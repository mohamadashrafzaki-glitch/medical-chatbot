import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class OutlineButtonWidget extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final double height;
  final EdgeInsets margin;

  const OutlineButtonWidget({
    super.key,
    required this.label,
    required this.onTap,
    this.height = 52,
    this.margin = const EdgeInsets.symmetric(horizontal: 20),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: SizedBox(
        height: height,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: AppColors.primary, width: 2),
            foregroundColor: AppColors.primary,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            minimumSize: const Size(double.infinity, 52),
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}
