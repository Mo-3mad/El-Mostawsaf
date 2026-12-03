import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Doctor Card Shimmer - Loading placeholder for DoctorCard
///
/// Mimics the exact layout of DoctorCard with:
/// - Circular avatar placeholder
/// - Text line placeholders for name, specialty, rating
/// - Status badge and fee placeholders
/// - Action button placeholder
class DoctorCardShimmer extends StatelessWidget {
  const DoctorCardShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Shimmer.fromColors(
        baseColor: isDark ? Colors.grey[800]! : Colors.grey[300]!,
        highlightColor: isDark ? Colors.grey[700]! : Colors.grey[100]!,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _buildAvatarPlaceholder(isDark),
              const SizedBox(width: 16),
              Expanded(
                child: _buildInfoPlaceholder(isDark),
              ),
              _buildActionPlaceholder(isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarPlaceholder(bool isDark) {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[900] : Colors.white,
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _buildInfoPlaceholder(bool isDark) {
    final color = isDark ? Colors.grey[900] : Colors.white;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Name placeholder
        Container(
          width: double.infinity,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        const SizedBox(height: 12),

        // Specialty placeholder
        Container(
          width: 120,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        const SizedBox(height: 12),

        // Rating placeholder
        Row(
          children: [
            Container(
              width: 70,
              height: 14,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Status and fee placeholders
        Row(
          children: [
            Container(
              width: 60,
              height: 20,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 50,
              height: 14,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionPlaceholder(bool isDark) {
    final color = isDark ? Colors.grey[900] : Colors.white;
    return Column(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: 50,
          height: 24,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ],
    );
  }
}

/// Doctor List Shimmer - Full loading screen component
///
/// Displays 5 DoctorCardShimmer widgets in a ListView
/// Use this as a drop-in replacement for loading states
class DoctorListShimmer extends StatelessWidget {
  final int count;

  const DoctorListShimmer({
    super.key,
    this.count = 5,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: count,
      itemBuilder: (context, index) {
        return const DoctorCardShimmer();
      },
    );
  }
}
