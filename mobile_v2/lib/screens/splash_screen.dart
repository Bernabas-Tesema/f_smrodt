import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final results = await Future.wait([
      AppState.instance.bootstrap(),
      Future.delayed(const Duration(milliseconds: 2200)),
    ]);
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final next = results[0] as String;
    String route;
    if (next == 'main') {
      route = Routes.main;
    } else if (next == 'connect') {
      route = Routes.connectDevice;
    } else if (!kIsWeb && await AppState.instance.hasSavedBiometricCredentials()) {
      route = Routes.biometric;
    } else {
      route = Routes.onboarding;
    }
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    Navigator.of(context).pushReplacementNamed(route);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        circuit: true,
        child: Center(
          child: FadeTransition(
            opacity: CurvedAnimation(parent: _c, curve: Curves.easeOut),
            child: ScaleTransition(
              scale: Tween(begin: 0.85, end: 1.0)
                  .animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack)),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LogoBadge(size: 160),
                  SizedBox(height: 32),
                  BrandHeader(),
                  SizedBox(height: 10),
                  Text('AI-Powered Vehicle Security',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 16)),
                  SizedBox(height: 6),
                  Text('Drive Safe · Stay Secure',
                      style: TextStyle(
                          color: AppColors.greenBright,
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w600)),
                  SizedBox(height: 40),
                  SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.greenBright),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
