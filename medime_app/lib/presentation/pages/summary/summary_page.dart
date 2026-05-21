import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/color_extensions.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/models/chat_summary_dto.dart';
import '../../../data/repositories/auth_repository.dart';

class SummaryPage extends StatefulWidget {
  const SummaryPage({super.key});
  @override State<SummaryPage> createState() => _SummaryPageState();
}

class _SummaryPageState extends State<SummaryPage> {
  final _chatRepo = getIt<ChatRepository>();
  List<ChatSummaryDto> _summaries = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try { _summaries = await _chatRepo.getSummaries(); } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.t('mySummaryTitle'))),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _summaries.isEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.summarize, size: 64, color: context.appOnSurfaceDim),
              const SizedBox(height: 16),
              Text(l.t('noSummaries'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text(l.t('chatFirstThenSummary'),
                style: TextStyle(color: context.appOnSurfaceMuted), textAlign: TextAlign.center),
            ])))
          : ListView.builder(padding: const EdgeInsets.all(16), itemCount: _summaries.length,
            itemBuilder: (_, i) {
              final s = _summaries[i];
              return Container(
                margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)]),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.title ?? 'Summary', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  if (s.symptoms != null) _SummaryItem(label: 'Symptoms', value: s.symptoms!, color: AppColors.warning),
                  if (s.recommendations != null) _SummaryItem(label: 'Recs', value: s.recommendations!, color: AppColors.success),
                  if (s.alertMessage != null) _SummaryItem(label: 'Action', value: s.alertMessage!, color: AppColors.error),
                ]),
              );
            }),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final String label, value; final Color color;
  const _SummaryItem({required this.label, required this.value, required this.color});
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 8),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), margin: const EdgeInsetsDirectional.only(end: 8, top: 2),
        decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
        child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color))),
      Expanded(child: Text(value, style: TextStyle(fontSize: 13, color: context.appOnSurfaceMuted, height: 1.4))),
    ]));
}
