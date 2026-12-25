import 'package:flutter/material.dart';

/// GoalPulse palette: deep navy with a vivid pitch-green accent.
class AppColors {
  AppColors._();

  static const navy900 = Color(0xFF070E1C);
  static const navy800 = Color(0xFF0B1426);
  static const navy700 = Color(0xFF111D35);
  static const navy600 = Color(0xFF182742);
  static const navy500 = Color(0xFF223355);
  static const green = Color(0xFF1EE07F);
  static const greenDark = Color(0xFF0B9F57);
  static const live = Color(0xFFFF3D57);
  static const yellowCard = Color(0xFFFFC928);
  static const redCard = Color(0xFFE5383B);
  static const win = Color(0xFF1EC871);
  static const draw = Color(0xFF8A94A6);
  static const loss = Color(0xFFE5484D);
  static const home = Color(0xFF1EE07F);
  static const away = Color(0xFF4D9BFF);

  static Color forResult(String? r) => switch (r) {
    'W' => win,
    'L' => loss,
    'D' => draw,
    _ => draw.withValues(alpha: 0.4),
  };

  static Color forRating(double? rating) {
    if (rating == null) return draw;
    if (rating >= 8) return const Color(0xFF1E88FF);
    if (rating >= 7) return win;
    if (rating >= 6.5) return const Color(0xFF9BD13B);
    if (rating >= 6) return const Color(0xFFF2B33D);
    return loss;
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.green, brightness: Brightness.dark).copyWith(
      primary: AppColors.green,
      onPrimary: AppColors.navy900,
      secondary: AppColors.away,
      surface: AppColors.navy800,
      onSurface: const Color(0xFFE8EEF8),
      surfaceContainerLowest: AppColors.navy900,
      surfaceContainerLow: AppColors.navy700,
      surfaceContainer: AppColors.navy700,
      surfaceContainerHigh: AppColors.navy600,
      surfaceContainerHighest: AppColors.navy500,
      onSurfaceVariant: const Color(0xFF9AA8C0),
      outlineVariant: const Color(0xFF22314F),
      error: AppColors.live,
    );
    return _base(scheme).copyWith(scaffoldBackgroundColor: AppColors.navy900);
  }

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.greenDark, brightness: Brightness.light).copyWith(
      primary: AppColors.greenDark,
      secondary: const Color(0xFF2366D1),
      surface: Colors.white,
      surfaceContainerLowest: const Color(0xFFF3F6FA),
      surfaceContainerLow: Colors.white,
      surfaceContainer: Colors.white,
      surfaceContainerHigh: const Color(0xFFEFF3F8),
      surfaceContainerHighest: const Color(0xFFE3E9F1),
      onSurface: const Color(0xFF0B1426),
      onSurfaceVariant: const Color(0xFF5A6780),
      outlineVariant: const Color(0xFFDDE3EC),
      error: AppColors.live,
    );
    return _base(scheme).copyWith(scaffoldBackgroundColor: const Color(0xFFF3F6FA));
  }

  static ThemeData _base(ColorScheme scheme) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.2),
      titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      titleSmall: base.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
    );
    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: 0.18),
        height: 66,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w500,
            color: states.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) =>
              IconThemeData(color: states.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: scheme.outlineVariant.withValues(alpha: 0.5),
        labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      chipTheme: base.chipTheme.copyWith(
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: 0.5), space: 1),
      listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
