import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:url_launcher/url_launcher.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/medical_history/medical_history_bloc.dart';

// ── Shared helpers ────────────────────────────────────────────────────────────

String _str(Map<String, dynamic> e, List<String> keys, {String fallback = ''}) {
  for (final k in keys) {
    final v = e[k];
    if (v != null && v.toString().trim().isNotEmpty) return v.toString();
  }
  return fallback;
}

List<String> _strList(dynamic v) {
  if (v is List) {
    return v
        .map((e) => e?.toString().trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
  }
  return const [];
}

Future<void> _showSheet(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surfaceLight,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: builder,
  );
}

Widget _sheetBody(BuildContext ctx, String title, List<Widget> children) {
  return Padding(
    padding: EdgeInsetsDirectional.fromSTEB(
        20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(ctx).size.height * 0.75,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textLight1)),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textLight3)),
          const SizedBox(height: 2),
          Text(value,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textLight1)),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  const _Badge({required this.text, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

// ── Prescription detail ───────────────────────────────────────────────────────

void showPrescriptionDetailSheet(BuildContext context, Map<String, dynamic> e) {
  final items = (e['items'] as List? ?? const [])
      .whereType<Map>()
      .map((m) => Map<String, dynamic>.from(m))
      .toList();

  _showSheet(context, (ctx) {
    final l10n = AppLocalizations.of(ctx);
    return _sheetBody(ctx, l10n.t('prescriptionDetails'), [
      _DetailRow(label: l10n.t('diagnosisLabel'), value: _str(e, ['diagnosis'])),
      _DetailRow(label: l10n.t('doctorLabel'), value: _str(e, ['doctor_name'])),
      _DetailRow(label: l10n.t('dateLabel'), value: _str(e, ['date', 'created_at'])),
      _DetailRow(label: l10n.t('symptomsLabel'), value: _str(e, ['symptoms', 'notes'])),
      const SizedBox(height: 4),
      Text(l10n.t('prescribedItems'),
          style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textLight2)),
      const SizedBox(height: 8),
      if (items.isEmpty)
        Text(l10n.t('noItemsListed'),
            style: const TextStyle(fontSize: 13, color: AppColors.textLight3))
      else
        for (final item in items) _PrescriptionItemTile(item: item),
    ]);
  });
}

class _PrescriptionItemTile extends StatelessWidget {
  final Map<String, dynamic> item;
  const _PrescriptionItemTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final detailParts = [
      _str(item, ['dosage']),
      _str(item, ['frequency']),
      _str(item, ['duration']),
    ].where((s) => s.isNotEmpty).join(' • ');
    final instructions = _str(item, ['instructions']);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_str(item, ['name'], fallback: 'Medication'),
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textLight1)),
          if (detailParts.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(detailParts,
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textLight2)),
          ],
          if (instructions.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(instructions,
                style: const TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: AppColors.textLight3)),
          ],
        ],
      ),
    );
  }
}

// ── Lab result detail ─────────────────────────────────────────────────────────

void showLabResultDetailSheet(BuildContext context, Map<String, dynamic> e) {
  final docUrl = _str(e, ['documentUrl', 'document_url']);
  final title = _str(e, ['title']);
  final doctorId = _str(e, ['doctor_id']);
  final doctorName = _str(e, ['doctor_name']);
  final items = (e['items'] as List? ?? const [])
      .whereType<Map>()
      .map((m) => Map<String, dynamic>.from(m))
      .toList();

  _showSheet(context, (ctx) {
    final l10n = AppLocalizations.of(ctx);
    return _sheetBody(ctx, l10n.t('labResultDetails'), [
      if (title.isNotEmpty) ...[
        Text(title,
            style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textLight1)),
        const SizedBox(height: 12),
      ],
      _DetailRow(label: l10n.t('doctorLabel'), value: doctorName),
      _DetailRow(label: l10n.t('dateLabel'), value: _str(e, ['date', 'created_at'])),
      _DetailRow(label: l10n.t('notesLabel'), value: _str(e, ['notes'])),
      if (items.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(l10n.t('testResults'),
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textLight2)),
        const SizedBox(height: 8),
        for (final item in items) _LabItemTile(item: item),
      ],
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          icon: const Icon(Icons.event_available, size: 18),
          label: Text(l10n.t('scheduleFollowUp')),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () {
            Navigator.of(ctx).pop(); // close the sheet first
            if (doctorId.isNotEmpty) {
              context.push('/book/slot', extra: {
                'doctorId': doctorId,
                'doctorName': doctorName.isNotEmpty ? doctorName : 'Doctor',
                'specialty': '',
              });
            } else {
              context.push('/booking'); // walk-in: no referring doctor
            }
          },
        ),
      ),
      if (docUrl.isNotEmpty) ...[
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.open_in_new, size: 18),
            label: Text(l10n.t('openDocument')),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: () async {
              final uri = Uri.tryParse(docUrl);
              final ok = uri != null &&
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
              if (!ok && ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text(parseApiError(Exception('Could not open document')))),
                );
              }
            },
          ),
        ),
      ],
    ]);
  });
}

class _LabItemTile extends StatelessWidget {
  final Map<String, dynamic> item;
  const _LabItemTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final name = _str(item, ['testName', 'test_name'], fallback: 'Test');
    final value = _str(item, ['value']);
    final unit = _str(item, ['unit']);
    final range = _str(item, ['referenceRange', 'reference_range']);
    final flag = _str(item, ['flag'], fallback: 'normal').toLowerCase();
    final isAbnormal = flag.isNotEmpty && flag != 'normal';
    final flagColor = (flag == 'critical' || flag == 'high' || flag == 'low')
        ? AppColors.danger
        : (isAbnormal ? AppColors.warn : AppColors.primary);
    final valueLine = [value, unit].where((s) => s.isNotEmpty).join(' ');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(name,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textLight1)),
              ),
              if (isAbnormal)
                _Badge(
                  text: flag.toUpperCase(),
                  bg: const Color(0x1FEF4444),
                  fg: flagColor,
                ),
            ],
          ),
          if (valueLine.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(valueLine,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isAbnormal ? flagColor : AppColors.textLight1)),
          ],
          if (range.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text('Ref: $range',
                style: const TextStyle(fontSize: 12, color: AppColors.textLight3)),
          ],
        ],
      ),
    );
  }
}

// ── Referral detail + change-lab flow ─────────────────────────────────────────

void showReferralDetailSheet(BuildContext context, Map<String, dynamic> e) {
  // Captured from the page context — the sheet route sits outside the
  // page's BlocProvider scope.
  final bloc = context.read<MedHistoryBloc>();
  final referralId = _str(e, ['id', 'referral_id']);
  final currentLabId = _str(e, ['to_lab_id']);
  final tests = _strList(e['tests']);
  final type = _str(e, ['type', 'referral_type'], fallback: 'lab');
  final urgency = _str(e, ['urgency']);
  final labName = _str(e, ['lab_name']);
  final labCity = _str(e, ['lab_city']);

  _showSheet(context, (ctx) {
    final l10n = AppLocalizations.of(ctx);
    return _sheetBody(ctx, l10n.t('referralDetails'), [
      Wrap(
        spacing: 8,
        children: [
          _Badge(
            text: type.toUpperCase(),
            bg: AppColors.blue.withValues(alpha: 0.12),
            fg: AppColors.blue,
          ),
          if (urgency.isNotEmpty)
            _Badge(
              text: urgency.toUpperCase(),
              bg: AppColors.warn.withValues(alpha: 0.12),
              fg: AppColors.warn,
            ),
        ],
      ),
      const SizedBox(height: 14),
      _DetailRow(label: l10n.t('reasonLabel'), value: _str(e, ['reason'])),
      _DetailRow(label: l10n.t('doctorLabel'), value: _str(e, ['doctor_name'])),
      _DetailRow(label: l10n.t('dateLabel'), value: _str(e, ['date', 'created_at'])),
      if (tests.isNotEmpty) ...[
        Text(l10n.t('requestedTests'),
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textLight3)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in tests)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.bgLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Text(t,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textLight2)),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      _DetailRow(
        label: l10n.t('currentLab'),
        value: [labName, labCity].where((s) => s.isNotEmpty).join(' — '),
      ),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.swap_horiz, size: 18),
          label: Text(l10n.t('changeLab')),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
          onPressed: () {
            Navigator.of(ctx).pop();
            showLabPickerSheet(
              context,
              bloc: bloc,
              referralId: referralId,
              currentLabId: currentLabId,
            );
          },
        ),
      ),
    ]);
  });
}

/// Lab directory picker. Visible for testing; production entry is the
/// referral sheet's "Change Lab" button.
void showLabPickerSheet(
  BuildContext pageContext, {
  required MedHistoryBloc bloc,
  required String referralId,
  required String currentLabId,
}) {
  final repo = GetIt.I<UserRepository>();

  _showSheet(pageContext, (ctx) {
    final l10n = AppLocalizations.of(ctx);
    return _sheetBody(ctx, l10n.t('selectLab'), [
      FutureBuilder<List<Map<String, dynamic>>>(
        future: repo.getLabDirectory(),
        builder: (fCtx, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(parseApiError(snap.error!),
                  style: const TextStyle(
                      fontSize: 14, color: AppColors.danger)),
            );
          }
          final labs = snap.data ?? const [];
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final lab in labs)
                _LabTile(
                  lab: lab,
                  isCurrent: lab['id']?.toString() == currentLabId,
                  onSelected: () => _confirmAndChangeLab(
                    pageContext: pageContext,
                    pickerContext: ctx,
                    bloc: bloc,
                    repo: repo,
                    referralId: referralId,
                    lab: lab,
                  ),
                ),
            ],
          );
        },
      ),
    ]);
  });
}

class _LabTile extends StatelessWidget {
  final Map<String, dynamic> lab;
  final bool isCurrent;
  final VoidCallback onSelected;
  const _LabTile({
    required this.lab,
    required this.isCurrent,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      _str(lab, ['city']),
      _str(lab, ['address']),
    ].where((s) => s.isNotEmpty).join(' • ');

    return GestureDetector(
      onTap: isCurrent ? null : onSelected,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isCurrent
              ? AppColors.primary.withValues(alpha: 0.08)
              : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isCurrent ? AppColors.primary : AppColors.borderLight,
            width: isCurrent ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_str(lab, ['name'], fallback: 'Lab'),
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textLight1)),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textLight3)),
                  ],
                ],
              ),
            ),
            if (isCurrent)
              const Icon(Icons.check_circle,
                  color: AppColors.primary, size: 20),
          ],
        ),
      ),
    );
  }
}

// ── Follow-up detail ──────────────────────────────────────────────────────────

void showFollowupDetailSheet(BuildContext context, Map<String, dynamic> e) {
  final doctorName = [_str(e, ['first_name']), _str(e, ['last_name'])]
      .where((s) => s.isNotEmpty)
      .join(' ')
      .trim();
  final doctorLabel = doctorName.isEmpty ? '' : 'Dr. $doctorName';
  final rawDate = _str(e, ['fire_at']);
  final parsed = DateTime.tryParse(rawDate);
  final dateLabel =
      parsed == null ? rawDate : DateFormat('EEE, MMM d, yyyy').format(parsed.toLocal());

  _showSheet(context, (ctx) {
    final l10n = AppLocalizations.of(ctx);
    return _sheetBody(ctx, l10n.t('followUpDetails'), [
      _DetailRow(label: l10n.t('followUpDetails'), value: l10n.t('followUpRecommended')),
      _DetailRow(label: l10n.t('doctorLabel'), value: doctorLabel),
      _DetailRow(label: l10n.t('dateLabel'), value: dateLabel),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          icon: const Icon(Icons.event_available, size: 18),
          label: Text(l10n.t('scheduleFollowUp')),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () {
            Navigator.of(ctx).pop();
            context.push('/booking');
          },
        ),
      ),
    ]);
  });
}

Future<void> _confirmAndChangeLab({
  required BuildContext pageContext,
  required BuildContext pickerContext,
  required MedHistoryBloc bloc,
  required UserRepository repo,
  required String referralId,
  required Map<String, dynamic> lab,
}) async {
  final l10n = AppLocalizations.of(pickerContext);
  final labName = _str(lab, ['name'], fallback: 'Lab');

  final confirmed = await showDialog<bool>(
    context: pickerContext,
    builder: (dCtx) => AlertDialog(
      backgroundColor: AppColors.surfaceLight,
      title: Text(l10n.t('changeLab'),
          style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textLight1)),
      content: Text('${l10n.t('sendReferralTo')} $labName?',
          style:
              const TextStyle(fontSize: 14, color: AppColors.textLight2)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dCtx).pop(false),
          child: Text(l10n.t('cancel'),
              style: const TextStyle(color: AppColors.textLight3)),
        ),
        TextButton(
          onPressed: () => Navigator.of(dCtx).pop(true),
          child: Text(l10n.t('confirm'),
              style: const TextStyle(
                  color: AppColors.primary, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  if (confirmed != true) return;

  try {
    final res = await repo.changeReferralDestination(
      referralId: referralId,
      labId: _str(lab, ['id']),
    );
    final newLabName = (res['labName'] ?? labName).toString();
    if (pickerContext.mounted) Navigator.of(pickerContext).pop();
    bloc.add(LoadMedicalHistory());
    if (pageContext.mounted) {
      ScaffoldMessenger.of(pageContext).showSnackBar(
        SnackBar(content: Text('${AppLocalizations.of(pageContext).t('labChangedTo')} $newLabName')),
      );
    }
  } catch (err) {
    // 409 (no longer modifiable) / 400 (invalid lab) surface the backend
    // message via parseApiError.
    if (pageContext.mounted) {
      ScaffoldMessenger.of(pageContext).showSnackBar(
        SnackBar(content: Text(parseApiError(err))),
      );
    }
  }
}
