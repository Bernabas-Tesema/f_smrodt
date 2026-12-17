import 'package:flutter/material.dart';

import '../app_state.dart';
import '../config/env.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Profile tab – profile card plus device, security tools, and backend status
/// (settings formerly under the Settings tab).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    return AppBackground(
      child: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) {
            final v = s.vehicle;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
              children: [
                const ScreenHeader(title: 'Profile', showBack: false),
                ProfileSummaryCard(onTap: () => Navigator.pushNamed(context, Routes.editProfile)),
                const SizedBox(height: 18),
                _group('Device', [
                  _nav(Icons.memory_rounded, 'VSCU-100 Device', v?.deviceId ?? 'Not paired',
                      () => _deviceSheet(context)),
                  _nav(Icons.add_link_rounded, 'Pair Another Device', null,
                      () => Navigator.pushNamed(context, Routes.connectDevice)),
                  _nav(Icons.history_rounded, 'Command History', '${s.commands.length} commands',
                      () => Navigator.pushNamed(context, Routes.commands)),
                ]),
                _group('Security', [
                  _nav(Icons.radar_rounded, 'Geofences',
                      '${s.geofences.where((g) => g.active).length} active',
                      () => Navigator.pushNamed(context, Routes.geofences)),
                  _nav(Icons.notifications_active_rounded, 'Alerts', '${s.unreadAlerts} unread',
                      () => Navigator.pushNamed(context, Routes.alerts)),
                  _nav(Icons.psychology_rounded, 'AI Insights', 'Risk ${s.risk.score}/100',
                      () => Navigator.pushNamed(context, Routes.aiInsights)),
                ]),
                _group('Support', [
                  _nav(Icons.support_agent_rounded, 'Help & Support', 'support@smrod.ai',
                      () => _supportSheet(context)),
                  _nav(Icons.cloud_done_rounded, 'Backend Status',
                      s.demo ? 'Demo mode (offline)' : (s.backendReady ? 'Connected' : 'Unavailable'),
                      () => _backendSheet(context)),
                  _nav(Icons.info_outline_rounded, 'About VSCU100', 'VSCU-100 · v1.0.0',
                      () => Navigator.pushNamed(context, Routes.brand)),
                ]),
                const SizedBox(height: 8),
                PrimaryButton(
                  label: s.demo ? 'Exit Demo' : 'Logout',
                  showArrow: false,
                  color: AppColors.red,
                  onPressed: () async {
                    await s.signOut();
                    if (context.mounted) {
                      Navigator.of(context).pushNamedAndRemoveUntil(Routes.login, (_) => false);
                    }
                  },
                ),
                const SizedBox(height: 24),
                const Center(
                  child: Column(children: [
                    Text('VSCU100',
                        style: TextStyle(fontWeight: FontWeight.w800, fontStyle: FontStyle.italic)),
                    Text('Innovating for a Safer Tomorrow',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  ]),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _group(String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(title.toUpperCase(),
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 12, letterSpacing: 1.2)),
          ),
          GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: children)),
        ]),
      );

  Widget _nav(IconData i, String t, String? sub, VoidCallback onTap) => ListTile(
        onTap: onTap,
        leading: IconCircle(icon: i, size: 38),
        title: Text(t),
        subtitle: sub == null
            ? null
            : Text(sub, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
      );

  void _sheet(BuildContext context, List<Widget> children) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 110, child: Text(k, style: const TextStyle(color: AppColors.textSecondary))),
          Expanded(child: SelectableText(v, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );

  void _deviceSheet(BuildContext context) {
    final v = AppState.instance.vehicle;
    _sheet(context, [
      const Center(child: IconCircle(icon: Icons.memory_rounded, size: 70)),
      const SizedBox(height: 12),
      const Text('VSCU100',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      _kv('Device ID', v?.deviceId ?? '-'),
      _kv('Vehicle', v == null ? '-' : '${v.displayName} · ${v.plateNumber}'),
      _kv('Record ID', v?.id ?? '-'),
      _kv('Status', v?.online == true ? 'Online' : 'Offline'),
      _kv('Last update', timeAgo(v?.updatedAt)),
    ]);
  }

  void _supportSheet(BuildContext context) {
    _sheet(context, [
      const Text('Help & Support', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      _kv('Email', 'support@smrod.ai'),
      _kv('Phone', '+251 911 000 112'),
      _kv('Hours', 'Mon–Sat · 8:00–20:00 EAT'),
      const SizedBox(height: 8),
      const Text('For emergencies use the SOS button on Home (below Disarm / Immobilize) – '
          'it alerts the SMROD operations team immediately.',
          style: TextStyle(color: AppColors.textSecondary, height: 1.4)),
    ]);
  }

  void _backendSheet(BuildContext context) {
    final s = AppState.instance;
    _sheet(context, [
      const Text('Backend', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      _kv('Mode', s.demo ? 'Demo (sample data)' : 'Live'),
      _kv('API', Env.apiBaseUrl),
      _kv('Updates', 'Every ${Env.pollSeconds} s'),
      _kv('AI model', s.aiModel?.isNotEmpty == true ? s.aiModel! : 'Not reachable'),
      _kv('Signed in as', s.profile?.email ?? '-'),
    ]);
  }
}

class ProfileSummaryCard extends StatelessWidget {
  const ProfileSummaryCard({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppState.instance.profile;
    return GlassCard(
      onTap: onTap,
      gradient: LinearGradient(colors: [
        AppColors.green.withValues(alpha: 0.25),
        AppColors.teal.withValues(alpha: 0.06),
      ]),
      borderColor: AppColors.green.withValues(alpha: 0.4),
      child: Row(children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: AppColors.teal,
          child: Text(
            (p?.firstName.isNotEmpty ?? false) ? p!.firstName[0].toUpperCase() : '?',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p?.fullName.isNotEmpty == true ? p!.fullName : (p?.firstName ?? 'Driver'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text(p?.email ?? '',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 4),
            const Text('Edit profile',
                style: TextStyle(color: AppColors.greenBright, fontSize: 13)),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
      ]),
    );
  }
}
