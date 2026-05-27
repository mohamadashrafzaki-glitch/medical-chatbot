import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class DangerButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final EdgeInsets margin;

  const DangerButton({
    super.key,
    required this.label,
    required this.onTap,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Material(
        color: AppColors.danger,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 60,
            alignment: Alignment.center,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
