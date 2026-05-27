import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../widgets/widgets.dart';

class RegisterAddressPage extends StatefulWidget {
  final Map<String, dynamic> registrationData;

  const RegisterAddressPage({super.key, required this.registrationData});

  @override
  State<RegisterAddressPage> createState() => _RegisterAddressPageState();
}

class _RegisterAddressPageState extends State<RegisterAddressPage> {
  final _formKey = GlobalKey<FormState>();
  final _streetController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _emergencyNameController = TextEditingController();
  final _emergencyRelController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();

  @override
  void dispose() {
    _streetController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _emergencyNameController.dispose();
    _emergencyRelController.dispose();
    _emergencyPhoneController.dispose();
    super.dispose();
  }

  String? _validateRequired(String? v, String field) {
    if (v == null || v.trim().isEmpty) return '$field is required';
    return null;
  }

  String? _validatePhone(String? v) {
    if (v == null || v.trim().isEmpty) return 'Phone number is required';
    final digits = v.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.length < 7) return 'Enter a valid phone number';
    return null;
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;

    final data = Map<String, dynamic>.from(widget.registrationData)
      ..addAll({
        'address': {
          'street': _streetController.text.trim(),
          'city': _cityController.text.trim(),
          'state': _stateController.text.trim(),
        },
        'emergencyContact': {
          'name': _emergencyNameController.text.trim(),
          'relationship': _emergencyRelController.text.trim(),
          'phone': _emergencyPhoneController.text.trim(),
        },
      });

    context.go('/register/clinical', extra: data);
  }

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.textLight3,
        letterSpacing: 0.5,
      ),
    ),
  );

  InputDecoration _inputDec(String hint, {Widget? prefix}) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(fontSize: 16, color: AppColors.textLight3),
    prefixIcon: prefix,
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
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.danger, width: 2),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
    constraints: const BoxConstraints(minHeight: 56),
  );

  Widget _rawField({
    required String label,
    required String placeholder,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    Widget? prefix,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            validator: validator,
            style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
            decoration: _inputDec(placeholder, prefix: prefix),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Gradient header ───────────────────────────────────────────
              Container(
                decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
                padding: EdgeInsets.fromLTRB(20, topPad + 16, 20, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () => context.go('/register/identity', extra: widget.registrationData),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Location & Emergency',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Used for care coordination only',
                      style: TextStyle(fontSize: 14, color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    Row(children: [
                      const Text('Step 3 of 4', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
                      const SizedBox(width: 8),
                      const Text('· Location', style: TextStyle(fontSize: 13, color: Colors.white70)),
                    ]),
                    const SizedBox(height: 10),
                    Row(
                      children: List.generate(4, (i) => Expanded(
                        child: Container(
                          height: 4,
                          margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
                          decoration: BoxDecoration(
                            color: i <= 2 ? Colors.white : Colors.white.withOpacity(0.35),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      )),
                    ),
                  ],
                ),
              ),
              // ── White card ────────────────────────────────────────────────
              Transform.translate(
                offset: const Offset(0, -16),
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 20),
                      _sectionLabel('YOUR ADDRESS'),
                      _rawField(
                        label: 'Street Address',
                        placeholder: '123 Main Street, Apt 4B',
                        controller: _streetController,
                        validator: (v) => _validateRequired(v, 'Street address'),
                      ),
                      // City + State row
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'City',
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2),
                                  ),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: _cityController,
                                    validator: (v) => _validateRequired(v, 'City'),
                                    style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
                                    decoration: _inputDec('New York'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'State / Governorate',
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2),
                                  ),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: _stateController,
                                    style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
                                    decoration: _inputDec('NY'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(color: AppColors.borderLight, height: 1),
                      const SizedBox(height: 8),
                      _sectionLabel('EMERGENCY CONTACT'),
                      _rawField(
                        label: 'Contact Name',
                        placeholder: 'Jane Doe',
                        controller: _emergencyNameController,
                        validator: (v) => _validateRequired(v, 'Contact name'),
                      ),
                      _rawField(
                        label: 'Relationship',
                        placeholder: 'Spouse, Parent, Sibling…',
                        controller: _emergencyRelController,
                      ),
                      _rawField(
                        label: 'Phone Number',
                        placeholder: '+1 (555) 000-0000',
                        controller: _emergencyPhoneController,
                        keyboardType: TextInputType.phone,
                        prefix: const Icon(Icons.phone_outlined, color: AppColors.textLight3, size: 20),
                        validator: _validatePhone,
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: GradientButton(
                          label: 'Continue →',
                          onTap: _continue,
                          margin: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
