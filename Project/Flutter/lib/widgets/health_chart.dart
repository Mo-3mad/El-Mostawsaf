import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

class HealthChart extends StatelessWidget {
  final String title;
  final List<FlSpot> data;
  final Color color;
  final String unit;
  final double? minX;
  final double? maxX;
  final double? minY;
  final double? maxY;

  const HealthChart({
    super.key,
    required this.title,
    required this.data,
    required this.color,
    required this.unit,
    this.minX,
    this.maxX,
    this.minY,
    this.maxY,
  });

  @override
  Widget build(BuildContext context) {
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
                  _getChartIcon(),
                  color: color,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                if (data.isNotEmpty)
                  Text(
                    '${data.last.y.toInt()} $unit',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (data.isEmpty)
              _buildEmptyState(context)
            else
              _buildChart(context),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 200,
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.grey[300]!,
          width: 1,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.show_chart,
              size: 48,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 12),
            Text(
              'No History Available',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: isDark ? Colors.grey[300] : Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Your health data will appear here once recorded',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey[500],
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChart(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 200,
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: true,
            horizontalInterval: _getHorizontalInterval(),
            verticalInterval: _getVerticalInterval(),
            getDrawingHorizontalLine: (value) {
              return FlLine(
                color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.grey[300]!,
                strokeWidth: 1,
              );
            },
            getDrawingVerticalLine: (value) {
              return FlLine(
                color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.grey[300]!,
                strokeWidth: 1,
              );
            },
          ),
          titlesData: FlTitlesData(
            show: true,
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: _getBottomInterval(),
                getTitlesWidget: (value, meta) {
                  return _getBottomTitle(context, value, meta);
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: _getLeftInterval(),
                reservedSize: 40,
                getTitlesWidget: (value, meta) {
                  return _getLeftTitle(context, value, meta);
                },
              ),
            ),
          ),
          borderData: FlBorderData(
            show: true,
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.grey[300]!,
              width: 1,
            ),
          ),
          minX: _getMinX(),
          maxX: _getMaxX(),
          minY: minY ?? _getMinY(),
          maxY: maxY ?? _getMaxY(),
          lineBarsData: [
            LineChartBarData(
              spots: data,
              isCurved: data.length > 2, // Only curve if enough points
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: 0.8),
                  color.withValues(alpha: 0.3),
                ],
              ),
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, barData, index) {
                  return FlDotCirclePainter(
                    radius: 4,
                    color: color,
                    strokeWidth: 2,
                    strokeColor: isDark ? const Color(0xFF121212) : Colors.white,
                  );
                },
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    color.withValues(alpha: 0.3),
                    color.withValues(alpha: 0.1),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getChartIcon() {
    if (title.toLowerCase().contains('heart')) {
      return Icons.favorite;
    } else if (title.toLowerCase().contains('steps')) {
      return Icons.directions_walk;
    } else if (title.toLowerCase().contains('blood')) {
      return Icons.monitor_heart;
    } else if (title.toLowerCase().contains('oxygen')) {
      return Icons.air;
    }
    return Icons.show_chart;
  }

  double _getHorizontalInterval() {
    final range = (maxY ?? _getMaxY()) - (minY ?? _getMinY());
    if (range >= 100) return 20; // BPM, SpO2, Sleep
    if (range >= 50) return 10;  // Temp
    return range <= 0 ? 1 : range / 5;
  }

  double _getVerticalInterval() {
    final xRange = _getMaxX() - _getMinX();
    return xRange <= 0 ? 1 : xRange / 5;
  }

  double _getBottomInterval() {
    final xRange = _getMaxX() - _getMinX();
    return xRange <= 0 ? 1 : xRange / 5;
  }

  double _getLeftInterval() {
    final range = (maxY ?? _getMaxY()) - (minY ?? _getMinY());
    if (range >= 100) return 20; //bpm, spo2, sleep
    if (range >= 50) return 10; // temp
    return range <= 0 ? 1 : range / 5;
  }

  double _getMinX() {
    if (minX != null) return minX!;
    if (data.isEmpty) return 0;
    final xValues = data.map((spot) => spot.x).toList();
    final min = xValues.reduce((a, b) => a < b ? a : b);
    
    // Add small padding (e.g., 5% of range)
    if (data.length > 1) {
      final max = xValues.reduce((a, b) => a > b ? a : b);
      final range = max - min;
      return range > 0 ? (min - range * 0.1) : (min - 10);
    }
    return min - 10;
  }

  double _getMaxX() {
    if (maxX != null) return maxX!;
    if (data.isEmpty) return 10;
    final xValues = data.map((spot) => spot.x).toList();
    final max = xValues.reduce((a, b) => a > b ? a : b);
    
    // Add small padding
    if (data.length > 1) {
      final min = xValues.reduce((a, b) => a < b ? a : b);
      final range = max - min;
      return range > 0 ? (max + range * 0.1) : (max + 10);
    }
    return max + 10;
  }

  double _getMinY() {
    if (data.isEmpty) return 0;
    final values = data.map((spot) => spot.y).toList();
    final min = values.reduce((a, b) => a < b ? a : b);
    if (min == 0) return 0;
    return min * 0.95; // Add some padding
  }

  double _getMaxY() {
    if (data.isEmpty) return 100;
    final values = data.map((spot) => spot.y).toList();
    final max = values.reduce((a, b) => a > b ? a : b);
    if (max == 0) return 10; // Avoid zero range
    return max * 1.05; // Add some padding
  }

  Widget _getBottomTitle(BuildContext context, double value, TitleMeta meta) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final style = TextStyle(
      color: isDark ? Colors.grey[400] : Colors.grey,
      fontWeight: FontWeight.bold,
      fontSize: 10,
    );

    if (title.toLowerCase().contains('weekly')) {
      final days = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final index = value.round();
      if (index >= 1 && index <= 7) {
        return Text(days[index], style: style);
      }
    } else if (title.toLowerCase().contains('monthly')) {
      return Text('W${value.toInt()}', style: style);
    } else {
      // Daily - show time for minutes since midnight
      final hour = (value / 60).floor() % 24;
      final minute = (value % 60).toInt();
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
          style: style,
        ),
      );
    }

    return const Text('');
  }

  Widget _getLeftTitle(BuildContext context, double value, TitleMeta meta) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final style = TextStyle(
      color: isDark ? Colors.grey[400] : Colors.grey,
      fontWeight: FontWeight.bold,
      fontSize: 12,
    );

    return Text(
      value.toInt().toString(),
      style: style,
    );
  }
}
