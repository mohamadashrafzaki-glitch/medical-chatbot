import 'package:flutter/material.dart';

const Color _kSurface = Color(0xFFFFFFFF);
const Color _kDanger = Color(0xFFEF4444);
const Color _kTeal = Color(0xFF00C9A7);
const Color _kBlue = Color(0xFF1A7FFF);
const LinearGradient _kGrad = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_kTeal, _kBlue],
);

class AppCard extends StatelessWidget {
  final Widget child;
  final bool isGrad;
  final bool isDanger;
  final EdgeInsetsGeometry? padding;

  const AppCard({
    super.key,
    required this.child,
    this.isGrad = false,
    this.isDanger = false,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    BoxDecoration decoration;

    if (isDanger) {
      decoration = BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kDanger, width: 2),
      );
    } else if (isGrad) {
      decoration = BoxDecoration(
        gradient: _kGrad,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      );
    } else {
      decoration = BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      );
    }

    return DecoratedBox(
      decoration: decoration,
      child: Padding(
        padding: padding ?? const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}
