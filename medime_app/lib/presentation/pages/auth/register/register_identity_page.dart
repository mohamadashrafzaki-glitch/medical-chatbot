import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../widgets/widgets.dart';

enum _BiologicalSex { male, female, other }

class RegisterIdentityPage extends StatefulWidget {
  final Map<String, dynamic> registrationData;

  const RegisterIdentityPage({super.key, required this.registrationData});

  @override
  State<RegisterIdentityPage> createState() => _RegisterIdentityPageState();
}

class _RegisterIdentityPageState extends State<RegisterIdentityPage> {
  final _formKey = GlobalKey<FormState>();
  final _dobController = TextEditingController();
  final _phoneController = TextEditingController();
  final _nationalIdController = TextEditingController();
  _BiologicalSex? _selectedSex;
  String? _sexError;

  @override
  void dispose() {
    _dobController.dispose();
    _phoneController.dispose();
    _nationalIdController.dispose();
    super.dispose();
  }

  String? _validatePhone(String? v) {
    if (v == null || v.trim().isEmpty) return 'Phone number is required';
    final digits = v.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.length < 7) return 'Enter a valid phone number';
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 25),
      firstDate: DateTime(1920),
      lastDate: DateTime(now.year - 5),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _dobController.text =
            '${picked.day.toString().padLeft(2, '0')} / ${picked.month.toString().padLeft(2, '0')} / ${picked.year}';
      });
    }
  }

  void _continue() {
    // Validate sex separately (not a form field)
    if (_selectedSex == null) {
      setState(() => _sexError = 'Please select biological sex');
    } else {
      setState(() => _sexError = null);
    }
    if (!_formKey.currentState!.validate() || _selectedSex == null) return;

    final data = Map<String, dynamic>.from(widget.registrationData)
      ..addAll({
        'dateOfBirth': _dobController.text,
        'biologicalSex': _selectedSex!.name,
        'phone': _phoneController.text.trim(),
        'nationalId': _nationalIdController.text.trim(),
      });

    context.go('/register/address', extra: data);
  }

  Widget _sexButton(_BiologicalSex sex, String label) {
    final selected = _selectedSex == sex;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() { _selectedSex = sex; _sexError = null; }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 44,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary.withOpacity(0.08) : AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.borderLight,
              width: selected ? 2 : 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.primary : AppColors.textLight2,
            ),
          ),
        ),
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
                      onTap: () => context.go('/register/verify', extra: widget.registrationData),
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
                      'Your Identity',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Secure · Encrypted at rest',
                      style: TextStyle(fontSize: 14, color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    Row(children: [
                      const Text('Step 2 of 4', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
                      const SizedBox(width: 8),
                      const Text('· Identity', style: TextStyle(fontSize: 13, color: Colors.white70)),
                    ]),
                    const SizedBox(height: 10),
                    Row(
                      children: List.generate(4, (i) => Expanded(
                        child: Container(
                          height: 4,
                          margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
                          decoration: BoxDecoration(
                            color: i <= 1 ? Colors.white : Colors.white.withOpacity(0.35),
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
                      const SizedBox(height: 28),
                      // Date of Birth
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Date of Birth',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2),
                            ),
                            const SizedBox(height: 6),
                            GestureDetector(
                              onTap: _pickDate,
                              child: AbsorbPointer(
                                child: TextFormField(
                                  controller: _dobController,
                                  validator: (v) => (v == null || v.isEmpty) ? 'Date of birth is required' : null,
                                  style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
                                  decoration: InputDecoration(
                                    hintText: 'DD / MM / YYYY',
                                    hintStyle: const TextStyle(fontSize: 16, color: AppColors.textLight3),
                                    suffixIcon: const Icon(Icons.calendar_today_outlined, color: AppColors.textLight3, size: 18),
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
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Biological Sex selector
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Biological Sex',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _sexButton(_BiologicalSex.male, 'Male'),
                                const SizedBox(width: 8),
                                _sexButton(_BiologicalSex.female, 'Female'),
                                const SizedBox(width: 8),
                                _sexButton(_BiologicalSex.other, 'Other'),
                              ],
                            ),
                            if (_sexError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _sexError!,
                                style: const TextStyle(fontSize: 12, color: AppColors.danger),
                              ),
                            ],
                          ],
                        ),
                      ),
                      // Phone field
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Phone Number',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              validator: _validatePhone,
                              style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
                              decoration: InputDecoration(
                                hintText: '+1 (555) 000-0000',
                                hintStyle: const TextStyle(fontSize: 16, color: AppColors.textLight3),
                                prefixIcon: const Icon(Icons.phone_outlined, color: AppColors.textLight3, size: 20),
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
                              ),
                            ),
                          ],
                        ),
                      ),
                      // National ID with ENCRYPTED badge
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  'National ID / Passport',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textLight2),
                                ),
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
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _nationalIdController,
                              style: const TextStyle(fontSize: 16, color: AppColors.textLight1),
                              decoration: InputDecoration(
                                hintText: 'ID number or passport number',
                                hintStyle: const TextStyle(fontSize: 16, color: AppColors.textLight3),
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
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                                constraints: const BoxConstraints(minHeight: 56),
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Row(
                              children: [
                                Icon(Icons.lock_outline_rounded, size: 12, color: AppColors.textLight3),
                                SizedBox(width: 4),
                                Text(
                                  'Stored encrypted with AES-256. Never shared without consent.',
                                  style: TextStyle(fontSize: 11, color: AppColors.textLight3),
                                ),
                              ],
                            ),
                          ],
                        ),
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
