import 'package:flutter/material.dart';
import '../../../core/network/api_client.dart';
import '../../../core/di/service_locator.dart';
import '../../widgets/widgets.dart';

// Design tokens (HTML spec)
const _kPrimary   = Color(0xFF0D9488);
const _kText      = Color(0xFF111827);
const _kText2     = Color(0xFF374151);
const _kText3     = Color(0xFF6B7280);
const _kBorder    = Color(0xFFE2E8F0);
const _kSurface   = Color(0xFFFFFFFF);
const _kBg        = Color(0xFFF0F4F8);
const _kSuccess   = Color(0xFF10B981);
const _kWarn      = Color(0xFFF59E0B);
const _kBlue      = Color(0xFF1A7FFF);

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
      backgroundColor: _kBg,
      body: RefreshIndicator(
        color: _kPrimary,
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Gradient header matching HTML .grad-hdr
            SliverAppBar(
              pinned: true,
              expandedHeight: 80,
              backgroundColor: _kPrimary,
              foregroundColor: Colors.white,
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF0D9488), Color(0xFF1A7FFF)],
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 48, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: const [
                      Text('Medical History',
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: -0.3)),
                      SizedBox(height: 2),
                      Text('Your complete health timeline',
                          style: TextStyle(
                              fontSize: 13,
                              color: Colors.white70)),
                    ],
                  ),
                ),
              ),
            ),
            if (_loading)
              const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator(color: _kPrimary)))
            else if (_events.isEmpty)
              const SliverFillRemaining(
                child: AppEmptyState(
                  icon: Icons.history_rounded,
                  title: 'No medical history yet',
                  subtitle: 'Your visits, referrals and results will appear here.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) => _TimelineItem(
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

/// Maps event_type → dot color matching HTML spec color tokens.
Color _dotColor(String? type) {
  switch (type) {
    case 'lab_result':   return _kPrimary;
    case 'appointment':  return _kPrimary;
    case 'referral':     return _kBlue;
    case 'prescription': return _kWarn;
    case 'followup':     return _kBlue;
    default:             return _kSuccess;
  }
}

/// Human-readable label for each event type.
String _eventLabel(String? type) {
  const m = {
    'appointment':  'Appointment',
    'referral':     'Referral',
    'lab_result':   'Lab Result',
    'prescription': 'Prescription',
    'followup':     'Follow-up',
  };
  return m[type] ?? (type ?? 'Event');
}

/// Builds a description line from available event fields.
String _buildDescription(Map<String, dynamic> e) {
  final parts = <String>[];
  if (e['diagnosis'] != null)   parts.add(e['diagnosis'].toString());
  if (e['notes'] != null)       parts.add(e['notes'].toString());
  if (e['doctor_name'] != null) parts.add('Dr. ${e['doctor_name']}');
  return parts.join(' · ');
}

/// Timeline item — HTML spec layout:
/// [dot + line] | [date (11px, text3, uppercase) / title (16px bold) / description (13px, text2) / optional notes card]
class _TimelineItem extends StatelessWidget {
  final Map<String, dynamic> event;
  final bool isLast;
  const _TimelineItem({required this.event, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final dotColor  = _dotColor(event['event_type'] as String?);
    final label     = _eventLabel(event['event_type'] as String?);
    final dateStr   = _formatDate(event['event_date'] as String?);
    final desc      = _buildDescription(event);
    final hasDoc    = event['document_url'] != null;
    final hasNotes  = event['notes'] != null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Left column: 12px dot + 2px vertical line ──
        SizedBox(
          width: 20,
          child: Column(
            children: [
              // 12px circle dot (HTML: .timeline-dot)
              Container(
                width: 12,
                height: 12,
                margin: const EdgeInsets.only(top: 4),
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              // 2px connector line (HTML: .timeline-line) — hidden on last item
              if (!isLast)
                Container(
                  width: 2,
                  height: double.infinity,
                  constraints: const BoxConstraints(minHeight: 40),
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  color: _kBorder,
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        // ── Right content ──
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Date — 11px, text3, bold, letter-spaced, uppercase
                Text(
                  dateStr,
                  style: const TextStyle(
                    fontSize: 11,
                    color: _kText3,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.05 * 11,
                  ),
                ),
                const SizedBox(height: 3),
                // Title (event type label) — 16px bold, text
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _kText,
                  ),
                ),
                // Description — 13px, text2
                if (desc.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    desc,
                    style: const TextStyle(
                      fontSize: 13,
                      color: _kText2,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                // Notes card — white card with border + shadow (HTML: background:var(--surface);border:1px solid var(--border);border-radius:8px)
                if (hasNotes && !hasDoc) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: _kSurface,
                      border: Border.all(color: _kBorder),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: const [BoxShadow(
                        color: Color(0x0A000000),
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      )],
                    ),
                    child: Text(
                      event['notes'].toString(),
                      style: const TextStyle(fontSize: 12, color: _kText2),
                    ),
                  ),
                ],
                // "View Report →" button — shown when document_url exists
                if (hasDoc) ...[
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Opening document...'),
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: _kPrimary,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: _kSurface,
                        border: Border.all(color: _kBorder),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'View Report →',
                        style: TextStyle(
                          fontSize: 12,
                          color: _kPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Formats ISO date string to HTML spec format: "TUE 10 JUN 2026"
String _formatDate(String? raw) {
  if (raw == null || raw.isEmpty) return '';
  try {
    final dt = DateTime.parse(raw);
    const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    const months   = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
                      'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    final wd  = weekdays[dt.weekday - 1];
    final mon = months[dt.month - 1];
    return '$wd ${dt.day.toString().padLeft(2, '0')} $mon ${dt.year}';
  } catch (_) {
    return raw;
  }
}
