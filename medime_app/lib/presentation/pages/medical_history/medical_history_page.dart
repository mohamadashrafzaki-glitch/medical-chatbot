import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/network/api_client.dart';
import '../../../core/di/service_locator.dart';

class MedicalHistoryPage extends StatefulWidget {
  const MedicalHistoryPage({super.key});
  @override
  State<MedicalHistoryPage> createState() => _MedicalHistoryPageState();
}

class _MedicalHistoryPageState extends State<MedicalHistoryPage> {
  List<Map<String, dynamic>> _events = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await getIt<ApiClient>().get('/medical-history');
      if (mounted) setState(() {
        _events = List<Map<String, dynamic>>.from(r.data ?? []);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
              title: const Text('Medical History', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Container(height: 1, color: AppColors.navyBorder),
              ),
            ),
            if (_loading)
              const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
            else if (_events.isEmpty)
              SliverFillRemaining(
                child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.history_rounded, size: 56, color: AppColors.textSecondary.withValues(alpha: 0.4)),
                  const SizedBox(height: 12),
                  Text('No medical history yet',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
                  const SizedBox(height: 4),
                  Text('Your visits, referrals and results will appear here.',
                      style: TextStyle(color: AppColors.textSecondary.withValues(alpha: 0.6), fontSize: 13)),
                ])),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) => _TimelineEvent(
                      event: _events[i],
                      isLast: i == _events.length - 1,
                    ),
                    childCount: _events.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimelineEvent extends StatelessWidget {
  final Map<String, dynamic> event;
  final bool isLast;
  const _TimelineEvent({required this.event, required this.isLast});

  Color get _accentColor {
    switch (event['event_type']) {
      case 'lab_result':   return const Color(0xFF0D9488);
      case 'referral':     return const Color(0xFF7C3AED);
      case 'prescription': return AppColors.accent;
      case 'followup':     return const Color(0xFFF59E0B);
      default:             return AppColors.primary;
    }
  }

  IconData get _icon {
    switch (event['event_type']) {
      case 'lab_result':   return Icons.science_rounded;
      case 'referral':     return Icons.send_rounded;
      case 'prescription': return Icons.medication_rounded;
      case 'followup':     return Icons.event_repeat_rounded;
      default:             return Icons.medical_services_outlined;
    }
  }

  String get _label {
    const m = {
      'appointment': 'Appointment', 'referral': 'Referral',
      'lab_result': 'Lab Result', 'prescription': 'Prescription', 'followup': 'Follow-up',
    };
    return m[event['event_type']] ?? (event['event_type'] ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final color = _accentColor;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 36, child: Column(children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(_icon, color: color, size: 18),
          ),
          if (!isLast)
            Expanded(child: Container(
              width: 2, margin: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(gradient: LinearGradient(
                begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [color.withValues(alpha: 0.25), Colors.transparent],
              )),
            )),
        ])),
        const SizedBox(width: 14),
        Expanded(child: Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: AppColors.navy,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.navyBorder),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 2))],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              splashColor: color.withValues(alpha: 0.08),
              onTap: event['document_url'] != null ? () {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: const Text('Opening document...'),
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: color,
                ));
              } : null,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(_label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
                    ),
                    const Spacer(),
                    Text(event['event_date'] ?? '',
                        style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ]),
                  if (event['doctor_name'] != null) ...[
                    const SizedBox(height: 8),
                    Text(event['doctor_name'].toString(),
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  ],
                  if (event['diagnosis'] != null) ...[
                    const SizedBox(height: 4),
                    Text(event['diagnosis'].toString(),
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                  if (event['notes'] != null) ...[
                    const SizedBox(height: 4),
                    Text(event['notes'].toString(),
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary.withValues(alpha: 0.7)),
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                  if (event['document_url'] != null) ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      Icon(Icons.picture_as_pdf_rounded, size: 14, color: color),
                      const SizedBox(width: 4),
                      Text('View Document',
                          style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500)),
                    ]),
                  ],
                ]),
              ),
            ),
          ),
        )),
      ]),
    );
  }
}
