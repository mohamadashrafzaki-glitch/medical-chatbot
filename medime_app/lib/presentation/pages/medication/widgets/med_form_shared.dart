import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/l10n/app_localizations.dart';

/// Animated opacity + pointer absorption — keeps widget in tree so focus/animation survive.
class FadingSection extends StatelessWidget {
  final bool visible;
  final Widget child;
  const FadingSection({super.key, required this.visible, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: visible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 200),
      child: IgnorePointer(ignoring: !visible, child: child),
    );
  }
}

/// Numeric text field — enforces numeric keyboard + filter, translates error key.
class MedNumericField extends StatelessWidget {
  final String label;
  final String hint;
  final String? errorKey;       // l10n key, not message
  final ValueChanged<String> onChanged;
  final bool allowDecimal;
  final TextEditingController? controller;

  const MedNumericField({
    super.key,
    required this.label,
    required this.hint,
    required this.errorKey,
    required this.onChanged,
    this.allowDecimal = false,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(decimal: allowDecimal),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          allowDecimal ? RegExp(r'^\d*\.?\d*') : RegExp(r'^\d*'),
        ),
      ],
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: errorKey != null ? l10n.t(errorKey!) : null,
      ),
    );
  }
}

/// Section card used by AddMedicationPage.
class MedSectionCard extends StatelessWidget {
  final String titleKey;
  final Widget child;
  const MedSectionCard({super.key, required this.titleKey, required this.child});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.t(titleKey),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFF00C9A7),
                letterSpacing: .5,
              ),
            ),
            const Divider(height: 20),
            child,
          ],
        ),
      ),
    );
  }
}
