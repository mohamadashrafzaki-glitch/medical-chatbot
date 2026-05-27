import 'package:flutter/material.dart';
import 'app_theme.dart';

extension ThemeColors on BuildContext {
  ColorScheme get cs => Theme.of(this).colorScheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  // ── Surfaces ───────────────────────────────────────────────────────────────
  Color get appCanvas =>
      isDark ? AppColors.bgDark : AppColors.bgLight;

  Color get appSurface =>
      isDark ? AppColors.surfaceDark : AppColors.surfaceLight;

  Color get appSurface2 =>
      isDark ? AppColors.surface2Dark : AppColors.surface2Light;

  Color get appSurfaceRaised => appSurface2;

  Color get appBorder =>
      isDark ? AppColors.borderDark : AppColors.borderLight;

  Color get appBorderDim =>
      isDark ? AppColors.navyBorder : AppColors.borderLight;

  // ── Text ──────────────────────────────────────────────────────────────────
  Color get appOnSurface =>
      isDark ? AppColors.textDark1 : AppColors.textLight1;

  Color get appOnSurfaceMuted =>
      isDark ? AppColors.textDark2 : AppColors.textLight2;

  Color get appOnSurfaceDim =>
      isDark ? AppColors.textDark3 : AppColors.textLight3;

  // Aliases matching design-token names
  Color get textSecondary => appOnSurfaceMuted;
  Color get textTertiary  => appOnSurfaceDim;

  // ── Brand colors ──────────────────────────────────────────────────────────
  /// --teal: #00C9A7
  Color get teal => AppColors.teal;

  /// --blue: #1A7FFF
  Color get blue => AppColors.blue;

  /// --accent: #2dd4bf
  Color get accent => AppColors.accent;

  // ── Gradient ─────────────────────────────────────────────────────────────
  /// --grad: linear-gradient(135deg, #00C9A7 0%, #1A7FFF 100%)
  LinearGradient get gradientPrimary => AppColors.gradientPrimary;

  /// Raw stop colors for use in widgets that need the list directly.
  List<Color> get gradientColors => const [AppColors.teal, AppColors.blue];

  // ── Semantic ──────────────────────────────────────────────────────────────
  Color get borderColor => appBorder;

  /// --danger: #ef4444
  Color get danger => AppColors.danger;

  /// --warn: #f59e0b
  Color get warn => AppColors.warn;

  /// --success: #10b981
  Color get success => AppColors.success;
}
