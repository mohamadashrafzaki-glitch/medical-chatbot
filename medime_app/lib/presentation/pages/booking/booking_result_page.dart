import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/widgets.dart';

enum BookingResultType { success, conflict, slotConflict, error }

class BookingResultPage extends StatefulWidget {
  final BookingResultType result;
  final String? confirmationId;
  final String? doctorName;
  final String? date;
  final String? time;
  final String? errorMessage;

  const BookingResultPage({
    super.key,
    required this.result,
    this.confirmationId,
    this.doctorName,
    this.date,
    this.time,
    this.errorMessage,
  });

  @override
  State<BookingResultPage> createState() => _BookingResultPageState();
}

class _BookingResultPageState extends State<BookingResultPage> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Column(
        children: [
          // ── Gradient header with centered checkmark ──────────────────────
          Container(
            decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.of(context).padding.top + 28,
              20,
              32,
            ),
            width: double.infinity,
            child: Column(
              children: [
                // Checkmark circle
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.20),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Text(
                      '✓',
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.t('appointmentRequested'),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.t('pendingDoctorConfirmation'),
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.white70,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          // ── Scrollable body ──────────────────────────────────────────────
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(top: 20, bottom: 40),
              children: [
                // Details card
                AppCard(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'APPOINTMENT DETAILS',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textLight3,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _DetailRow(
                        label: 'Booking ID',
                        value: widget.confirmationId ?? 'N/A',
                        valueColor: AppColors.primary,
                        isLast: false,
                      ),
                      _DetailRow(
                        label: 'Doctor',
                        value: widget.doctorName ?? 'N/A',
                        isLast: false,
                      ),
                      _DetailRow(
                        label: 'Date & Time',
                        value: _formatDateTime(widget.date, widget.time),
                        isLast: false,
                      ),
                      const _DetailRow(
                        label: 'Location',
                        value: 'MediMe Clinic',
                        isLast: true,
                      ),
                    ],
                  ),
                ),
                // DoctorBot hint
                AppCard(
                  variant: AppCardVariant.success,
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('🤖', style: TextStyle(fontSize: 20)),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'DoctorBot can help you prepare for your appointment. Ask it about what to expect and how to get ready.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF065F46),
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                GradientButton(
                  label: l10n.t('viewDetails'),
                  onTap: () => context.go('/appointments'),
                  height: 54,
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  fontSize: 16,
                ),
                const SizedBox(height: 10),
                OutlineButtonWidget(
                  label: l10n.t('back'),
                  onTap: () => context.go('/'),
                  height: 50,
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(String? date, String? time) {
    if (date != null && time != null) return '$date · $time';
    if (date != null) return date;
    return 'N/A';
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Detail row with border-bottom except last
// ─────────────────────────────────────────────────────────────────────────────

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool isLast;

  const _DetailRow({
    required this.label,
    required this.value,
    this.valueColor,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: isLast
          ? null
          : const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.borderLight),
              ),
            ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textLight3,
            ),
          ),
          const SizedBox(width: 12),
          // Long values (e.g. the booking-ID UUID) must wrap/ellipsize rather
          // than overflow the row.
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: valueColor ?? AppColors.textLight1,
                fontFeatures: valueColor != null
                    ? const [FontFeature.tabularFigures()]
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
