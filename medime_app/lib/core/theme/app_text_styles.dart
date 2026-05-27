import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  static const TextStyle splash = TextStyle(
    fontSize: 42, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -1.5,
  );
  static const TextStyle pageTitle = TextStyle(
    fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white,
  );
  static const TextStyle pageTitleDark = TextStyle(
    fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.text,
  );
  static const TextStyle sectionHeader = TextStyle(
    fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white,
  );
  static const TextStyle cardTitle = TextStyle(
    fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text,
  );
  static const TextStyle cardTitleLg = TextStyle(
    fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.text,
  );
  static const TextStyle sectionTitle = TextStyle(
    fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text,
  );
  static const TextStyle body = TextStyle(
    fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.text2, height: 1.5,
  );
  static const TextStyle bodyBold = TextStyle(
    fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text2,
  );
  static const TextStyle caption = TextStyle(
    fontSize: 13, fontWeight: FontWeight.w400, color: AppColors.text3,
  );
  static const TextStyle captionBold = TextStyle(
    fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text3,
  );
  static const TextStyle micro = TextStyle(
    fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.text3, letterSpacing: 0.5,
  );
  static const TextStyle microUpper = TextStyle(
    fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.text3,
    letterSpacing: 0.8, height: 1.2,
  );
  static const TextStyle fieldLabel = TextStyle(
    fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text2,
  );
  static const TextStyle fieldPlaceholder = TextStyle(
    fontSize: 16, fontWeight: FontWeight.w400, color: AppColors.text3,
  );
  static const TextStyle btnLg = TextStyle(
    fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white,
  );
  static const TextStyle btnMd = TextStyle(
    fontSize: 16, fontWeight: FontWeight.w600,
  );
  static const TextStyle link = TextStyle(
    fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary,
  );
  static const TextStyle navLabel = TextStyle(
    fontSize: 10, fontWeight: FontWeight.w600,
  );
  static const TextStyle tabular = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
