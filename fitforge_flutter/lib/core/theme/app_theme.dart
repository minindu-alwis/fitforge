import 'package:flutter/material.dart';

import '../models/enums.dart';

/// Material 3 theme generated from one "ember" seed colour. Orange suggests energy and effort;
/// the generated tonal palette keeps contrast at accessible levels in light and dark mode.
class AppTheme {
  AppTheme._();

  static const seed = Color(0xFFE8572A);

  // Semantic colours used consistently across screens.
  static const success = Color(0xFF2E9D5B); // completed set, synced
  static const warning = Color(0xFFE0A100); // pending changes
  static const ai = Color(0xFF6C4CE0); // anything produced by the AI coach

  // `fidelity` keeps the primary colour close to the seed (a vivid orange) instead of the muted
  // default tonal palette, so the brand colour is recognisable.
  static ThemeData light() =>
      _build(ColorScheme.fromSeed(seedColor: seed, dynamicSchemeVariant: DynamicSchemeVariant.fidelity));
  static ThemeData dark() => _build(ColorScheme.fromSeed(
      seedColor: seed, brightness: Brightness.dark, dynamicSchemeVariant: DynamicSchemeVariant.fidelity));

  static ThemeData _build(ColorScheme scheme) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
    );
  }

  /// One colour per muscle group, used for chips and set markers.
  static Color muscleColor(Muscle m) => switch (m) {
        Muscle.chest => const Color(0xFFE8572A),
        Muscle.back => const Color(0xFF2F7DD1),
        Muscle.shoulders => const Color(0xFFD9822B),
        Muscle.biceps => const Color(0xFF8E44AD),
        Muscle.triceps => const Color(0xFFB0478F),
        Muscle.forearms => const Color(0xFF7A6A53),
        Muscle.abs => const Color(0xFF16A085),
        Muscle.glutes => const Color(0xFFC0392B),
        Muscle.quads => const Color(0xFF2E9D5B),
        Muscle.hamstrings => const Color(0xFF27AE60),
        Muscle.calves => const Color(0xFF00897B),
        Muscle.cardio => const Color(0xFFE91E63),
      };
}
