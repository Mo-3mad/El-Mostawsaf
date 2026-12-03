import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/call_provider.dart';
import '../../providers/auth_provider.dart';
import '../../l10n/app_localizations.dart';

class SpecialtyDoctorsScreen extends StatefulWidget {
  const SpecialtyDoctorsScreen({super.key});

  @override
  State<SpecialtyDoctorsScreen> createState() => _SpecialtyDoctorsScreenState();
}

class _SpecialtyDoctorsScreenState extends State<SpecialtyDoctorsScreen> {
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)!.settings.arguments as Map<String, String>;
      final specializationId = args['id']!;
      
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Provider.of<CallProvider>(context, listen: false).fetchLiveDoctors(specializationId);
      });
      _initialized = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final args = ModalRoute.of(context)!.settings.arguments as Map<String, String>;
    final specialtyName = args['name'] ?? (l10n?.instant_consultation ?? 'Instant Consultation');
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          specialtyName,
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        toolbarHeight: 100,
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? [const Color(0xFF1E1E2C), const Color(0x001E1E2C)]
                  : [const Color(0xFF005EB8), const Color(0x00005EB8)],
            ),
          ),
        ),
      ),
      body: Consumer<CallProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading && provider.doctors.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF0D47A1)),
              ),
            );
          }

          if (provider.errorMessage != null && provider.doctors.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 64),
                    const SizedBox(height: 16),
                    Text(
                      provider.errorMessage!,
                      style: const TextStyle(fontFamily: 'Cairo', fontSize: 14),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D47A1),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        final args = ModalRoute.of(context)!.settings.arguments as Map<String, String>;
                        provider.fetchLiveDoctors(args['id']!);
                      },
                      child: Text(
                        l10n?.retry_btn ?? 'Retry',
                        style: const TextStyle(fontFamily: 'Cairo', color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          if (provider.doctors.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.voice_over_off_rounded,
                    size: 80,
                    color: Colors.grey.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n?.no_doctors_available_specialty ?? 'No doctors are currently available in this specialty',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n?.please_try_again_later ?? 'Please try again later',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              final args = ModalRoute.of(context)!.settings.arguments as Map<String, String>;
              await provider.fetchLiveDoctors(args['id']!);
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: provider.doctors.length,
              itemBuilder: (context, index) {
                final doctor = provider.doctors[index];
                final doctorId = doctor['doctor_id'] ?? '';
                final fullName = doctor['full_name'] ?? (l10n?.unknown_doctor ?? 'Unknown Doctor');
                final fee = doctor['consultation_fee'] ?? '150';
                final rating = doctor['average_rating']?.toString() ?? '4.8';
                final liveStatus = doctor['live_status'] ?? 'offline';
                final queue = doctor['live_queue'] as List? ?? [];
                
                final isOnline = liveStatus == 'online';
                final isBusy = liveStatus == 'busy';

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 4,
                  shadowColor: Colors.black.withValues(alpha: 0.05),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark ? const Color(0xFF2E2E3F) : Colors.grey.shade200,
                      ),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              alignment: Alignment.bottomRight,
                              children: [
                                CircleAvatar(
                                  radius: 30,
                                  backgroundColor: const Color(0xFF0D47A1).withValues(alpha: 0.1),
                                  child: const Icon(Icons.person_rounded, size: 36, color: Color(0xFF0D47A1)),
                                ),
                                Container(
                                  width: 16,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: isOnline ? Colors.green : (isBusy ? Colors.orange : Colors.grey),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    fullName,
                                    style: const TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                                      const SizedBox(width: 4),
                                      Text(
                                        rating,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      const Icon(Icons.payments_outlined, color: Colors.grey, size: 18),
                                      const SizedBox(width: 4),
                                      Text(
                                        l10n?.localeName == 'ar' ? '$fee ج.م' : '$fee EGP',
                                        style: const TextStyle(
                                          fontFamily: 'Cairo',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isOnline
                                        ? Colors.green.withValues(alpha: 0.1)
                                        : (isBusy ? Colors.orange.withValues(alpha: 0.1) : Colors.grey.withValues(alpha: 0.1)),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    isOnline ? (l10n?.available_now ?? 'Available Now') : (isBusy ? (l10n?.busy_now ?? 'Busy Now') : (l10n?.offline ?? 'Offline')),
                                    style: TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: isOnline ? Colors.green : (isBusy ? Colors.orange : Colors.grey),
                                    ),
                                  ),
                                ),
                                if (isBusy) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    l10n?.waiting_queue(queue.length.toString()) ?? 'Waiting: ${queue.length} patients',
                                    style: const TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isOnline ? const Color(0xFF0D47A1) : Colors.orange.shade700,
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: provider.isLoading
                                  ? null
                                  : () async {
                                      final authProvider = Provider.of<AuthProvider>(context, listen: false);
                                      final patientId = authProvider.userId;
                                      
                                      if (patientId.isEmpty) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              l10n?.please_login_to_call ?? 'Please login first to call the doctor',
                                              style: const TextStyle(fontFamily: 'Cairo'),
                                            ),
                                            backgroundColor: Colors.redAccent,
                                          ),
                                        );
                                        return;
                                      }

                                      await provider.startConsultation(
                                        doctorId: doctorId,
                                        doctorName: fullName,
                                        patientId: patientId,
                                        context: context,
                                      );
                                    },
                              child: Text(
                                isOnline ? (l10n?.instant_call ?? 'Instant Call') : (l10n?.enter_waiting_room ?? 'Enter Waiting Room'),
                                style: const TextStyle(
                                  fontFamily: 'Cairo',
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
