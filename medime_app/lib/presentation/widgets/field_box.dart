import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class FieldBox extends StatefulWidget {
  final String label;
  final String placeholder;
  final bool obscure;
  final TextEditingController? controller;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;
  final Widget? prefix;
  final bool enabled;
  final String? Function(String?)? validator;
  final bool encrypted;
  final String? helperText;

  const FieldBox({
    super.key,
    required this.label,
    required this.placeholder,
    this.obscure = false,
    this.controller,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.errorText,
    this.onChanged,
    this.suffix,
    this.prefix,
    this.enabled = true,
    this.validator,
    this.encrypted = false,
    this.helperText,
  });

  @override
  State<FieldBox> createState() => _FieldBoxState();
}

class _FieldBoxState extends State<FieldBox> {
  late bool _obscure;

  @override
  void initState() {
    super.initState();
    _obscure = widget.obscure;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                widget.label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textLight2,
                ),
              ),
              if (widget.encrypted) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'ENCRYPTED',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: AppColors.success,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: widget.controller,
            obscureText: _obscure,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            onChanged: widget.onChanged,
            enabled: widget.enabled,
            validator: widget.validator,
            style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
            decoration: InputDecoration(
              hintText: widget.placeholder,
              hintStyle: const TextStyle(fontSize: 16, color: AppColors.textLight3),
              errorText: widget.errorText,
              suffixIcon: widget.obscure
                  ? IconButton(
                      icon: Icon(
                        _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: AppColors.textLight3,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    )
                  : widget.suffix,
              prefixIcon: widget.prefix,
              filled: true,
              fillColor: AppColors.surfaceLight,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.borderLight, width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.primary, width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
              constraints: const BoxConstraints(minHeight: 56),
            ),
          ),
          if (widget.helperText != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.lock_outline_rounded, size: 12, color: AppColors.textLight3),
                const SizedBox(width: 4),
                Text(
                  widget.helperText!,
                  style: const TextStyle(fontSize: 11, color: AppColors.textLight3),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
