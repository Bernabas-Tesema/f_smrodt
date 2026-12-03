import 'package:flutter/material.dart';

/// SMROD design-system palette (from the "Design Philosophy" board).
class AppColors {
  static const green = Color(0xFF009E4B); // SMROD Green
  static const greenBright = Color(0xFF22C55E);
  static const neon = Color(0xFF3DDC84);
  static const teal = Color(0xFF20B8A5);
  static const amber = Color(0xFFF2B544);
  static const red = Color(0xFFEB3023);
  static const dark = Color(0xFF101820);
  static const darker = Color(0xFF0A1015);
  static const surface = Color(0xFF16212A);
  static const card = Color(0xFF1A262F);
  static const border = Color(0xFF2A3A44);
  static const textPrimary = Colors.white;
  static const textSecondary = Color(0xFF9AA8B2);
  static const textMuted = Color(0xFF6B7A85);

  static const primaryGradient = LinearGradient(
    colors: [Color(0xFF1FB86A), Color(0xFF009E4B)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}

class AppTheme {
  static ThemeData get dark {
    final base = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.dark,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.greenBright,
        secondary: AppColors.teal,
        error: AppColors.red,
        surface: AppColors.surface,
      ),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
            fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.white : AppColors.textSecondary),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? AppColors.green : AppColors.border),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.card,
        contentTextStyle: TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
