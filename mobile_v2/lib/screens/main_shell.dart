import 'package:flutter/material.dart';

import '../app_state.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'security_center_screen.dart';
import 'track_screen.dart';
import 'vehicle_health_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  static void switchTab(BuildContext context, int index) =>
      context.findAncestorStateOfType<_MainShellState>()?.setTab(index);

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  void setTab(int i) => setState(() => _index = i);

  static const _items = [
    (Icons.home_rounded, Icons.home_outlined, 'Home'),
    (Icons.near_me_rounded, Icons.near_me_outlined, 'Track'),
    (Icons.shield_rounded, Icons.shield_outlined, 'Security'),
    (Icons.monitor_heart_rounded, Icons.monitor_heart_outlined, 'Health'),
    (Icons.person_rounded, Icons.person_outline_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onMenu: () => _scaffoldKey.currentState?.openDrawer()),
      const TrackScreen(),
      const SecurityCenterScreen(),
      const VehicleHealthScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      key: _scaffoldKey,
      extendBody: true,
      drawer: const _AppDrawer(),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF111A21),
          border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(
              children: List.generate(_items.length, (i) {
                final sel = i == _index;
                final item = _items[i];
                return Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _index = i),
                    child: Column(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          height: 3,
                          width: sel ? 56 : 0,
                          decoration: BoxDecoration(
                            color: AppColors.greenBright,
                            borderRadius: BorderRadius.circular(2),
                            boxShadow: [
                              BoxShadow(
                                  color: AppColors.greenBright.withValues(alpha: 0.7),
                                  blurRadius: 8),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Icon(sel ? item.$1 : item.$2,
                            color: sel ? AppColors.greenBright : AppColors.textSecondary,
                            size: 26),
                        const SizedBox(height: 4),
                        Text(item.$3,
                            style: TextStyle(
                                fontSize: 12,
                                color: sel ? AppColors.greenBright : AppColors.textSecondary)),
                        const Spacer(),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppDrawer extends StatelessWidget {
  const _AppDrawer();

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    void go(String route) {
      Navigator.pop(context);
      Navigator.pushNamed(context, route);
    }

    void tab(int i) {
      Navigator.pop(context);
      MainShell.switchTab(context, i);
    }

    return Drawer(
      backgroundColor: AppColors.dark,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Center(child: LogoBadge(size: 90)),
            const SizedBox(height: 12),
            const Center(child: BrandHeader(small: true)),
            const SizedBox(height: 20),
            GlassCard(
              onTap: () => tab(4),
              child: Row(children: [
                const CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.teal,
                  child: Icon(Icons.person_rounded, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.profile?.fullName.isNotEmpty == true ? s.profile!.fullName : s.userName,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(s.profile?.email ?? '',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            _tile(Icons.dashboard_rounded, 'Vehicle Overview', () => go(Routes.overview)),
            _tile(Icons.settings_remote_rounded, 'Remote Control', () => go(Routes.remote)),
            _tile(Icons.psychology_rounded, 'AI Insights', () => go(Routes.aiInsights)),
            _tile(Icons.notifications_rounded, 'Alerts', () => go(Routes.alerts)),
            _tile(Icons.radar_rounded, 'Geofences', () => go(Routes.geofences)),
            _tile(Icons.history_rounded, 'Command History', () => go(Routes.commands)),
            _tile(Icons.person_rounded, 'Profile', () => tab(4)),
            _tile(Icons.edit_rounded, 'Edit profile', () => go(Routes.editProfile)),
            _tile(Icons.add_link_rounded, 'Connect New Device', () => go(Routes.connectDevice)),
            const Divider(color: Colors.white12, height: 30),
            _tile(Icons.logout_rounded, s.demo ? 'Exit demo' : 'Logout', () async {
              await s.signOut();
              if (context.mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil(Routes.login, (_) => false);
              }
            }, color: AppColors.red),
          ],
        ),
      ),
    );
  }

  Widget _tile(IconData i, String t, VoidCallback onTap, {Color color = AppColors.greenBright}) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(i, color: color),
      title: Text(t),
      onTap: onTap,
    );
  }
}
