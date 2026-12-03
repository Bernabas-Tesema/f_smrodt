import 'package:flutter/material.dart';

import '../app_state.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'main_shell.dart';

/// Detailed dashboard – the "Hello, Tewdros 👋" mockup, on live data.
class VehicleOverviewScreen extends StatelessWidget {
  const VehicleOverviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) {
              final v = s.vehicle;
              final risk = s.risk;
              final crashOpen = s.openIncidents.any((e) => e.eventType == 'crash_detected');
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                children: [
                  Row(children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                    ),
                    const Expanded(
                      child: Center(
                        child: Text.rich(
                            TextSpan(children: [
                              TextSpan(
                                  text: 'SMROD ',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w900, fontStyle: FontStyle.italic)),
                              TextSpan(
                                  text: 'VSCU-100',
                                  style: TextStyle(
                                      color: AppColors.greenBright,
                                      fontWeight: FontWeight.w800,
                                      fontStyle: FontStyle.italic)),
                            ]),
                            style: TextStyle(fontSize: 18)),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pushNamed(context, Routes.alerts),
                      icon: Badge(
                        label: Text('${s.unreadAlerts}'),
                        isLabelVisible: s.unreadAlerts > 0,
                        backgroundColor: AppColors.red,
                        child: const Icon(Icons.notifications_none_rounded, size: 28),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  GlassCard(
                    padding: const EdgeInsets.all(14),
                    onTap: () => Navigator.pushNamed(context, Routes.editProfile),
                    child: Row(children: [
                      const CircleAvatar(
                        radius: 24,
                        backgroundColor: AppColors.teal,
                        child: Icon(Icons.person_rounded, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Hello, ${s.userName} 👋',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          Text(s.secure ? 'Your vehicle is secure' : 'Your vehicle needs attention',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                        ]),
                      ),
                      ProtectedBadge(
                          label: (v?.online ?? false) ? 'Online' : 'Offline',
                          dot: true,
                          warning: !(v?.online ?? false)),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  GlassCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Expanded(
                        flex: 5,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset('assets/images/car_hero.png',
                              height: 100, fit: BoxFit.cover),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(v?.isImmobilized == true ? Icons.lock_rounded : Icons.verified_user_rounded,
                          color: v?.isImmobilized == true ? AppColors.amber : AppColors.greenBright,
                          size: 40),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 4,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(v?.displayName ?? '-',
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          Text(v?.batteryPercent == null ? '--' : '${v!.batteryPercent}%',
                              style: const TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.greenBright)),
                          Text(
                              v?.batteryVoltage == null
                                  ? 'Battery'
                                  : 'Battery · ${v!.batteryVoltage!.toStringAsFixed(1)} V',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(
                              v?.fuelLevel == null ? '' : 'Fuel ${v!.fuelLevel!.round()}%',
                              style: const TextStyle(fontSize: 12)),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  GlassCard(
                    onTap: () {
                      Navigator.pop(context);
                      MainShell.switchTab(context, 2);
                    },
                    child: Row(children: [
                      IconCircle(
                          icon: Icons.verified_user_rounded,
                          size: 48,
                          color: s.secure ? AppColors.greenBright : AppColors.amber),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Security Status',
                              style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                          Text(s.secure ? 'PROTECTED' : 'ATTENTION',
                              style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: s.secure ? AppColors.greenBright : AppColors.amber)),
                          Text(
                              s.openIncidents.isEmpty
                                  ? 'Online, and no active threat.'
                                  : '${s.openIncidents.length} open incident(s).',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  GlassCard(
                    onTap: () => Navigator.pushNamed(context, Routes.aiInsights),
                    gradient: LinearGradient(colors: [
                      const Color(0xFF6C4BD8).withValues(alpha: 0.22),
                      Colors.white.withValues(alpha: 0.03),
                    ]),
                    child: Column(children: [
                      Row(children: [
                        const Icon(Icons.auto_awesome_rounded, color: Color(0xFF9B7BFF), size: 20),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text('AI Intelligence Engine',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.teal.withValues(alpha: 0.6)),
                          ),
                          child: Text(s.aiModel != null ? '● Online' : '● On-device',
                              style: const TextStyle(fontSize: 12, color: AppColors.teal)),
                        ),
                      ]),
                      const SizedBox(height: 14),
                      Row(children: [
                        _Metric('Risk Score', '${risk.score}/100',
                            risk.score >= 60 ? AppColors.red : Colors.white),
                        _Metric('Threat Guard', s.secure ? 'ARMED' : 'ALERT',
                            s.secure ? AppColors.greenBright : AppColors.amber),
                        _Metric('Crash Triage', crashOpen ? 'CHECK' : 'NORMAL',
                            crashOpen ? AppColors.red : AppColors.greenBright),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  SectionTitle('Quick actions',
                      action: 'View all',
                      onAction: () => Navigator.pushNamed(context, Routes.remote)),
                  Row(children: [
                    _QuickAction(
                      icon: v?.isImmobilized == true ? Icons.lock_rounded : Icons.lock_open_rounded,
                      label: v?.isImmobilized == true ? 'Mobilize' : 'Immobilize',
                      active: v?.isImmobilized == true,
                      onTap: () => _toggleImmobilizer(context),
                    ),
                    _QuickAction(
                      icon: Icons.location_on_rounded,
                      label: 'Live map',
                      onTap: () {
                        Navigator.pop(context);
                        MainShell.switchTab(context, 1);
                      },
                    ),
                    _QuickAction(
                      icon: Icons.campaign_rounded,
                      label: 'Alarm',
                      onTap: () => _command(context, 'trigger_alarm', 'Horn & lights triggered'),
                    ),
                    _QuickAction(
                      icon: Icons.radar_rounded,
                      label: 'Geofence',
                      onTap: () => Navigator.pushNamed(context, Routes.geofences),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  const _SosCard(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static Future<void> _command(BuildContext context, String type, String done) async {
    try {
      await AppState.instance.sendCommand(type);
      if (context.mounted) showSnack(context, '$done – sent to VSCU-100');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  static Future<void> _toggleImmobilizer(BuildContext context) async {
    final immobilized = AppState.instance.vehicle?.isImmobilized == true;
    final ok = await confirmAction(
      context,
      title: immobilized ? 'Release immobilizer?' : 'Immobilize engine?',
      message: immobilized
          ? 'The engine will be allowed to start again.'
          : 'The fuel relay will be cut. The vehicle must be stopped (below 5 km/h).',
      confirm: immobilized ? 'Release' : 'Immobilize',
      danger: !immobilized,
    );
    if (ok && context.mounted) {
      await _command(context, immobilized ? 'mobilize' : 'immobilize',
          immobilized ? 'Immobilizer released' : 'Engine immobilized');
    }
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(color: color, fontSize: 17, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction(
      {required this.icon, required this.label, required this.onTap, this.active = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            IconCircle(
                icon: icon, size: 54, color: active ? AppColors.amber : AppColors.greenBright),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 12)),
          ]),
        ),
      ),
    );
  }
}

class _SosCard extends StatelessWidget {
  const _SosCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(colors: [
          AppColors.red.withValues(alpha: 0.55),
          AppColors.red.withValues(alpha: 0.15),
        ]),
        border: Border.all(color: AppColors.red.withValues(alpha: 0.6)),
      ),
      child: Row(children: [
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Need Help?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            SizedBox(height: 2),
            Text('Alert the SMROD response team with your location',
                style: TextStyle(fontSize: 13)),
          ]),
        ),
        GestureDetector(
          onTap: () async {
            final ok = await confirmAction(
              context,
              title: 'Send SOS?',
              message: 'An emergency incident with your vehicle location will be sent to '
                  'the SMROD operations team.',
              confirm: 'Send SOS',
              danger: true,
            );
            if (!ok || !context.mounted) return;
            try {
              await AppState.instance.sendSos();
              if (context.mounted) {
                showSnack(context, 'SOS sent – the response team has been alerted',
                    icon: Icons.sos_rounded, color: AppColors.red);
              }
            } catch (e) {
              if (context.mounted) showError(context, e);
            }
          },
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.red,
              boxShadow: [BoxShadow(color: AppColors.red.withValues(alpha: 0.7), blurRadius: 18)],
            ),
            child: const Center(
              child: Text('SOS', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
          ),
        ),
      ]),
    );
  }
}
