import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../providers/health_provider.dart';
import '../../widgets/health_chart.dart';
import '../../widgets/premium_app_bar.dart';
import '../../l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/services/pdf_report_service.dart';
import '../../models/medical_history.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../core/services/api_service.dart';
class VitalsScreen extends StatefulWidget {
  const VitalsScreen({super.key});

  @override
  State<VitalsScreen> createState() => _VitalsScreenState();
}

class _VitalsScreenState extends State<VitalsScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late HealthProvider _healthProvider;
  final ScrollController _scrollController = ScrollController();
  final ApiService _apiService = ApiService();

  bool _isMeasuring = false;
  bool _isMeasurementCompleted = false;
  String? _measurementFinalResult;
  bool _isRefreshing = false;
  int _measurementRemainingSeconds = 30;
  Timer? _measurementTimer;
  Timer? _refreshAutoOffTimer;
  String? _measuringLabel;
  int? _targetMeasuringMode;
  List<int> _measuredHRs = [];
  List<int> _measuredSpO2s = [];
  List<double> _measuredTemps = [];
  dynamic _lastProcessedTimestamp;

  int? _lastValidHeartRate;
  int? _lastValidSpO2;
  double? _lastValidTemp;
  int? _lastValidSteps;
  int? _lastValidSleepScore;

  @override
  void initState() {
    super.initState();
    _healthProvider = Provider.of<HealthProvider>(context, listen: false);
    _tabController = TabController(length: 3, vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _healthProvider.fetchAiAnalyses();
      if (!mounted) return;
      _healthProvider.startLiveMonitoring();
      // Restore user's preferred mode (Continuous Live or Standby) when returning to this screen
      if (_healthProvider.userPreferredMode == 0x31) {
        _healthProvider.updateBandMode(0x31);
      }
    });
  }

  void _handleTabSelection() {
    // Left empty so it doesn't auto-trigger the sensors on tab swipe
  }

  @override
  void dispose() {
    _measurementTimer?.cancel();
    _refreshAutoOffTimer?.cancel();
    _tabController.removeListener(_handleTabSelection);

    // Return band to Sleep (0x30)
    _healthProvider.setScreenMode(0x30);

    _healthProvider.stopLiveMonitoring();
    _tabController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _startMeasurement(int modeVal, String label) {
    _measurementTimer?.cancel();
    _healthProvider.updateBandMode(modeVal);

    // Scroll to top of page to see the countdown and animation card
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOut,
      );
    }

    setState(() {
      _isMeasuring = true;
      _isMeasurementCompleted = false;
      _measurementFinalResult = null;
      _measurementRemainingSeconds = 30;
      _measuringLabel = label;
      _targetMeasuringMode = modeVal;
      _measuredHRs = [];
      _measuredSpO2s = [];
      _measuredTemps = [];
      _lastProcessedTimestamp = null;
    });

    _measurementTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_measurementRemainingSeconds > 1) {
          _measurementRemainingSeconds--;
        } else {
          timer.cancel();
          _measurementRemainingSeconds = 0;
          _healthProvider.updateBandMode(_healthProvider
              .userPreferredMode); // Return to user's preferred mode

          // Calculate average of collected valid measurements
          int? finalHr;
          int? finalSpO2;
          double? finalTemp;

          if (_measuredHRs.isNotEmpty) {
            finalHr =
                (_measuredHRs.reduce((a, b) => a + b) / _measuredHRs.length)
                    .round();
          }
          if (_measuredSpO2s.isNotEmpty) {
            finalSpO2 =
                (_measuredSpO2s.reduce((a, b) => a + b) / _measuredSpO2s.length)
                    .round();
          }
          if (_measuredTemps.isNotEmpty) {
            final double sumTemp = _measuredTemps.reduce((a, b) => a + b);
            finalTemp = double.parse(
                (sumTemp / _measuredTemps.length).toStringAsFixed(1));
          }

          // We no longer save manual measurements to the database
          // so they don't pollute the trends and AI analysis.
          // if (finalHr != null || finalSpO2 != null || finalTemp != null) {
          //   _healthProvider.saveManualMeasurement(...);
          // }

          final isAr = AppLocalizations.of(context)?.localeName == 'ar';
          String resultText = '';

          if (_targetMeasuringMode == 0x32 && finalHr != null) {
            resultText += '${isAr ? 'متوسط النبض' : 'Avg HR'}: $finalHr bpm\n';
          } else if (_targetMeasuringMode == 0x33 && finalSpO2 != null) {
            resultText +=
                '${isAr ? 'متوسط الأكسجين' : 'Avg SpO2'}: $finalSpO2%\n';
          } else if (_targetMeasuringMode == 0x34 && finalTemp != null) {
            resultText +=
                '${isAr ? 'متوسط الحرارة' : 'Avg Temp'}: $finalTemp °C';
          }

          if (resultText.isEmpty) {
            resultText = isAr
                ? 'لم يتم التقاط قراءات صحيحة.'
                : 'No valid readings captured.';
          }

          _measurementFinalResult = resultText;
          _isMeasurementCompleted = true;
        }
      });
    });
  }

  void _cancelMeasurement() {
    _measurementTimer?.cancel();
    _healthProvider.updateBandMode(
        _healthProvider.userPreferredMode); // Return to user's preferred mode
    setState(() {
      _isMeasuring = false;
      _isMeasurementCompleted = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PremiumAppBar(
        title: Text(Theme.of(context).platform == TargetPlatform.iOS
            ? (l10n?.localeName == 'ar' ? 'المؤشرات الحيوية' : 'Vitals')
            : (l10n?.localeName == 'ar' ? 'المؤشرات الحيوية' : 'Vitals')),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Theme.of(context).brightness == Brightness.dark
              ? Colors.white
              : Colors.black87,
          unselectedLabelColor: Theme.of(context).brightness == Brightness.dark
              ? Colors.white70
              : Colors.black54,
          indicatorColor: Theme.of(context).brightness == Brightness.dark
              ? Colors.white
              : Colors.black87,
          tabs: [
            Tab(
              text: l10n?.localeName == 'ar' ? 'المؤشرات الحية' : 'Live Vitals',
            ),
            Tab(
              text: l10n?.localeName == 'ar'
                  ? 'تحليل المؤشرات'
                  : 'Vitals Analysis',
            ),
            Tab(
              text: l10n?.localeName == 'ar' ? 'الاتجاهات' : 'Trends',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildLiveVitalsView(),
          _buildAnalysisView(),
          _buildTrendsView(),
        ],
      ),
    );
  }

  Widget _buildLiveVitals(BuildContext context,
      Map<String, dynamic> currentData, Map<String, dynamic> testData) {
    final l10n = AppLocalizations.of(context);
    final isConnected = _healthProvider.isDeviceConnected;

    if (!isConnected) {
      return _buildNoDataState(context, isConnected);
    }

    // Seed from database if null
    final lastValidData = _healthProvider.getLastValidHealthData();
    if (lastValidData.isNotEmpty) {
      final int dbHr = lastValidData['heartRate'] as int? ?? 0;
      if (dbHr > 0) _lastValidHeartRate ??= dbHr;

      final int dbSpo2 = lastValidData['oxygenSaturation'] as int? ?? 0;
      if (dbSpo2 > 0) _lastValidSpO2 ??= dbSpo2;

      final double dbTemp =
          (lastValidData['temperature'] as num?)?.toDouble() ?? 0.0;
      if (dbTemp > 0.0) _lastValidTemp ??= dbTemp;

      final int dbSteps = lastValidData['steps'] as int? ?? 0;
      if (dbSteps > 0) _lastValidSteps ??= dbSteps;

      final int dbSleep = lastValidData['sleepScore'] as int? ?? 0;
      if (dbSleep > 0) _lastValidSleepScore ??= dbSleep;
    }

    // Accumulate valid readings during 30s measurement window from TEST data
    final timestamp = testData['timestamp'];
    if (_isMeasuring &&
        timestamp != null &&
        timestamp != _lastProcessedTimestamp) {
      _lastProcessedTimestamp = timestamp;

      final int hr = testData['heartRate'] as int? ?? 0;
      if (hr > 0) _measuredHRs.add(hr);

      final int spo2 = testData['oxygenSaturation'] as int? ?? 0;
      if (spo2 > 0) _measuredSpO2s.add(spo2);

      final double temp = (testData['temperature'] as num?)?.toDouble() ?? 0.0;
      if (temp > 0.0) _measuredTemps.add(temp);
    }

    // Update with non-zero live values ONLY if we aren't actively doing a manual 30s measurement
    // from CURRENT data (which ignores manual measurements)
    // and the incoming packet is not a residual manual measurement packet
    final int pktStatus = currentData['status'] as int? ?? 0;
    final bool isManualPacket = (pktStatus == 0x32 ||
        pktStatus == 0x33 ||
        pktStatus == 0x34 ||
        pktStatus == 0x35);

    if (!_isMeasuring && !isManualPacket) {
      final int rawHr = currentData['heartRate'] as int? ?? 0;
      if (rawHr > 0) _lastValidHeartRate = rawHr;

      final int rawSpo2 = currentData['oxygenSaturation'] as int? ?? 0;
      if (rawSpo2 > 0) _lastValidSpO2 = rawSpo2;

      final double rawTemp =
          (currentData['temperature'] as num?)?.toDouble() ?? 0.0;
      if (rawTemp > 0.0) _lastValidTemp = rawTemp;

      final int rawSteps = currentData['steps'] as int? ?? 0;
      if (rawSteps > 0) {
        _lastValidSteps = rawSteps;
      }
    }

    final int rawSleep = currentData['sleepScore'] as int? ?? 0;
    if (rawSleep > 0) {
      _lastValidSleepScore = rawSleep;
    }

    if (_isMeasuring) {
      final String liveValue;
      final IconData measureIcon;
      final Color measureColor;

      if (_targetMeasuringMode == 0x32) {
        final int hr = testData['heartRate'] as int? ?? 0;
        liveValue = hr == 0 ? '--' : '$hr BPM';
        measureIcon = Icons.favorite;
        measureColor = Colors.red;
      } else if (_targetMeasuringMode == 0x33) {
        final int spo2 = testData['oxygenSaturation'] as int? ?? 0;
        liveValue = spo2 == 0 ? '--' : '$spo2%';
        measureIcon = Icons.air;
        measureColor = Colors.cyan;
      } else if (_targetMeasuringMode == 0x34) {
        final double temp =
            (testData['temperature'] as num?)?.toDouble() ?? 0.0;
        liveValue = temp == 0.0 ? '--' : '${temp.toStringAsFixed(1)}°C';
        measureIcon = Icons.thermostat;
        measureColor = Colors.orange;
      } else {
        // Continuous Live (0x31) - Measuring all sensors
        final int hr = testData['heartRate'] as int? ?? 0;
        final int spo2 = testData['oxygenSaturation'] as int? ?? 0;
        final double temp =
            (testData['temperature'] as num?)?.toDouble() ?? 0.0;
        final String hrStr = hr == 0 ? '--' : '$hr';
        final String spo2Str = spo2 == 0 ? '--' : '$spo2%';
        final String tempStr =
            temp == 0.0 ? '--' : '${temp.toStringAsFixed(1)}°C';
        liveValue = 'HR: $hrStr | SpO2: $spo2Str | Temp: $tempStr';
        measureIcon = Icons.sensors;
        measureColor = Colors.purple;
      }

      return Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              colors: [
                measureColor.withValues(alpha: 0.15),
                Theme.of(context).cardColor,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _measuringLabel ?? '',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  Text(
                    '${_measurementRemainingSeconds}s',
                    style: TextStyle(
                      color: measureColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    height: 120,
                    width: 120,
                    child: CircularProgressIndicator(
                      value: _isMeasurementCompleted
                          ? 1.0
                          : _measurementRemainingSeconds / 30.0,
                      strokeWidth: 8,
                      color:
                          _isMeasurementCompleted ? Colors.green : measureColor,
                      backgroundColor: measureColor.withValues(alpha: 0.2),
                    ),
                  ),
                  Icon(
                      _isMeasurementCompleted
                          ? Icons.check_circle
                          : measureIcon,
                      color:
                          _isMeasurementCompleted ? Colors.green : measureColor,
                      size: 48),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                _isMeasurementCompleted
                    ? (l10n?.localeName == 'ar'
                        ? 'نتيجة القياس:'
                        : 'Average Result:')
                    : (l10n?.localeName == 'ar'
                        ? 'القيمة الحالية:'
                        : 'Current Reading:'),
                style: const TextStyle(color: Colors.grey, fontSize: 14),
              ),
              const SizedBox(height: 8),
              Text(
                _isMeasurementCompleted
                    ? (_measurementFinalResult ?? '')
                    : liveValue,
                style: TextStyle(
                  color: _isMeasurementCompleted ? Colors.green : measureColor,
                  fontWeight: FontWeight.bold,
                  fontSize:
                      (_targetMeasuringMode == 0x31 || _isMeasurementCompleted)
                          ? 16
                          : 36,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _cancelMeasurement,
                  icon: Icon(
                      _isMeasurementCompleted ? Icons.check : Icons.cancel,
                      color: Colors.white),
                  label: Text(_isMeasurementCompleted
                      ? 'OK'
                      : (l10n?.localeName == 'ar'
                          ? 'إلغاء القياس'
                          : 'Cancel Measurement')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        _isMeasurementCompleted ? Colors.green : Colors.red,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final String hrDisplay =
        (_lastValidHeartRate == null || _lastValidHeartRate == 0)
            ? '--'
            : '$_lastValidHeartRate ${l10n?.bpm_unit ?? 'bpm'}';
    final String spo2Display = (_lastValidSpO2 == null || _lastValidSpO2 == 0)
        ? '--'
        : '$_lastValidSpO2%';
    final String tempDisplay = (_lastValidTemp == null || _lastValidTemp == 0.0)
        ? '--'
        : '${_lastValidTemp!.toStringAsFixed(1)}${l10n?.celsius_unit ?? '°C'}';
    final String stepsDisplay = '${_lastValidSteps ?? 0}';
    final String sleepDisplay =
        (_lastValidSleepScore == null || _lastValidSleepScore == 0)
            ? '--'
            : '$_lastValidSleepScore/100';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.monitor_heart,
              color: Theme.of(context).colorScheme.primary,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n?.live_s3_vitals ?? 'Live Medical Vitals',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            _isRefreshing
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
                      ),
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.refresh, color: Colors.blue),
                    tooltip: l10n?.localeName == 'ar'
                        ? 'تحديث وقياس كل المؤشرات الحيوية'
                        : 'Refresh and measure all vitals',
                    onPressed: () {
                      setState(() {
                        _isRefreshing = true;
                      });
                      _healthProvider.sendRawCommand(
                          0x35); // Reset 5-minute counter on band

                      _refreshAutoOffTimer?.cancel();
                      _refreshAutoOffTimer =
                          Timer(const Duration(seconds: 30), () {
                        if (mounted) {
                          setState(() {
                            _isRefreshing = false;
                          });
                        }
                      });
                    },
                  ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
                child: _buildMetricItem(
                    context,
                    l10n?.heart_rate ?? 'Heart Rate',
                    hrDisplay,
                    Icons.favorite,
                    Colors.red)),
            const SizedBox(width: 12),
            Expanded(
                child: _buildMetricItem(context, l10n?.oxygen ?? 'Oxygen',
                    spo2Display, Icons.air, Colors.cyan)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
                child: _buildMetricItem(
                    context,
                    l10n?.temperature ?? 'Temperature',
                    tempDisplay,
                    Icons.thermostat,
                    Colors.orange)),
            const SizedBox(width: 12),
            Expanded(
                child: _buildMetricItem(context, l10n?.steps ?? 'Steps',
                    stepsDisplay, Icons.directions_walk, Colors.blue)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Spacer(),
            Expanded(
                flex: 2,
                child: _buildMetricItem(
                    context,
                    l10n?.sleep_quality ?? 'Sleep Quality',
                    sleepDisplay,
                    Icons.bedtime,
                    Colors.indigo)),
            const Spacer(),
          ],
        ),
        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 12),
        Text(
          l10n?.localeName == 'ar'
              ? 'أوامر القياس والتحكم بالسوار:'
              : 'Band Control & Measurement Options:',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 12,
          childAspectRatio:
              1.25, // Increased ratio makes them shorter vertically
          children: [
            _buildMeasurementCard(
              context: context,
              modeVal: 0x32,
              title: l10n?.localeName == 'ar' ? 'قياس النبض' : 'Measure HR',
              icon: Icons.favorite,
              color: Colors.red,
              onTap: () => _startMeasurement(
                  0x32,
                  l10n?.localeName == 'ar'
                      ? 'جاري قياس نبض القلب...'
                      : 'Measuring Heart Rate...'),
            ),
            _buildMeasurementCard(
              context: context,
              modeVal: 0x33,
              title:
                  l10n?.localeName == 'ar' ? 'قياس الأكسجين' : 'Measure SpO2',
              icon: Icons.air,
              color: Colors.cyan,
              onTap: () => _startMeasurement(
                  0x33,
                  l10n?.localeName == 'ar'
                      ? 'جاري قياس نسبة الأكسجين...'
                      : 'Measuring SpO2...'),
            ),
            _buildMeasurementCard(
              context: context,
              modeVal: 0x34,
              title: l10n?.localeName == 'ar' ? 'قياس الحرارة' : 'Measure Temp',
              icon: Icons.thermostat,
              color: Colors.orange,
              onTap: () => _startMeasurement(
                  0x34,
                  l10n?.localeName == 'ar'
                      ? 'جاري قياس درجة الحرارة...'
                      : 'Measuring Temperature...'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildMeasurementCard(
                context: context,
                modeVal: 0x31,
                title: l10n?.localeName == 'ar'
                    ? 'بث حي مستمر'
                    : 'Continuous Live',
                icon: Icons.sensors,
                color: Colors.purple,
                onTap: () {
                  _measurementTimer?.cancel();
                  _healthProvider.setUserPreferredMode(0x31);
                  _healthProvider.updateBandMode(0x31);
                  setState(() {
                    _isMeasuring = false;
                  });

                  // Keep sending heartbeat to maintain the live data stream
                  _measurementTimer =
                      Timer.periodic(const Duration(seconds: 4), (timer) {
                    _healthProvider.sendHeartbeat();
                  });

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        l10n?.localeName == 'ar'
                            ? 'تم تفعيل البث الحي المستمر لكافة الحساسات'
                            : 'Continuous live stream activated for all sensors',
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMeasurementCard(
                context: context,
                modeVal: 0x30,
                title:
                    l10n?.localeName == 'ar' ? 'وضع الاستعداد' : 'Standby Mode',
                icon: Icons.power_settings_new,
                color: Colors.grey.shade600,
                isSelectedOverride: _healthProvider.userPreferredMode == 0x30,
                onTap: () {
                  _measurementTimer?.cancel();
                  _healthProvider.setUserPreferredMode(0x30);
                  _healthProvider.updateBandMode(0x30);
                  setState(() {
                    _isMeasuring = false;
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        l10n?.localeName == 'ar'
                            ? 'تم وضع السوار في وضع الاستعداد الموفر للطاقة'
                            : 'Band placed in power-saving standby mode',
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMeasurementCard({
    required BuildContext context,
    required int modeVal,
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    bool? isSelectedOverride,
  }) {
    final currentMode = _healthProvider.currentBandMode;
    final isSelected = isSelectedOverride ?? (currentMode == modeVal);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      color: isSelected ? color : null,
      elevation: isSelected ? 4 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected
              ? color
              : (isDark ? Colors.white24 : Colors.grey.shade200),
          width: isSelected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: isSelected ? Colors.white : color,
                size: 24,
              ),
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isSelected
                      ? Colors.white
                      : (isDark ? Colors.white : Colors.black87),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricItem(BuildContext context, String label, String value,
      IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey[600],
                ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildNoDataState(BuildContext context, bool isConnected) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color:
              isDark ? Colors.white.withValues(alpha: 0.1) : Colors.grey[300]!,
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Icon(
            isConnected ? Icons.sensors : Icons.bluetooth_searching,
            size: 48,
            color: isConnected ? Colors.blue[400] : Colors.grey[400],
          ),
          const SizedBox(height: 12),
          Text(
            isConnected
                ? (l10n?.reading_data ?? 'Reading data...')
                : (l10n?.no_health_device_connected ??
                    'No Health Device Connected'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: isDark ? Colors.grey[300] : Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            isConnected
                ? (l10n?.wear_band_wait ??
                    'Please wear the band and wait a moment for data collection')
                : (l10n?.connect_wearable_device ??
                    'Connect a wearable device to see live health data'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey[500],
                ),
            textAlign: TextAlign.center,
          ),
          if (!isConnected) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pushNamed(context, '/settings', arguments: 'show_ble');
                },
                icon: const Icon(Icons.bluetooth, size: 18),
                label: Text(l10n?.connect_device ?? 'Connect Device'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLiveVitalsView() {
    final topPadding =
        MediaQuery.of(context).padding.top + kToolbarHeight + 48.0 + 16.0;
    return SingleChildScrollView(
      controller: _scrollController,
      padding: EdgeInsets.only(
        top: topPadding,
        left: 16,
        right: 16,
        bottom: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Consumer<HealthProvider>(
            builder: (context, hp, _) => _buildLiveVitals(
                context, hp.currentHealthData, hp.testHealthData),
          ),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  Widget _buildTrendsView() {
    final topPadding =
        MediaQuery.of(context).padding.top + kToolbarHeight + 48.0;

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Expanded(
            child: TabBarView(
              children: [
                _buildDailyTrendsView(topPadding),
                _buildWeeklyView(topPadding),
                _buildMonthlyView(topPadding),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubTabBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white10
            : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(24),
        child: TabBar(
          dividerColor: Colors.transparent,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: Theme.of(context).colorScheme.primary,
          ),
          labelColor: Colors.white,
          unselectedLabelColor: Theme.of(context).brightness == Brightness.dark
              ? Colors.white70
              : Colors.black87,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          unselectedLabelStyle:
              const TextStyle(fontWeight: FontWeight.normal, fontSize: 13),
          tabs: [
            Tab(text: l10n?.daily ?? 'Daily'),
            Tab(text: l10n?.weekly ?? 'Weekly'),
            Tab(text: l10n?.monthly ?? 'Monthly'),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyTrendsView(double topPadding) {
    return Selector<HealthProvider, int>(
      selector: (_, provider) => provider.trendsVersion,
      builder: (context, _, __) {
        final healthProvider =
            Provider.of<HealthProvider>(context, listen: false);
        final trends = healthProvider.getHealthTrends();
        final dailyRecords = trends['daily'] ?? [];

        return SingleChildScrollView(
          padding: EdgeInsets.only(
            top: topPadding + 16.0,
            left: 16,
            right: 16,
            bottom: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSubTabBar(context),
              const SizedBox(height: 16),
              _buildHeartRateChart(dailyRecords),
              const SizedBox(height: 16),
              _buildOxygenChart(dailyRecords),
              const SizedBox(height: 16),
              _buildTemperatureChart(dailyRecords),
              const SizedBox(height: 16),
              _buildSleepScoreChart(dailyRecords),
              const SizedBox(height: 100),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWeeklyView(double topPadding) {
    return Selector<HealthProvider, int>(
      selector: (_, provider) => provider.trendsVersion,
      builder: (context, _, __) {
        final healthProvider =
            Provider.of<HealthProvider>(context, listen: false);
        final trends = healthProvider.getHealthTrends();
        final weeklyRecords = trends['weekly'] ?? [];

        return SingleChildScrollView(
          padding: EdgeInsets.only(
            top: topPadding + 16.0,
            left: 16,
            right: 16,
            bottom: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSubTabBar(context),
              const SizedBox(height: 16),
              _buildWeeklyHeartRateChart(weeklyRecords),
              const SizedBox(height: 16),
              _buildWeeklyOxygenChart(weeklyRecords),
              const SizedBox(height: 16),
              _buildWeeklyTemperatureChart(weeklyRecords),
              const SizedBox(height: 100),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMonthlyView(double topPadding) {
    return Selector<HealthProvider, int>(
      selector: (_, provider) => provider.trendsVersion,
      builder: (context, _, __) {
        final healthProvider =
            Provider.of<HealthProvider>(context, listen: false);
        final trends = healthProvider.getHealthTrends();
        final monthlyRecords = trends['monthly'] ?? [];

        return SingleChildScrollView(
          padding: EdgeInsets.only(
            top: topPadding + 16.0,
            left: 16,
            right: 16,
            bottom: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSubTabBar(context),
              const SizedBox(height: 16),
              _buildMonthlyHeartRateChart(monthlyRecords),
              const SizedBox(height: 16),
              _buildMonthlyOxygenChart(monthlyRecords),
              const SizedBox(height: 16),
              _buildMonthlyTemperatureChart(monthlyRecords),
              const SizedBox(height: 100),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeartRateChart(List<dynamic> records) {
    final l10n = AppLocalizations.of(context);
    return HealthChart(
      title: l10n?.heart_rate_trend ?? 'Heart Rate Trend',
      data: _prepareChartData(records, (r) => r.heartRate?.toDouble()),
      color: Colors.red,
      unit: l10n?.bpm_unit ?? 'bpm',
      minY: 0,
      maxY: 120,
    );
  }

  Widget _buildOxygenChart(List<dynamic> records) {
    final l10n = AppLocalizations.of(context);
    return HealthChart(
      title: l10n?.oxygen_trend ?? 'Oxygen Trend',
      data: _prepareChartData(records, (r) => r.oxygenSaturation?.toDouble()),
      color: Colors.cyan,
      unit: '%',
      minY: 0,
      maxY: 100,
    );
  }

  Widget _buildWeeklyHeartRateChart(List<dynamic> records) {
    final l10n = AppLocalizations.of(context);
    return HealthChart(
      title: l10n?.weekly_heart_rate ?? 'Weekly Heart Rate',
      data: _prepareWeeklyData(records, (r) => r.heartRate?.toDouble()),
      color: Colors.red,
      unit: l10n?.bpm_unit ?? 'bpm',
      minX: 1,
      maxX: 7,
      minY: 0,
      maxY: 120,
    );
  }

  Widget _buildMonthlyHeartRateChart(List<dynamic> records) {
    final l10n = AppLocalizations.of(context);
    return HealthChart(
      title: l10n?.monthly_heart_rate ?? 'Monthly Heart Rate',
      data: _prepareMonthlyData(records, (r) => r.heartRate?.toDouble()),
      color: Colors.red,
      unit: l10n?.bpm_unit ?? 'bpm',
      minX: 1,
      maxX: 5,
      minY: 0,
      maxY: 120,
    );
  }

  Widget _buildWeeklyOxygenChart(List<dynamic> records) {
    final l10n = AppLocalizations.of(context);
    return HealthChart(
      title: l10n?.weekly_oxygen ?? 'Weekly Oxygen',
      data: _prepareWeeklyData(records, (r) => r.oxygenSaturation?.toDouble()),
      color: Colors.cyan,
      unit: '%',
      minX: 1,
      maxX: 7,
      minY: 0,
      maxY: 100,
    );
  }

  Widget _buildMonthlyOxygenChart(List<dynamic> records) {
    final l10n = AppLocalizations.of(context);
    return HealthChart(
      title: l10n?.monthly_oxygen ?? 'Monthly Oxygen',
      data: _prepareMonthlyData(records, (r) => r.oxygenSaturation?.toDouble()),
      color: Colors.cyan,
      unit: '%',
      minX: 1,
      maxX: 5,
      minY: 0,
      maxY: 100,
    );
  }

  Widget _buildTemperatureChart(List<dynamic> records) {
    final l10n = AppLocalizations.of(context);
    return HealthChart(
      title: l10n?.temperature_trend ?? 'Temperature Trend',
      data: _prepareChartData(records, (r) => r.temperature?.toDouble()),
      color: Colors.orange,
      unit: l10n?.celsius_unit ?? '°C',
      minY: 0,
      maxY: 50,
    );
  }

  Widget _buildSleepScoreChart(List<dynamic> records) {
    final l10n = AppLocalizations.of(context);
    return HealthChart(
      title: l10n?.sleep_quality ?? 'Sleep Quality',
      data: _prepareChartData(records, (r) => r.sleepScore?.toDouble()),
      color: Colors.indigo,
      unit: '/100',
      minY: 0,
      maxY: 100,
    );
  }

  Widget _buildWeeklyTemperatureChart(List<dynamic> records) {
    final l10n = AppLocalizations.of(context);
    return HealthChart(
      title: l10n?.weekly_temperature ?? 'Weekly Temperature',
      data: _prepareWeeklyData(records, (r) => r.temperature?.toDouble()),
      color: Colors.orange,
      unit: l10n?.celsius_unit ?? '°C',
      minX: 1,
      maxX: 7,
      minY: 0,
      maxY: 50,
    );
  }

  Widget _buildMonthlyTemperatureChart(List<dynamic> records) {
    final l10n = AppLocalizations.of(context);
    return HealthChart(
      title: l10n?.monthly_temperature ?? 'Monthly Temperature',
      data: _prepareMonthlyData(records, (r) => r.temperature?.toDouble()),
      color: Colors.orange,
      unit: l10n?.celsius_unit ?? '°C',
      minX: 1,
      maxX: 5,
      minY: 0,
      maxY: 50,
    );
  }

  List<FlSpot> _prepareChartData(
      List<dynamic> records, double? Function(dynamic) getValue) {
    if (records.isEmpty) return [];

    // Group records by 10-minute intervals
    final Map<int, List<double>> groupedData = {};
    for (final record in records) {
      final value = getValue(record);
      if (value != null && value > 0) {
        // Special case: Ignore room temperature in daily averages
        if (record.temperature != null && value < 30.0) {
          continue;
        }

        final date = record.timestamp;
        // Calculate minutes since midnight
        final minutesSinceMidnight = date.hour * 60 + date.minute;
        // Group into 1-minute blocks for highest precision
        final blockIndex = minutesSinceMidnight;

        groupedData.putIfAbsent(blockIndex, () => []).add(value);
      }
    }

    final spots = <FlSpot>[];
    // Sort keys to ensure chronological order on X axis
    final sortedKeys = groupedData.keys.toList()..sort();

    for (final key in sortedKeys) {
      final values = groupedData[key]!;
      if (values.isNotEmpty) {
        final average = values.reduce((a, b) => a + b) / values.length;
        // Use the actual minute as the X value
        spots.add(FlSpot(key.toDouble(), average));
      }
    }

    return spots;
  }

  List<FlSpot> _prepareWeeklyData(
      List<dynamic> records, double? Function(dynamic) getValue) {
    // Group records by day of week
    final Map<int, List<dynamic>> weeklyData = {};

    for (final record in records) {
      final date = record.timestamp;
      final dayOfWeek = date.weekday;
      weeklyData.putIfAbsent(dayOfWeek, () => []).add(record);
    }

    final spots = <FlSpot>[];
    for (int day = 1; day <= 7; day++) {
      final dayRecords = weeklyData[day] ?? [];
      if (dayRecords.isNotEmpty) {
        final values = dayRecords
            .map((r) => getValue(r))
            .where((v) {
              if (v == null || v <= 0) return false;
              // Special case for temperature: ignore room temp (<30)
              // We need to check if this specific value comes from a temperature record
              final relatedRecord =
                  dayRecords.firstWhere((r) => getValue(r) == v);
              if (relatedRecord.temperature != null) {
                return v >= 30.0;
              }
              return true;
            })
            .cast<double>()
            .toList();

        if (values.isNotEmpty) {
          final avg = values.reduce((a, b) => a + b) / values.length;
          spots.add(FlSpot(day.toDouble(), avg));
        }
      }
    }

    return spots;
  }

  List<FlSpot> _prepareMonthlyData(
      List<dynamic> records, double? Function(dynamic) getValue) {
    // Group records by week of month
    final Map<int, List<dynamic>> monthlyData = {};

    for (final record in records) {
      final date = record.timestamp;
      // Approximate week of month (1-5)
      final weekOfMonth = ((date.day - 1) / 7).floor() + 1;
      monthlyData.putIfAbsent(weekOfMonth, () => []).add(record);
    }

    final spots = <FlSpot>[];
    for (int week = 1; week <= 5; week++) {
      final weekRecords = monthlyData[week] ?? [];
      if (weekRecords.isNotEmpty) {
        final values = weekRecords
            .map((r) => getValue(r))
            .where((v) {
              if (v == null || v <= 0) return false;
              final relatedRecord =
                  weekRecords.firstWhere((r) => getValue(r) == v);
              if (relatedRecord.temperature != null) {
                return v >= 30.0;
              }
              return true;
            })
            .cast<double>()
            .toList();

        if (values.isNotEmpty) {
          final avg = values.reduce((a, b) => a + b) / values.length;
          spots.add(FlSpot(week.toDouble(), avg));
        }
      }
    }

    return spots;
  }

  Widget _buildAnalysisView() {
    final l10n = AppLocalizations.of(context);
    final analyses = context.watch<HealthProvider>().aiAnalyses;
    final isLoading = context.watch<HealthProvider>().isLoading;

    final isAr = l10n?.localeName == 'ar';

    return Padding(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + kToolbarHeight + 48,
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Row(
                  children: [
                    // Update & Analyze Vitals Button (Purple)
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: isLoading
                            ? null
                            : () async {
                                final hp = context.read<HealthProvider>();
                                await hp.triggerAiAnalysis();
                                if (!mounted) return;
                                if (hp.error != null && hp.error!.isNotEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(hp.error!),
                                      backgroundColor: hp.error!.contains('successfully') ? Colors.green : Colors.red,
                                    ),
                                  );
                                  hp.clearError();
                                }
                              },
                        icon: isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Icon(Icons.auto_awesome, color: Colors.white),
                        label: Text(
                          isAr ? 'تحديث وتحليل المؤشرات' : 'Update & Analyze Vitals',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.purple.shade600,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 3,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          const Divider(height: 1),

          // Analysis Result Area
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (analyses.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: Text(
                        isAr ? 'تقارير التحليل السابقة' : 'Previous Analysis Reports',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: analyses.length,
                      itemBuilder: (context, index) {
                        final analysis = analyses[index];
                        return _buildHistoryCard(context, analysis, isAr);
                      },
                    ),
                  ] else ...[
                    SizedBox(
                      height: 250,
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.analytics_outlined, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 16),
                            Text(
                              isAr
                                  ? 'لا يوجد تحليل متاح حالياً.\nاضغط على زر التحديث في الأعلى لبدء التحليل.'
                                  : 'No analysis report available.\nPress Update & Analyze Vitals above to get started.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.grey.shade600,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(BuildContext context, Map<String, dynamic> analysis, bool isAr) {
    final date = DateTime.tryParse(analysis['timestamp'] ?? analysis['created_at'] ?? '');
    String dateStr;
    if (date != null) {
      final localDate = date.toLocal();
      final formatted = DateFormat('hh:mm a yyyy/MM/dd').format(localDate);
      dateStr = '\u2066$formatted\u2069';
    } else {
      dateStr = isAr ? 'تاريخ غير معروف' : 'Unknown Date';
    }

    final riskLevel = (analysis['risk_level'] ?? 'low').toString().toLowerCase();
    final String riskText;
    switch (riskLevel) {
      case 'high':
      case 'critical':
        riskText = isAr ? 'مرتفعة' : 'High';
        break;
      case 'medium':
      case 'moderate':
        riskText = isAr ? 'متوسطة' : 'Medium';
        break;
      case 'low':
      default:
        riskText = isAr ? 'منخفضة' : 'Low';
        break;
    }

    final subtitleText = isAr
        ? 'تاريخ: $dateStr | خطورة: $riskText'
        : 'Date: $dateStr | Severity: $riskText';

    final summary = analysis['summary'] ?? analysis['analysis'] ?? '';
    final recommendations = analysis['recommendations'] ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          controlAffinity: ListTileControlAffinity.leading,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          trailing: const Icon(Icons.auto_awesome, color: Colors.amber, size: 28),
          title: Text(
            isAr ? 'تحليل المؤشرات الحيوية' : 'Vitals Analysis',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4.0),
            child: Text(
              subtitleText,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16, top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr ? 'الملخص السريري:' : 'Clinical Summary:',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  MarkdownBody(
                    data: summary,
                    selectable: false,
                    styleSheet: MarkdownStyleSheet(
                      p: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        height: 1.5,
                        color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade200 : Colors.black87,
                      ),
                      h1: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.blueAccent,
                      ),
                      h2: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.blueAccent,
                      ),
                      listBullet: TextStyle(
                        color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade200 : Colors.black87,
                      ),
                    ),
                  ),
                  if (recommendations.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      isAr ? 'التوصيات والإرشادات:' : 'Recommendations & Advice:',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Colors.purple,
                      ),
                    ),
                    const SizedBox(height: 8),
                    MarkdownBody(
                      data: recommendations,
                      selectable: false,
                      styleSheet: MarkdownStyleSheet(
                        p: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 14,
                          height: 1.5,
                          color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade200 : Colors.black87,
                        ),
                        h1: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.purple,
                        ),
                        h2: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.purple,
                        ),
                        listBullet: TextStyle(
                          color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade200 : Colors.black87,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () => _shareReportText('$summary\n$recommendations'),
                        icon: const Icon(Icons.share, size: 18),
                        label: Text(isAr ? 'مشاركة' : 'Share',
                            style: const TextStyle(fontSize: 12)),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: () => _exportReportToPdf(analysis),
                        icon: const Icon(Icons.picture_as_pdf, size: 18),
                        label: Text(isAr ? 'تصدير PDF' : 'Export PDF',
                            style: const TextStyle(fontSize: 12)),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: () => _deleteReport(analysis),
                        icon: const Icon(Icons.delete_outline,
                            size: 18, color: Colors.red),
                        label: Text(isAr ? 'حذف' : 'Delete',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.red)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _shareReportText(String reportText) async {
    final localizations = AppLocalizations.of(context);
    try {
      await Share.share(reportText,
          subject:
              localizations?.ai_report_summary ?? 'AI Medical Report Summary');
    } catch (e) {
      _showSnackBar(
          localizations != null
              ? localizations.report_share_failed(e.toString())
              : 'Failed to share report: $e',
          isError: true);
    }
  }

  Future<void> _exportReportToPdf(Map<String, dynamic> report) async {
    final profile = Provider.of<ProfileProvider>(context, listen: false);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final history = profile.medicalHistory;
    final localizations = AppLocalizations.of(context);

    try {
      _showSnackBar(localizations?.generating_pdf_sharing ??
          'Generating PDF and sharing...');

      await PdfReportService.generateAndShareEhrReport(
        patientName: auth.userDisplayName,
        patientAge:
            history?.height != null ? 35 : 0, 
        patientGender: history?.gender ?? '',
        patientId: auth.userId,
        vitals: [], 
        medicalHistory: history ?? MedicalHistory(userId: auth.userId),
        aiDiagnosticSummary: report['summary'] ?? report['analysis'] ?? '',
      );
    } catch (e) {
      _showSnackBar(
          localizations != null
              ? localizations.pdf_generation_failed(e.toString())
              : 'Failed to generate PDF: $e',
          isError: true);
    }
  }

  Future<void> _deleteReport(Map<String, dynamic> report) async {
    final localizations = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizations?.delete_session_title ?? 'Delete Report'),
        content: Text(
          localizations != null && localizations.localeName == 'ar'
              ? 'هل أنت متأكد من رغبتك في حذف هذا التقرير؟'
              : 'Are you sure you want to delete this report?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(localizations?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(localizations?.delete_btn ?? 'Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final backendId = report['id'] ?? report['backend_id'];
      if (backendId != null) {
        final success = await _apiService.deleteAiReport(backendId as int);
        if (!success) {
          debugPrint('Backend deletion failed.');
        }
      }

      _showSnackBar(
        localizations != null && localizations.localeName == 'ar'
            ? 'تم حذف التقرير بنجاح'
            : 'Report deleted successfully',
      );

      if (mounted) {
        await Provider.of<HealthProvider>(context, listen: false).fetchAiAnalyses();
      }
    } catch (e) {
      _showSnackBar(
        localizations != null && localizations.localeName == 'ar'
            ? 'فشل حذف التقرير: $e'
            : 'Failed to delete report: $e',
        isError: true,
      );
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Cairo')),
        backgroundColor: isError ? Colors.red : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
