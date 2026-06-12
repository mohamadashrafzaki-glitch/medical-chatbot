import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/profile_constants.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/family_invitation_dto.dart';
import '../../../data/models/family_member_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/family/family_bloc.dart';
import '../../widgets/widgets.dart';

class FamilyCarePage extends StatelessWidget {
  const FamilyCarePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          FamilyBloc(GetIt.I<FamilyRepository>())..add(LoadFamily()),
      child: const _FamilyCareView(),
    );
  }
}

class _FamilyCareView extends StatelessWidget {
  const _FamilyCareView();

  void _showInviteDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final contactCtrl = TextEditingController();
    String? selectedRelation;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceLight,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: Text(
          l10n.t('inviteFamilyTitle'),
          style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textLight1),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.t('inviteFamilyHint'),
              style: const TextStyle(
                  fontSize: 14, color: AppColors.textLight2),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: contactCtrl,
              keyboardType: TextInputType.emailAddress,
              style: const TextStyle(fontSize: 15, color: AppColors.textLight1),
              decoration: InputDecoration(
                hintText: l10n.t('emailOrPhone'),
                hintStyle: const TextStyle(color: AppColors.textLight3),
                filled: true,
                fillColor: AppColors.bgLight,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                        color: AppColors.borderLight)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                        color: AppColors.borderLight)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                        color: AppColors.primary, width: 2)),
              ),
            ),
            const SizedBox(height: 12),
            StatefulBuilder(
              builder: (ctx2, setDialogState) => DropdownButtonFormField<String>(
                value: selectedRelation,
                hint: Text(l10n.t('relationshipHint')),
                isExpanded: true,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.bgLight,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.borderLight)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.borderLight)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.primary, width: 2)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                  constraints: const BoxConstraints(minHeight: 52),
                ),
                items: kRelationshipTypes
                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                    .toList(),
                onChanged: (v) => setDialogState(() => selectedRelation = v),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.t('cancel'),
                style: const TextStyle(color: AppColors.textLight3)),
          ),
          GestureDetector(
            onTap: () {
              final contact = contactCtrl.text.trim();
              if (contact.isNotEmpty) {
                context.read<FamilyBloc>().add(
                    InviteMember(contact, selectedRelation ?? ''));
              }
              Navigator.of(ctx).pop();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                gradient: AppColors.gradientPrimary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                l10n.t('sendInvite'),
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Stack(
        children: [
          BlocBuilder<FamilyBloc, FamilyState>(
            builder: (context, state) {
              return RefreshIndicator(
                onRefresh: () async {
                  context.read<FamilyBloc>().add(LoadFamily());
                  await context.read<FamilyBloc>().stream
                      .firstWhere((s) => s is! FamilyLoading);
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                  SliverToBoxAdapter(
                    child: GradientHeader(
                        title: l10n.t('familyCare'), bottomPadding: 20),
                  ),
                  if (state is FamilyLoading)
                    const SliverFillRemaining(
                      child: Center(
                          child: CircularProgressIndicator()),
                    )
                  else if (state is FamilyError)
                    SliverFillRemaining(
                      child: AppErrorView(
                        message: state.message,
                        onRetry: () => context.read<FamilyBloc>().add(LoadFamily()),
                      ),
                    )
                  else if (state is FamilyLoaded)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                          20, 20, 20, 100),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate(
                          _buildContent(context, state),
                        ),
                      ),
                    )
                  else
                    const SliverToBoxAdapter(
                        child: SizedBox.shrink()),
                ],
                ),
              );
            },
          ),
          Positioned(
            bottom: 28,
            right: 22,
            child: GestureDetector(
              onTap: () => _showInviteDialog(context),
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: AppColors.gradientPrimary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.teal.withOpacity(0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.person_add,
                    color: Colors.white, size: 26),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildContent(
      BuildContext context, FamilyLoaded state) {
    final l10n = AppLocalizations.of(context);
    final authState = GetIt.I<AuthBloc>().state;
    final user =
        authState is Authenticated ? authState.user : null;

    return [
      if (state.pendingInvitations.isNotEmpty) ...[
        _SectionLabel(
            label:
                '${l10n.t('pendingInvitations')} (${state.pendingInvitations.length})'),
        const SizedBox(height: 10),
        ...state.pendingInvitations.map(
          (inv) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _InvitationCard(
              invitation: inv,
              onAccept: () => context
                  .read<FamilyBloc>()
                  .add(AcceptInvitation(inv.token ?? '')),
              onDecline: () => context
                  .read<FamilyBloc>()
                  .add(DeclineInvitation(inv.token ?? '')),
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
      _SectionLabel(label: l10n.t('myProfile').toUpperCase()),
      const SizedBox(height: 10),
      _MyProfileCard(user: user),
      const SizedBox(height: 24),
      _SectionLabel(
          label:
              '${l10n.t('familyMembersSection')} (${state.members.length})'),
      const SizedBox(height: 10),
      if (state.members.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Center(
            child: Text(
              l10n.t('noFamilyMembers'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 14, color: AppColors.textLight3),
            ),
          ),
        )
      else
        ...state.members.map(
          (m) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _FamilyMemberCard(member: m),
          ),
        ),
    ];
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: AppColors.textLight3,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _InvitationCard extends StatelessWidget {
  final FamilyInvitationDto invitation;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  const _InvitationCard({
    required this.invitation,
    required this.onAccept,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = [
      invitation.firstName ?? '',
      invitation.lastName ?? '',
    ].where((s) => s.isNotEmpty).join(' ');
    final displayName =
        name.isNotEmpty ? name : (invitation.email ?? 'Someone');
    final initials = displayName.isNotEmpty
        ? displayName.trim().split(' ').map((w) => w[0]).take(2).join().toUpperCase()
        : '?';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: const Color(0xFFEC4899),
            child: Text(initials,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(displayName,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textLight1)),
                const SizedBox(height: 2),
                Text(
                  '${invitation.relationship ?? l10n.t('family')} · ${l10n.t('invitedYou')}',
                  style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textLight3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onDecline,
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.danger.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(l10n.t('declineInvite'),
                  style: const TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onAccept,
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                gradient: AppColors.gradientPrimary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(l10n.t('acceptInvite'),
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }
}

class _MyProfileCard extends StatelessWidget {
  final dynamic user;
  const _MyProfileCard({this.user});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final firstName = user?.firstName as String? ?? '';
    final lastName = user?.lastName as String? ?? '';
    final displayName = [firstName, lastName]
        .where((s) => s.isNotEmpty)
        .join(' ');
    final initials = displayName.isNotEmpty
        ? displayName
            .trim()
            .split(' ')
            .map((w) => w[0])
            .take(2)
            .join()
            .toUpperCase()
        : '?';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.gradientPrimary,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: AppColors.teal.withOpacity(0.3),
              blurRadius: 12,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.3),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(initials,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 18)),
            ),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                displayName.isNotEmpty ? displayName : l10n.t('you'),
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Colors.white),
              ),
              const SizedBox(height: 3),
              Text(
                l10n.t('youAccountOwner'),
                style:
                    const TextStyle(fontSize: 13, color: Colors.white70),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FamilyMemberCard extends StatelessWidget {
  final FamilyMemberDto member;
  const _FamilyMemberCard({required this.member});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = member.name ?? l10n.t('familyMemberTitle');
    final relation = member.relationship ?? '';
    final initials = name.isNotEmpty
        ? name
            .trim()
            .split(' ')
            .map((w) => w[0])
            .take(2)
            .join()
            .toUpperCase()
        : '?';

    const avatarColors = [
      AppColors.blue,
      AppColors.success,
      Color(0xFFEC4899),
      Color(0xFFF59E0B),
    ];
    final colorIndex =
        (member.id?.hashCode ?? name.hashCode).abs() %
            avatarColors.length;

    return GestureDetector(
      onTap: () => context.go(
        '/family-member',
        extra: {'isSelf': false, 'data': member.toJson()},
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2))
          ],
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: avatarColors[colorIndex],
              child: Text(initials,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textLight1)),
                  const SizedBox(height: 2),
                  Text(
                    relation.isNotEmpty ? relation : l10n.t('familyMembersSection'),
                    style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textLight3),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right,
                color: AppColors.textLight3),
          ],
        ),
      ),
    );
  }
}
