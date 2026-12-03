import 'package:flutter/material.dart';
import '../models/doctor.dart';
import '../l10n/app_localizations.dart';
import '../core/utils/helpers.dart';

class DoctorInfoCard extends StatelessWidget {
  final Doctor doctor;

  const DoctorInfoCard({
    super.key,
    required this.doctor,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = l10n?.localeName == 'ar';

    final expVal = doctor.experience
        .replaceAll('years', isArabic ? 'سنوات' : 'years')
        .replaceAll('year', isArabic ? 'سنة' : 'year');

    final isDark = Theme.of(context).brightness == Brightness.dark;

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
                  Icons.info_outline,
                  color: Theme.of(context).colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  l10n?.doctor_info_title ?? 'Doctor Information',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildInfoRow(
              context,
              l10n?.specialty ?? 'Specialty',
              Helpers.getLocalizedSpecialty(context, doctor.specialty),
              Icons.medical_services,
            ),
            const SizedBox(height: 12),
            _buildInfoRow(
              context,
              l10n?.experience ?? 'Experience',
              expVal,
              Icons.work_outline,
            ),
            if (doctor.clinicAddress != null && doctor.clinicAddress!.isNotEmpty) ...[
              const SizedBox(height: 12),
              _buildInfoRow(
                context,
                'Clinic',
                doctor.clinicAddress!,
                Icons.location_on_outlined,
              ),
            ],
            const SizedBox(height: 12),
            _buildInfoRow(
              context,
              l10n?.consultation_fee ?? 'Consultation Fee',
              doctor.formattedFee,
              Icons.attach_money,
            ),
            const SizedBox(height: 16),
            if ((doctor.bio != null && doctor.bio!.isNotEmpty) || doctor.description.isNotEmpty) ...[
              const Divider(),
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(Icons.notes, size: 20, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    l10n?.about_doctor ?? 'About',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                (doctor.bio != null && doctor.bio!.isNotEmpty) ? doctor.bio! : doctor.description,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  height: 1.5,
                  color: isDark ? Colors.grey[300] : Colors.grey[800],
                ),
              ),
            ],
            if (doctor.education != null && doctor.education!.trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(Icons.school_outlined, size: 20, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    l10n?.education ?? 'Education',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                doctor.education!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  height: 1.5,
                  color: isDark ? Colors.grey[300] : Colors.grey[800],
                ),
              ),
            ],
            if (doctor.certifications != null && doctor.certifications!.trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(Icons.verified_outlined, size: 20, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    l10n?.certifications ?? 'Certifications',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                doctor.certifications!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  height: 1.5,
                  color: isDark ? Colors.grey[300] : Colors.grey[800],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: isDark ? Colors.grey[400] : Colors.grey[600],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
