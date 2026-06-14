import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/models/chat_response_dto.dart';

abstract class ChatEvent {}
class SendChatMessage extends ChatEvent {
  final String message;
  SendChatMessage(this.message);
}
// Fire-and-forget: trigger background summary for the current session.
class SummarizeSessionRequested extends ChatEvent {}

abstract class ChatState {}
class ChatInitial extends ChatState {}
class ChatReady extends ChatState {
  final List<ChatMessage> messages;
  final bool isTyping;
  ChatReady({required this.messages, this.isTyping = false});
  ChatReady copyWith({List<ChatMessage>? messages, bool? isTyping}) =>
      ChatReady(messages: messages ?? this.messages, isTyping: isTyping ?? this.isTyping);
}
class ChatError extends ChatState {
  final String message;
  final List<ChatMessage> previousMessages;
  ChatError(this.message, this.previousMessages);
}

class ChatMessage {
  final String role;
  final String text;

  /// Set only on a completed-triage bot reply that offers booking
  /// (book == true && book_specialty != null). Null for assistant/looping
  /// replies so the page shows no booking CTA.
  final String? bookSpecialty;

  // Structured triage result fields (only set on isComplete bot messages)
  final String? triageSpecialty;
  final String? triageUrgency;
  final List<String> triageSymptoms;
  /// Scored differentials. Use [DifferentialDto.displayLabel] for "Migraine — 84% Match".
  final List<DifferentialDto> triadDifferentials;
  final bool isTriageComplete;
  final bool isEmergency;

  const ChatMessage({
    required this.role,
    required this.text,
    this.bookSpecialty,
    this.triageSpecialty,
    this.triageUrgency,
    this.triageSymptoms = const [],
    this.triadDifferentials = const [],
    this.isTriageComplete = false,
    this.isEmergency = false,
  });

  bool get hasBookingCta => role == 'bot' && bookSpecialty != null;
}

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final ChatRepository _repo;
  String? _sessionId;
  String? _lastCompletedSessionId;

  /// Current chat session id, or null before the first exchange.
  String? get sessionId => _sessionId;

  /// Session id of the most recently completed triage, preserved after
  /// _sessionId is cleared so the summary call can still reference it.
  String? get lastCompletedSessionId => _lastCompletedSessionId;

  static const _welcome = ChatMessage(
    role: 'bot',
    text: 'Hello! I\'m DoctorBot, your AI health assistant powered by MediMe Core Technologies. '
        'I can help you understand symptoms, medications, lab results, and general health questions.\n\nHow can I help you today?',
  );

  ChatBloc(this._repo) : super(ChatReady(messages: const [_welcome])) {
    on<SendChatMessage>(_onSend);
    on<SummarizeSessionRequested>(_onSummarize);
  }

  // Side-effect-only: no disruptive state emits. Best-effort background summary.
  Future<void> _onSummarize(
      SummarizeSessionRequested event, Emitter<ChatState> emit) async {
    final id = _sessionId;
    if (id == null) return;
    await _repo.summarizeSession(id);
  }

  Future<void> _onSend(SendChatMessage event, Emitter<ChatState> emit) async {
    final current = state is ChatReady ? (state as ChatReady).messages : [_welcome];
    final userMsg = ChatMessage(role: 'user', text: event.message);
    final withUser = [...current, userMsg];

    emit(ChatReady(messages: withUser, isTyping: true));
    try {
      final r = await _repo.sendTriage(event.message, sessionId: _sessionId);
      _sessionId = r.sessionId;
      final botMsg = ChatMessage(
        role: 'bot',
        text: r.isEmergency
            ? '🚨 ${r.responseText}'
            : r.responseText,
        bookSpecialty: r.shouldOfferBooking ? r.bookSpecialty : null,
        triageSpecialty: r.isComplete ? r.specialty : null,
        triageUrgency: r.isComplete ? r.urgency : null,
        triageSymptoms: r.isComplete ? r.symptoms : const [],
        triadDifferentials: r.isComplete ? r.differentials : const <DifferentialDto>[],
        isTriageComplete: r.isComplete,
        isEmergency: r.isEmergency,
      );
      emit(ChatReady(messages: [...withUser, botMsg]));
      // Reset session after triage completes so the next patient message
      // starts a fresh session instead of re-seeding the same engine thread.
      if (r.isComplete) {
        _lastCompletedSessionId = _sessionId;
        _sessionId = null;
        _repo.summarizeSession(_lastCompletedSessionId!).ignore();
      }
    } catch (_) {
      // Never surface raw backend error bodies (e.g. "Access token required")
      // as a bot bubble. Show a friendly, generic retry message instead.
      const errMsg = ChatMessage(
        role: 'bot',
        text: 'Something went wrong — please try again.',
      );
      emit(ChatReady(messages: [...withUser, errMsg]));
    }
  }
}
