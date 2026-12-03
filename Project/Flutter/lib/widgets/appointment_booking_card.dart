import 'package:flutter/material.dart';
import '../models/doctor.dart';
import '../core/services/api_service.dart';
import '../l10n/app_localizations.dart';

class AppointmentBookingCard extends StatefulWidget {
  final Doctor doctor;
  final DateTime? selectedDate;
  final String? selectedTimeSlot;
  final TextEditingController notesController;
  final TextEditingController symptomsController;
  final Function(DateTime) onDateSelected;
  final Function(String) onTimeSlotSelected;
  final String selectedAppointmentType;
  final Function(String) onAppointmentTypeSelected;
  final VoidCallback onBookAppointment;
  final bool isBooking;

  const AppointmentBookingCard({
    super.key,
    required this.doctor,
    required this.selectedDate,
    required this.selectedTimeSlot,
    required this.notesController,
    required this.symptomsController,
    required this.onDateSelected,
    required this.onTimeSlotSelected,
    required this.selectedAppointmentType,
    required this.onAppointmentTypeSelected,
    required this.onBookAppointment,
    this.isBooking = false,
  });

  @override
  State<AppointmentBookingCard> createState() => _AppointmentBookingCardState();
}

class _AppointmentBookingCardState extends State<AppointmentBookingCard> {
  List<Map<String, dynamic>> _rawSlots = [];
  List<DateTime> _upcomingDays = [];
  bool _isLoadingSlots = false;

  @override
  void initState() {
    super.initState();
    _generateUpcomingDays();
    _loadAvailableTimeSlots();
  }

  void _generateUpcomingDays() {
    _upcomingDays =
        List.generate(14, (index) => DateTime.now().add(Duration(days: index)));
  }

  @override
  void didUpdateWidget(covariant AppointmentBookingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedDate != oldWidget.selectedDate) {
      _loadAvailableTimeSlots();
    }
  }

  Future<void> _loadAvailableTimeSlots() async {
    if (widget.selectedDate == null) {
      setState(() {
        _rawSlots = [];
      });
      return;
    }

    setState(() {
      _isLoadingSlots = true;
    });

    try {
      final apiService = ApiService();
      final slots = await apiService.getAvailableSlots(
        doctorId: widget.doctor.id!,
        date: widget.selectedDate!,
      );

      if (mounted) {
        setState(() {
          _rawSlots = slots;
          _isLoadingSlots = false;
        });
      }
    } catch (e) {
      print('[AppointmentBookingCard] Error loading available slots: $e');
      if (mounted) {
        setState(() {
          _rawSlots = [];
          _isLoadingSlots = false;
        });
      }
    }
  }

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
                  Icons.calendar_today,
                  color: Theme.of(context).colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  l10n?.book_appointment_title ?? 'Book Appointment',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildDateSelector(),
            const SizedBox(height: 24),
            if (widget.selectedDate != null) ...[
              _buildTimeSlotSelector(),
              const SizedBox(height: 24),
            ],
            _buildAppointmentTypeSelector(),
            const SizedBox(height: 24),
            _buildNotesSection(),
            const SizedBox(height: 24),
            _buildBookButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildDateSelector() {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n?.select_date ?? 'Select Date',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 80,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _upcomingDays.length,
            itemBuilder: (context, index) {
              final date = _upcomingDays[index];
              final jsDay = date.weekday == 7 ? 0 : date.weekday;
              final isAvailable = widget.doctor.availableDays != null &&
                  widget.doctor.availableDays!.isNotEmpty &&
                  widget.doctor.availableDays!.any((d) => d['day'] == jsDay);

              final isSelected = widget.selectedDate != null &&
                  widget.selectedDate!.year == date.year &&
                  widget.selectedDate!.month == date.month &&
                  widget.selectedDate!.day == date.day;

              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: GestureDetector(
                  onTap: isAvailable
                      ? () {
                          widget.onDateSelected(date);
                        }
                      : null,
                  child: Opacity(
                    opacity: isAvailable ? 1.0 : 0.4,
                    child: Container(
                      width: 60,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Theme.of(context).colorScheme.primary
                            : isAvailable
                                ? Colors.grey[50]
                                : Colors.grey[200],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey[300]!,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _getWeekdayLabel(context, date.weekday),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: isSelected
                                  ? Colors.white
                                  : isAvailable
                                      ? Colors.black54
                                      : Colors.grey[500],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            date.day.toString(),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: isSelected
                                  ? Colors.white
                                  : isAvailable
                                      ? Colors.black87
                                      : Colors.grey[600],
                            ),
                          ),
                          Text(
                            _getMonthLabel(context, date.month),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: isSelected
                                  ? Colors.white70
                                  : isAvailable
                                      ? Colors.black54
                                      : Colors.grey[500],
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
      ],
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

  String _getMonthLabel(BuildContext context, int month) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    
    if (isArabic) {
      const arMonths = [
        '', 'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 
        'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
      ];
      if (month >= 1 && month <= 12) return arMonths[month];
      return '';
    }

    const enMonths = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    if (month >= 1 && month <= 12) return enMonths[month];
    return '';
  }

  Widget _buildTimeSlotSelector() {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n?.select_time ?? 'Select Time',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
        ),
        const SizedBox(height: 8),
        if (_isLoadingSlots)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else if (_rawSlots.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Text(
              l10n?.no_slots_available ?? 'No slots defined for this date.',
              style: TextStyle(
                  color: Colors.red[700], fontWeight: FontWeight.w500),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _rawSlots.map((slot) {
              final timeSlot = slot['time_label'] ?? '';
              final bool isAvailable = slot['available'] == true || slot['available'] == 1 || slot['available'] == 'true';
              final isSelected = widget.selectedTimeSlot == timeSlot;

              return IgnorePointer(
                ignoring: !isAvailable,
                child: GestureDetector(
                  onTap: isAvailable
                      ? () {
                          widget.onTimeSlotSelected(timeSlot);
                        }
                      : null,
                  child: Opacity(
                    opacity: isAvailable ? 1.0 : 0.3,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : isAvailable
                              ? Colors.grey[100]
                              : Colors.grey[50],
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? Theme.of(context).colorScheme.primary
                            : isAvailable ? Colors.grey[300]! : Colors.grey[200]!,
                      ),
                    ),
                    child: Text(
                      timeSlot,
                      style: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : isAvailable
                                ? Colors.grey[800]
                                : Colors.grey[500],
                        fontWeight: FontWeight.w500,
                        decoration:
                            isAvailable ? null : TextDecoration.lineThrough,
                      ),
                    ),
                  ),
                ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildAppointmentTypeSelector() {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n?.appointment_type ?? 'Appointment Type',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildTypeOption(
                type: 'disclosure',
                title: l10n?.type_disclosure ?? 'Disclosure',
                icon: Icons.medical_services_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTypeOption(
                type: 'consultation',
                title: l10n?.type_consultation ?? 'Consultation',
                icon: Icons.chat_bubble_outline,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTypeOption({
    required String type,
    required String title,
    required IconData icon,
  }) {
    final isSelected = widget.selectedAppointmentType == type;
    return GestureDetector(
      onTap: () => widget.onAppointmentTypeSelected(type),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey[300]!,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey[600],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey[800],
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotesSection() {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n?.additional_info ?? 'Additional Information',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: widget.symptomsController,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: l10n?.symptoms_label ?? 'Symptoms (Optional)',
            hintText: l10n?.symptoms_hint ?? 'Describe your symptoms...',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            prefixIcon: const Icon(Icons.health_and_safety),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: widget.notesController,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: l10n?.notes_label ?? 'Notes (Optional)',
            hintText: l10n?.notes_hint ?? 'Any additional notes...',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            prefixIcon: const Icon(Icons.note),
          ),
        ),
      ],
    );
  }

  Widget _buildBookButton() {
    final l10n = AppLocalizations.of(context);
    final canBook = widget.selectedDate != null &&
        widget.selectedTimeSlot != null &&
        !widget.isBooking;

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: canBook ? widget.onBookAppointment : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: widget.isBooking
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Text(
                canBook
                    ? '${l10n?.book_appointment_title ?? 'Book Appointment'} - ${widget.doctor.formattedFee}'
                    : (l10n?.select_date_time_prompt ?? 'Select Date and Time'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }
}
