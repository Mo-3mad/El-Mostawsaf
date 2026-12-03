import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:provider/provider.dart';

import '../../core/domain/entities/ble_device.dart' hide BleService;
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../../providers/health_provider.dart';
import '../../providers/ble_device_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/notification_provider.dart';
import '../../core/utils/image_compress.dart';
import '../../providers/language_provider.dart';
import '../../routes.dart';
import '../../widgets/settings_tile.dart';
import '../auth/verify_otp_screen.dart';
import '../../widgets/profile_card.dart';
import '../../widgets/premium_app_bar.dart';
import '../../core/services/api_service.dart';
import '../../core/services/bluetooth_service.dart';

class SettingsScreen extends StatefulWidget {
  final bool autoOpenBle;
  const SettingsScreen({super.key, this.autoOpenBle = false});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _biometricEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    if (widget.autoOpenBle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showBleManagerSheet();
      });
    }
  }

  Future<void> _loadSettings() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final biometricEnabled = await authProvider.isBiometricEnabled();

    setState(() {
      _biometricEnabled = biometricEnabled;
    });
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PremiumAppBar(
        title: Text(localizations?.settings ?? 'Settings'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(48.0),
          child: SizedBox(height: 48.0),
        ),
      ),
      body: Consumer<AuthProvider>(
        builder: (context, authProvider, child) {
          return SingleChildScrollView(
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top,
              left: 16,
              right: 16,
              bottom: 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProfileCard(
                  userName: authProvider.userDisplayName,
                  userEmail: authProvider.userEmail,
                  userPhotoUrl: authProvider.userPhotoUrl,
                  onEditProfile: () {
                    _showEditProfileDialog(authProvider);
                  },
                ),
                const SizedBox(height: 24),
                _buildPreferencesSection(),
                const SizedBox(height: 24),
                _buildSecuritySection(),
                const SizedBox(height: 24),
                _buildDeviceSection(),
                const SizedBox(height: 24),
                _buildAboutSection(),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _showLogoutDialog(),
                    icon: const Icon(Icons.logout, color: Colors.redAccent),
                    label: Text(
                      localizations?.logout ?? 'Logout',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        color: Colors.redAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: const BorderSide(color: Colors.redAccent, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 100), // Bottom padding
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPreferencesSection() {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final notificationProvider = Provider.of<NotificationProvider>(context);
    final languageProvider = Provider.of<LanguageProvider>(context);
    final localizations = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations?.preferences ?? 'Preferences',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        SettingsTile(
          icon: Icons.dark_mode,
          title: localizations?.dark_mode ?? 'Theme',
          subtitle: localizations?.dark_mode_subtitle ??
              'Switch between light and dark themes',
          trailing: DropdownButton<ThemeMode>(
            value: themeProvider.themeMode,
            underline: const SizedBox(),
            alignment: AlignmentDirectional.centerEnd,
            items: [
              DropdownMenuItem(
                value: ThemeMode.system,
                child: Text(languageProvider.isArabic ? 'النظام' : 'System'),
              ),
              DropdownMenuItem(
                value: ThemeMode.light,
                child: Text(languageProvider.isArabic ? 'الوضع النهاري' : 'Light'),
              ),
              DropdownMenuItem(
                value: ThemeMode.dark,
                child: Text(languageProvider.isArabic ? 'الوضع الليلي' : 'Dark'),
              ),
            ],
            onChanged: (ThemeMode? value) {
              if (value != null) {
                themeProvider.setThemeMode(value);
              }
            },
          ),
        ),
        SettingsTile(
          icon: Icons.language,
          title: localizations?.language ?? 'Language',
          subtitle: languageProvider.isArabic
              ? localizations?.arabic ?? 'العربية'
              : localizations?.english ?? 'English',
          trailing: DropdownButton<String>(
            value: languageProvider.isArabic ? 'ar' : 'en',
            underline: const SizedBox(),
            alignment: AlignmentDirectional.centerEnd,
            items: const [
              DropdownMenuItem(
                value: 'en',
                child: Text('English'),
              ),
              DropdownMenuItem(
                value: 'ar',
                child: Text('العربية'),
              ),
            ],
            onChanged: (String? value) async {
              if (value != null) {
                await languageProvider.setLocale(
                    value == 'ar' ? const Locale('ar', '') : const Locale('en', ''));
              }
            },
          ),
        ),
        SettingsTile(
          icon: Icons.notifications,
          title: localizations?.notifications ?? 'Notifications',
          subtitle: localizations?.notifications_subtitle ??
              'Receive health reminders and updates',
          trailing: Switch(
            value: notificationProvider.notificationsEnabled,
            onChanged: (value) {
              notificationProvider.toggleNotifications(value);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSecuritySection() {
    final localizations = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations?.security ?? 'Security',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        SettingsTile(
          icon: Icons.fingerprint,
          title: localizations?.biometric_login ?? 'Biometric Login',
          subtitle: _biometricEnabled
              ? localizations?.biometric_enabled_subtitle ??
                  'Enabled - Use fingerprint to login'
              : localizations?.biometric_disabled_subtitle ??
                  'Enable quick login with biometrics',
          trailing: Switch(
            value: _biometricEnabled,
            onChanged: (value) async {
              final authProvider =
                  Provider.of<AuthProvider>(context, listen: false);

              if (value) {
                // Show info dialog before enabling
                final shouldEnable = await _showBiometricEnableDialog();
                if (shouldEnable != true) return;

                final success = await authProvider.enableBiometricAuth();
                if (success) {
                  setState(() {
                    _biometricEnabled = true;
                  });
                  _showSnackBar(localizations?.biometric_enabled_success ??
                      'Biometric login enabled successfully! You can now use it on the login screen.');
                } else {
                  _showSnackBar(localizations?.biometric_error ??
                      'Failed to enable biometric authentication. Make sure your device supports biometrics.');
                }
              } else {
                await authProvider.disableBiometricAuth();
                setState(() {
                  _biometricEnabled = false;
                });
                _showSnackBar(localizations?.biometric_disabled ??
                    'Biometric login disabled');
              }
            },
          ),
        ),
        SettingsTile(
          icon: Icons.lock,
          title: localizations?.change_password ?? 'Change Password',
          subtitle: localizations?.change_password_subtitle ??
              'Update your account password',
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showChangePasswordDialog(),
        ),
        Consumer<AuthProvider>(
          builder: (context, authProvider, child) {
            return SettingsTile(
              icon: Icons.security,
              title: localizations?.localeName == 'ar' ? 'التحقق بخطوتين' : '2-Step Verification',
              subtitle: authProvider.is2FAUserEnabled
                  ? (localizations?.localeName == 'ar' ? 'مفعل - يتطلب رمزًا لتسجيل الدخول' : 'Enabled - Requires code to login')
                  : (localizations?.localeName == 'ar' ? 'تفعيل حماية إضافية لحسابك' : 'Enable extra security for your account'),
              trailing: Switch(
                value: authProvider.is2FAUserEnabled,
                onChanged: (value) async {
                  if (value == true) {
                    // Enabling 2FA requires OTP
                    // Fire off the OTP send in the background
                    authProvider.send2FASetupOtp().then((sent) {
                      if (!sent && mounted) {
                        _showSnackBar(authProvider.error ?? 'Failed to send OTP');
                      }
                    });
                    
                    if (!context.mounted) return;
                    // Instantly open the verification screen
                    final verified = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => VerifyOtpScreen(
                          email: authProvider.userProfile?['email'] ?? '',
                          contextType: 'setup_2fa',
                        ),
                      ),
                    );
                    if (verified == true) {
                      _showSnackBar('2-Step Verification enabled');
                    }
                  } else {
                    // Disabling 2FA
                    final success = await authProvider.toggle2FA(false);
                    if (success) {
                      _showSnackBar('2-Step Verification disabled');
                    } else {
                      _showSnackBar(authProvider.error ?? 'Failed to update 2-Step Verification setting');
                    }
                  }
                },
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildDeviceSection() {
    final localizations = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations?.health_device ?? 'Health Device',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        Consumer2<BleDeviceProvider, HealthProvider>(
          builder: (context, bleProvider, healthProvider, child) {
            final connected = healthProvider.isDeviceConnected;
            final deviceName = bleProvider.selectedDevice?.name ??
                healthProvider.connectedDeviceName;
            final displayDeviceName = deviceName ?? "S3 Medical Band";

            return Column(
              children: [
                // Status tile
                SettingsTile(
                  icon: connected
                      ? Icons.bluetooth_connected
                      : Icons.bluetooth_disabled,
                  title: localizations?.smart_band_ble ?? 'Smart Band (BLE)',
                  subtitle: connected
                      ? (localizations != null
                          ? localizations.connected_to_val(displayDeviceName)
                          : 'Connected to: $displayDeviceName')
                      : (localizations?.not_connected_device ??
                          'Not connected to any device'),
                  trailing: connected
                      ? _buildStatusBadge(connected: true)
                      : _buildStatusBadge(connected: false),
                ),
                const SizedBox(height: 8),
                // Action buttons row
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showBleManagerSheet(),
                        icon: const Icon(Icons.bluetooth_searching, size: 18),
                        label: Text(
                            localizations?.link_new_band ?? 'Link New Band'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF005EB8),
                          side: const BorderSide(color: Color(0xFF005EB8)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    if (connected) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await healthProvider.disconnectDevice();
                            _showSnackBar(
                                localizations?.disconnect_device_snack ??
                                    'Disconnected from device');
                          },
                          icon: const Icon(Icons.link_off, size: 18),
                          label: Text(
                              localizations?.disconnect_action ?? 'Disconnect'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildStatusBadge({required bool connected}) {
    final localizations = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: connected
            ? Colors.green.withValues(alpha: 0.12)
            : Colors.grey.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: connected ? Colors.green : Colors.grey,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: connected ? Colors.green : Colors.grey,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            connected
                ? (localizations?.connected ?? 'Connected')
                : (localizations?.disconnected ?? 'Disconnected'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: connected ? Colors.green : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutSection() {
    final localizations = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations?.about ?? 'About',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        SettingsTile(
          icon: Icons.info,
          title: localizations?.app_version ?? 'App Version',
          subtitle: 'v1.0.0',
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showAboutDialog(),
        ),
        SettingsTile(
          icon: Icons.privacy_tip,
          title: localizations?.privacy_policy ?? 'Privacy Policy',
          subtitle: localizations?.privacy_policy_subtitle ??
              'Read our privacy policy',
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showPrivacyPolicyDialog(),
        ),
        SettingsTile(
          icon: Icons.help,
          title: localizations?.help_support ?? 'Help & Support',
          subtitle: localizations?.help_support_subtitle ??
              'Get help and contact support',
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showHelpSupportDialog(),
        ),
      ],
    );
  }

  void _showEditProfileDialog(AuthProvider authProvider) {
    final nameController =
        TextEditingController(text: authProvider.userDisplayName);
    final emailController = TextEditingController(text: authProvider.userEmail);
    bool isLoading = false;
    final localizations = AppLocalizations.of(context);

    String? profilePhotoBase64;
    File? imageFile;
    String completePhoneNumber = authProvider.userProfile?['phone'] ?? '';
    
    Future<void> pickImage(StateSetter setState) async {
      final result = await pickAndCompressImage();
      if (result != null) {
        setState(() {
          imageFile = result.file;
        });
        profilePhotoBase64 = result.base64DataUrl;
      }
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text(localizations?.edit_profile ?? 'Edit Profile'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () => pickImage(setState),
                    child: Stack(
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.grey[200],
                            image: imageFile != null
                                ? DecorationImage(image: FileImage(imageFile!), fit: BoxFit.cover)
                                : (authProvider.userPhotoUrl != null
                                    ? DecorationImage(
                                        image: (authProvider.userPhotoUrl!.startsWith('http')
                                            ? NetworkImage(authProvider.userPhotoUrl!)
                                            : MemoryImage(base64Decode(authProvider.userPhotoUrl!.split(',').last))) as ImageProvider,
                                        fit: BoxFit.cover)
                                    : null),
                          ),
                          child: imageFile == null && authProvider.userPhotoUrl == null
                              ? const Icon(Icons.person, size: 40, color: Colors.grey)
                              : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(color: Colors.blue, shape: BoxShape.circle),
                            child: const Icon(Icons.camera_alt, size: 14, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: localizations?.full_name ?? 'Full Name',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.person),
                    ),
                    enabled: !isLoading,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: emailController,
                    decoration: InputDecoration(
                      labelText: localizations?.email ?? 'Email',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.email),
                      helperText: localizations?.email_unchangeable ??
                          'Email cannot be changed',
                    ),
                    enabled: false,
                  ),
                  const SizedBox(height: 16),
                  IntlPhoneField(
                    initialValue: completePhoneNumber,
                    initialCountryCode: 'EG',
                    decoration: InputDecoration(
                      labelText: localizations?.phone ?? 'Phone Number',
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (phone) {
                      completePhoneNumber = phone.completeNumber;
                    },
                    invalidNumberMessage: localizations?.invalid_phone ?? 'Invalid Phone Number',
                    enabled: !isLoading,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isLoading ? null : () => Navigator.pop(context),
                child: Text(localizations?.cancel ?? 'Cancel'),
              ),
              ElevatedButton(
                onPressed: isLoading
                    ? null
                    : () async {
                        // Validate input
                        if (nameController.text.trim().isEmpty) {
                          _showSnackBar(localizations?.please_enter_name ??
                              'Please enter your name');
                          return;
                        }

                        setState(() {
                          isLoading = true;
                        });

                        try {
                          final Map<String, dynamic> updateData = {
                            'fullName': nameController.text.trim(),
                          };

                          // Add phone if provided
                          if (completePhoneNumber.isNotEmpty) {
                            updateData['phone'] = completePhoneNumber;
                          }
                          if (profilePhotoBase64 != null) {
                            updateData['profile_photo'] = profilePhotoBase64;
                          }

                          final success =
                              await authProvider.updateUserProfile(updateData);

                          if (context.mounted) {
                            Navigator.pop(context);

                            if (success) {
                              _showSnackBar(localizations?.profile_updated ??
                                  'Profile updated successfully');
                            } else {
                              _showSnackBar(
                                  '${localizations?.profile_update_failed ?? "Failed to update profile"}: ${authProvider.error ?? "Unknown error"}');
                            }
                          }
                        } catch (e) {
                          if (context.mounted) {
                            Navigator.pop(context);
                            _showSnackBar(
                                '${localizations?.profile_update_error ?? "Error updating profile"}: $e');
                          }
                        }
                      },
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(localizations?.save_btn ?? 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showLogoutDialog() {
    final localizations = AppLocalizations.of(context);
    final scaffoldContext = context;
    final authProvider =
        Provider.of<AuthProvider>(scaffoldContext, listen: false);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(localizations?.logout ?? 'Logout'),
        content: Text(localizations?.logout_confirmation ??
            'Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(localizations?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              // 1. Pop the dialog using dialog's context
              Navigator.pop(dialogContext);

              // 2. Call signout on screen's context
              await authProvider.signOut(context: scaffoldContext);

              // 3. Navigate to login using screen's context
              if (!scaffoldContext.mounted) return;
              AppRoutes.navigateToLogin(scaffoldContext);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text(localizations?.logout ?? 'Logout'),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog() {
    final localizations = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizations?.about ?? 'About'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${localizations?.app_version ?? "App Version"}: 1.0.0'),
            const SizedBox(height: 8),
            Text(localizations?.about_desc ??
                'A smart telemedicine and health tracking app built with Flutter.'),
            const SizedBox(height: 16),
            Text(localizations?.features ?? 'Features:'),
            Text(localizations?.feature_ai_chat ?? '• AI-powered health chat'),
            Text(localizations?.feature_bluetooth ??
                '• Bluetooth device integration'),
            Text(localizations?.feature_ehr ?? '• Electronic health records'),
            Text(
                localizations?.feature_appointments ?? '• Doctor appointments'),
            Text(localizations?.feature_monitoring ??
                '• Real-time health monitoring'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(localizations?.close_btn ?? 'Close'),
          ),
        ],
      ),
    );
  }

  void _showPrivacyPolicyDialog() {
    final localizations = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizations?.privacy_policy ?? 'Privacy Policy'),
        content: SingleChildScrollView(
          child: Text(
            localizations?.privacy_policy_text ??
                'Your privacy is important to us. This application collects minimal health data required to provide telemedicine services. '
                    'All data is encrypted and securely stored. We do not share your personal information with third parties without your explicit consent.\n\n'
                    'For more detailed information, please visit our website.',
            style: const TextStyle(height: 1.5),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(localizations?.close_btn ?? 'Close'),
          ),
        ],
      ),
    );
  }

  void _showHelpSupportDialog() {
    final localizations = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizations?.help_support ?? 'Help & Support'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              localizations?.help_support_text ?? 'Need assistance? We are here to help!',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Row(
              children: [
                Icon(Icons.email, color: Colors.blue),
                SizedBox(width: 12),
                Expanded(child: Text('support@elmostawsaf.com')),
              ],
            ),
            const SizedBox(height: 12),
            const Row(
              children: [
                Icon(Icons.phone, color: Colors.green),
                SizedBox(width: 12),
                Text('+1 (800) 123-4567'),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(localizations?.close_btn ?? 'Close'),
          ),
        ],
      ),
    );
  }

  Future<bool?> _showBiometricEnableDialog() async {
    final localizations = AppLocalizations.of(context);
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.fingerprint, size: 28),
            const SizedBox(width: 12),
            Text(localizations?.enable_biometric_title ??
                'Enable Biometric Login'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              localizations?.enable_biometric_desc ??
                  'You are about to enable biometric login. This will allow you to:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            Text(localizations?.enable_biometric_bullet1 ??
                '• Login quickly using your fingerprint'),
            Text(localizations?.enable_biometric_bullet2 ??
                '• Skip entering email and password'),
            Text(localizations?.enable_biometric_bullet3 ??
                '• Secure access to your health data'),
            const SizedBox(height: 16),
            Text(
              localizations?.enable_biometric_note ??
                  'Note: You must remain logged in for biometric login to work. Make sure your device has biometric authentication set up.',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(localizations?.cancel ?? 'Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.fingerprint),
            label: Text(localizations?.enable_btn ?? 'Enable'),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String message) {
    final localizations = AppLocalizations.of(context);
    String localizedMessage = message;

    // Map common messages to localized versions
    if (message.contains('Biometric login enabled successfully')) {
      localizedMessage = localizations?.biometric_enabled_success ?? message;
    } else if (message.contains('Failed to enable biometric')) {
      localizedMessage = localizations?.biometric_error ?? message;
    } else if (message.contains('Biometric login disabled')) {
      localizedMessage = localizations?.biometric_disabled ?? message;
    } else if (message.contains('Health data synced')) {
      localizedMessage = localizations?.data_synced ?? message;
    } else if (message.contains('Profile updated successfully')) {
      localizedMessage = localizations?.profile_updated ?? message;
    } else if (message.contains('Please enter your name')) {
      localizedMessage = localizations?.please_enter_name ?? message;
    } else if (message.contains('Connected to')) {
      localizedMessage = localizations?.connected_to_device ?? message;
    } else if (message.contains('Failed to connect to')) {
      localizedMessage = localizations?.connection_failed ?? message;
    } else if (message.contains('Device disconnected')) {
      localizedMessage = localizations?.device_disconnected ?? message;
    } else if (message.contains('No devices found')) {
      localizedMessage = localizations?.no_devices_found ?? message;
    } else if (message.contains('Password changed successfully')) {
      localizedMessage = localizations?.password_changed ?? message;
    } else if (message.contains('Please enter your current password')) {
      localizedMessage =
          localizations?.please_enter_current_password ?? message;
    } else if (message.contains('Please enter a new password')) {
      localizedMessage = localizations?.please_enter_new_password ?? message;
    } else if (message.contains('Password must be at least 6 characters')) {
      localizedMessage = localizations?.password_min_length ?? message;
    } else if (message.contains('Passwords do not match')) {
      localizedMessage = localizations?.passwords_dont_match ?? message;
    } else if (message.contains('New password must be different')) {
      localizedMessage = localizations?.new_password_different ?? message;
    } else if (message.contains('Failed to change password')) {
      localizedMessage = localizations?.password_change_failed ?? message;
    } else if (message.contains('Error changing password')) {
      localizedMessage = localizations?.password_change_error ?? message;
    } else if (message.contains('Error updating profile')) {
      localizedMessage = localizations?.profile_update_error ?? message;
    } else if (message.contains('Failed to update profile')) {
      localizedMessage = localizations?.profile_update_failed ?? message;
    } else if (message.contains('biometrics')) {
      localizedMessage = localizations?.biometric_not_supported ?? message;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(localizedMessage),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showChangePasswordDialog() {
    final localizations = AppLocalizations.of(context);
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool isLoading = false;
    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;
    
    String? currentPasswordError;
    String? newPasswordError;
    String? confirmPasswordError;
    String? serverError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.lock_reset, size: 48, color: Colors.blue),
                      const SizedBox(height: 16),
                      Text(
                        localizations?.change_password ?? 'Change Password',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 24),
                      if (serverError != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: Colors.red, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  serverError!,
                                  style: const TextStyle(color: Colors.red, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      TextField(
                        controller: currentPasswordController,
                        obscureText: obscureCurrent,
                        onChanged: (_) => setState(() { currentPasswordError = null; serverError = null; }),
                        decoration: InputDecoration(
                          labelText: localizations?.current_password ?? 'Current Password',
                          errorText: currentPasswordError,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(obscureCurrent ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => setState(() => obscureCurrent = !obscureCurrent),
                          ),
                        ),
                        enabled: !isLoading,
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: newPasswordController,
                        obscureText: obscureNew,
                        onChanged: (_) => setState(() { newPasswordError = null; serverError = null; }),
                        decoration: InputDecoration(
                          labelText: localizations?.new_password ?? 'New Password',
                          errorText: newPasswordError,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.lock),
                          suffixIcon: IconButton(
                            icon: Icon(obscureNew ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => setState(() => obscureNew = !obscureNew),
                          ),
                        ),
                        enabled: !isLoading,
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: confirmPasswordController,
                        obscureText: obscureConfirm,
                        onChanged: (_) => setState(() { confirmPasswordError = null; serverError = null; }),
                        decoration: InputDecoration(
                          labelText: localizations?.confirm_password ?? 'Confirm New Password',
                          errorText: confirmPasswordError,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.check_circle_outline),
                          suffixIcon: IconButton(
                            icon: Icon(obscureConfirm ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => setState(() => obscureConfirm = !obscureConfirm),
                          ),
                        ),
                        enabled: !isLoading,
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: isLoading ? null : () => Navigator.pop(dialogContext),
                            child: Text(localizations?.cancel ?? 'Cancel'),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: isLoading ? null : () async {
                              setState(() {
                                currentPasswordError = null;
                                newPasswordError = null;
                                confirmPasswordError = null;
                                serverError = null;
                              });

                              bool hasError = false;
                              if (currentPasswordController.text.isEmpty) {
                                currentPasswordError = localizations?.please_enter_current_password ?? 'Please enter your current password';
                                hasError = true;
                              }
                              if (newPasswordController.text.isEmpty) {
                                newPasswordError = localizations?.please_enter_new_password ?? 'Please enter a new password';
                                hasError = true;
                              } else if (newPasswordController.text.length < 8) {
                                newPasswordError = localizations?.password_min_length ?? 'Password must be at least 6 characters';
                                hasError = true;
                              }
                              if (newPasswordController.text != confirmPasswordController.text) {
                                confirmPasswordError = localizations?.passwords_dont_match ?? 'Passwords do not match';
                                hasError = true;
                              }

                              if (hasError) {
                                setState(() {});
                                return;
                              }

                              setState(() => isLoading = true);
                              
                              try {
                                final apiService = ApiService();
                                final result = await apiService.changePassword(
                                  currentPasswordController.text, 
                                  newPasswordController.text
                                );
                                
                                if (dialogContext.mounted) {
                                  if (result != null && result['success'] == true) {
                                    Navigator.pop(dialogContext);
                                    _showSnackBar(localizations?.password_changed ?? 'Password changed successfully');
                                  } else {
                                    setState(() {
                                      isLoading = false;
                                      serverError = localizations?.password_change_failed ?? 'Failed to change password';
                                    });
                                  }
                                }
                              } catch (e) {
                                if (dialogContext.mounted) {
                                  setState(() {
                                    isLoading = false;
                                    serverError = '${localizations?.password_change_error ?? "Error changing password"}: $e';
                                  });
                                }
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: isLoading 
                                ? const SizedBox(
                                    width: 20, 
                                    height: 20, 
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)
                                  )
                                : Text(localizations?.save_btn ?? 'Save'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showBleManagerSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _BleManagerSheet(),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// BLE Manager Bottom Sheet (stateful widget for scan lifecycle)
// ─────────────────────────────────────────────────────────────
class _BleManagerSheet extends StatefulWidget {
  @override
  State<_BleManagerSheet> createState() => _BleManagerSheetState();
}

class _BleManagerSheetState extends State<_BleManagerSheet> {
  final BleService _bleService = BleService();
  List<ScanResult> _scanResults = [];
  bool _isScanning = false;
  String? _connectingDeviceId;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // Auto-start scan after the sheet is fully visible
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 400), _startScan);
    });
  }

  @override
  void dispose() {
    if (_isScanning) _bleService.stopScan();
    super.dispose();
  }

  Future<void> _startScan() async {
    final localizations = AppLocalizations.of(context);
    setState(() {
      _isScanning = true;
      _scanResults = [];
      _errorMessage = null;
    });

    try {
      // Check BT adapter first
      final adapterState = await _bleService.getAdapterState();
      if (adapterState != BluetoothAdapterState.on) {
        if (mounted) {
          setState(() {
            _isScanning = false;
            _errorMessage = localizations?.please_enable_bluetooth ??
                'Please enable Bluetooth first';
          });
        }
        return;
      }

      // Live scan — results appear in real-time, only named BLE devices
      await _bleService.scanForDevicesLive(
        timeout: const Duration(seconds: 10),
        onDeviceFound: (result) {
          if (mounted) {
            setState(() {
              // Avoid duplicates (safety guard)
              final alreadyAdded = _scanResults
                  .any((r) => r.device.remoteId == result.device.remoteId);
              if (!alreadyAdded) _scanResults.add(result);
            });
          }
        },
      );

      if (mounted) {
        setState(() {
          _isScanning = false;
          if (_scanResults.isEmpty) {
            _errorMessage = localizations?.no_bluetooth_devices_found ??
                'No nearby Bluetooth devices found';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isScanning = false;
          _errorMessage = localizations != null
              ? localizations.scan_error(e.toString())
              : 'Scan error: $e';
        });
      }
    }
  }

  Future<void> _connectToDevice(ScanResult result) async {
    final bleProvider = Provider.of<BleDeviceProvider>(context, listen: false);
    final localizations = AppLocalizations.of(context);

    setState(() {
      _connectingDeviceId = result.device.remoteId.str;
      _errorMessage = null;
    });

    // Stop scan first — Android cannot scan and connect at the same time
    if (_isScanning) {
      await _bleService.stopScan();
      setState(() => _isScanning = false);
    }

    try {
      final name = result.device.platformName.isNotEmpty
          ? result.device.platformName
          : result.advertisementData.advName.isNotEmpty
              ? result.advertisementData.advName
              : result.device.remoteId.str;

      final error = await _bleService.connectToDeviceWithError(result.device,
          deviceName: name);

      if (!mounted) return;

      if (error == null) {
        // Success — build entity and update provider
        final bleDevice = BleDevice.fromScanResult(result).copyWith(
          isConnected: true,
        );
        bleProvider.selectDevice(bleDevice);

        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(localizations != null
                ? localizations.connected_to_success(bleDevice.name)
                : 'Connected to ${bleDevice.name}'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        setState(() {
          _connectingDeviceId = null;
          _errorMessage = error;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _connectingDeviceId = null;
          _errorMessage = localizations != null
              ? localizations.unexpected_error(e.toString())
              : 'Unexpected error: $e';
        });
      }
    }
  }

  int _rssiToPercent(int rssi) {
    // RSSI range: -100 (weakest) to -40 (strongest)
    final clamped = rssi.clamp(-100, -40);
    return ((clamped + 100) / 60 * 100).round();
  }

  Color _rssiColor(int rssi) {
    final pct = _rssiToPercent(rssi);
    if (pct >= 66) return Colors.green;
    if (pct >= 33) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final localizations = AppLocalizations.of(context);
    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF121212) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Handle bar
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Header
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF005EB8).withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.bluetooth_searching,
                        color: Color(0xFF005EB8),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            localizations?.link_smart_band ?? 'Link Smart Band',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF3F51B5),
                            ),
                          ),
                          Text(
                            localizations?.search_nearby_devices_desc ??
                                'Search for nearby devices and connect',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Scan button
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isScanning ? null : _startScan,
                    icon: _isScanning
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.radar, size: 20),
                    label: Text(_isScanning
                        ? (localizations?.scanning_dots ?? 'Scanning...')
                        : (localizations?.start_search_devices ??
                            'Start searching for devices')),
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark
                          ? const Color(0xFF005EB8)
                          : const Color(0xFF005EB8),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ),
              // Error message
              if (_errorMessage != null)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.red.withValues(alpha: 0.1)
                          : Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: isDark
                              ? Colors.red.withValues(alpha: 0.3)
                              : Colors.orange.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline,
                            size: 16, color: Colors.orange.shade700),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(
                                fontSize: 13, color: Colors.orange.shade800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              // Scanning animation
              if (_isScanning)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.6, end: 1.0),
                        duration: const Duration(milliseconds: 900),
                        builder: (context, value, child) {
                          return Opacity(
                            opacity: value,
                            child: child,
                          );
                        },
                        child: const Icon(
                          Icons.bluetooth_searching,
                          size: 64,
                          color: Color(0xFF00BCD4),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        localizations?.searching_nearby_devices ??
                            'Searching for nearby devices...',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              // Device list
              if (_scanResults.isNotEmpty)
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: _scanResults.length,
                    itemBuilder: (context, index) {
                      final result = _scanResults[index];
                      // Prefer platformName, fall back to advName from advertisement data
                      final name = result.device.platformName.isNotEmpty
                          ? result.device.platformName
                          : result.advertisementData.advName.isNotEmpty
                              ? result.advertisementData.advName
                              : result.device.remoteId.str;
                      final rssi = result.rssi;
                      final rssiPct = _rssiToPercent(rssi);
                      final isConnecting =
                          _connectingDeviceId == result.device.remoteId.str;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        elevation: 0,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : const Color(0xFF005EB8)
                                    .withValues(alpha: 0.15),
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          leading: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: const Color(0xFF00BCD4)
                                  .withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.watch_rounded,
                              color: Color(0xFF00BCD4),
                              size: 24,
                            ),
                          ),
                          title: Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text(
                                result.device.remoteId.str,
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.grey),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(Icons.signal_cellular_alt,
                                      size: 13, color: Colors.grey),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$rssi dBm',
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.grey),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: rssiPct / 100,
                                        backgroundColor: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.1)
                                            : Colors.grey.shade200,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                          _rssiColor(rssi),
                                        ),
                                        minHeight: 5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          trailing: isConnecting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF005EB8),
                                  ),
                                )
                              : FilledButton(
                                  onPressed: () => _connectToDevice(result),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF005EB8),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 8),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: Text(
                                    localizations?.connect_action ?? 'Connect',
                                    style: const TextStyle(
                                        fontSize: 13, color: Colors.white),
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
