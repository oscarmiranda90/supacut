import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class AppColors {
  // Backgrounds (dark theme — .dark CSS vars)
  static const bg = Color(0xFF0F0E0D); // --background
  static const bgCard = Color(0xFF1A1614); // --card
  static const bgCardHover = Color(0xFF221E1B); // between card and secondary
  static const surface = Color(0xFF2A2420); // --secondary / --muted

  // Borders
  static const border = Color(0xFF2A2724); // --border
  static const borderSubtle = Color(0xFF221E1B); // softer variant

  // Accent — warm orange
  static const accent = Color(0xFFE8702A); // --primary
  static const accentLight = Color(0xFFEFA060); // --accent-foreground
  static const accentDim = Color(0xFF2C1F14); // --accent
  static const accentGlow = Color(0x55E8702A); // orange glow

  // Text
  static const textPrimary = Color(0xFFF5EFE8); // --foreground
  static const textSecondary = Color(0xFFB5A898); // mid tone
  static const textMuted = Color(0xFF8A7D72); // --muted-foreground

  // Gradient stops
  static const gradStart = Color(0xFF2C1F14); // deep orange-brown
  static const gradMid = Color(0xFF1A1614); // card bg
  static const gradEnd = Color(0xFF0F0E0D); // background

  // Status
  static const success = Color(0xFF22C55E);
  static const warning = Color(0xFFF59E0B);
  static const error = Color(0xFF8F3A0E); // --destructive
}

abstract final class AppTheme {
  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: const ColorScheme.dark(
        brightness: Brightness.dark,
        primary: AppColors.accent,
        onPrimary: Color(0xFF1A0E06), // --primary-foreground
        secondary: AppColors.surface,
        onSecondary: AppColors.textPrimary,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        error: AppColors.error,
        onError: Color(0xFFF5EFE8),
      ),
      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
        ),
        hintStyle: const TextStyle(color: AppColors.textMuted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      dividerColor: AppColors.border,
      cardColor: AppColors.bgCard,
    );
  }
}
