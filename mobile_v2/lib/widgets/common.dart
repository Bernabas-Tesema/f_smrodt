import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/backend.dart';
import '../theme/app_theme.dart';

/// Dark gradient background with teal glow on top and glowing waves at the
/// bottom, matching the mockups.
class AppBackground extends StatelessWidget {
  const AppBackground({
    super.key,
    required this.child,
    this.showWaves = true,
    this.topGlow = true,
    this.circuit = false,
  });

  final Widget child;
  final bool showWaves;
  final bool topGlow;
  final bool circuit;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0F2A2A), AppColors.dark, AppColors.darker],
          stops: [0, 0.45, 1],
        ),
      ),
      child: Stack(
        children: [
          if (topGlow)
            Positioned(
              top: -160,
              left: -80,
              right: -80,
              height: 420,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [
                        AppColors.teal.withValues(alpha: 0.28),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (circuit)
            const Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _CircuitPainter())),
            ),
          if (showWaves)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 140,
              child: IgnorePointer(child: CustomPaint(painter: WavePainter())),
            ),
          child,
        ],
      ),
    );
  }
}

class WavePainter extends CustomPainter {
  const WavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 7; i++) {
      final t = i / 7;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = i == 3 ? 2.2 : 1
        ..color = Color.lerp(AppColors.teal, AppColors.greenBright, t)!
            .withValues(alpha: 0.15 + 0.35 * (1 - (t - 0.5).abs() * 2))
        ..maskFilter = i == 3 ? const MaskFilter.blur(BlurStyle.solid, 3) : null;
      final path = Path();
      final baseY = size.height * (0.55 + t * 0.35);
      path.moveTo(0, baseY);
      for (double x = 0; x <= size.width; x += 4) {
        final y = baseY +
            math.sin((x / size.width) * math.pi * 2 + i * 0.5) * (14 + i * 2) -
            (x / size.width) * 30;
        path.lineTo(x, y);
      }
      canvas.drawPath(path, paint);
    }
    final glow = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, AppColors.green.withValues(alpha: 0.18)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, glow);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CircuitPainter extends CustomPainter {
  const _CircuitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AppColors.teal.withValues(alpha: 0.18)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final dot = Paint()..color = AppColors.teal.withValues(alpha: 0.4);
    final cy = size.height * 0.16;
    for (var side in [-1, 1]) {
      for (var i = 0; i < 6; i++) {
        final y = cy - 40 + i * 16.0;
        final sx = size.width / 2 + side * 80;
        final ex = size.width / 2 + side * (150 + i * 18);
        final path = Path()
          ..moveTo(sx, cy)
          ..lineTo(sx + side * 20, y)
          ..lineTo(ex, y);
        canvas.drawPath(path, p);
        canvas.drawCircle(Offset(ex, y), 1.8, dot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Frosted dark card with a thin border.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.borderColor,
    this.gradient,
    this.radius = 16,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Gradient? gradient;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: gradient ??
            LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.07),
                Colors.white.withValues(alpha: 0.025),
              ],
            ),
        border: Border.all(color: borderColor ?? Colors.white.withValues(alpha: 0.09)),
      ),
      child: child,
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// The glowing green pill button ("Login →", "Continue →", "View Details →").
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.showArrow = true,
    this.height = 54,
    this.loading = false,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool showArrow;
  final double height;
  final bool loading;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.green;
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(c, Colors.white, 0.15)!, c],
        ),
        boxShadow: [
          BoxShadow(color: c.withValues(alpha: 0.45), blurRadius: 18, spreadRadius: -2),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(height / 2),
          onTap: loading ? null : onPressed,
          child: Center(
            child: loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white)),
                      if (showArrow) ...[
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class OutlineButtonX extends StatelessWidget {
  const OutlineButtonX({super.key, required this.label, required this.onPressed, this.icon});
  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon ?? Icons.refresh_rounded, size: 18),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.neon,
          side: const BorderSide(color: AppColors.green, width: 1.2),
          shape: const StadiumBorder(),
        ),
      ),
    );
  }
}

/// "✓ Protected" glowing pill.
class ProtectedBadge extends StatelessWidget {
  const ProtectedBadge({super.key, this.label = 'Protected', this.dot = false, this.warning = false});
  final String label;
  final bool dot;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final c = warning ? AppColors.amber : AppColors.greenBright;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dot ? 12 : 16, vertical: dot ? 5 : 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        color: c.withValues(alpha: 0.14),
        border: Border.all(color: c.withValues(alpha: 0.8), width: 1.2),
        boxShadow: [
          BoxShadow(color: c.withValues(alpha: 0.35), blurRadius: 14),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot)
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle),
            )
          else
            Icon(warning ? Icons.priority_high_rounded : Icons.check_rounded,
                color: warning ? c : AppColors.neon, size: 18),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  color: dot ? Colors.white : (warning ? c : AppColors.neon),
                  fontWeight: FontWeight.w600,
                  fontSize: dot ? 13 : 16)),
        ],
      ),
    );
  }
}

/// The SMROD wordmark with the green → red speed arc.
class SmrodWordmark extends StatelessWidget {
  const SmrodWordmark({super.key, this.fontSize = 30});
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: Size(fontSize * 4.2, fontSize * 0.45),
          painter: _ArcPainter(),
        ),
        Text(
          'SMROD',
          style: TextStyle(
            fontSize: fontSize,
            height: 1.0,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            letterSpacing: 0.5,
            color: Colors.white,
            shadows: const [Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2))],
          ),
        ),
      ],
    );
  }
}

class _ArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(size.width * 0.05, 0, size.width * 0.9, size.height * 2.6);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.height * 0.42
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        startAngle: math.pi,
        endAngle: math.pi * 2,
        colors: [AppColors.green, AppColors.green, AppColors.red],
        stops: [0, 0.55, 0.85],
      ).createShader(rect);
    canvas.drawArc(rect, math.pi * 1.12, math.pi * 0.78, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Chrome "VSCU-100" title.
class VscuTitle extends StatelessWidget {
  const VscuTitle({super.key, this.fontSize = 34});
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFE6F2EE), Color(0xFF8FA5A0), Color(0xFFDDEBE6), Color(0xFF6E8781)],
        stops: [0, 0.45, 0.55, 1],
      ).createShader(r),
      child: Text(
        'VSCU-100',
        style: TextStyle(
          fontSize: fontSize,
          height: 1.05,
          fontWeight: FontWeight.w800,
          fontStyle: FontStyle.italic,
          letterSpacing: 1.5,
          color: Colors.white,
        ),
      ),
    );
  }
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, this.small = false});
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SmrodWordmark(fontSize: small ? 18 : 30),
        const SizedBox(height: 4),
        VscuTitle(fontSize: small ? 16 : 34),
      ],
    );
  }
}

/// The app logo (shield + car + AI brain) in a glowing circle.
class LogoBadge extends StatelessWidget {
  const LogoBadge({super.key, this.size = 130});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.05),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2F6B5A), Color(0xFF0E1B1F)],
        ),
        boxShadow: [
          BoxShadow(color: AppColors.teal.withValues(alpha: 0.45), blurRadius: 30, spreadRadius: 2),
        ],
      ),
      child: ClipOval(
        child: Container(
          color: Colors.white,
          padding: EdgeInsets.all(size * 0.04),
          child: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
        ),
      ),
    );
  }
}

/// Dark round badge with the SMROD wordmark (login mockup).
class SmrodBadge extends StatelessWidget {
  const SmrodBadge({super.key, this.size = 150});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: AppColors.teal.withValues(alpha: 0.4), blurRadius: 34, spreadRadius: 2),
        ],
      ),
      child: Image.asset('assets/images/login_badge.png',
          fit: BoxFit.contain, semanticLabel: 'SMROD'),
    );
  }
}

/// Car render with a glowing ring on the ground and faded edges.
class CarHero extends StatelessWidget {
  const CarHero({super.key, this.height = 220, this.pulse = true});
  final double height;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
              stops: [0, 0.22, 0.78, 1],
            ).createShader(r),
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
                stops: [0, 0.25, 0.85, 1],
              ).createShader(r),
              child: Image.asset('assets/images/car_hero.png', fit: BoxFit.cover, height: height),
            ),
          ),
          if (pulse) const Positioned.fill(child: _PulseRing()),
        ],
      ),
    );
  }
}

class _PulseRing extends StatefulWidget {
  const _PulseRing();
  @override
  State<_PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<_PulseRing> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(painter: _RingPainter(_c.value)),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.86);
    final w = size.width * (0.55 + 0.4 * t);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = AppColors.teal.withValues(alpha: 0.7 * (1 - t))
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3);
    canvas.drawOval(Rect.fromCenter(center: c, width: w, height: w * 0.16), p);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.t != t;
}

/// Circle icon holder with a soft glow (used on stats tiles, lists, etc.)
class IconCircle extends StatelessWidget {
  const IconCircle({
    super.key,
    required this.icon,
    this.color = AppColors.greenBright,
    this.size = 46,
    this.iconSize,
  });
  final IconData icon;
  final Color color;
  final double size;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.18), blurRadius: 12)],
      ),
      child: Icon(icon, color: color, size: iconSize ?? size * 0.5),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor = Colors.white,
    this.iconColor = AppColors.greenBright,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final String value;
  final Color valueColor;
  final Color iconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Row(
        children: [
          IconCircle(icon: icon, color: iconColor, size: 42),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value,
                      style: TextStyle(
                          color: valueColor, fontSize: 20, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded dark input with a leading icon and optional password toggle.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.hint,
    required this.icon,
    this.controller,
    this.isPassword = false,
    this.keyboardType,
    this.validator,
    this.textInputAction,
  });
  final String hint;
  final IconData icon;
  final TextEditingController? controller;
  final bool isPassword;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _obscure = widget.isPassword;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c, width: w),
        );
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      keyboardType: widget.keyboardType,
      validator: widget.validator,
      textInputAction: widget.textInputAction ?? TextInputAction.next,
      style: const TextStyle(color: Colors.white, fontSize: 16),
      cursorColor: AppColors.greenBright,
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: const TextStyle(color: AppColors.textSecondary),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        contentPadding: const EdgeInsets.symmetric(vertical: 18),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 14, right: 10),
          child: Icon(widget.icon, color: AppColors.textSecondary),
        ),
        suffixIcon: widget.isPassword
            ? IconButton(
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: AppColors.textSecondary,
                ),
              )
            : null,
        enabledBorder: border(Colors.white.withValues(alpha: 0.1)),
        focusedBorder: border(AppColors.greenBright.withValues(alpha: 0.8), 1.3),
        errorBorder: border(AppColors.red.withValues(alpha: 0.8)),
        focusedErrorBorder: border(AppColors.red, 1.3),
      ),
    );
  }
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final line = Expanded(child: Container(height: 1, color: Colors.white.withValues(alpha: 0.12)));
    return Row(children: [
      line,
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 14),
        child: Text('or', style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
      ),
      line,
    ]);
  }
}

class SocialButton extends StatelessWidget {
  const SocialButton({super.key, required this.apple, required this.onTap});
  final bool apple;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 74,
        height: 74,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.06),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Center(
          child: Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: apple
                ? const Icon(Icons.apple, color: Colors.black, size: 28)
                : const Padding(
                    padding: EdgeInsets.all(11),
                    child: CustomPaint(painter: _GoogleGPainter()),
                  ),
          ),
        ),
      ),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.2;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, s - stroke, s - stroke);
    Paint p(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = c;
    const d = math.pi / 180;
    canvas.drawArc(rect, -40 * d, -95 * d, false, p(const Color(0xFFEA4335)));
    canvas.drawArc(rect, -135 * d, -90 * d, false, p(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, 135 * d, -90 * d, false, p(const Color(0xFF34A853)));
    canvas.drawArc(rect, 45 * d, -45 * d, false, p(const Color(0xFF4285F4)));
    canvas.drawRect(
      Rect.fromLTWH(s / 2, s / 2 - stroke / 2, s / 2, stroke),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Back arrow + centered title + optional trailing action.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({super.key, required this.title, this.trailing, this.showBack = true});
  final String title;
  final Widget? trailing;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: showBack && Navigator.of(context).canPop()
                ? IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                  )
                : null,
          ),
          Expanded(
            child: Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
          ),
          SizedBox(width: 48, child: trailing),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Row(children: [
                Text(action!,
                    style: const TextStyle(color: AppColors.greenBright, fontWeight: FontWeight.w500)),
                const SizedBox(width: 2),
                const Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.greenBright),
              ]),
            ),
        ],
      ),
    );
  }
}

/// Glowing shield with check/lock, used in Security Center and onboarding.
class GlowShield extends StatelessWidget {
  const GlowShield({super.key, this.size = 140, this.icon = Icons.check_rounded});
  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size * 1.3,
      height: size * 1.3,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [
          AppColors.greenBright.withValues(alpha: 0.3),
          Colors.transparent,
        ]),
      ),
      child: Stack(alignment: Alignment.center, children: [
        Icon(Icons.shield, size: size, color: AppColors.green.withValues(alpha: 0.35)),
        Icon(Icons.shield_outlined, size: size, color: AppColors.neon, shadows: const [
          Shadow(color: AppColors.greenBright, blurRadius: 20),
        ]),
        Padding(
          padding: EdgeInsets.only(bottom: size * 0.06),
          child: Icon(icon, size: size * 0.42, color: AppColors.neon),
        ),
      ]),
    );
  }
}

void showError(BuildContext context, Object error) => showSnack(
    context, error is StateError ? error.message : friendlyError(error),
    icon: Icons.error_outline_rounded, color: AppColors.red);

void showSnack(BuildContext context, String msg,
    {IconData icon = Icons.check_circle_rounded, Color color = AppColors.greenBright}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(icon, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(msg)),
      ]),
    ));
}

/// Small amber pill shown while the app runs on sample data.
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: AppColors.amber.withValues(alpha: 0.12),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.6)),
      ),
      child: const Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.science_outlined, size: 15, color: AppColors.amber),
        SizedBox(width: 6),
        Text('Demo mode · sample data', style: TextStyle(color: AppColors.amber, fontSize: 12)),
      ]),
    );
  }
}

/// "Today, 08:30 AM", "Yesterday, 6:05 PM" or "12 Mar, 08:30 AM".
String dayAndTime(DateTime t) {
  final now = DateTime.now();
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final time = '${h.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} '
      '${t.hour < 12 ? 'AM' : 'PM'}';
  final day = DateTime(t.year, t.month, t.day);
  final diff = DateTime(now.year, now.month, now.day).difference(day).inDays;
  if (diff == 0) return 'Today, $time';
  if (diff == 1) return 'Yesterday, $time';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${t.day} ${m[t.month - 1]}, $time';
}

String timeAgo(DateTime? t) {
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return 'Just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  if (d.inDays == 1) return 'Yesterday';
  return '${d.inDays} days ago';
}

Color severityColor(String severity) => switch (severity) {
      'critical' => AppColors.red,
      'high' => AppColors.red,
      'moderate' => AppColors.amber,
      _ => AppColors.teal,
    };

IconData eventIcon(String type) => switch (type) {
      'unauthorized_movement' => Icons.vibration_rounded,
      'tampering' => Icons.warning_rounded,
      'power_loss' => Icons.battery_alert_rounded,
      'crash_detected' => Icons.car_crash_rounded,
      'geofence_breach' => Icons.radar_rounded,
      'device_offline' => Icons.wifi_off_rounded,
      'sos_emergency' => Icons.sos_rounded,
      _ => Icons.notifications_rounded,
    };

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  bool danger = false,
}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(title),
      content: Text(message, style: const TextStyle(color: AppColors.textSecondary)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: danger ? AppColors.red : AppColors.green),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return res ?? false;
}
