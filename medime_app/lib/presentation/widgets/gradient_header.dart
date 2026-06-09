import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'ekg_logo.dart';

class GradientHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool showLogo;
  final double bottomPadding;
  final List<Widget>? extraContent;

  /// Whether to show a back button. When null, auto-shows if the navigator
  /// can pop (i.e. this page was pushed, not a tab root).
  final bool? showBack;
  final VoidCallback? onBack;

  const GradientHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.showLogo = false,
    this.bottomPadding = 20,
    this.extraContent,
    this.showBack,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final canPop = showBack ?? (leading == null && Navigator.of(context).canPop());
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 16, 20, bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (canPop) ...[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onBack ?? () => Navigator.of(context).maybePop(),
              child: const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Icon(Icons.arrow_back, color: Colors.white, size: 24),
              ),
            ),
          ],
          if (showLogo) ...[
            Row(children: [
              const EkgLogo(width: 24, height: 19),
              const SizedBox(width: 8),
              RichText(text: const TextSpan(
                text: 'Medi',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white),
                children: [TextSpan(text: 'Me', style: TextStyle(color: Color(0xFFA5F3FC)))],
              )),
            ]),
            const SizedBox(height: 8),
          ],
          if (leading != null) ...[leading!, const SizedBox(height: 4)],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white,
                    )),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: const TextStyle(
                        fontSize: 14, color: Colors.white70,
                      )),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          if (extraContent != null) ...extraContent!,
        ],
      ),
    );
  }
}

class GradientFormHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? backRow;
  final Widget? extra;

  const GradientFormHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.backRow,
    this.extra,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 16, 20, 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (backRow != null) ...[backRow!, const SizedBox(height: 12)],
          Row(children: [
            const EkgLogo(width: 32, height: 26),
            const SizedBox(width: 8),
            RichText(text: const TextSpan(
              text: 'Medi',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white),
              children: [TextSpan(text: 'Me', style: TextStyle(color: Color(0xFFA5F3FC)))],
            )),
          ]),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontSize: 15, color: Colors.white70)),
          if (extra != null) ...[const SizedBox(height: 4), extra!],
        ],
      ),
    );
  }
}
