import 'package:flutter/material.dart';

const Color _kPrimary = Color(0xFF0D9488);
const Color _kSurface = Color(0xFFFFFFFF);
const Color _kBorder = Color(0xFFE2E8F0);

class SpecialtyChip extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const SpecialtyChip({
    super.key,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? _kPrimary : _kSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive ? _kPrimary : _kBorder,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : _kPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            fontFamily: 'Inter',
          ),
        ),
      ),
    );
  }
}
