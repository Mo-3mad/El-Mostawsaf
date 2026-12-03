import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/doctor.dart';
import '../l10n/app_localizations.dart';
import '../core/utils/helpers.dart';

class DoctorCard extends StatelessWidget {
  final Doctor doctor;
  final VoidCallback? onTap;

  const DoctorCard({
    super.key,
    required this.doctor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _buildDoctorImage(),
              const SizedBox(width: 16),
              Expanded(
                child: _buildDoctorInfo(context),
              ),
              _buildActionButton(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDoctorImage() {
    return Hero(
      tag: 'doctor-${doctor.id}',
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          image: doctor.imageUrl.isNotEmpty
              ? (doctor.imageUrl.startsWith('data:image') || doctor.imageUrl.startsWith('data:application'))
                  ? DecorationImage(
                      image: MemoryImage(base64Decode(doctor.imageUrl.split(',').last)),
                      fit: BoxFit.cover,
                    )
                  : DecorationImage(
                      image: NetworkImage(doctor.imageUrl),
                      fit: BoxFit.cover,
                    )
              : null,
        ),
        child: doctor.imageUrl.isEmpty
            ? Icon(
                Icons.person,
                size: 30,
                color: Colors.grey[400],
              )
            : null,
      ),
    );
  }

  Widget _buildDoctorInfo(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          Helpers.getFormattedDoctorName(context, doctor.name),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(
              Icons.medical_services,
              size: 16,
              color: Colors.grey[600],
            ),
            const SizedBox(width: 4),
            Text(
              Helpers.getLocalizedSpecialty(context, doctor.specialty),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.grey[600],
              ),
            ),
          ],
        ),

        const SizedBox(height: 4),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: doctor.isAvailable ? Colors.green : Colors.red,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                Helpers.getLocalizedAvailability(context, doctor.isAvailable),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              doctor.formattedFee,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }


  Widget _buildActionButton(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Icon(
          Icons.arrow_forward_ios,
          size: 16,
          color: Colors.grey[400],
        ),
        const SizedBox(height: 4),
        if (doctor.isAvailable)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              l10n?.book_btn ?? 'Book',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}
