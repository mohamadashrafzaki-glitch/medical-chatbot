import 'package:flutter/material.dart';

extension ThemeColors on BuildContext {
  ColorScheme get cs => Theme.of(this).colorScheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  // Surfaces
  Color get appCanvas => isDark ? const Color(0xFF07090C) : const Color(0xFFF0F4F8);
  Color get appSurface => cs.surface;
  Color get appSurfaceRaised => isDark ? const Color(0xFF0F172A) : Colors.white;
  Color get appBorder => isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
  Color get appBorderDim => isDark ? const Color(0xFF1A2234) : const Color(0xFFE2E8F0);

  // Text
  Color get appOnSurface => cs.onSurface;
  Color get appOnSurfaceMuted => cs.onSurfaceVariant;
  Color get appOnSurfaceDim =>
      isDark ? const Color(0xFF475569) : const Color(0xFF6B7280);
}
