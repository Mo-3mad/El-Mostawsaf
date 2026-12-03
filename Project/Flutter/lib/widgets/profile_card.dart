import 'dart:convert';
import 'package:flutter/material.dart';

class ProfileCard extends StatelessWidget {
  final String userName;
  final String userEmail;
  final String? userPhotoUrl;
  final VoidCallback? onEditProfile;

  const ProfileCard({
    super.key,
    required this.userName,
    required this.userEmail,
    this.userPhotoUrl,
    this.onEditProfile,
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
        child: Row(
          children: [
            _buildProfileImage(context),
            const SizedBox(width: 16),
            Expanded(
              child: _buildProfileInfo(context),
            ),
            if (onEditProfile != null)
              IconButton(
                onPressed: onEditProfile,
                icon: const Icon(Icons.edit),
                style: IconButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileImage(BuildContext context) {
    return Hero(
      tag: 'profile-image',
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          image: userPhotoUrl != null && userPhotoUrl!.isNotEmpty
              ? DecorationImage(
                  image: userPhotoUrl!.startsWith('http')
                      ? NetworkImage(userPhotoUrl!) as ImageProvider
                      : MemoryImage(
                          base64Decode(userPhotoUrl!.split(',').last),
                        ),
                  fit: BoxFit.cover,
                )
              : null,
          color: userPhotoUrl == null || userPhotoUrl!.isEmpty
              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
              : null,
        ),
        child: userPhotoUrl == null || userPhotoUrl!.isEmpty
            ? Icon(
                Icons.person,
                size: 30,
                color: Theme.of(context).colorScheme.primary,
              )
            : null,
      ),
    );
  }

  Widget _buildProfileInfo(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          userName,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          userEmail,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Colors.grey[600],
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.green.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.verified,
                size: 14,
                color: Colors.green[700],
              ),
              const SizedBox(width: 4),
              Text(
                'Verified',
                style: TextStyle(
                  color: Colors.green[700],
                  fontSize: 12,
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
