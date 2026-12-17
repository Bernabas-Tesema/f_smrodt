import 'package:flutter/material.dart';

import '../routes.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class _Page {
  const _Page(this.title, this.accent, this.body, this.button, this.badgeIcon, this.badge2);
  final String title;
  final String accent;
  final String body;
  final String button;
  final IconData badgeIcon;
  final IconData? badge2;
}

const _pages = [
  _Page(
    'Live Tracking',
    'Know Where It Is',
    'See your vehicle location, journey history, speed, and status whenever you need it.',
    'Continue',
    Icons.location_on_rounded,
    Icons.satellite_alt_rounded,
  ),
  _Page(
    'Remote Control',
    'Stay in Control',
    'Manage security, geofences, emergency actions, and vehicle controls from one simple app.',
    'Get Started',
    Icons.lock_rounded,
    Icons.wifi_off_rounded,
  ),
  _Page(
    'Vehicle Safety',
    'Stay Protected',
    'Get instant alerts about movement, tampering, and unusual activity around your vehicle.',
    'Continue',
    Icons.check_rounded,
    null,
  ),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  void _next() {
    if (_index < _pages.length - 1) {
      _controller.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOut);
    } else {
      _finish();
    }
  }

  void _finish() => Navigator.of(context).pushReplacementNamed(Routes.login);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showWaves: false,
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _finish,
                  child: const Text('Skip',
                      style: TextStyle(color: AppColors.greenBright, fontSize: 16)),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) => _OnboardPage(page: _pages[i], index: i),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_pages.length, (i) {
                  final active = i == _index;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: active ? AppColors.greenBright : Colors.white24,
                    ),
                  );
                }),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                child: PrimaryButton(
                  label: _pages[_index].button,
                  showArrow: _pages[_index].button == 'Continue',
                  onPressed: _next,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardPage extends StatelessWidget {
  const _OnboardPage({required this.page, required this.index});
  final _Page page;
  final int index;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          SizedBox(
            height: 330,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // radar circles
                for (final r in [300.0, 230.0, 160.0])
                  Positioned(
                    top: 0,
                    child: Container(
                      width: r,
                      height: r,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.teal.withValues(alpha: 0.18)),
                      ),
                    ),
                  ),
                const Positioned(bottom: 0, left: 0, right: 0, child: CarHero(height: 200)),
                Positioned(top: index == 2 ? 0 : 40, child: _hero()),
                if (page.badge2 != null)
                  Positioned(
                    top: index == 0 ? 20 : 50,
                    left: index == 0 ? null : 20,
                    right: index == 0 ? 20 : null,
                    child: index == 0
                        ? Icon(page.badge2, size: 48, color: AppColors.teal.withValues(alpha: 0.8))
                        : IconCircle(icon: page.badge2!, color: AppColors.textSecondary, size: 64),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const ProtectedBadge(dot: true),
          const SizedBox(height: 24),
          Text(page.title,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
          Text(page.accent,
              style: const TextStyle(
                  fontSize: 28, fontWeight: FontWeight.w700, color: AppColors.greenBright)),
          const SizedBox(height: 16),
          Text(page.body,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 16, height: 1.5)),
        ],
      ),
    );
  }

  Widget _hero() {
    switch (index) {
      case 0:
        return Icon(Icons.location_on_rounded, size: 76, color: AppColors.teal, shadows: [
          Shadow(color: AppColors.teal.withValues(alpha: 0.8), blurRadius: 24),
        ]);
      case 1:
        return Icon(Icons.lock_rounded, size: 80, color: AppColors.teal, shadows: [
          Shadow(color: AppColors.teal.withValues(alpha: 0.8), blurRadius: 24),
        ]);
      default:
        return const GlowShield(size: 110);
    }
  }
}
