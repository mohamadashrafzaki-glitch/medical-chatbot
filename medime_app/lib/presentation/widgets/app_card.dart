import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

enum AppCardVariant { normal, warn, danger, gradient, info, success }

class AppCard extends StatelessWidget {
  final Widget child;
  final AppCardVariant variant;
  final EdgeInsets? margin;
  final EdgeInsets? padding;
  final VoidCallback? onTap;
  final double radius;

  const AppCard({
    super.key,
    required this.child,
    this.variant = AppCardVariant.normal,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, border) = switch (variant) {
      AppCardVariant.normal   => (AppColors.surfaceLight, AppColors.borderLight),
      AppCardVariant.warn     => (const Color(0xFFFFFBEB), const Color(0xFFFCD34D)),
      AppCardVariant.danger   => (const Color(0xFFFEF2F2), AppColors.danger),
      AppCardVariant.info     => (const Color(0xFFEFF6FF), const Color(0xFF93C5FD)),
      AppCardVariant.success  => (const Color(0xFFF0FDF4), const Color(0xFF86EFAC)),
      AppCardVariant.gradient => (null, Colors.transparent),
    };

    Widget content = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        decoration: variant == AppCardVariant.gradient
            ? BoxDecoration(gradient: AppColors.gradientPrimary, borderRadius: BorderRadius.circular(radius))
            : BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: border, width: variant == AppCardVariant.normal ? 1 : 1.5),
                boxShadow: variant == AppCardVariant.normal
                    ? [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 4, offset: const Offset(0, 1))]
                    : null,
              ),
        padding: padding,
        child: child,
      ),
    );

    if (onTap != null) {
      content = InkWell(onTap: onTap, borderRadius: BorderRadius.circular(radius), child: content);
    }

    return margin != null ? Padding(padding: margin!, child: content) : content;
  }
}
