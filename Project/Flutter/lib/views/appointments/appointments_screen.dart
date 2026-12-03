import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../core/utils/helpers.dart';
import '../../routes.dart';
import '../../widgets/doctor_card.dart';
import '../../widgets/doctor_card_shimmer.dart';
import '../../widgets/appointment_card.dart';
import '../../widgets/search_bar_widget.dart';
import '../../providers/appointment_provider.dart';
import '../../widgets/premium_app_bar.dart';

class AppointmentsScreen extends StatefulWidget {
  final bool isActive;
  const AppointmentsScreen({super.key, this.isActive = true});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _doctorsScrollController = ScrollController();
  final ScrollController _appointmentsScrollController = ScrollController();
  Timer? _refreshTimer;

  // Network state
  bool _isOffline = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _checkConnectivity();

    _doctorsScrollController.addListener(() {
      if (_doctorsScrollController.position.pixels >=
          _doctorsScrollController.position.maxScrollExtent - 200) {
        context.read<AppointmentProvider>().loadMoreDoctors();
      }
    });

    _appointmentsScrollController.addListener(() {
      if (_appointmentsScrollController.position.pixels >=
          _appointmentsScrollController.position.maxScrollExtent - 200) {
        context.read<AppointmentProvider>().loadMoreAppointments();
      }
    });

    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && !_isOffline && widget.isActive) {
        final isTopRoute = ModalRoute.of(context)?.isCurrent ?? false;
        if (isTopRoute) {
          context.read<AppointmentProvider>().refreshAppointments(force: true);
        }
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _tabController.dispose();
    _searchController.dispose();
    _doctorsScrollController.dispose();
    _appointmentsScrollController.dispose();
    super.dispose();
  }

  /// Check internet connectivity
  Future<void> _checkConnectivity() async {
    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      setState(() {
        _isOffline = connectivityResult == ConnectivityResult.none;
      });
    } catch (e) {
      debugPrint('[Appointments] Failed to check connectivity: $e');
      setState(() {
        _isOffline = false;
      });
    }
  }

  /// Retry loading after connection restored
  Future<void> _retryLoading() async {
    await _checkConnectivity();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PremiumAppBar(
        title: Text(l10n?.appointments ?? 'Appointments'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Theme.of(context).brightness == Brightness.dark
              ? Colors.white
              : Colors.black87,
          unselectedLabelColor: Theme.of(context).brightness == Brightness.dark
              ? Colors.white70
              : Colors.black54,
          indicatorColor: Theme.of(context).brightness == Brightness.dark
              ? Colors.white
              : Colors.black87,
          tabs: [
            Tab(text: l10n?.find_doctors ?? 'Find Doctors'),
            Tab(text: l10n?.my_appointments ?? 'My Appointments'),
          ],
        ),
      ),
      body: Consumer<AppointmentProvider>(
        builder: (context, provider, _) {
          if (provider.error != null &&
              provider.doctors.isEmpty &&
              provider.appointments.isEmpty) {
            return _buildErrorState(provider);
          }

          if (provider.isLoading &&
              provider.doctors.isEmpty &&
              provider.appointments.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (_isOffline) {
            return _buildOfflineState();
          }

          return TabBarView(
            controller: _tabController,
            children: [
              _buildFindDoctorsTab(provider),
              _buildMyAppointmentsTab(provider),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFindDoctorsTab(AppointmentProvider provider) {
    return RefreshIndicator(
      onRefresh: () => provider.refreshData(force: true),
      child: CustomScrollView(
        controller: _doctorsScrollController,
        slivers: [
          SliverToBoxAdapter(
            child: _buildSearchSection(provider),
          ),
          _buildDoctorsSliverList(provider),
        ],
      ),
    );
  }

  Widget _buildMyAppointmentsTab(AppointmentProvider provider) {
    return RefreshIndicator(
      onRefresh: () => provider.refreshAppointments(force: true),
      child: _buildAppointmentsList(provider),
    );
  }

  Widget _buildSearchSection(AppointmentProvider provider) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 104 + 16,
        left: 16,
        right: 16,
        bottom: 16,
      ),
      child: Column(
        children: [
          SearchBarWidget(
            controller: _searchController,
            hintText: l10n?.search_placeholder ??
                'Search doctors by name or specialty...',
            onChanged: (value) {
              provider.searchDoctors(value);
            },
          ),
          const SizedBox(height: 12),
          _buildSpecialtyFilter(provider),
        ],
      ),
    );
  }

  Widget _buildSpecialtyFilter(AppointmentProvider provider) {
    final l10n = AppLocalizations.of(context);
    final specializations = provider.specializations;

    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: specializations.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(l10n?.all ?? 'All'),
                selected: provider.selectedSpecializationId == null,
                onSelected: (_) => provider.filterBySpecializationId(null),
              ),
            );
          }

          final spec = specializations[index - 1];
          final isSelected =
              provider.selectedSpecializationId == spec['id'].toString();

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(
                  Helpers.getLocalizedSpecialty(context, spec['name'] ?? '')),
              selected: isSelected,
              onSelected: (selected) {
                provider.filterBySpecializationId(
                    selected ? spec['id'].toString() : null);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildDoctorsSliverList(AppointmentProvider provider) {
    final doctors = provider.doctors;
    final l10n = AppLocalizations.of(context);

    // Loading state - Show shimmer
    if (doctors.isEmpty && provider.isLoading) {
      return const SliverToBoxAdapter(child: DoctorListShimmer(count: 5));
    }

    // Empty state - Show Lottie animation
    if (doctors.isEmpty && !provider.isLoading) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Lottie.asset(
                  'assets/animations/empty_doctors.json',
                  width: 200,
                  height: 200,
                  repeat: true,
                ),
                const SizedBox(height: 24),
                Text(
                  l10n?.no_doctors_found ?? 'No doctors found',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w500,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n?.adjust_search_criteria ??
                      'Try adjusting your search criteria',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.grey[500],
                      ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 100),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            if (index == doctors.length) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 32.0),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final doctor = doctors[index];
            return DoctorCard(
              doctor: doctor,
              onTap: () {
                AppRoutes.navigateToDoctorDetails(context, doctor.id!);
              },
            );
          },
          childCount: doctors.length + (provider.hasMoreDoctors ? 1 : 0),
        ),
      ),
    );
  }

  Widget _buildAppointmentsList(AppointmentProvider provider) {
    final appointments = provider.appointments;
    final l10n = AppLocalizations.of(context);

    // Empty state - Show Lottie animation
    if (appointments.isEmpty && !provider.isLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Lottie.asset(
                'assets/animations/no_calendar.json',
                width: 200,
                height: 200,
                repeat: true,
              ),
              const SizedBox(height: 24),
              Text(
                l10n?.no_appointments_yet ?? 'No appointments',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                l10n?.no_upcoming_appointments ??
                    'You have no appointments yet',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.grey[500],
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _appointmentsScrollController,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 104 + 16,
        left: 16,
        right: 16,
        bottom: 100,
      ),
      itemCount: appointments.length + (provider.hasMoreAppointments ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == appointments.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 32.0),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final appointment = appointments[index];
        return AppointmentCard(
          appointment: appointment,
          onTap: () {
            // Navigate to appointment details
          },
        );
      },
    );
  }

  Widget _buildErrorState(AppointmentProvider provider) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Lottie.asset(
              'assets/animations/no_internet.json', // Reuse no_internet or use an error one
              width: 200,
              height: 200,
              repeat: true,
            ),
            const SizedBox(height: 24),
            Text(
              l10n?.error_loading_data ??
                  'An error occurred while loading data',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              provider.error ??
                  (l10n?.failed_connect_server ??
                      'Failed to connect to server'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey[500],
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => provider.refreshData(force: true),
              icon: const Icon(Icons.refresh),
              label: Text(l10n?.retry_btn ?? 'Retry'),
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                backgroundColor: const Color(0xFF00BCD4),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOfflineState() {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Lottie.asset(
              'assets/animations/no_internet.json',
              width: 200,
              height: 200,
              repeat: true,
            ),
            const SizedBox(height: 24),
            Text(
              l10n?.no_internet ?? 'No internet connection',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              l10n?.check_internet ?? 'Please check your internet connection',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey[500],
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _retryLoading,
              icon: const Icon(Icons.refresh),
              label: Text(l10n?.retry_btn ?? 'Retry'),
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                backgroundColor: const Color(0xFF00BCD4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
