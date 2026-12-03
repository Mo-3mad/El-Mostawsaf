import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/health_provider.dart';
import '../../providers/appointment_provider.dart';
import '../../widgets/live_health_widget.dart';
import '../../widgets/appointment_card.dart';
import '../../widgets/premium_app_bar.dart';
import '../../l10n/app_localizations.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late HealthProvider _healthProvider;

  @override
  void initState() {
    super.initState();
    _healthProvider = context.read<HealthProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: PremiumAppBar(
        title: Consumer<AuthProvider>(
          builder: (context, auth, _) => Text(
            '${AppLocalizations.of(context)?.welcome_back ?? 'Welcome back,'} ${auth.userDisplayName}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(48.0),
          child: SizedBox(height: 48.0),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 72 + 16,
              left: 16,
              right: 16,
              bottom: 16,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildLiveMonitorSection(),
                const SizedBox(height: 24),
                _buildAppointmentsSection(),
                const SizedBox(height: 100),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveMonitorSection() {
    return Consumer<HealthProvider>(
      builder: (context, healthProvider, child) {
        return LiveHealthWidget(
          healthData: healthProvider.currentHealthData,
          isConnected: healthProvider.isDeviceConnected,
          onConnect: () {
            Navigator.pushNamed(context, '/settings', arguments: 'show_ble');
          },
          onDisconnect: () {
            healthProvider.disconnectDevice();
          },
        );
      },
    );
  }

  Widget _buildAppointmentsSection() {
    return Consumer<AppointmentProvider>(
      builder: (context, provider, child) {
        final upcoming = provider.upcomingAppointments;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppLocalizations.of(context)?.upcoming_appointments ??
                      'Upcoming Appointments',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pushNamed(context, '/appointments');
                  },
                  child: Text(
                      AppLocalizations.of(context)?.view_all ?? 'View All'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (upcoming.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white.withValues(alpha: 0.1)
                          : Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    Icon(Icons.event_available,
                        size: 48, color: Colors.grey.shade400),
                    const SizedBox(height: 8),
                    Text(
                      AppLocalizations.of(context)?.no_upcoming_appointments ??
                          'No upcoming appointments',
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              )
            else
              Column(
                children: upcoming
                    .take(2)
                    .map((appointment) => AppointmentCard(
                          appointment: appointment,
                          onTap: () {
                            // Navigate to appointment details
                          },
                        ))
                    .toList(),
              ),
          ],
        );
      },
    );
  }
}
