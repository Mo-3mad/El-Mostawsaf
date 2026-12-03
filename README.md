<div align="center">

# El-Mostawsaf — Smart Hospital Ecosystem

**End-to-end AI-assisted hospital platform uniting an encrypted Node.js + PostgreSQL RLS backend, bilingual Flutter patient app, doctor/admin web portals, multimodal clinical AI, and a custom ESP32-S3 BLE medical band.**

*Graduation Project · Grade A+ · Benha University, Faculty of Engineering at Shoubra (2025–2026)*

[![Grade](https://img.shields.io/badge/Grade-A%2B-10b981?style=for-the-badge)](https://github.com/Mo-3mad/El-Mostawsaf)
[![Role](https://img.shields.io/badge/Role-Team%20Leader-38bdf8?style=for-the-badge)](https://github.com/Mo-3mad)
[![Backend](https://img.shields.io/badge/Node.js-Express%20%2B%20PostgreSQL%20RLS-339933?style=for-the-badge&logo=node.js&logoColor=white)](Project/Backend)
[![Mobile](https://img.shields.io/badge/Flutter-Dart%203%20%2B%20SQLCipher-02569B?style=for-the-badge&logo=flutter&logoColor=white)](Project/Flutter)
[![Firmware](https://img.shields.io/badge/ESP32--S3-BLE%20Wearable-E7352C?style=for-the-badge&logo=espressif&logoColor=white)](Project/Band)
[![AI](https://img.shields.io/badge/AI-MedGemma%20%2B%20RAG%20%2B%20FastAPI-7C3AED?style=for-the-badge)](Project/Backend/src/routes/ai.routes.js)

[Overview Video](Elmostawsaf%20Video.mp4) · [Mobile Demo](DEMO/Mobile%20App%20Demo.mp4) · [Doctor Demo](DEMO/Doctor%20Portal%20Demo.mp4) · [Admin Demo](DEMO/Admin%20Portal%20Demo.mp4) · [Project Book PDF](Term%202/Graduation%20Project%20book/El-Mostawsaf%20Book.pdf) · [A1 Poster PDF](Term%202/Poster/El-Mostawsaf_Poster_A1.pdf)

</div>

---

## Visual Preview

<p align="center">
  <img src="Term%202/Graduation%20Project%20book/latex/figures/fig9a_architecture.png" alt="El-Mostawsaf 5-Layer System Architecture" width="92%" />
</p>

<table>
  <tr>
    <td align="center" width="33%">
      <img src="Term%202/Graduation%20Project%20book/latex/figures/Screenshot_20260615-013821.png" alt="Flutter Patient Dashboard & BLE Vitals" height="320" /><br/>
      <sub><b>Patient Flutter App &amp; Live BLE Vitals</b></sub>
    </td>
    <td align="center" width="33%">
      <img src="Term%202/Graduation%20Project%20book/latex/figures/image24.jpeg" alt="Physician Web Dashboard" height="320" /><br/>
      <sub><b>Physician Web Portal (Dark UI)</b></sub>
    </td>
    <td align="center" width="33%">
      <img src="Term%202/Graduation%20Project%20book/latex/figures/image19.jpeg" alt="Admin Users Management Portal" height="320" /><br/>
      <sub><b>Admin Management Portal</b></sub>
    </td>
  </tr>
</table>

---

## Overview

**El-Mostawsaf** addresses fragmented electronic medical records (EMRs), delayed specialist triage, and disconnected home monitoring by combining mobile, web, cloud database security, AI clinical assistance, and custom wearable hardware into one cohesive clinical workflow.

### Core Subsystems

| Subsystem | Directory | Tech Stack & Responsibilities |
|---|---|---|
| **Backend REST API** | [`Project/Backend/`](Project/Backend) | Node.js (>=18), Express, PostgreSQL with transaction-scoped Row-Level Security (`runWithRLS`), JWT + 2FA OTP auth, AES-256-CBC field encryption, Agora RTC tokens, Nodemailer, Winston logging |
| **Database & RLS** | [`Project/Backend/myhealth_db_schema.sql`](Project/Backend/myhealth_db_schema.sql) & [`Project/Database/`](Project/Database) | MyHealthDB (`pgcrypto`, `pg_stat_statements`), `FORCE ROW LEVEL SECURITY` policies, monthly partitioned `audit_logs_all`, encrypted medical views (`pgp_sym_decrypt`), Supabase SQL extension |
| **Patient Mobile App** | [`Project/Flutter/`](Project/Flutter) | Cross-platform Flutter (`Provider` + `BLoC`), encrypted offline cache (`sqflite_sqlcipher`), biometric lock (`local_auth`), BLE GATT wearable sync (`flutter_blue_plus`), Agora video calls, Arabic/English (`l10n`) |
| **Physician & Admin Portals** | [`Project/Frontend/`](Project/Frontend) | Static HTML5 + Bootstrap 5.3 + Vanilla JS portals with Agora WebRTC teleconsultations (`AgoraRTC_N-4.20.0.js`), Chart.js analytics, PDF export (`html2pdf.js`), and maintenance mode |
| **BLE Medical Band** | [`Project/Band/Band_Code/`](Project/Band/Band_Code) | ESP32-S3 Super Mini firmware interfacing `MAX30105`, `MAX30205`, `MPU6050`, analog pulse sensor, and Li-Po battery ADC with 144-slot offline ring cache and power-saving sleep cycles |
| **Wearable Ingestion Worker** | [`Project/Flutter/backend/data-processing-microservice/`](Project/Flutter/backend/data-processing-microservice) | FastAPI (`0.109.0`) + RabbitMQ (`pika` `health_data_queue`) asynchronous vitals ingestion & threshold alerting service |
| **Cloud AI Gateway** | [`ai.routes.js`](Project/Backend/src/routes/ai.routes.js) & [`ch6_ai_backend.tex`](Term%202/Graduation%20Project%20book/latex/chapters/ch6_ai_backend.tex) | Hosted Modal Labs FastAPI + Gradio service (LangChain + `GPT-OSS-120B`, Hybrid `FAISS` + `BM25` Arabic medical RAG, LoRA fine-tuned `MedGemma-4B-IT` vision analysis, 22-biomarker Lab CDSS) |

---

## System Architecture & Security Model

```mermaid
flowchart LR
  Band["ESP32-S3 Medical Band<br/>MAX30105 · MAX30205 · MPU6050"] -->|BLE GATT Notify 14B| App["Flutter Patient App<br/>SQLCipher · Agora · AR/EN"]
  Web["Doctor & Admin Portals<br/>Bootstrap 5 · AgoraRTC"] -->|HTTPS / REST + JWT| API["Node.js + Express API<br/>AES-256-CBC · Helmet · Joi"]
  App -->|HTTPS / REST + JWT| API
  API -->|SET LOCAL RLS Context| PG[("PostgreSQL + pgcrypto<br/>FORCE ROW LEVEL SECURITY")]
  API -->|Proxied AI Requests| AI["Modal Labs AI Gateway<br/>GPT-OSS-120B · FAISS/BM25 · MedGemma-4B"]
  App -->|Batch Vitals| Ingest["FastAPI Ingestion API"] -->|health_data_queue| RMQ["RabbitMQ Worker<br/>Threshold Analysis"]
```

### Security Highlights
- **PostgreSQL Row-Level Security (`FORCE ROW LEVEL SECURITY`):** Every protected request runs inside `runWithRLS(userId, userRole, queryFn)`, binding `app.current_user_id`, `app.current_user_role`, and `app.encryption_key` cleanly per transaction.
- **Defense-in-Depth Encryption:** Field-level AES-256-CBC encryption (`ivHex:encryptedHex`) in Node.js alongside database-level `pgcrypto` (`pgp_sym_encrypt` / `pgp_sym_decrypt`, `bcrypt` password triggers), partitioned monthly audit logs (`audit_logs_all_YYYY_MM`), and `SQLCipher` local storage in Flutter.

---

## ESP32-S3 BLE Medical Band Specification

| Parameter | Specification |
|---|---|
| **MCU / Advertised Name** | ESP32-S3 Super Mini · `"El-Mostawsaf_Band"` |
| **GATT Service UUID** | `4fafc201-1fb5-459e-8fcc-c5c9c331914b` |
| **Notify Characteristic (14B packed)** | `beb5483e-36e1-4688-b7f5-ea07361b26a8` (`temp`, `steps`, `heartRate`, `spo2`, `sleepScore`, `batt`, `status`) |
| **Control Characteristic (Write)** | `1ccebe06-6df7-46dc-a8fb-0ec694a919ea` (`0x30` sleep, `0x31` live all, `0x32` HR, `0x33` SpO2, `0x34` temp, `0x35` manual 30s) |
| **I2C Bus (`100 kHz`)** | `SDA = GPIO 12`, `SCL = GPIO 13` · `MAX30105` (SpO2/PPG), `MAX30205` (`0x48`–`0x4C` Temp), `MPU6050` (Steps/Sleep) |
| **Analog & Power Pins** | `PULSE_PIN = GPIO 11`, `PULSE_PWR_PIN = GPIO 10`, `BATT_PIN = GPIO 8` (`2000–2600` ADC calibration) |
| **Offline Buffering** | 144-slot ring cache (`CACHE_SIZE = 144`) · 4.5-min sleep / 30s active duty cycle |

---

## Repository Structure

```text
El-Mostawsaf/
├── Project/
│   ├── Backend/                          # Express REST API, RLS middleware, MyHealthDB v1.2 SQL
│   │   ├── src/{config,controllers,middleware,queries,routes,utils}/
│   │   ├── myhealth_db_schema.sql
│   │   ├── package.json
│   │   └── .env.example
│   ├── Database/                         # Extended Supabase schema, RLS.sql, permissions_supabase.sql
│   ├── Frontend/                         # Static Doctor & Admin web portals (HTML/Bootstrap/JS + Agora)
│   ├── Flutter/                          # Cross-platform patient app + AR/EN localization
│   │   ├── lib/
│   │   ├── pubspec.yaml
│   │   ├── .env.example
│   │   └── backend/data-processing-microservice/   # FastAPI + RabbitMQ worker
│   └── Band/Band_Code/Band_Code.ino      # ESP32-S3 wearable firmware
├── DEMO/                                 # Admin, Doctor, and Mobile demo videos
├── Term 1/                               # Proposal, Research Plan, Book, Presentation & WEB captures
├── Term 2/                               # Final LaTeX book, chapters, figures & A1 Poster
└── Elmostawsaf Video.mp4                 # Full ecosystem overview video
```

---

## Getting Started

### 1. Database & Backend API
```bash
# Configure PostgreSQL (apply Project/Backend/myhealth_db_schema.sql or Project/Database/ files)
cd Project/Backend
cp .env.example .env   # Fill DB credentials, JWT_SECRET, DB_ENCRYPTION_KEY, AGORA_APP_*, AI_API_KEY
npm install
npm run dev            # Runs server.js with nodemon (or: npm start)
```

### 2. Patient Flutter Mobile App
```bash
cd Project/Flutter
cp .env.example .env   # Set API_BASE_URL
flutter pub get
flutter run
```

### 3. Doctor & Admin Web Portals
Serve [`Project/Frontend/`](Project/Frontend) using any static HTTP server (e.g., VS Code Live Server or `python -m http.server`) and point [`Project/Frontend/js/api.js`](Project/Frontend/js/api.js) to your running backend URL.

### 4. Wearable Ingestion Microservice (Optional Local Worker)
```bash
cd Project/Flutter/backend/data-processing-microservice
cp .env.example .env   # Configure RABBITMQ_URL and service host/port
pip install -r requirements.txt
uvicorn main:app --host 0.0.0.0 --port 8000
# In a second terminal (requires RabbitMQ):
python worker.py
```

---

## Documentation & Demos

- **Full Thesis Book (LaTeX + PDF):** [`Term 2/Graduation Project book/El-Mostawsaf Book.pdf`](Term%202/Graduation%20Project%20book/El-Mostawsaf%20Book.pdf)
- **A1 Graduation Poster:** [`Term 2/Poster/El-Mostawsaf_Poster_A1.pdf`](Term%202/Poster/El-Mostawsaf_Poster_A1.pdf)
- **Video Walkthroughs:** [`Elmostawsaf Video.mp4`](Elmostawsaf%20Video.mp4) and the three module demos inside [`DEMO/`](DEMO)

---

## Author & Role

**Mohamed Emad Fawzy** — Team Leader (Communication & Computer Engineering, Benha University)  
GitHub: [@Mo-3mad](https://github.com/Mo-3mad) · LinkedIn: [moo-emad](https://linkedin.com/in/moo-emad)
