import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/repositories/auth_repository.dart';

/// Approver-side (existing-device) prompt. Surfaced when this device receives a
/// `login_approval_requested` event (FCM data message OR Socket.IO). Shows the
/// requesting ip / device / time and lets the user Approve or Deny via the
/// authenticated [AuthRepository]. Result is reported with a snackbar.
///
/// Safe to call from anywhere with a [BuildContext] that has a Navigator and a
/// ScaffoldMessenger above it. No-ops silently if [approvalId] is empty.
Future<void> showLoginApprovalPrompt(
  BuildContext context, {
  required String approvalId,
  String? ip,
  String? userAgent,
  String? createdAt,
}) async {
  if (approvalId.isEmpty) return;
  final l10n = AppLocalizations.of(context);
  // Capture the messenger before the await so we don't touch `context` across
  // the async gap after the dialog closes.
  final messenger = ScaffoldMessenger.maybeOf(context);

  final approved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.surfaceLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(Icons.verified_user_outlined, color: AppColors.primary, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.t('newSignInTitle'),
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textLight1),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.t('newSignInBody'),
            style: const TextStyle(fontSize: 14, color: AppColors.textLight3, height: 1.5),
          ),
          const SizedBox(height: 14),
          if (userAgent != null && userAgent.isNotEmpty)
            _DetailRow(icon: Icons.devices_outlined, label: userAgent),
          if (ip != null && ip.isNotEmpty)
            _DetailRow(icon: Icons.public, label: ip),
          if (createdAt != null && createdAt.isNotEmpty)
            _DetailRow(icon: Icons.schedule, label: createdAt),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            l10n.t('deny'),
            style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(
            l10n.t('approve'),
            style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );

  if (approved == null) return; // dialog dismissed without a choice
  final repo = GetIt.I<AuthRepository>();
  try {
    if (approved) {
      await repo.approveLogin(approvalId);
    } else {
      await repo.denyLogin(approvalId);
    }
    messenger?.showSnackBar(SnackBar(
      content: Text(approved ? l10n.t('signInApproved') : l10n.t('signInDenied')),
      backgroundColor: approved ? AppColors.primary : AppColors.danger,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  } catch (e) {
    messenger?.showSnackBar(SnackBar(
      content: Text(parseApiError(e)),
      backgroundColor: AppColors.danger,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  const _DetailRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.textLight3),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                  fontSize: 13, color: AppColors.textLight1, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
