import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color teal = Color(0xFF00C9A7);
  static const Color blue = Color(0xFF1A7FFF);
  static const Color primary = Color(0xFF0D9488);
  static const Color bg = Color(0xFFF0F4F8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surface2 = Color(0xFFF8FAFB);
  static const Color text = Color(0xFF111827);
  static const Color text2 = Color(0xFF374151);
  static const Color text3 = Color(0xFF6B7280);
  static const Color border = Color(0xFFE2E8F0);
  static const Color danger = Color(0xFFEF4444);
  static const Color warning = Color(0xFFF59E0B);
  static const Color success = Color(0xFF10B981);
  static const Color accent = Color(0xFF2DD4BF);

  static const LinearGradient gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF00C9A7), Color(0xFF1A7FFF)],
  );

  // Status badge backgrounds/foregrounds
  static const Color successBg = Color(0xFFD1FAE5);
  static const Color successFg = Color(0xFF065F46);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color warningFg = Color(0xFF92400E);
  static const Color dangerBg = Color(0xFFFEF2F2);
  static const Color dangerFg = Color(0xFFDC2626);
  static const Color infoBg = Color(0xFFEFF6FF);
  static const Color infoFg = Color(0xFF1E40AF);
}
