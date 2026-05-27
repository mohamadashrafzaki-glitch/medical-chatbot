import 'package:flutter/material.dart';

const Color _kSurface = Color(0xFFFFFFFF);
const Color _kBorder = Color(0xFFE2E8F0);

class FieldBox extends StatelessWidget {
  final Widget child;

  const FieldBox({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: _kSurface,
        border: Border.all(color: _kBorder, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }
}
