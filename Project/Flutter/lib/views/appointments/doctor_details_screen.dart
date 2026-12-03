import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/appointment_provider.dart';
import '../../models/doctor.dart';
import '../../widgets/doctor_info_card.dart';
import '../../widgets/appointment_booking_card.dart';
import '../../core/services/api_service.dart';
import '../../l10n/app_localizations.dart';
import '../../core/utils/helpers.dart';

class DoctorDetailsScreen extends StatefulWidget {
  const DoctorDetailsScreen({super.key});

  @override
  State<DoctorDetailsScreen> createState() => _DoctorDetailsScreenState();
}

class _DoctorDetailsScreenState extends State<DoctorDetailsScreen> {
  Doctor? _doctor;
  DateTime? _selectedDate;
  String? _selectedTimeSlot;
  String _appointmentType = 'disclosure';
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _symptomsController = TextEditingController();
  bool _isBooking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDoctor();
    });
  }

  @override
  void dispose() {
    _notesController.dispose();
    _symptomsController.dispose();
    super.dispose();
  }

  Future<void> _loadDoctor() async {
    final doctorId = ModalRoute.of(context)?.settings.arguments as String?;
    if (doctorId != null) {
      final appointmentProvider =
          Provider.of<AppointmentProvider>(context, listen: false);
      
      // 1. Try local cache first to show basic info immediately
      final cachedDoctor = appointmentProvider.getDoctorById(doctorId);
      if (cachedDoctor != null) {
        setState(() {
          _doctor = cachedDoctor;
        });
      }

      // 2. Fetch full rich profile details from Backend API asynchronously
      try {
        final apiService = ApiService();
        final fullDoctor = await apiService.getDoctorById(doctorId);
        if (mounted) {
          setState(() {
            _doctor = fullDoctor;
          });
        }
      } catch (e) {
        print('Error loading doctor details from API: $e');
        if (_doctor == null && mounted) {
          final l10n = AppLocalizations.of(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${l10n?.failed_to_load_details ?? 'Failed to load doctor details'}: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_doctor == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(l10n?.doctor_details_title ?? 'Doctor Details'),
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _buildAppBar(),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                DoctorInfoCard(doctor: _doctor!),
                const SizedBox(height: 16),
                AppointmentBookingCard(
                  doctor: _doctor!,
                  selectedDate: _selectedDate,
                  selectedTimeSlot: _selectedTimeSlot,
                  selectedAppointmentType: _appointmentType,
                  notesController: _notesController,
                  symptomsController: _symptomsController,
                  isBooking: _isBooking,
                  onAppointmentTypeSelected: (type) {
                    setState(() {
                      _appointmentType = type;
                    });
                  },
                  onDateSelected: (date) {
                    setState(() {
                      _selectedDate = date;
                      _selectedTimeSlot = null; // Reset time slot when date changes
                    });
                  },
                  onTimeSlotSelected: (timeSlot) {
                    setState(() {
                      _selectedTimeSlot = timeSlot;
                    });
                  },
                  onBookAppointment: _bookAppointment,
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 260,
      pinned: true,
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            shape: BoxShape.circle,
          ),
          child: const BackButton(color: Colors.white),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF005EB8), Color(0x00005EB8)],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Hero(
                    tag: 'doctor-${_doctor!.id}',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(40),
                      child: Container(
                        width: 80,
                        height: 80,
                        color: Theme.of(context).colorScheme.primaryContainer,
                        child: _doctor!.imageUrl.isNotEmpty
                            ? (_doctor!.imageUrl.startsWith('data:image') || _doctor!.imageUrl.startsWith('data:application'))
                                ? Image.memory(
                                    base64Decode(_doctor!.imageUrl.split(',').last),
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return const Icon(
                                        Icons.person,
                                        size: 40,
                                        color: Colors.white,
                                      );
                                    },
                                  )
                                : Image.network(
                                    Helpers.resolveImageUrl(_doctor!.imageUrl),
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return const Icon(
                                        Icons.person,
                                        size: 40,
                                        color: Colors.white,
                                      );
                                    },
                                  )
                            : const Icon(
                                Icons.person,
                                size: 40,
                                color: Colors.white,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    Helpers.getFormattedDoctorName(context, _doctor!.name),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    Helpers.getLocalizedSpecialty(context, _doctor!.specialty),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _bookAppointment() async {
    final l10n = AppLocalizations.of(context);
    if (_selectedDate == null || _selectedTimeSlot == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n?.please_select_date_time ?? 'Please select date and time'),
        ),
      );
      return;
    }

    setState(() {
      _isBooking = true;
    });

    final appointmentProvider =
        Provider.of<AppointmentProvider>(context, listen: false);

    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final success = await appointmentProvider.bookAppointment(
      doctorId: _doctor!.id ?? '',
      appointmentDate: _selectedDate!,
      timeSlot: _selectedTimeSlot!,
      appointmentType: _appointmentType,
      notes: _notesController.text.trim(),
      symptoms: _symptomsController.text.trim(),
    );

    if (!context.mounted) return;

    setState(() {
      _isBooking = false;
    });

    if (success) {
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text(l10n?.appointment_booked_success ?? 'Appointment booked successfully!'),
        ),
      );
      navigator.pop();
    } else {
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content:
              Text('${l10n?.failed_to_book_appointment ?? 'Failed to book appointment'}: ${appointmentProvider.error}'),
        ),
      );
    }
  }
}
