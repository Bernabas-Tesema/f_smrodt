import 'package:flutter/material.dart';

import '../app_state.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'main_shell.dart';

/// Home – matches the main "SMROD VSCU-100 / Protected / Vehicle Secure" mockup.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onMenu});
  final VoidCallback onMenu;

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
            final battery = v?.batteryPercent;
            // A unit that is not reporting cannot vouch for the vehicle.
            final offline = v != null && !v.online && !s.demo;
            final title = offline
                ? 'Device Offline'
                : (s.secure ? 'Vehicle Secure' : 'Check Your Vehicle');
            final subtitle = offline
                ? (v.updatedAt == null
                    ? 'Waiting for the first report from your VSCU-100'
                    : 'Last report ${timeAgo(v.updatedAt).toLowerCase()}')
                : s.secure
                    ? (s.openIncidents.isEmpty
                        ? 'All systems normal'
                        : '${s.openIncidents.length} minor alert(s) open')
                    : '${s.openIncidents.length} open incident(s)';
            return RefreshIndicator(
              color: AppColors.greenBright,
              onRefresh: s.refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconButton(onPressed: onMenu, icon: const Icon(Icons.menu_rounded, size: 30)),
                      const Expanded(child: Center(child: BrandHeader())),
                      _Bell(
                        count: s.unreadAlerts,
                        onTap: () => Navigator.pushNamed(context, Routes.alerts),
                      ),
                    ],
                  ),
                  if (s.demo) ...[
                    const SizedBox(height: 10),
                    const Center(child: DemoBanner()),
                  ],
                  const SizedBox(height: 16),
                  Center(
                    child: offline
                        ? const ProtectedBadge(label: 'Not reporting', warning: true)
                        : s.secure
                            ? const ProtectedBadge()
                            : const ProtectedBadge(label: 'Attention needed', warning: true),
                  ),
                  const SizedBox(height: 8),
                  const CarHero(height: 230),
                  if (v != null)
                    Text('${v.displayName} · ${v.plateNumber}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 14),
                  GlassCard(
                    onTap: () => MainShell.switchTab(context, 2),
                    child: Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: Colors.white.withValues(alpha: 0.05),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                          ),
                          child: Icon(
                              offline
                                  ? Icons.cloud_off_rounded
                                  : (s.secure
                                      ? Icons.verified_user_rounded
                                      : Icons.gpp_maybe_rounded),
                              color: s.secure && !offline
                                  ? AppColors.greenBright
                                  : AppColors.amber,
                              size: 38),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title,
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              Text(subtitle,
                                  style: const TextStyle(
                                      color: AppColors.textSecondary, fontSize: 15)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(
                      child: StatTile(
                        icon: Icons.battery_5_bar_rounded,
                        label: 'Battery',
                        value: battery == null
                            ? '--'
                            : '$battery%',
                        onTap: () => MainShell.switchTab(context, 3),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StatTile(
                        icon: Icons.location_on_rounded,
                        label: 'Location',
                        value: v?.hasLocation == true ? 'Live' : 'No fix',
                        valueColor: v?.hasLocation == true ? AppColors.greenBright : AppColors.amber,
                        onTap: () => MainShell.switchTab(context, 1),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: StatTile(
                        icon: Icons.thermostat_rounded,
                        label: 'Temp',
                        value: v?.cabinTempC == null ? '--' : '${v!.cabinTempC!.round()}°C',
                        onTap: () => MainShell.switchTab(context, 3),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StatTile(
                        icon: Icons.signal_cellular_alt_rounded,
                        label: 'Connectivity',
                        value: s.connectivity,
                        valueColor: s.connectivity == 'Excellent' || s.connectivity == 'Good'
                            ? AppColors.greenBright
                            : AppColors.amber,
                      ),
                    ),
                  ]),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: 'View Details',
                    onPressed: () => Navigator.pushNamed(context, Routes.overview),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Bell extends StatelessWidget {
  const _Bell({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      icon: Stack(clipBehavior: Clip.none, children: [
        const Icon(Icons.notifications_none_rounded, size: 30),
        if (count > 0)
          Positioned(
            right: 1,
            top: 1,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: AppColors.greenBright,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.dark, width: 1.5),
              ),
            ),
          ),
      ]),
    );
  }
}
