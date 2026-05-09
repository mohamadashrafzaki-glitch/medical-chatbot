import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/repositories/auth_repository.dart';

class FamilyPage extends StatefulWidget {
  const FamilyPage({super.key});
  @override State<FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends State<FamilyPage> {
  final _familyRepo = getIt<FamilyRepository>();
  List _members = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try { _members = await _familyRepo.getMembers(); } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.t('familyCareTitle')), actions: [
        IconButton(icon: const Icon(Icons.person_add), onPressed: _showInviteDialog),
      ]),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : ListView.builder(padding: const EdgeInsets.all(16), itemCount: _members.length,
          itemBuilder: (_, i) {
            final m = _members[i];
            final initials = (m['name'] ?? 'U').split(' ').map((w) => w.isNotEmpty ? w[0] : '').take(2).join().toUpperCase();
            final colors = [AppColors.success, AppColors.cardIndigo, AppColors.cardOrange, AppColors.cardPink];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)]),
              child: ListTile(
                contentPadding: const EdgeInsets.all(12),
                leading: CircleAvatar(radius: 24, backgroundColor: colors[i % colors.length],
                  child: Text(initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                title: Text(m['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(m['relationship'] ?? '', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (m['blood_type'] != null) Text(m['blood_type'], style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  Icon(Icons.chevron_right, color: AppColors.textLight),
                ]),
                onTap: () { /* Navigate to member detail */ },
              ),
            );
          }),
    );
  }

  void _showInviteDialog() {
    final contactC = TextEditingController();
    String relationship = 'Spouse';
    final l = AppLocalizations.of(context);
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: Text(l.t('inviteMember')), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: contactC, decoration: InputDecoration(labelText: l.t('phoneOrEmail'))),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(value: relationship, decoration: InputDecoration(labelText: l.t('relationship')),
          items: ['Spouse', 'Child', 'Parent', 'Sibling', 'Other'].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
          onChanged: (v) => relationship = v!),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.t('cancel'))),
        ElevatedButton(onPressed: () async {
          await _familyRepo.sendInvitation(contactC.text, relationship);
          Navigator.pop(ctx);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.t('invitationSent'))));
        }, child: Text(l.t('sendInvitation'))),
      ],
    ));
  }
}
