import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/network/api_client.dart';

// Design tokens — Screen 24 "Medication Refill"
const _kPrimary  = Color(0xFF0D9488);
const _kTeal     = Color(0xFF00C9A7);
const _kBlue     = Color(0xFF1A7FFF);
const _kGrad     = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF00C9A7), Color(0xFF1A7FFF)],
);
const _kBg       = Color(0xFFF0F4F8);
const _kSurface  = Color(0xFFFFFFFF);
const _kText     = Color(0xFF111827);
const _kText2    = Color(0xFF374151);
const _kText3    = Color(0xFF6B7280);
const _kBorder   = Color(0xFFE2E8F0);
const _kDanger   = Color(0xFFEF4444);
const _kSuccess  = Color(0xFF10B981);
const _kWarn     = Color(0xFFF59E0B);

class MedicationRefillPage extends StatefulWidget {
  final String medicationId;
  final String medicationName;
  final String dosage;
  final int daysRemaining;

  const MedicationRefillPage({
    super.key,
    required this.medicationId,
    required this.medicationName,
    required this.dosage,
    required this.daysRemaining,
  });

  @override
  State<MedicationRefillPage> createState() => _MedicationRefillPageState();
}

class _MedicationRefillPageState extends State<MedicationRefillPage> {
  final _api = getIt<ApiClient>();
  final _addressController = TextEditingController();
  final _notesController   = TextEditingController();

  List<Map<String, dynamic>> _pharmacies = [];
  String? _selectedPharmacyId;
  bool _loadingPharmacies = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadPharmacies();
  }

  @override
  void dispose() {
    _addressController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadPharmacies() async {
    try {
      final res = await _api.get('/pharmacy/nearby');
      final data = res.data;
      final list = (data is List ? data : (data['pharmacies'] as List? ?? []));
      setState(() {
        _pharmacies = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        if (_pharmacies.isNotEmpty) _selectedPharmacyId = _pharmacies.first['id']?.toString();
      });
    } catch (_) {
      // non-fatal — user can still submit without pharmacy selection
    } finally {
      if (mounted) setState(() => _loadingPharmacies = false);
    }
  }

  Future<void> _submit() async {
    final address = _addressController.text.trim();
    if (address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a delivery address')));
      return;
    }

    setState(() => _submitting = true);
    try {
      await _api.post('/medications/refill', data: {
        'medicationId': widget.medicationId,
        'address':      address,
        'notes':        _notesController.text.trim(),
        if (_selectedPharmacyId != null) 'pharmacyId': _selectedPharmacyId,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Refill request submitted successfully!'),
            backgroundColor: _kSuccess,
          ),
        );
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to submit refill request. Please try again.'),
            backgroundColor: _kDanger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final remainingColor = widget.daysRemaining < 7 ? _kWarn : _kSuccess;

    return Scaffold(
      backgroundColor: _kBg,
      body: Column(
        children: [
          // ── Gradient header ─────────────────────────────────────────────
          Container(
            decoration: const BoxDecoration(gradient: _kGrad),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 16, 20),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => context.pop(),
                    ),
                    const Expanded(
                      child: Text(
                        'Request Refill',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── Scrollable body ─────────────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Medication summary card ────────────────────────────
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _kSurface,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.06),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              gradient: _kGrad,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.medication, color: Colors.white, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.medicationName,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: _kText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.dosage,
                                  style: const TextStyle(fontSize: 14, color: _kText2),
                                ),
                              ],
                            ),
                          ),
                        ]),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: remainingColor.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(
                              widget.daysRemaining < 7
                                  ? Icons.warning_amber_rounded
                                  : Icons.check_circle_outline,
                              size: 15,
                              color: remainingColor,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Remaining: ${widget.daysRemaining} day${widget.daysRemaining == 1 ? '' : 's'}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: remainingColor,
                              ),
                            ),
                          ]),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ── Delivery address ───────────────────────────────────
                  const Text(
                    'Delivery Address',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _kText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 56,
                    decoration: BoxDecoration(
                      color: _kSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _kBorder, width: 1.5),
                    ),
                    child: TextField(
                      controller: _addressController,
                      style: const TextStyle(fontSize: 14, color: _kText),
                      decoration: InputDecoration(
                        hintText: 'Enter your delivery address',
                        hintStyle: const TextStyle(fontSize: 14, color: _kText3),
                        prefixIcon: const Icon(Icons.location_on_outlined, color: _kText3, size: 20),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Notes for pharmacist ───────────────────────────────
                  const Text(
                    'Notes for Pharmacist',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _kText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 120,
                    decoration: BoxDecoration(
                      color: _kSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _kBorder, width: 1.5),
                    ),
                    child: TextField(
                      controller: _notesController,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      style: const TextStyle(fontSize: 14, color: _kText),
                      decoration: const InputDecoration(
                        hintText: 'Any special instructions or notes…',
                        hintStyle: TextStyle(fontSize: 14, color: _kText3),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.all(14),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Preferred pharmacy ─────────────────────────────────
                  const Text(
                    'Preferred Pharmacy',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _kText,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _loadingPharmacies
                      ? const SizedBox(
                          height: 40,
                          child: Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _kPrimary,
                              ),
                            ),
                          ),
                        )
                      : _pharmacies.isEmpty
                          ? Text(
                              'No nearby pharmacies found',
                              style: TextStyle(fontSize: 13, color: _kText3),
                            )
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: _pharmacies.map((pharmacy) {
                                  final id       = pharmacy['id']?.toString() ?? '';
                                  final name     = pharmacy['name']?.toString() ?? 'Pharmacy';
                                  final selected = _selectedPharmacyId == id;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: GestureDetector(
                                      onTap: () => setState(() => _selectedPharmacyId = id),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 180),
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: selected ? _kPrimary : _kSurface,
                                          borderRadius: BorderRadius.circular(20),
                                          border: Border.all(
                                            color: selected ? _kPrimary : _kBorder,
                                            width: 1.5,
                                          ),
                                          boxShadow: selected
                                              ? [BoxShadow(
                                                  color: _kPrimary.withOpacity(0.25),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                )]
                                              : null,
                                        ),
                                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                                          Icon(
                                            Icons.local_pharmacy,
                                            size: 14,
                                            color: selected ? Colors.white : _kText3,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            name,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: selected ? Colors.white : _kText2,
                                            ),
                                          ),
                                        ]),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),

          // ── Submit button ────────────────────────────────────────────────
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              12 + MediaQuery.of(context).padding.bottom,
            ),
            decoration: BoxDecoration(
              color: _kSurface,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 8,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: _submitting ? null : _kGrad,
                  color: _submitting ? _kBorder : null,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    disabledBackgroundColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _submitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Submit Refill Request',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
