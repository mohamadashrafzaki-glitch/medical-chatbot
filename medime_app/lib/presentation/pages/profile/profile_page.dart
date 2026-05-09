import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/auth/auth_bloc.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _userRepo = getIt<UserRepository>();
  Map<String, dynamic>? _profile;
  List _insurance = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      _profile = await _userRepo.getProfile();
      _insurance = await _userRepo.getInsurance();
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final p = _profile ?? {};
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.t('profileTitle'))),
      body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
        // Avatar
        CircleAvatar(radius: 48, backgroundColor: AppColors.primary,
          child: Text('${(p['first_name'] ?? 'U')[0]}${(p['last_name'] ?? '')[0]}'.toUpperCase(),
            style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700))),
        const SizedBox(height: 12),
        Text('${p['first_name'] ?? ''} ${p['last_name'] ?? ''}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        Text(p['email'] ?? '', style: TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 24),

        // Info cards
        _ProfileSection(title: l.t('insuranceInfo'), icon: Icons.health_and_safety, children: [
          if (_insurance.isNotEmpty) ...[
            _InfoTile(label: 'Provider', value: _insurance[0]['provider'] ?? ''),
            _InfoTile(label: 'Member ID', value: _insurance[0]['member_id'] ?? ''),
          ] else Text(l.t('noInsurance')),
        ]),
        const SizedBox(height: 12),

        _ProfileSection(title: l.t('paymentMethods'), icon: Icons.payment, children: [
          const _InfoTile(label: 'Visa', value: '•••• 4242'),
        ]),
        const SizedBox(height: 12),

        _ProfileSection(title: l.t('personalInfo'), icon: Icons.person, children: [
          _InfoTile(label: 'Phone', value: p['phone'] ?? 'Not set'),
          _InfoTile(label: 'Blood Type', value: p['blood_type'] ?? 'Not set'),
          _InfoTile(label: 'City', value: p['city'] ?? 'Not set'),
        ]),
        const SizedBox(height: 24),

        SizedBox(width: double.infinity, child: OutlinedButton.icon(
          onPressed: () {
            context.read<AuthBloc>().add(LogoutRequested());
            context.go('/login');
          },
          icon: const Icon(Icons.logout, color: AppColors.error),
          label: Text(l.t('signOut'), style: const TextStyle(color: AppColors.error)),
          style: OutlinedButton.styleFrom(side: BorderSide(color: AppColors.error.withOpacity(0.3)), padding: const EdgeInsets.symmetric(vertical: 14)),
        )),
      ])),
    );
  }
}

class _ProfileSection extends StatelessWidget {
  final String title; final IconData icon; final List<Widget> children;
  const _ProfileSection({required this.title, required this.icon, required this.children});
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(icon, color: AppColors.primary, size: 20), const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))]),
      const SizedBox(height: 12), ...children,
    ]));
}

class _InfoTile extends StatelessWidget {
  final String label, value;
  const _InfoTile({required this.label, required this.value});
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 8),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: TextStyle(color: AppColors.textSecondary, fontSize: 14)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
    ]));
}
