import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/repositories/auth_repository.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});
  @override State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final _reportRepo = getIt<ReportRepository>();
  List _reports = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try { _reports = await _reportRepo.getReports(); } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Doctor Reports'), actions: [
        IconButton(icon: const Icon(Icons.upload_file), onPressed: () {}),
      ]),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _reports.isEmpty ? const Center(child: Text('No reports found'))
        : ListView.builder(padding: const EdgeInsets.all(16), itemCount: _reports.length,
          itemBuilder: (_, i) {
            final r = _reports[i];
            return GestureDetector(
              onTap: () => context.go('/report/${r['id']}'),
              child: Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)]),
                child: Row(children: [
                  Container(width: 4, height: 60, decoration: BoxDecoration(
                    color: AppColors.secondary, borderRadius: BorderRadius.circular(2))),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                    const SizedBox(height: 4),
                    Text(r['doctor_name'] ?? '', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                    Text(r['report_date'] ?? '', style: TextStyle(fontSize: 12, color: AppColors.textLight)),
                  ])),
                  const Icon(Icons.chevron_right, color: AppColors.textLight),
                ]),
              ),
            );
          }),
    );
  }
}

class ReportDetailPage extends StatefulWidget {
  final String reportId;
  const ReportDetailPage({super.key, required this.reportId});
  @override State<ReportDetailPage> createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends State<ReportDetailPage> {
  final _reportRepo = getIt<ReportRepository>();
  Map<String, dynamic>? _report;
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try { _report = await _reportRepo.getReportDetail(widget.reportId); } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_report == null) return const Scaffold(body: Center(child: Text('Report not found')));
    final r = _report!;
    return Scaffold(
      appBar: AppBar(title: Text(r['title'] ?? 'Report')),
      body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(r['doctor_name'] ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        Text('${r['location'] ?? ''} · ${r['report_date'] ?? ''}', style: TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 20),
        _Section(title: 'Reported Symptoms', content: r['symptoms'] ?? 'None'),
        _Section(title: 'Diagnosis', content: r['diagnosis'] ?? 'None'),
        if (r['medications'] != null) ...[
          const Text('Treatment Plan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          ...(r['medications'] as List).where((m) => m != null).map((m) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(children: [const Icon(Icons.medication, size: 16, color: AppColors.primary), const SizedBox(width: 8), Expanded(child: Text(m.toString()))]),
          )),
        ],
        const SizedBox(height: 20),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(icon: const Icon(Icons.share), label: const Text('Share Report'), onPressed: () {})),
      ])),
    );
  }
}

class _Section extends StatelessWidget {
  final String title, content;
  const _Section({required this.title, required this.content});
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      Text(content, style: TextStyle(color: AppColors.textSecondary, height: 1.5)),
    ]));
}
