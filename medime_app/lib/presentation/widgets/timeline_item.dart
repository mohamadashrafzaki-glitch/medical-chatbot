import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class TimelineItem extends StatelessWidget {
  final String date;
  final String title;
  final String subtitle;
  final Color dotColor;
  final bool isLast;
  final Widget? action;

  const TimelineItem({
    super.key,
    required this.date,
    required this.title,
    required this.subtitle,
    this.dotColor = AppColors.primary,
    this.isLast = false,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 12, height: 12,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 60,
                color: AppColors.borderLight,
                margin: const EdgeInsets.symmetric(vertical: 4),
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(date, style: const TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700,
                  color: AppColors.textLight3, letterSpacing: 0.5,
                )),
                const SizedBox(height: 3),
                Text(title, style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textLight1,
                )),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(
                  fontSize: 13, color: AppColors.textLight2,
                )),
                if (action != null) ...[const SizedBox(height: 6), action!],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
