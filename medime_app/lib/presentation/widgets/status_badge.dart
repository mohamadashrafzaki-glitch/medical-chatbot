import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

enum BadgeType { success, warning, danger, info, pending }

class StatusBadge extends StatelessWidget {
  final String label;
  final BadgeType type;

  const StatusBadge({super.key, required this.label, required this.type});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (type) {
      BadgeType.success => (const Color(0xFFD1FAE5), const Color(0xFF065F46)),
      BadgeType.warning => (const Color(0xFFFEF3C7), const Color(0xFF92400E)),
      BadgeType.danger  => (const Color(0xFFFEE2E2), AppColors.danger),
      BadgeType.info    => (const Color(0xFFEFF6FF), const Color(0xFF1E40AF)),
      BadgeType.pending => (const Color(0xFFF3F4F6), AppColors.textLight2),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}
