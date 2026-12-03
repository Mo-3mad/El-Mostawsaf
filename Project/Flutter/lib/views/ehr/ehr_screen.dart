import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../providers/health_provider.dart';
import '../../widgets/health_chart.dart';
import '../../widgets/premium_app_bar.dart';
import '../../l10n/app_localizations.dart';

class EHRScreen extends StatefulWidget {
  const EHRScreen({super.key});

  @override
  State<EHRScreen> createState() => _EHRScreenState();
}

class _EHRScreenState extends State<EHRScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late HealthProvider _healthProvider;
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _healthProvider = context.read<HealthProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PremiumAppBar(
        title: Text(l10n?.ehr ?? 'EHR'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87,
          unselectedLabelColor: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.black54,
          indicatorColor: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87,
          tabs: [
            Tab(text: l10n?.daily ?? 'Daily'),
            Tab(text: l10n?.weekly ?? 'Weekly'),
            Tab(text: l10n?.monthly ?? 'Monthly'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDailyView(),
          _buildWeeklyView(),
          _buildMonthlyView(),
        ],
      ),
    );
  }

  Widget _buildLiveVitals(BuildContext context, Map<String, dynamic> data) {
    if (data.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);

    final int status = data['status'] as int? ?? 0;
    String statusStr = 'Sleeping';
    if (status == 1) statusStr = 'Scanning...';
    if (status == 2) statusStr = 'Live';

    final int hr = data['heartRate'] as int? ?? 0;
    final String hrDisplay = hr == 0 ? '--' : '$hr';

    final double temp = (data['temperature'] as num?)?.toDouble() ?? 0.0;
    final String tempDisplay = temp == 0.0 ? 'Standby' : '$temp${l10n?.celsius_unit ?? '°C'}';
    
    final int spo2 = data['oxygenSaturation'] as int? ?? 0;
    final String spo2Display = spo2 == 0 ? 'Standby' : '$spo2%';

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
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
                  Text(
                    l10n?.live_s3_vitals ?? 'Live Medical Vitals',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: _buildMetricItem(context, l10n?.temperature ?? 'Temperature', tempDisplay, Icons.thermostat, Colors.orange)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildMetricItem(context, l10n?.steps ?? 'Steps', '${data['steps'] ?? '--'}', Icons.directions_walk, Colors.blue)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _buildMetricItem(context, l10n?.heart_rate ?? 'Heart Rate', '$hrDisplay ${l10n?.bpm_unit ?? 'bpm'}', Icons.favorite, Colors.red)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildMetricItem(context, l10n?.oxygen ?? 'Oxygen', spo2Display, Icons.air, Colors.cyan)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Spacer(),
                  Expanded(flex: 2, child: _buildMetricItem(context, l10n?.sleep_quality ?? 'Sleep Quality', '${data['sleepScore'] ?? '--'}/100', Icons.bedtime, Colors.indigo)),
                  const Spacer(),
                ],
              ),
            ],
          ),
        ),
      );
  }

  Widget _buildMetricItem(BuildContext context, String label, String value, IconData icon, Color color) {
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

  Widget _buildDailyView() {
    return Selector<HealthProvider, int>(
      selector: (_, provider) => provider.trendsVersion,
      builder: (context, _, __) {
        final healthProvider = Provider.of<HealthProvider>(context, listen: false);
        final trends = healthProvider.getHealthTrends();
        final dailyRecords = trends['daily'] ?? [];

        return SingleChildScrollView(
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 16,
            left: 16,
            right: 16,
            bottom: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Consumer<HealthProvider>(
                builder: (context, hp, _) => _buildLiveVitals(context, hp.currentHealthData),
              ),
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

  Widget _buildWeeklyView() {
    return Selector<HealthProvider, int>(
      selector: (_, provider) => provider.trendsVersion,
      builder: (context, _, __) {
        final healthProvider = Provider.of<HealthProvider>(context, listen: false);
        final trends = healthProvider.getHealthTrends();
        final weeklyRecords = trends['weekly'] ?? [];

        return SingleChildScrollView(
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 16,
            left: 16,
            right: 16,
            bottom: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Consumer<HealthProvider>(
                builder: (context, hp, _) => _buildLiveVitals(context, hp.currentHealthData),
              ),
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

  Widget _buildMonthlyView() {
    return Selector<HealthProvider, int>(
      selector: (_, provider) => provider.trendsVersion,
      builder: (context, _, __) {
        final healthProvider = Provider.of<HealthProvider>(context, listen: false);
        final trends = healthProvider.getHealthTrends();
        final monthlyRecords = trends['monthly'] ?? [];

        return SingleChildScrollView(
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 16,
            left: 16,
            right: 16,
            bottom: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Consumer<HealthProvider>(
                builder: (context, hp, _) => _buildLiveVitals(context, hp.currentHealthData),
              ),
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
      maxY: 100,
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
      maxY: 100,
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
      maxY: 100,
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


  List<FlSpot> _prepareChartData(List<dynamic> records, double? Function(dynamic) getValue) {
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

  List<FlSpot> _prepareWeeklyData(List<dynamic> records, double? Function(dynamic) getValue) {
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
              final relatedRecord = dayRecords.firstWhere((r) => getValue(r) == v);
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

  List<FlSpot> _prepareMonthlyData(List<dynamic> records, double? Function(dynamic) getValue) {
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
              final relatedRecord = weekRecords.firstWhere((r) => getValue(r) == v);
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
}
