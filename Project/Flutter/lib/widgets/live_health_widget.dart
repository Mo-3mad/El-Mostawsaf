import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

class LiveHealthWidget extends StatelessWidget {
  final Map<String, dynamic> healthData;
  final bool isConnected;
  final VoidCallback? onConnect;
  final VoidCallback? onDisconnect;

  const LiveHealthWidget({
    super.key,
    required this.healthData,
    required this.isConnected,
    this.onConnect,
    this.onDisconnect,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.bluetooth,
                  color: isConnected ? Colors.green : Colors.grey,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    healthData['status'] == 2 
                        ? (l10n?.live_data ?? 'Live Health Data')
                        : (l10n?.localeName == 'ar' ? 'آخر البيانات المسجلة' : 'Last Saved Data'),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isConnected ? Colors.green : Colors.grey,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isConnected
                        ? (l10n?.status_online ?? 'Connected')
                        : (l10n?.disconnected ?? 'Disconnected'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (isConnected) _buildS3StatusBanner(context),
            const SizedBox(height: 8),
            if (isConnected && healthData.isNotEmpty) ...[
              _buildHealthMetrics(context),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onDisconnect,
                  icon: const Icon(Icons.bluetooth_disabled, size: 18),
                  label: Text(l10n?.disconnect ?? 'Disconnect'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                  ),
                ),
              ),
            ] else ...[
              _buildNoDataState(context, isConnected),
              if (!isConnected) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: onConnect,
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
          ],
        ),
      ),
    );
  }

  Widget _buildS3StatusBanner(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (healthData.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? Colors.blue.withValues(alpha: 0.15) : Colors.blue.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDark ? Colors.blue.withValues(alpha: 0.3) : Colors.blue.shade200,
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: isDark ? Colors.blue[300] : Colors.blue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n?.waiting_first_packet ?? 'Connecting & Waiting for first packet...',
                style: TextStyle(
                  color: isDark ? Colors.blue[100] : Colors.blue.shade900,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final int status = healthData['status'] as int? ?? 0;
    final int hr = healthData['heartRate'] as int? ?? 0;

    if (status == 0 && hr == 0) {
      return Container(
        padding: const EdgeInsets.all(12),
        width: double.infinity,
        decoration: BoxDecoration(
          color: isDark ? Colors.orange.withValues(alpha: 0.15) : Colors.orange.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDark ? Colors.orange.withValues(alpha: 0.3) : Colors.orange.shade200,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.battery_saver,
              color: isDark ? Colors.orange[300] : Colors.orange.shade700,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n?.power_saving_mode ?? 'Band is in Power-Saving Mode. Next scan soon.',
                style: TextStyle(
                  color: isDark ? Colors.orange[100] : Colors.black87,
                ),
              ),
            ),
          ],
        ),
      );
    } else if (hr == 0 && (status == 1 || status == 2)) {
      return Container(
        padding: const EdgeInsets.all(12),
        width: double.infinity,
        decoration: BoxDecoration(
          color: isDark ? Colors.blue.withValues(alpha: 0.15) : Colors.blue.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDark ? Colors.blue.withValues(alpha: 0.3) : Colors.blue.shade200,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.touch_app,
              color: isDark ? Colors.blue[300] : Colors.blue.shade700,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n?.place_finger_sensor ?? 'Place finger on sensor to read vitals.',
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildHealthMetrics(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final int hr = healthData['heartRate'] as int? ?? 0;
    final String hrDisplay = hr == 0 ? '--' : '$hr';
    final int spo2 = healthData['oxygenSaturation'] as int? ?? 0;
    final String spo2Display = spo2 == 0 ? '--' : '$spo2%';
    final double temp = (healthData['temperature'] as num?)?.toDouble() ?? 0.0;
    final String tempDisplay = temp == 0.0 ? '--' : '${temp.toStringAsFixed(1)}${l10n?.celsius_unit ?? '°C'}';
    final int battery = healthData['battery'] as int? ?? 0;
    final String batteryDisplay = battery == 0 ? '--' : '$battery%';

    return Column(
      children: [
        // Steps Circular Progress
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.orange.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
          ),
          child: Column(
            children: [
              Text(
                l10n?.daily_steps ?? 'Daily Steps',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: Colors.orange.shade800),
              ),
              const SizedBox(height: 12),
              Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    height: 80,
                    width: 80,
                    child: CircularProgressIndicator(
                      value: ((healthData['steps'] as int? ?? 0) / 10000)
                          .clamp(0.0, 1.0),
                      strokeWidth: 8,
                      backgroundColor: Colors.orange.shade200,
                      color: Colors.orange,
                    ),
                  ),
                  Text(
                    '${healthData['steps'] ?? 0}',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildMetricItem(
                context,
                l10n?.heart_rate ?? 'Heart Rate',
                '$hrDisplay BPM',
                Icons.favorite,
                Colors.red,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricItem(
                context,
                l10n?.oxygen ?? 'SpO2',
                spo2Display,
                Icons.air,
                Colors.blue,
              ),
            ),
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
                Colors.orange,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricItem(
                context,
                l10n?.battery ?? 'Battery',
                batteryDisplay,
                Icons.battery_charging_full,
                Colors.green,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricItem(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
          ),
          const SizedBox(height: 2),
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
        ],
      ),
    );
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return 'Unknown';

    DateTime dateTime;
    if (timestamp is int) {
      dateTime = DateTime.fromMillisecondsSinceEpoch(timestamp);
    } else if (timestamp is DateTime) {
      dateTime = timestamp;
    } else {
      return 'Unknown';
    }

    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }
}
