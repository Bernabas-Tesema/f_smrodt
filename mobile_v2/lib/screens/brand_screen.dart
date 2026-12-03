import 'package:flutter/material.dart';

import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Brand page – "SMROD VSCU-100 · The Digital Brain for Your Vehicle" (mockup 7).
/// Shown after the splash for signed-out users, and from Settings → About SMROD.
class BrandScreen extends StatelessWidget {
  const BrandScreen({super.key});

  static const _features = [
    (Icons.psychology_outlined, 'AI Threat\nDetection'),
    (Icons.verified_user_outlined, 'Advanced\nProtection'),
    (Icons.signal_cellular_alt_rounded, 'Real-Time\nMonitoring'),
    (Icons.directions_car_filled_rounded, 'Smart\nControl'),
  ];

  static const _swatches = [
    (AppColors.green, 'SMROD\nGreen', '#009E4B'),
    (AppColors.teal, 'Teal', '#20B8A5'),
    (AppColors.amber, 'Amber', '#F2B544'),
    (AppColors.red, 'Red', '#EB3023'),
    (AppColors.dark, 'Dark', '#101820'),
  ];

  @override
  Widget build(BuildContext context) {
    // Opened from Settings it is an "About" page; after the splash it starts onboarding.
    final about = Navigator.of(context).canPop();
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Stack(children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
              children: [
                Center(
                  child: Image.asset('assets/images/wordmark.png',
                      height: 74, semanticLabel: 'SMROD'),
                ),
                const SizedBox(height: 4),
                const Center(child: VscuTitle(fontSize: 46)),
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
                const SizedBox(height: 28),
                Container(
                  height: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                      Colors.transparent,
                      AppColors.greenBright.withValues(alpha: 0.35),
                      Colors.transparent,
                    ]),
                  ),
                ),
                const SizedBox(height: 22),
                const Text('Design Philosophy',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                const Text('Intelligent   •   Secure   •   Connected',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 14)),
                const SizedBox(height: 22),
                Row(children: [
                  for (final c in _swatches)
                    Expanded(
                      child: Column(children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: c.$1,
                            shape: BoxShape.circle,
                            border: c.$1 == AppColors.dark
                                ? Border.all(color: Colors.white24)
                                : null,
                            boxShadow: [
                              BoxShadow(color: c.$1.withValues(alpha: 0.4), blurRadius: 10),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text('${c.$2}\n${c.$3}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: AppColors.textSecondary, fontSize: 11, height: 1.35)),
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
