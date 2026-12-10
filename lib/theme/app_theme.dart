import 'package:flutter/material.dart';

class KosKuyColors {
  // Brand: Indigo -> Violet
  static const Color brand50 = Color(0xFFEEF2FF);
  static const Color brand100 = Color(0xFFE0E7FF);
  static const Color brand200 = Color(0xFFC7D2FE);
  static const Color brand300 = Color(0xFFA5B4FC);
  static const Color brand400 = Color(0xFF818CF8);
  static const Color brand500 = Color(0xFF6366F1);
  static const Color brand600 = Color(0xFF4F46E5);
  static const Color brand700 = Color(0xFF4338CA);
  static const Color brand800 = Color(0xFF3730A3);
  static const Color brand900 = Color(0xFF312E81);
  static const Color brand950 = Color(0xFF1E1B4B);

  // Accent: Emerald
  static const Color accent50 = Color(0xFFECFDF5);
  static const Color accent100 = Color(0xFFD1FAE5);
  static const Color accent200 = Color(0xFFA7F3D0);
  static const Color accent300 = Color(0xFF6EE7B7);
  static const Color accent400 = Color(0xFF34D399);
  static const Color accent500 = Color(0xFF10B981);
  static const Color accent600 = Color(0xFF059669);
  static const Color accent700 = Color(0xFF047857);
  static const Color accent800 = Color(0xFF065F46);
  static const Color accent900 = Color(0xFF064E3B);

  // Sun: Amber
  static const Color sun50 = Color(0xFFFFFBEB);
  static const Color sun100 = Color(0xFFFEF3C7);
  static const Color sun200 = Color(0xFFFDE68A);
  static const Color sun300 = Color(0xFFFCD34D);
  static const Color sun400 = Color(0xFFFBBF24);
  static const Color sun500 = Color(0xFFF59E0B);
  static const Color sun600 = Color(0xFFD97706);
  static const Color sun700 = Color(0xFFB45309);

  // Ink: Warm Slate Neutrals
  static const Color ink50 = Color(0xFFF7F8FA);
  static const Color ink100 = Color(0xFFEEF0F4);
  static const Color ink200 = Color(0xFFE0E3EA);
  static const Color ink300 = Color(0xFFC8CDD9);
  static const Color ink400 = Color(0xFF9AA2B5);
  static const Color ink500 = Color(0xFF6F7891);
  static const Color ink600 = Color(0xFF515A72);
  static const Color ink700 = Color(0xFF3B4358);
  static const Color ink800 = Color(0xFF262D3F);
  static const Color ink900 = Color(0xFF171C2B);
  static const Color ink950 = Color(0xFF0C1019);

  // Gradients (--gradient-brand, --gradient-brand-soft, --gradient-ink, --gradient-sun)
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: [0.0, 0.55, 1.0],
    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFFA855F7)],
  );

  static const LinearGradient brandSoftGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: [0.0, 0.5, 1.0],
    colors: [Color(0xFFEEF2FF), Color(0xFFF5F3FF), Color(0xFFECFDF5)],
  );

  static const LinearGradient inkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF171C2B), Color(0xFF312E81)],
  );

  static const LinearGradient sunGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF59E0B), Color(0xFFF97316)],
  );

  // Shadows (--shadow-soft, --shadow-card, --shadow-lift)
  static List<BoxShadow> get shadowSoft => [
        BoxShadow(
          color: const Color(0xFF101828).withValues(alpha: 0.04),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
        BoxShadow(
          color: const Color(0xFF101828).withValues(alpha: 0.10),
          blurRadius: 24,
          spreadRadius: -8,
          offset: const Offset(0, 8),
        ),
      ];

  static List<BoxShadow> get shadowCard => [
        BoxShadow(
          color: const Color(0xFF101828).withValues(alpha: 0.06),
          blurRadius: 3,
          offset: const Offset(0, 1),
        ),
        BoxShadow(
          color: const Color(0xFF101828).withValues(alpha: 0.16),
          blurRadius: 32,
          spreadRadius: -12,
          offset: const Offset(0, 12),
        ),
      ];

  static List<BoxShadow> get shadowLift => [
        BoxShadow(
          color: const Color(0xFF101828).withValues(alpha: 0.06),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
        BoxShadow(
          color: const Color(0xFF4F46E5).withValues(alpha: 0.30),
          blurRadius: 56,
          spreadRadius: -20,
          offset: const Offset(0, 24),
        ),
      ];
}

class KosKuyTheme {
  static const String fontFamily = 'Plus Jakarta Sans';

  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: KosKuyColors.ink50,
      colorScheme: ColorScheme.fromSeed(
        seedColor: KosKuyColors.brand600,
        primary: KosKuyColors.brand600,
        secondary: KosKuyColors.accent600,
        surface: Colors.white,
        onSurface: KosKuyColors.ink900,
      ),
      textTheme: base.textTheme.apply(
        fontFamily: fontFamily,
        bodyColor: KosKuyColors.ink700,
        displayColor: KosKuyColors.ink900,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: KosKuyColors.ink900,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: KosKuyColors.ink900,
          letterSpacing: -0.4,
        ),
      ),
    );
  }
}