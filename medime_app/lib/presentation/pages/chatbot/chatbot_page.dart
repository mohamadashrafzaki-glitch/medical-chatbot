import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/bot_prefill.dart';
import '../../../data/models/chat_response_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../blocs/chat/chat_bloc.dart';

class ChatbotPage extends StatelessWidget {
  const ChatbotPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ChatBloc(GetIt.I<ChatRepository>()),
      child: const _ChatView(),
    );
  }
}

class _ChatView extends StatefulWidget {
  const _ChatView();

  @override
  State<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<_ChatView> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  ChatBloc? _chatBloc;

  @override
  void initState() {
    super.initState();
    _inputFocusNode.addListener(() {
      if (_inputFocusNode.hasFocus) _scrollToBottom();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Capture the bloc reference so dispose() never touches a closing Provider.
    _chatBloc = context.read<ChatBloc>();
  }

  List<String> _buildQuickReplies(AppLocalizations l10n) => [
    l10n.t('quickReplyMedications'),
    l10n.t('quickReplyLabResults'),
    l10n.t('quickReplyHeadache'),
    l10n.t('quickReplyBloodPressure'),
  ];

  @override
  void dispose() {
    _fireSummaryOnExit();
    _inputFocusNode.dispose();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Fire-and-forget: when the patient leaves the chat, generate a session
  /// summary IF there has been at least one real exchange (a sessionId exists
  /// and the user sent at least one message). Calls the repository directly via
  /// GetIt for reliability — the owning bloc may already be closing on dispose.
  void _fireSummaryOnExit() {
    final bloc = _chatBloc;
    if (bloc == null) return;
    final sessionId = bloc.lastCompletedSessionId ?? bloc.sessionId;
    if (sessionId == null) return; // no completed exchange yet
    final state = bloc.state;
    final hasUserMessage =
        state is ChatReady && state.messages.any((m) => m.role == 'user');
    if (!hasUserMessage) return;
    // Best-effort background call; errors are swallowed inside the repo.
    GetIt.I<ChatRepository>().summarizeSession(sessionId);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _send(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    FocusScope.of(context).unfocus();
    _inputController.clear();
    context.read<ChatBloc>().add(SendChatMessage(trimmed));
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final l10n = AppLocalizations.of(context);
    final quickReplies = _buildQuickReplies(l10n);

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      resizeToAvoidBottomInset: true,
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: BlocConsumer<ChatBloc, ChatState>(
        listenWhen: (prev, curr) => curr is ChatReady && !curr.isTyping,
        listener: (_, __) => _scrollToBottom(),
        builder: (context, state) {
          final messages = state is ChatReady ? state.messages : <ChatMessage>[];
          final isTyping = state is ChatReady ? state.isTyping : false;

          return Column(
            children: [
              _ChatHeader(),
              Container(
                color: const Color(0xFFFFFBEB),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('⚠️', style: TextStyle(fontSize: 14)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.t('doctorBotDisclaimer'),
                        style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w500,
                          color: Color(0xFF92400E), height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: quickReplies.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => _send(quickReplies[i]),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Text(
                        quickReplies[i],
                        style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: messages.length + (isTyping ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (isTyping && i == messages.length) return _TypingIndicator();
                    final msg = messages[i];
                    return msg.role == 'bot'
                        ? _BotBubble(
                            text: msg.text,
                            bookSpecialty: msg.bookSpecialty,
                            sessionId: context.read<ChatBloc>().sessionId,
                            triageSpecialty: msg.triageSpecialty,
                            triageUrgency: msg.triageUrgency,
                            triageSymptoms: msg.triageSymptoms,
                            triadDifferentials: msg.triadDifferentials,
                            isTriageComplete: msg.isTriageComplete,
                            isEmergency: msg.isEmergency,
                          )
                        : _UserBubble(text: msg.text);
                  },
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  color: AppColors.surfaceLight,
                  border: Border(top: BorderSide(color: AppColors.borderLight)),
                ),
                padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottomPadding),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.bgLight,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: TextField(
                          controller: _inputController,
                          focusNode: _inputFocusNode,
                          minLines: 1,
                          maxLines: 4,
                          textCapitalization: TextCapitalization.sentences,
                          style: const TextStyle(fontSize: 14, color: AppColors.textLight1),
                          decoration: InputDecoration(
                            hintText: l10n.t('askDoctorBotHint'),
                            hintStyle: TextStyle(color: AppColors.textLight3, fontSize: 14),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          ),
                          onSubmitted: _send,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => _send(_inputController.text),
                      child: Container(
                        width: 48, height: 48,
                        decoration: const BoxDecoration(
                          gradient: AppColors.gradientPrimary,
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 22),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        ),
      ),
    );
  }
}

class _ChatHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.gradientPrimary),
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 12, 16, 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.canPop() ? context.pop() : context.go('/'),
            child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(22)),
            child: const Center(child: Text('🤖', style: TextStyle(fontSize: 22))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Builder(
              builder: (context) {
                final l10n = AppLocalizations.of(context);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.t('doctorBot'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                    Text(l10n.t('doctorBotSubtitle'), style: const TextStyle(fontSize: 13, color: Colors.white70)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

String _buildDoctorNotes({
  required List<String> symptoms,
  required String? urgency,
  required List<DifferentialDto> differentials,
}) {
  final parts = <String>[];
  if (symptoms.isNotEmpty) parts.add('Symptoms: ${symptoms.join(', ')}');
  if (urgency != null && urgency.isNotEmpty) parts.add('Severity: $urgency');
  if (differentials.isNotEmpty) {
    parts.add('Diagnoses: ${differentials.map((d) => d.displayLabel).join(', ')}');
  }
  return parts.map((p) => '• $p').join('\n');
}

class _BotBubble extends StatelessWidget {
  final String text;

  /// Non-null only on completed-triage replies that offer booking
  /// (book == true && book_specialty != null). Assistant/looping replies
  /// pass null so no booking CTA is rendered.
  final String? bookSpecialty;

  /// Chat session ID forwarded to BotPrefill so the booking is linked.
  final String? sessionId;

  final String? triageSpecialty;
  final String? triageUrgency;
  final List<String> triageSymptoms;
  final List<DifferentialDto> triadDifferentials;
  final bool isTriageComplete;
  final bool isEmergency;

  const _BotBubble({
    required this.text,
    this.bookSpecialty,
    this.sessionId,
    this.triageSpecialty,
    this.triageUrgency,
    this.triageSymptoms = const [],
    this.triadDifferentials = const [],
    this.isTriageComplete = false,
    this.isEmergency = false,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final l10n = AppLocalizations.of(context);
    final showBooking = bookSpecialty != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(gradient: AppColors.gradientPrimary, borderRadius: BorderRadius.circular(16)),
            child: const Center(child: Text('🤖', style: TextStyle(fontSize: 16))),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
                  bottomLeft: isRtl ? const Radius.circular(16) : const Radius.circular(4),
                  bottomRight: isRtl ? const Radius.circular(4) : const Radius.circular(16),
                ),
                boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 4, offset: Offset(0, 1))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(text, style: const TextStyle(fontSize: 14, color: AppColors.textLight1, height: 1.5)),
                  if (isEmergency) ...[
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: AppColors.danger),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final uri = Uri(scheme: 'tel', path: '911');
                          if (await canLaunchUrl(uri)) await launchUrl(uri);
                        },
                        icon: const Icon(Icons.phone, size: 18),
                        label: Text(l10n.t('emergencyCallNow')),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.danger,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                  if (isTriageComplete) ...[
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: AppColors.borderLight),
                    const SizedBox(height: 10),
                    if (triageSpecialty != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${l10n.t('suggestedSpecialty')}: $triageSpecialty',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textLight1),
                        ),
                      ),
                    if (triageUrgency != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${l10n.t('urgencyLabel')}: $triageUrgency',
                          style: const TextStyle(fontSize: 13, color: AppColors.textLight2),
                        ),
                      ),
                    if (triadDifferentials.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        l10n.t('possibleConsiderations'),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textLight1),
                      ),
                      const SizedBox(height: 4),
                      ...triadDifferentials.map((d) => Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Row(
                          children: [
                            const Text('• ', style: TextStyle(fontSize: 13, color: AppColors.textLight2)),
                            Expanded(
                              child: Text(
                                d.displayLabel,
                                style: const TextStyle(fontSize: 13, color: AppColors.textLight2),
                              ),
                            ),
                          ],
                        ),
                      )),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      l10n.t('notADiagnosis'),
                      style: const TextStyle(fontSize: 12, color: AppColors.textLight3, fontStyle: FontStyle.italic),
                    ),
                  ],
                  if (showBooking) ...[
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () {
                        // Consume-once: the slot page takes this exactly once.
                        BotPrefill.prime(
                          _buildDoctorNotes(
                            symptoms: triageSymptoms,
                            urgency: triageUrgency,
                            differentials: triadDifferentials,
                          ),
                          sessionId: sessionId,
                        );
                        context.push('/booking', extra: {'specialty': bookSpecialty});
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: const BoxDecoration(
                          gradient: AppColors.gradientPrimary,
                          borderRadius: BorderRadius.all(Radius.circular(20)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 16),
                            const SizedBox(width: 6),
                            Text(
                              l10n.t('bookAppointment'),
                              style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 40),
        ],
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  final String text;
  const _UserBubble({required this.text});

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          const SizedBox(width: 48),
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: AppColors.gradientPrimary,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
                  bottomLeft: isRtl ? const Radius.circular(4) : const Radius.circular(16),
                  bottomRight: isRtl ? const Radius.circular(16) : const Radius.circular(4),
                ),
              ),
              child: Text(text, style: const TextStyle(fontSize: 14, color: Colors.white, height: 1.5)),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypingIndicator extends StatefulWidget {
  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(gradient: AppColors.gradientPrimary, borderRadius: BorderRadius.circular(16)),
            child: const Center(child: Text('🤖', style: TextStyle(fontSize: 16))),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16), topRight: Radius.circular(16),
                bottomLeft: Radius.circular(4), bottomRight: Radius.circular(16),
              ),
            ),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (_, __) => Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (i) {
                  final offset = (i * 0.3).clamp(0.0, 1.0);
                  final opacity = (_controller.value - offset).clamp(0.0, 1.0);
                  return Padding(
                    padding: EdgeInsetsDirectional.only(start: i > 0 ? 4.0 : 0),
                    child: Container(
                      width: 8, height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.3 + opacity * 0.7),
                        shape: BoxShape.circle,
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
