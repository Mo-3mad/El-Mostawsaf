#include <BLE2902.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <ClosedCube_MAX30205.h>
#include <MAX30105.h>
#include <MPU6050.h>
#include <Wire.h>
#include <freertos/semphr.h>


#define DEBUG_MODE 1 // Set to 0 for silent production build

#if DEBUG_MODE
#define DEBUG_PRINT(x) Serial.print(x)
#define DEBUG_PRINTLN(x) Serial.println(x)
#define DEBUG_PRINTF(...) Serial.printf(__VA_ARGS__)
#else
#define DEBUG_PRINT(x)
#define DEBUG_PRINTLN(x)
#define DEBUG_PRINTF(...)
#endif

// --- Pin Definitions & Hardware Config ---
#define PULSE_PIN 11
#define PULSE_PWR_PIN 10
#define BATT_PIN 8

// Battery ADC Mapping (100k/100k voltage divider on 4.2V LiPo)
const int ADC_BATT_MIN = 2000;
const int ADC_BATT_MAX = 2600;

// ======== CONFIGURATION ========
unsigned long normalInterval = 270000; // 4.5 Minutes asleep
unsigned long readDuration = 30000;    // 30 Seconds awake
unsigned long liveTimeout = 8000;      // Watchdog timeout

enum DeviceMode {
  MODE_SLEEP = 0,
  MODE_SCHEDULED = 1,
  MODE_LIVE_ALL = 2,
  MODE_LIVE_HR = 3,
  MODE_LIVE_SPO2 = 4,
  MODE_LIVE_TEMP = 5
};

bool isLiveMode(DeviceMode m) {
  return (m == MODE_LIVE_ALL || m == MODE_LIVE_HR || m == MODE_LIVE_SPO2 ||
          m == MODE_LIVE_TEMP);
}

// Thread-safe state management
DeviceMode currentMode = MODE_SLEEP;
DeviceMode prevMode = MODE_SLEEP;

// Volatile shared variables
volatile DeviceMode pendingMode = MODE_SLEEP;
volatile bool modeChangedAsync = false;
volatile unsigned long sharedLiveKeepAlive = 0;
volatile bool deviceConnected = false;
volatile bool triggerManualSession = false; // NEW: Triggers the 30s manual read
SemaphoreHandle_t modeMutex;

// Safe State Request Funnel
void requestModeChange(DeviceMode newMode, TickType_t waitTicks) {
  if (xSemaphoreTake(modeMutex, waitTicks)) {
    pendingMode = newMode;
    modeChangedAsync = true;
    xSemaphoreGive(modeMutex);
  } else {
    DEBUG_PRINTLN(">>> WARN: requestModeChange mutex contention, will retry");
  }
}

unsigned long lastLiveKeepAlive = 0;
unsigned long lastSessionTime = 0;

// 14-byte packed payload
struct __attribute__((__packed__)) MedicalData {
  float temp;
  uint32_t steps;
  uint16_t heartRate;
  uint8_t spo2;
  uint8_t sleepScore;
  uint8_t batt;
  uint8_t status;
} myData;

static_assert(sizeof(MedicalData) <= 20,
              "Payload exceeds default 20-byte BLE ATT MTU");

// OFFLINE CACHE
#define CACHE_SIZE 144
MedicalData offlineCache[CACHE_SIZE];
int cacheHead = 0;
int cacheTail = 0;
int cacheCount = 0;

// Global Trackers
long sumHR = 0, sumSpO2 = 0;
float sumTemp = 0;
int cntHR = 0, cntSpO2 = 0, cntTemp = 0;
unsigned long lastAccTime = 0;
float globalBattEMA = -1.0f;
unsigned long lastLiveScoreReset = 0;

// Global Analog State
float smoothedSignal = 0, baselineEMA = 2040, currentBPM = 0;
bool isPeak = false;
unsigned long lastAnalogBeat = 0;

MAX30105 pulseOX;
ClosedCube_MAX30205 max30205;
MPU6050 mpu;

BLECharacteristic *pNotifyChar;

// Hardware Tracking
uint32_t stepCount = 0;
float motionAccumulator = 0;
unsigned long lastStepTime = 0;
float filteredMag = 1.0f;
uint8_t tempAddress = 0;

// ======== CALLBACKS ========
class ControlCallbacks : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *pCharacteristic) {
    String rxValue = pCharacteristic->getValue();
    if (rxValue.length() > 0) {
      uint8_t cmd = rxValue[0];
      DEBUG_PRINTF(">>> BLE Write Received: 0x%02X (Length: %d)\n", cmd,
                   rxValue.length());
      DeviceMode targetMode = currentMode;
      bool isManualTrigger = false;

      if (cmd == 0x30) {
        // Only force sleep if we are in a LIVE mode.
        if (isLiveMode(currentMode))
          targetMode = MODE_SLEEP;
      } else if (cmd == 0x31)
        targetMode = MODE_LIVE_ALL;
      else if (cmd == 0x32)
        targetMode = MODE_LIVE_HR;
      else if (cmd == 0x33)
        targetMode = MODE_LIVE_SPO2;
      else if (cmd == 0x34)
        targetMode = MODE_LIVE_TEMP;
      else if (cmd == 0x35) {
        // APP COMMAND: Force a 30s Scheduled Session
        targetMode = MODE_SCHEDULED;
        isManualTrigger = true;
      }

      if (xSemaphoreTake(modeMutex, portMAX_DELAY)) {
        pendingMode = targetMode;
        modeChangedAsync = true;
        if (isLiveMode(targetMode))
          sharedLiveKeepAlive = millis();
        if (isManualTrigger)
          triggerManualSession = true;
        xSemaphoreGive(modeMutex);
      }
    } else {
      DEBUG_PRINTLN(">>> BLE Write Warning: Empty payload received");
    }
  }
};

class ServerCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer *pServer) {
    deviceConnected = true;
    DEBUG_PRINTLN(">>> BLE Connected");
  }
  void onDisconnect(BLEServer *pServer) {
    deviceConnected = false;

    // Only force sleep if the app disconnected during a live stream.
    if (isLiveMode(currentMode)) {
      requestModeChange(MODE_SLEEP, portMAX_DELAY);
    }

    BLEDevice::startAdvertising();
    DEBUG_PRINTLN(">>> BLE Disconnected");
  }
};

void resetAveraging() {
  sumHR = 0;
  sumSpO2 = 0;
  sumTemp = 0;
  cntHR = 0;
  cntSpO2 = 0;
  cntTemp = 0;
  lastAccTime = millis();
}

uint8_t getBatteryEMA() {
  int rawBatt = analogRead(BATT_PIN);
  float instantBatt =
      constrain(map(rawBatt, ADC_BATT_MIN, ADC_BATT_MAX, 0, 100), 0, 100);
  globalBattEMA = (globalBattEMA < 0)
                      ? instantBatt
                      : (globalBattEMA * 0.9f) + (instantBatt * 0.1f);
  return (uint8_t)globalBattEMA;
}

void setup() {
  Serial.begin(115200);
  Wire.begin(12, 13);
  Wire.setClock(100000);

  modeMutex = xSemaphoreCreateMutex();

  pinMode(PULSE_PIN, INPUT);
  pinMode(PULSE_PWR_PIN, OUTPUT);
  digitalWrite(PULSE_PWR_PIN, LOW);

  if (pulseOX.begin(Wire, I2C_SPEED_FAST)) {
    pulseOX.setup(0x19, 1, 2, 100, 411, 4096);
  }
  mpu.initialize();

  byte possibleAddresses[] = {0x48, 0x49, 0x4A, 0x4B, 0x4C};
  for (int i = 0; i < 5; i++) {
    Wire.beginTransmission(possibleAddresses[i]);
    if (Wire.endTransmission() == 0) {
      tempAddress = possibleAddresses[i];
      max30205.begin(tempAddress);
      break;
    }
  }

  // Sync boot sequence correctly
  lastSessionTime = millis();
  currentMode = MODE_SCHEDULED;
  pendingMode = MODE_SCHEDULED;
  resetAveraging();
  motionAccumulator = 0;

  BLEDevice::init("El-Mostawsaf_Band");
  BLEServer *pServer = BLEDevice::createServer();
  pServer->setCallbacks(new ServerCallbacks());

  BLEService *pService =
      pServer->createService("4fafc201-1fb5-459e-8fcc-c5c9c331914b");
  pNotifyChar =
      pService->createCharacteristic("beb5483e-36e1-4688-b7f5-ea07361b26a8",
                                     BLECharacteristic::PROPERTY_NOTIFY);
  pNotifyChar->addDescriptor(new BLE2902());

  BLECharacteristic *pControlChar = pService->createCharacteristic(
      "1ccebe06-6df7-46dc-a8fb-0ec694a919ea",
      BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  pControlChar->setCallbacks(new ControlCallbacks());

  pService->start();
  BLEDevice::getAdvertising()->start();
  DEBUG_PRINTLN(">>> System Ready.");
}

void loop() {
  unsigned long currentMillis = millis();

  // --- 1. THREAD-SAFE STATE SYNC ---
  if (xSemaphoreTake(modeMutex, 0)) {
    if (modeChangedAsync) {
      currentMode = pendingMode;
      modeChangedAsync = false;
    }
    // Manual Trigger Sync
    if (triggerManualSession) {
      lastSessionTime = currentMillis; // Reset the 30s / 5m clock!
      triggerManualSession = false;
      DEBUG_PRINTLN(">>> MANUAL TRIGGER: 30s Session Started & Clocks Reset");
    }

    lastLiveKeepAlive = sharedLiveKeepAlive;
    xSemaphoreGive(modeMutex);
  }

  // --- 2. WATCHDOG & SCHEDULER (State Modifiers) ---
  if (isLiveMode(currentMode) &&
      (currentMillis - lastLiveKeepAlive > liveTimeout)) {
    DEBUG_PRINTLN(">>> Watchdog Timeout: Forcing Sleep");
    requestModeChange(MODE_SLEEP, 0);
  }

  bool sessionJustEnded = false; // Prevents double-transition race

  // Scheduled Session Logic
  if (currentMode == MODE_SCHEDULED) {
    if (currentMillis - lastSessionTime > readDuration) {

      MedicalData avgData = {0};

      avgData.heartRate = (cntHR > 0) ? (uint16_t)(sumHR / cntHR) : 0;
      avgData.spo2 = (cntSpO2 > 0) ? (uint8_t)(sumSpO2 / cntSpO2) : 0;
      if (cntTemp > 0)
        avgData.temp = (sumTemp / cntTemp);
      avgData.steps = stepCount;
      avgData.sleepScore =
          constrain(100 - (int)(motionAccumulator / 5.0), 0, 100);
      avgData.batt = getBatteryEMA();
      avgData.status = 1;

      if (deviceConnected && cacheCount == 0) {
        pNotifyChar->setValue((uint8_t *)&avgData, sizeof(avgData));
        pNotifyChar->notify();
        DEBUG_PRINTLN(">>> Scheduled Packet Sent");
      } else {
        offlineCache[cacheHead] = avgData;
        cacheHead = (cacheHead + 1) % CACHE_SIZE;
        if (cacheCount < CACHE_SIZE)
          cacheCount++;
        else
          cacheTail = (cacheTail + 1) % CACHE_SIZE;
        DEBUG_PRINTF(">>> Cached Packet. Total: %d\n", cacheCount);
      }

      motionAccumulator = 0;
      requestModeChange(MODE_SLEEP, 0);
      lastSessionTime = currentMillis;
      sessionJustEnded = true;
    }
  }
  // Wake-up Logic (Only if NOT just ended)
  else if (!sessionJustEnded && currentMode == MODE_SLEEP &&
           (currentMillis - lastSessionTime > normalInterval)) {
    DEBUG_PRINTLN(">>> Wake Timer: Scheduled Session Starting");
    requestModeChange(MODE_SCHEDULED, 0);
    lastSessionTime = currentMillis;
  }

  // --- 3. CENTRALIZED TRANSITION HANDLER ---
  if (currentMode != prevMode) {
    resetAveraging();

    if (isLiveMode(currentMode) && !isLiveMode(prevMode)) {
      lastLiveScoreReset = currentMillis;
    }

    bool needHR = (currentMode == MODE_SCHEDULED ||
                   currentMode == MODE_LIVE_ALL || currentMode == MODE_LIVE_HR);
    bool needSpO2 =
        (currentMode == MODE_SCHEDULED || currentMode == MODE_LIVE_ALL ||
         currentMode == MODE_LIVE_SPO2);
    bool needTemp =
        (currentMode == MODE_SCHEDULED || currentMode == MODE_LIVE_ALL ||
         currentMode == MODE_LIVE_TEMP);

    bool prevNeedHR = (prevMode == MODE_SCHEDULED ||
                       prevMode == MODE_LIVE_ALL || prevMode == MODE_LIVE_HR);
    bool prevNeedSpO2 =
        (prevMode == MODE_SCHEDULED || prevMode == MODE_LIVE_ALL ||
         prevMode == MODE_LIVE_SPO2);
    bool prevNeedTemp =
        (prevMode == MODE_SCHEDULED || prevMode == MODE_LIVE_ALL ||
         prevMode == MODE_LIVE_TEMP);

    // Power Management Execute
    if (needHR && !prevNeedHR) {
      digitalWrite(PULSE_PWR_PIN, HIGH);
      smoothedSignal = 0;
      baselineEMA = 2040;
      currentBPM = 0;
      isPeak = false;
      lastAnalogBeat = 0;
      DEBUG_PRINTLN(">>> Pulse Sensor Powered ON");
    } else if (!needHR && prevNeedHR) {
      digitalWrite(PULSE_PWR_PIN, LOW);
      DEBUG_PRINTLN(">>> Pulse Sensor Powered OFF");
    }

    if (needSpO2 && !prevNeedSpO2) {
      pulseOX.setup(0x19, 1, 2, 100, 411, 4096);
    } else if (!needSpO2 && prevNeedSpO2) {
      pulseOX.setPulseAmplitudeIR(0);
      pulseOX.setPulseAmplitudeRed(0);
    }

    if (needTemp && !prevNeedTemp && tempAddress != 0) {
      Wire.beginTransmission(tempAddress);
      Wire.write(0x01);
      Wire.endTransmission(false);
      Wire.requestFrom((uint16_t)tempAddress, (uint8_t)1);
      if (Wire.available()) {
        uint8_t conf = Wire.read();
        Wire.beginTransmission(tempAddress);
        Wire.write(0x01);
        Wire.write(conf & ~0x01);
        Wire.endTransmission();
      }
    } else if (!needTemp && prevNeedTemp && tempAddress != 0) {
      Wire.beginTransmission(tempAddress);
      Wire.write(0x01);
      Wire.endTransmission(false);
      Wire.requestFrom((uint16_t)tempAddress, (uint8_t)1);
      if (Wire.available()) {
        uint8_t conf = Wire.read();
        Wire.beginTransmission(tempAddress);
        Wire.write(0x01);
        Wire.write(conf | 0x01);
        Wire.endTransmission();
      }
    }

    prevMode = currentMode;
  }

  // --- 4. HOT LOOP: MOTION TRACKING ---
  int16_t ax, ay, az;
  mpu.getAcceleration(&ax, &ay, &az);

  float ax_g = ax / 16384.0f;
  float ay_g = ay / 16384.0f;
  float az_g = az / 16384.0f;
  float rawMag = sqrtf(ax_g * ax_g + ay_g * ay_g + az_g * az_g);

  filteredMag = (filteredMag * 0.8f) + (rawMag * 0.2f);

  if (filteredMag > 1.35f && (currentMillis - lastStepTime > 400)) {
    stepCount++;
    lastStepTime = currentMillis;
  }

  float motionDiff = abs(filteredMag - 1.0f);
  if (motionDiff > 0.08f)
    motionAccumulator += motionDiff;

  // --- 5. DATA ACQUISITION & ACCUMULATION ---
  if (currentMode != MODE_SLEEP) {

    // A. Heart Rate
    if (currentMode == MODE_SCHEDULED || currentMode == MODE_LIVE_ALL ||
        currentMode == MODE_LIVE_HR) {
      int rawPulse = analogRead(PULSE_PIN);
      smoothedSignal = (smoothedSignal == 0)
                           ? rawPulse
                           : (smoothedSignal * 0.7) + (rawPulse * 0.3);
      baselineEMA = (baselineEMA * 0.95) + (rawPulse * 0.05);

      if (smoothedSignal > baselineEMA + 25 && !isPeak &&
          (currentMillis - lastAnalogBeat > 400)) {
        isPeak = true;
        if (lastAnalogBeat == 0) {
          lastAnalogBeat = currentMillis;
        } else {
          int calcBPM = 60000 / (currentMillis - lastAnalogBeat);
          lastAnalogBeat = currentMillis;
          if (calcBPM > 50 && calcBPM < 110) {
            currentBPM = (currentBPM == 0)
                             ? calcBPM
                             : (currentBPM * 0.95) + (calcBPM * 0.05);
            myData.heartRate = (uint16_t)currentBPM;
          }
        }
      } else if (smoothedSignal <= baselineEMA + 5) {
        isPeak = false;
      }
      if (currentMillis - lastAnalogBeat > 1500 && lastAnalogBeat != 0) {
        myData.heartRate = 0;
        currentBPM = 0;
      }
    } else {
      myData.heartRate = 0;
    }

    // B. SpO2 Read
    // WARNING: The following SpO2 formula is an empirical approximation using a
    // fixed offset. It MUST be clinically calibrated against a medical-grade
    // reference pulse oximeter before deployment in a diagnostic or clinical
    // environment.
    if (currentMode == MODE_SCHEDULED || currentMode == MODE_LIVE_ALL ||
        currentMode == MODE_LIVE_SPO2) {
      long ir = pulseOX.getIR();
      myData.spo2 =
          (ir > 50000)
              ? constrain(
                    (int)((110.0 - (25.0 * ((float)pulseOX.getRed() / ir))) +
                          7.0),
                    80, 100)
              : 0;
    } else {
      myData.spo2 = 0;
    }

    // C. Temp & Accumulation (1Hz)
    if (currentMode == MODE_SCHEDULED && (currentMillis - lastAccTime > 1000)) {
      if (myData.heartRate > 0) {
        sumHR += myData.heartRate;
        cntHR++;
      }
      if (myData.spo2 > 0) {
        sumSpO2 += myData.spo2;
        cntSpO2++;
      }

      if (tempAddress != 0) {
        float t = max30205.readTemperature();
        if (t > 10.0 && t < 60.0) {
          sumTemp += t;
          cntTemp++;
          myData.temp = t;
        }
      }
      lastAccTime = currentMillis;
    }
  }

  // --- 6. BLE ROUTER (Interleaved Timers) ---
  static unsigned long lastCacheTx = 0;
  static unsigned long lastLiveTx = 0;

  if (deviceConnected) {
    // Dump Offline Cache
    if (cacheCount > 0 && (currentMillis - lastCacheTx > 500)) {
      MedicalData cd = offlineCache[cacheTail];
      cd.status = 100; // FLAG: CACHED
      pNotifyChar->setValue((uint8_t *)&cd, sizeof(cd));
      pNotifyChar->notify();
      cacheTail = (cacheTail + 1) % CACHE_SIZE;
      cacheCount--;
      lastCacheTx = currentMillis;
      DEBUG_PRINTF(">>> Flushing Cache... Remaining: %d\n", cacheCount);
      yield();
    }

    // Live Mode Notify
    if (isLiveMode(currentMode) && (currentMillis - lastLiveTx > 1500)) {
      if (currentMode == MODE_LIVE_ALL || currentMode == MODE_LIVE_TEMP) {
        if (tempAddress != 0) {
          float t = max30205.readTemperature();
          if (t > 10.0 && t < 60.0)
            myData.temp = t;
        }
      } else {
        // Explicitly zero out temp so the Flutter app knows the sensor is
        // offline
        myData.temp = 0.0f;
      }

      myData.steps = stepCount;
      myData.sleepScore =
          constrain(100 - (int)(motionAccumulator / 5.0), 0, 100);

      if (currentMillis - lastLiveScoreReset > 30000) {
        motionAccumulator = 0;
        lastLiveScoreReset = currentMillis;
      }

      myData.batt = getBatteryEMA();
      myData.status = currentMode;

      pNotifyChar->setValue((uint8_t *)&myData, sizeof(myData));
      pNotifyChar->notify();
      lastLiveTx = currentMillis;

      DEBUG_PRINTF("LIVE [%d] HR:%d SpO2:%d Temp:%.1f Stp:%d Slp:%d Bat:%d\n",
                   currentMode, myData.heartRate, myData.spo2, myData.temp,
                   myData.steps, myData.sleepScore, myData.batt);

      yield();
    }
  }

  delay(10);
}
