import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/appointment.dart';
import '../models/doctor.dart';
import '../providers/appointment_provider.dart';
import '../core/services/api_service.dart';
import '../views/appointments/call_page.dart';
import '../core/utils/helpers.dart';
import '../l10n/app_localizations.dart';

class AppointmentCard extends StatelessWidget {
  final Appointment appointment;
  final VoidCallback? onTap;

  const AppointmentCard({
    super.key,
    required this.appointment,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final statusColor = _getStatusColor();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A1A1A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 6,
                color: statusColor,
              ),
              Expanded(
                child: InkWell(
                  onTap: onTap,
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildDoctorHeader(context),
                        const SizedBox(height: 16),
                        _buildAppointmentDetails(context),
                        if (appointment.notes != null &&
                            appointment.notes!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _buildNotes(context),
                        ],
                        if (appointment.status.toLowerCase() == 'confirmed' ||
                            appointment.status.toLowerCase() ==
                                'scheduled') ...[
                          if (DateTime.now().isBefore(appointment
                              .appointmentDate
                              .add(const Duration(minutes: 30)))) ...[
                            const SizedBox(height: 16),
                            _buildCallButton(context),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCallButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CallPage(
                channelName: 'appointment_${appointment.id ?? 'session'}',
                otherPartyName: Helpers.getFormattedDoctorName(context, appointment.doctorName),
                appointmentId: appointment.id,
              ),
            ),
          );
          if (context.mounted) {
            Provider.of<AppointmentProvider>(context, listen: false)
                .refreshData();
          }
        },
        icon: const Icon(Icons.video_call, color: Colors.white, size: 24),
        label: Text(
          AppLocalizations.of(context)?.start_checkup_video ??
              'Start Checkup (Video Call)',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF7C3AED), // El-Mostawsaf Purple
          shadowColor: const Color(0xFF7C3AED).withValues(alpha: 0.4),
          padding: const EdgeInsets.symmetric(vertical: 14),
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildDoctorHeader(BuildContext context) {
    final statusLower = appointment.status.toLowerCase();
    final canModify = statusLower == 'scheduled' || statusLower == 'pending';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark ? Colors.grey[800] : Colors.blue[50],
            border: Border.all(
              color: isDark ? Colors.grey[700]! : Colors.blue.shade100,
              width: 1.5,
            ),
          ),
          child: ClipOval(
            child: appointment.doctorImageUrl.isNotEmpty
                ? (appointment.doctorImageUrl.startsWith('data:image') || appointment.doctorImageUrl.startsWith('data:application'))
                    ? Image.memory(
                        base64Decode(appointment.doctorImageUrl.split(',').last),
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Icon(
                          Icons.person,
                          size: 28,
                          color: isDark ? Colors.white60 : Colors.blue.shade300,
                        ),
                      )
                    : Image.network(
                        appointment.doctorImageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Icon(
                          Icons.person,
                          size: 28,
                          color: isDark ? Colors.white60 : Colors.blue.shade300,
                        ),
                      )
                : Icon(
                    Icons.person,
                    size: 28,
                    color: isDark ? Colors.white60 : Colors.blue.shade300,
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                Helpers.getFormattedDoctorName(context, appointment.doctorName),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                Helpers.getLocalizedSpecialty(
                    context, appointment.doctorSpecialty),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF262626) : Colors.grey[100],
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${AppLocalizations.of(context)?.fee_prefix ?? 'Fee: '}${appointment.consultationFee.toStringAsFixed(0)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: isDark ? Colors.grey[400] : Colors.grey[700],
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: appointment.type.toLowerCase() == 'consultation'
                    ? Colors.orange.withValues(alpha: 0.15)
                    : Colors.blue.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: appointment.type.toLowerCase() == 'consultation'
                      ? Colors.orange.withValues(alpha: 0.3)
                      : Colors.blue.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Text(
                appointment.type.toUpperCase(),
                style: TextStyle(
                  color: appointment.type.toLowerCase() == 'consultation'
                      ? Colors.orange
                      : Colors.blue,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _getStatusColor().withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _getStatusColor().withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Text(
                Helpers.getLocalizedStatus(context, appointment.status),
                style: TextStyle(
                  color: _getStatusColor(),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (canModify && appointment.id != null) ...[
              const SizedBox(height: 8),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 20),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onSelected: (value) {
                  if (value == 'edit') {
                    _showEditDialog(context);
                  } else if (value == 'cancel') {
                    _showCancelDialog(context);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        const Icon(Icons.edit, size: 18, color: Colors.blue),
                        const SizedBox(width: 8),
                        Text(AppLocalizations.of(context)?.edit_appointment ??
                            'Reschedule'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'cancel',
                    child: Row(
                      children: [
                        const Icon(Icons.cancel, size: 18, color: Colors.red),
                        const SizedBox(width: 8),
                        Text(AppLocalizations.of(context)?.cancel_appointment ??
                            'Cancel Appointment'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildAppointmentDetails(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF242424)
            : const Color(0xFF7C3AED).withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? const Color(0xFF333333)
              : const Color(0xFF7C3AED).withValues(alpha: 0.15),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF333333)
                        : const Color(0xFF7C3AED).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.calendar_today,
                    size: 16,
                    color:
                        isDark ? Colors.purple[300] : const Color(0xFF7C3AED),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n?.date ?? 'Date',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color:
                                  isDark ? Colors.grey[400] : Colors.grey[500],
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        Helpers.getLocalizedDate(
                            context, appointment.appointmentDate),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 32,
            width: 1,
            color: isDark ? Colors.grey[700] : Colors.grey[300],
            margin: const EdgeInsets.symmetric(horizontal: 12),
          ),
          Expanded(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF333333)
                        : const Color(0xFF7C3AED).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.access_time,
                    size: 16,
                    color:
                        isDark ? Colors.purple[300] : const Color(0xFF7C3AED),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n?.time ?? 'Time',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color:
                                  isDark ? Colors.grey[400] : Colors.grey[500],
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        Helpers.getLocalizedTime(
                            context, appointment.appointmentDate),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotes(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(12),
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF222222) : Colors.grey[50],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? const Color(0xFF333333) : Colors.grey[200]!,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.note_alt_outlined,
                size: 16,
                color: isDark ? Colors.amber[400] : Colors.amber[700],
              ),
              const SizedBox(width: 6),
              Text(
                AppLocalizations.of(context)?.notes ?? 'Notes',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            appointment.notes!,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: isDark ? Colors.grey[300] : Colors.black87,
                ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor() {
    switch (appointment.status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'confirmed':
      case 'scheduled':
        return Colors.blue;
      case 'completed':
        return Colors.green;
      case 'cancelled':
      case 'ignored':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  void _showCancelDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n?.cancel_appointment ?? 'Cancel Appointment'),
          content: Text(l10n?.cancel_appointment_confirm ??
              'Are you sure you want to cancel this appointment?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n?.cancel ?? 'Cancel'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                final provider =
                    Provider.of<AppointmentProvider>(context, listen: false);

                // Show a loading indicator
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (context) =>
                      const Center(child: CircularProgressIndicator()),
                );

                final success =
                    await provider.cancelAppointment(appointment.id!);

                if (context.mounted) {
                  Navigator.pop(context); // Pop loading indicator
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? (l10n?.cancel_appointment_success ??
                                'Appointment cancelled successfully')
                            : (l10n?.cancel_appointment_failed ??
                                'Failed to cancel appointment'),
                      ),
                      backgroundColor: success ? Colors.green : Colors.red,
                    ),
                  );
                }
              },
              child: Text(
                l10n?.confirm_cancellation ?? 'Confirm Cancellation',
                style: const TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showEditDialog(BuildContext context) async {
    // 1. Show loading indicator while fetching doctor details
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    Doctor? doctor;
    try {
      final apiService = ApiService();
      doctor = await apiService.getDoctorById(appointment.doctorId);
    } catch (e) {
      print('[AppointmentCard] Error fetching doctor details: $e');
    }

    if (!context.mounted) return;
    Navigator.pop(context); // Pop loading indicator

    final l10n = AppLocalizations.of(context);
    if (doctor == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n?.failed_load_doctor_info ??
              'Failed to load doctor information'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Generate upcoming 14 days
    final upcomingDays =
        List.generate(14, (index) => DateTime.now().add(Duration(days: index)));

    // Find first available date
    DateTime initialDate = upcomingDays.first;
    if (doctor.availableDays != null && doctor.availableDays!.isNotEmpty) {
      for (final date in upcomingDays) {
        final jsDay = date.weekday == 7 ? 0 : date.weekday;
        if (doctor.availableDays!.any((d) => d['day'] == jsDay)) {
          initialDate = date;
          break;
        }
      }
    }

    final doc = doctor;

    // 2. Show custom rescheduling dialog
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) {
        return _RescheduleDialog(
          doctor: doc,
          initialDate: initialDate,
          upcomingDays: upcomingDays,
        );
      },
    );

    if (result == null) return;

    final String timeIso = result['time'];
    final newDateTime = DateTime.parse(timeIso).toLocal();

    if (!context.mounted) return;

    // 3. Update appointment
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    final provider = Provider.of<AppointmentProvider>(context, listen: false);
    final success = await provider.updateAppointment(
      appointment.id!,
      appointmentTime: newDateTime,
    );

    if (context.mounted) {
      Navigator.pop(context); // Pop loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? (l10n?.edit_appointment_success ??
                    'Appointment updated successfully')
                : (l10n?.edit_appointment_failed ??
                    'Failed to update appointment'),
          ),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );
    }
  }
}

class _RescheduleDialog extends StatefulWidget {
  final Doctor doctor;
  final DateTime initialDate;
  final List<DateTime> upcomingDays;

  const _RescheduleDialog({
    required this.doctor,
    required this.initialDate,
    required this.upcomingDays,
  });

  @override
  _RescheduleDialogState createState() => _RescheduleDialogState();
}

class _RescheduleDialogState extends State<_RescheduleDialog> {
  late DateTime _selectedDate;
  String? _selectedTimeSlot;
  List<Map<String, dynamic>> _slots = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate;
    _loadSlots();
  }

  Future<void> _loadSlots() async {
    setState(() {
      _isLoading = true;
      _slots = [];
      _selectedTimeSlot = null;
    });
    try {
      final apiService = ApiService();
      final fetchedSlots = await apiService.getAvailableSlots(
        doctorId: widget.doctor.id!,
        date: _selectedDate,
      );
      if (mounted) {
        setState(() {
          _slots = fetchedSlots;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('[RescheduleDialog] Error loading slots: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        padding: const EdgeInsets.all(20),
        width: MediaQuery.of(context).size.width * 0.85,
        constraints: const BoxConstraints(maxWidth: 500),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Pinned Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.grey),
                  onPressed: () => Navigator.pop(context),
                ),
                Text(
                  AppLocalizations.of(context)?.edit_booking_appointment ??
                      'Edit Booking Appointment',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isDarkMode ? Colors.white : Colors.blueGrey[800],
                      ),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 10),

            // Scrollable Content Palette
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Doctor preview
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              Helpers.getFormattedDoctorName(context, widget.doctor.name),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color:
                                    isDarkMode ? Colors.white : Colors.black87,
                              ),
                            ),
                            Text(
                              widget.doctor.specialty,
                              style: TextStyle(
                                color: isDarkMode
                                    ? Colors.white70
                                    : Colors.grey[600],
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color:
                                isDarkMode ? Colors.grey[800] : Colors.blue[50],
                          ),
                          child: ClipOval(
                            child: widget.doctor.imageUrl.isNotEmpty
                                ? (widget.doctor.imageUrl.startsWith('data:image') || widget.doctor.imageUrl.startsWith('data:application'))
                                    ? Image.memory(
                                        base64Decode(widget.doctor.imageUrl.split(',').last),
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) => Icon(
                                          Icons.person,
                                          size: 24,
                                          color: isDarkMode ? Colors.white60 : Colors.grey,
                                        ),
                                      )
                                    : Image.network(
                                        widget.doctor.imageUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) => Icon(
                                          Icons.person,
                                          size: 24,
                                          color: isDarkMode ? Colors.white60 : Colors.grey,
                                        ),
                                      )
                                : Icon(
                                    Icons.person,
                                    size: 24,
                                    color: isDarkMode
                                        ? Colors.white60
                                        : Colors.grey,
                                  ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Date Selection Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Icon(Icons.calendar_today,
                            size: 16, color: Colors.blue),
                        const SizedBox(width: 6),
                        Text(
                          AppLocalizations.of(context)?.choose_new_date ??
                              'Select new date',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: isDarkMode
                                ? Colors.white
                                : Colors.blueGrey[700],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Horizontal scrollable strip
                    SizedBox(
                      height: 75,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        reverse: true, // Arabic RTL strip!
                        itemCount: widget.upcomingDays.length,
                        itemBuilder: (context, index) {
                          final date = widget.upcomingDays[index];
                          final jsDay = date.weekday == 7 ? 0 : date.weekday;
                            final isAvailable =
                                widget.doctor.availableDays != null &&
                                    widget.doctor.availableDays!.isNotEmpty &&
                                    widget.doctor.availableDays!
                                        .any((d) => d['day'] == jsDay);

                          final isSelected = _selectedDate.year == date.year &&
                              _selectedDate.month == date.month &&
                              _selectedDate.day == date.day;

                          return Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 4.0),
                            child: GestureDetector(
                              onTap: isAvailable
                                  ? () {
                                      setState(() {
                                        _selectedDate = date;
                                      });
                                      _loadSlots();
                                    }
                                  : null,
                              child: Opacity(
                                opacity: isAvailable ? 1.0 : 0.35,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: 55,
                                  decoration: BoxDecoration(
                                    gradient: isSelected
                                        ? LinearGradient(
                                            colors: [
                                              Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                              Theme.of(context)
                                                  .colorScheme
                                                  .primary
                                                  .withValues(alpha: 0.8),
                                            ],
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                          )
                                        : null,
                                    color: isSelected
                                        ? null
                                        : isAvailable
                                            ? (isDarkMode
                                                ? Colors.blue[900]!
                                                    .withValues(alpha: 0.4)
                                                : Colors.blue[50]!
                                                    .withValues(alpha: 0.5))
                                            : (isDarkMode
                                                ? Colors.grey[900]
                                                : Colors.grey[200]),
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(
                                      color: isSelected
                                          ? Theme.of(context)
                                              .colorScheme
                                              .primary
                                          : (isDarkMode
                                              ? Colors.grey[700]!
                                              : Colors.grey[300]!),
                                      width: isSelected ? 1.5 : 1.0,
                                    ),
                                    boxShadow: isSelected
                                        ? [
                                            BoxShadow(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary
                                                  .withValues(alpha: 0.3),
                                              blurRadius: 6,
                                              offset: const Offset(0, 3),
                                            )
                                          ]
                                        : null,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        _getWeekdayLabel(context, date.weekday),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: isSelected
                                              ? Colors.white
                                              : isAvailable
                                                  ? (isDarkMode
                                                      ? Colors.blue[200]
                                                      : Colors.blue[700])
                                                  : (isDarkMode
                                                      ? Colors.white30
                                                      : Colors.grey[500]),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        date.day.toString(),
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: isSelected
                                              ? Colors.white
                                              : isAvailable
                                                  ? (isDarkMode
                                                      ? Colors.white
                                                      : Colors.blueGrey[900])
                                                  : (isDarkMode
                                                      ? Colors.white24
                                                      : Colors.grey[600]),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Time Selection Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Icon(Icons.access_time,
                            size: 16, color: Colors.blue),
                        const SizedBox(width: 6),
                        Text(
                          AppLocalizations.of(context)?.choose_suitable_time ??
                              'Select a suitable time',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: isDarkMode
                                ? Colors.white
                                : Colors.blueGrey[700],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Slots Grid
                    _isLoading
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 24.0),
                              child: CircularProgressIndicator(),
                            ),
                          )
                        : _slots.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 24.0),
                                  child: Text(
                                    AppLocalizations.of(context)
                                            ?.no_slots_day ??
                                        'No slots available on this day',
                                    style: const TextStyle(
                                        color: Colors.red,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              )
                            : GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                  childAspectRatio: 2.2,
                                ),
                                itemCount: _slots.length,
                                itemBuilder: (context, index) {
                                  final slot = _slots[index];
                                  final timeLabel = slot['time_label'] ?? '';
                                  final isAvailable = slot['available'] == true;
                                  final isSelected =
                                      _selectedTimeSlot == timeLabel;

                                  return Opacity(
                                    opacity: isAvailable ? 1.0 : 0.35,
                                    child: IgnorePointer(
                                      ignoring: !isAvailable,
                                      child: InkWell(
                                        onTap: isAvailable
                                          ? () {
                                              setState(() {
                                                _selectedTimeSlot = timeLabel;
                                              });
                                            }
                                          : null,
                                      borderRadius: BorderRadius.circular(10),
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 150),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? Theme.of(context)
                                                  .colorScheme
                                                  .primary
                                              : isAvailable
                                                  ? (isDarkMode
                                                      ? Colors.grey[800]
                                                      : Colors.white)
                                                  : (isDarkMode
                                                      ? Colors.grey[900]
                                                      : Colors.grey[50]),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: isSelected
                                                ? Theme.of(context)
                                                    .colorScheme
                                                    .primary
                                                : isAvailable
                                                    ? (isDarkMode
                                                        ? Colors.grey[700]!
                                                        : Colors.grey[300]!)
                                                    : (isDarkMode
                                                        ? Colors.grey[850]!
                                                        : Colors.grey[100]!),
                                            width: isSelected ? 1.5 : 1.0,
                                          ),
                                          boxShadow: isSelected
                                              ? [
                                                  BoxShadow(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .primary
                                                        .withValues(alpha: 0.2),
                                                    blurRadius: 4,
                                                    offset: const Offset(0, 2),
                                                  )
                                                ]
                                              : null,
                                        ),
                                        child: Center(
                                          child: Text(
                                            timeLabel,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: isSelected
                                                  ? Colors.white
                                                  : isAvailable
                                                      ? (isDarkMode
                                                          ? Colors.white
                                                          : Colors
                                                              .blueGrey[800])
                                                      : (isDarkMode
                                                          ? Colors.white24
                                                          : Colors.grey[500]),
                                              decoration: isAvailable
                                                  ? null
                                                  : TextDecoration.lineThrough,
                                            ),
                                          ),
                                        ),
                                      ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Pinned Actions
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child:
                        Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _selectedTimeSlot != null
                        ? () {
                            final selectedSlotObj = _slots.firstWhere(
                                (s) => s['time_label'] == _selectedTimeSlot);
                            Navigator.pop(context, selectedSlotObj);
                          }
                        : null,
                    child: Text(AppLocalizations.of(context)?.confirm_edit ??
                        'Confirm Edit'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _getWeekdayLabel(BuildContext context, int weekday) {
    final l10n = AppLocalizations.of(context);
    switch (weekday) {
      case DateTime.monday:
        return l10n?.mon ?? 'Mon';
      case DateTime.tuesday:
        return l10n?.tue ?? 'Tue';
      case DateTime.wednesday:
        return l10n?.wed ?? 'Wed';
      case DateTime.thursday:
        return l10n?.thu ?? 'Thu';
      case DateTime.friday:
        return l10n?.fri ?? 'Fri';
      case DateTime.saturday:
        return l10n?.sat ?? 'Sat';
      case DateTime.sunday:
        return l10n?.sun ?? 'Sun';
      default:
        return '';
    }
  }
}
