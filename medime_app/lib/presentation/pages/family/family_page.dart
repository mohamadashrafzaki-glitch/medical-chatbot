import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/utils/error_handler.dart';
import '../../../data/repositories/auth_repository.dart';
import 'family_member_detail_page.dart';

class FamilyPage extends StatefulWidget {
  const FamilyPage({super.key});
  @override State<FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends State<FamilyPage> {
  final _familyRepo = getIt<FamilyRepository>();
  final _userRepo   = getIt<UserRepository>();
  List _members = [];
  List _pendingInvitations = [];
  List _sentInvitations = [];
  Map<String, dynamic>? _self;
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    await Future.wait([
      () async { try { _self = await _userRepo.getProfile(); } catch (_) {} }(),
      () async { try { _members = (await _familyRepo.getMembers()) as List; } catch (_) {} }(),
      () async { try { _pendingInvitations = (await _familyRepo.getReceivedInvitations()) as List; } catch (_) {} }(),
      () async { try { _sentInvitations = (await _familyRepo.getSentInvitations()) as List; } catch (_) {} }(),
    ]);
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.t('familyCareTitle')), actions: [
        IconButton(icon: const Icon(Icons.person_add_outlined), onPressed: _showInviteDialog),
      ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Pending invitations received
                  if (_pendingInvitations.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        Container(width: 4, height: 16, decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(2))),
                        const SizedBox(width: 8),
                        Text('Pending Invitations', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.textPrimary)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
                          child: Text('${_pendingInvitations.length}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                        ),
                      ]),
                    ),
                    ..._pendingInvitations.map((inv) => _InvitationCard(
                      invitation: Map<String, dynamic>.from(inv),
                      onAccept: () => _respondToInvitation(inv, accept: true),
                      onDecline: () => _respondToInvitation(inv, accept: false),
                    )),
                    const SizedBox(height: 8),
                  ],

                  // Sent invitations (awaiting response)
                  if (_sentInvitations.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        Container(width: 4, height: 16, decoration: BoxDecoration(color: AppColors.warning, borderRadius: BorderRadius.circular(2))),
                        const SizedBox(width: 8),
                        Text('Sent Invitations', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.textPrimary)),
                      ]),
                    ),
                    ..._sentInvitations.map((inv) => _SentInvitationCard(
                      invitation: Map<String, dynamic>.from(inv),
                      onCancel: () => _cancelInvitation(inv),
                    )),
                    const SizedBox(height: 8),
                  ],

                  if (_self != null)
                    _SelfCard(
                      profile: _self!,
                      onTap: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => FamilyMemberDetailPage(isSelf: true, data: _self!),
                      )),
                    ),
                  if (_members.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        Container(width: 4, height: 16, decoration: BoxDecoration(color: AppColors.success, borderRadius: BorderRadius.circular(2))),
                        const SizedBox(width: 8),
                        Text('Family Members', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.textPrimary)),
                      ]),
                    ),
                  ],
                  ..._members.asMap().entries.map((e) => _MemberCard(
                    member: e.value,
                    index: e.key,
                    onTap: () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => FamilyMemberDetailPage(isSelf: false, data: Map<String, dynamic>.from(e.value)),
                    )),
                  )),
                  if (_members.isEmpty && _pendingInvitations.isEmpty && _sentInvitations.isEmpty)
                    Center(child: Padding(
                      padding: const EdgeInsets.only(top: 48),
                      child: Column(children: [
                        Icon(Icons.people_outline, size: 56, color: AppColors.textLight),
                        const SizedBox(height: 12),
                        Text('No family members yet', style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
                        const SizedBox(height: 4),
                        Text('Tap + to invite someone', style: TextStyle(color: AppColors.textLight, fontSize: 13)),
                      ]),
                    )),
                ],
              ),
            ),
    );
  }

  Future<void> _respondToInvitation(Map inv, {required bool accept}) async {
    final token = inv['token'] as String;
    try {
      if (accept) {
        await _familyRepo.acceptInvitation(token);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invitation accepted! Family member added.'),
            backgroundColor: Color(0xFF16A34A), behavior: SnackBarBehavior.floating));
      } else {
        await _familyRepo.declineInvitation(token);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invitation declined.'), behavior: SnackBarBehavior.floating));
      }
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(e, fallback: 'Something went wrong.')),
          backgroundColor: AppColors.error, behavior: SnackBarBehavior.floating));
    }
  }

  Future<void> _cancelInvitation(Map inv) async {
    final id = inv['id']?.toString() ?? '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancel Invitation'),
        content: Text('Cancel the invitation sent to ${inv['email'] ?? 'this contact'}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Cancel Invitation'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _familyRepo.cancelInvitation(id);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invitation cancelled.'), behavior: SnackBarBehavior.floating));
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(e, fallback: 'Could not cancel invitation.')),
          backgroundColor: AppColors.error, behavior: SnackBarBehavior.floating));
    }
  }

  void _showInviteDialog() {
    final contactC = TextEditingController();
    String relationship = 'Spouse';
    String? dialogError;
    bool sending = false;
    final l = AppLocalizations.of(context);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(l.t('inviteMember')),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: contactC,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: l.t('phoneOrEmail'),
                prefixIcon: const Icon(Icons.contact_mail_outlined),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: relationship,
              decoration: InputDecoration(labelText: l.t('relationship')),
              items: ['Spouse', 'Child', 'Parent', 'Sibling', 'Other']
                  .map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
              onChanged: (v) => setDlgState(() => relationship = v!),
            ),
            if (dialogError != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.07),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(children: [
                  Icon(Icons.error_outline, size: 16, color: AppColors.error),
                  const SizedBox(width: 8),
                  Expanded(child: Text(dialogError!, style: TextStyle(color: AppColors.error, fontSize: 13))),
                ]),
              ),
            ],
          ]),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.pop(ctx),
              child: Text(l.t('cancel')),
            ),
            ElevatedButton(
              onPressed: sending ? null : () async {
                final contact = contactC.text.trim();
                if (contact.isEmpty) {
                  setDlgState(() => dialogError = 'Please enter an email or phone number.');
                  return;
                }
                setDlgState(() { sending = true; dialogError = null; });
                try {
                  await _familyRepo.sendInvitation(contact, relationship);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Invitation sent successfully!'),
                        backgroundColor: Color(0xFF16A34A),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                    _load(); // refresh so sent invitation appears immediately
                  }
                } catch (e) {
                  setDlgState(() {
                    sending = false;
                    dialogError = friendlyError(e, fallback: 'Failed to send invitation. Please try again.');
                  });
                }
              },
              child: sending
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text(l.t('sendInvitation')),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Self card ──────────────────────────────────────────────────────────────
class _SelfCard extends StatelessWidget {
  final Map<String, dynamic> profile;
  final VoidCallback onTap;
  const _SelfCard({required this.profile, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final first = profile['first_name'] ?? '';
    final last  = profile['last_name']  ?? '';
    final name  = '$first $last'.trim().ifEmpty('You');
    final initials = [first, last].where((s) => s.isNotEmpty).map((s) => s[0]).join().toUpperCase();
    final blood = profile['blood_type'] ?? '';
    final dob   = profile['date_of_birth'];
    int? age;
    if (dob != null) {
      try {
        final d = DateTime.parse(dob);
        final t = DateTime.now();
        age = t.year - d.year - ((t.month < d.month || (t.month == d.month && t.day < d.day)) ? 1 : 0);
      } catch (_) {}
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [AppColors.primary.withOpacity(0.08), AppColors.primary.withOpacity(0.03)]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primary.withOpacity(0.25)),
        ),
        child: Row(children: [
          CircleAvatar(radius: 28, backgroundColor: AppColors.primary,
            child: Text(initials.isEmpty ? 'U' : initials,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16))),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
                child: const Text('You', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
              ),
            ]),
            const SizedBox(height: 3),
            Text('Tap to view full profile', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            if (age != null || blood.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(children: [
                if (age != null) _Chip('$age yrs', Icons.cake_outlined),
                if (blood.isNotEmpty) ...[const SizedBox(width: 6), _Chip(blood, Icons.bloodtype_outlined)],
                if (profile['organ_donor'] == true) ...[const SizedBox(width: 6),
                  _Chip('Donor', Icons.favorite, color: Colors.red)],
              ]),
            ],
          ])),
          Icon(Icons.chevron_right, color: AppColors.textLight),
        ]),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color? color;
  const _Chip(this.label, this.icon, {this.color});
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: (color ?? AppColors.primary).withOpacity(0.1),
      borderRadius: BorderRadius.circular(20)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 11, color: color ?? AppColors.primary),
      const SizedBox(width: 3),
      Text(label, style: TextStyle(fontSize: 11, color: color ?? AppColors.primary, fontWeight: FontWeight.w600)),
    ]),
  );
}

// ── Family member card ──────────────────────────────────────────────────────
class _MemberCard extends StatelessWidget {
  final Map<String, dynamic> member;
  final int index;
  final VoidCallback onTap;
  const _MemberCard({required this.member, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = member['name'] ?? 'Unknown';
    final initials = name.split(' ').map((w) => w.isNotEmpty ? w[0] : '').take(2).join().toUpperCase();
    final colors = [AppColors.cardIndigo, AppColors.cardOrange, AppColors.cardPink, AppColors.success];
    final avatarColor = colors[index % colors.length];

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)],
        ),
        child: Row(children: [
          CircleAvatar(radius: 26, backgroundColor: avatarColor,
            child: Text(initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            Text(member['relationship'] ?? '', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            if (member['blood_type'] != null) ...[
              const SizedBox(height: 3),
              _Chip(member['blood_type'], Icons.bloodtype_outlined),
            ],
          ])),
          Icon(Icons.chevron_right, color: AppColors.textLight),
        ]),
      ),
    );
  }
}

// ── Pending invitation card ─────────────────────────────────────────────────
class _InvitationCard extends StatelessWidget {
  final Map<String, dynamic> invitation;
  final VoidCallback onAccept, onDecline;
  const _InvitationCard({required this.invitation, required this.onAccept, required this.onDecline});

  @override
  Widget build(BuildContext context) {
    final first = invitation['first_name'] as String? ?? '';
    final last  = invitation['last_name']  as String? ?? '';
    final name  = '$first $last'.trim().ifEmpty(invitation['inviter_email'] as String? ?? 'Someone');
    final initials = name.split(' ').where((w) => w.isNotEmpty).map((w) => w[0]).take(2).join().toUpperCase();
    final relationship = invitation['relationship'] as String? ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withOpacity(0.3)),
        boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.06), blurRadius: 8)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(radius: 22, backgroundColor: AppColors.primary.withOpacity(0.15),
            child: Text(initials.isEmpty ? '?' : initials,
              style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 14))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            Text('Invited you as $relationship', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          ])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
            child: const Text('Pending', style: TextStyle(color: Colors.orange, fontSize: 11, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: OutlinedButton(
            onPressed: onDecline,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: BorderSide(color: AppColors.error.withOpacity(0.4)),
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Decline', style: TextStyle(fontWeight: FontWeight.w600)),
          )),
          const SizedBox(width: 10),
          Expanded(child: ElevatedButton(
            onPressed: onAccept,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Accept', style: TextStyle(fontWeight: FontWeight.w600)),
          )),
        ]),
      ]),
    );
  }
}

class _SentInvitationCard extends StatelessWidget {
  final Map<String, dynamic> invitation;
  final VoidCallback onCancel;
  const _SentInvitationCard({required this.invitation, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    final email        = invitation['email'] as String? ?? 'Unknown';
    final relationship = invitation['relationship'] as String? ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.warning.withOpacity(0.3)),
        boxShadow: [BoxShadow(color: AppColors.warning.withOpacity(0.06), blurRadius: 8)],
      ),
      child: Row(children: [
        Container(padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.12), shape: BoxShape.circle),
          child: Icon(Icons.schedule, color: AppColors.warning, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(email, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          Text('Invited as $relationship · Awaiting response',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        ])),
        TextButton(
          onPressed: onCancel,
          style: TextButton.styleFrom(foregroundColor: AppColors.error, padding: EdgeInsets.zero),
          child: const Text('Cancel', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

extension _StringX on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
