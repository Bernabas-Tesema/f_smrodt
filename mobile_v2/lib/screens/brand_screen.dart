import 'package:flutter/material.dart';

import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Brand page – "SMROD VSCU-100 · The Digital Brain for Your Vehicle" (mockup 7).
/// Shown after the splash for signed-out users, and from Profile → About SMROD.
class BrandScreen extends StatelessWidget {
  const BrandScreen({super.key});

  static const _features = [
    (Icons.psychology_outlined, 'AI Threat\nDetection'),
    (Icons.verified_user_outlined, 'Advanced\nProtection'),
    (Icons.signal_cellular_alt_rounded, 'Real-Time\nMonitoring'),
    (Icons.directions_car_filled_rounded, 'Smart\nControl'),
  ];

  @override
  Widget build(BuildContext context) {
    // Opened from Profile it is an "About" page; after the splash it starts onboarding.
    final about = Navigator.of(context).canPop();
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Stack(children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
              children: [
                const Center(child: SmrodWordmark(fontSize: 42)),
                const SizedBox(height: 8),
                const Text('AI-Powered Vehicle Security',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500)),
                const SizedBox(height: 22),
                const Text('The Digital Brain\nfor Your Vehicle',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 15,
                        letterSpacing: 1.6,
                        height: 1.45)),
                const SizedBox(height: 10),
                ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (r) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
                    stops: [0, 0.12, 0.85, 1],
                  ).createShader(r),
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => const LinearGradient(
                      colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
                      stops: [0, 0.08, 0.92, 1],
                    ).createShader(r),
                    child: AspectRatio(
                      aspectRatio: 450 / 285,
                      child: Image.asset('assets/images/brand_hero.png', fit: BoxFit.cover),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(children: [
                  for (final f in _features)
                    Expanded(
                      child: Column(children: [
                        IconCircle(icon: f.$1, size: 62, iconSize: 32),
                        const SizedBox(height: 10),
                        Text(f.$2,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13, height: 1.3)),
                      ]),
                    ),
                ]),
                const SizedBox(height: 30),
                PrimaryButton(
                  label: about ? 'Back' : 'Get Started',
                  showArrow: !about,
                  onPressed: () => about
                      ? Navigator.pop(context)
                      : Navigator.pushReplacementNamed(context, Routes.onboarding),
                ),
              ],
            ),
            if (about)
              Positioned(
                left: 4,
                top: 4,
                child: IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
