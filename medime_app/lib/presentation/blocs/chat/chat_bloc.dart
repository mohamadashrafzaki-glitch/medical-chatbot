import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/error_parser.dart';
import '../../../data/repositories/auth_repository.dart';

abstract class ChatEvent {}
class SendChatMessage extends ChatEvent {
  final String message;
  SendChatMessage(this.message);
}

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
  const ChatMessage({required this.role, required this.text});
}

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final ChatRepository _repo;
  String? _sessionId;

  static const _welcome = ChatMessage(
    role: 'bot',
    text: 'Hello! I\'m DoctorBot, your AI health assistant powered by MediMe Core Technologies. '
        'I can help you understand symptoms, medications, lab results, and general health questions.\n\nHow can I help you today?',
  );

  ChatBloc(this._repo) : super(ChatReady(messages: const [_welcome])) {
    on<SendChatMessage>(_onSend);
  }

  Future<void> _onSend(SendChatMessage event, Emitter<ChatState> emit) async {
    final current = state is ChatReady ? (state as ChatReady).messages : [_welcome];
    final userMsg = ChatMessage(role: 'user', text: event.message);
    final withUser = [...current, userMsg];

    emit(ChatReady(messages: withUser, isTyping: true));
    try {
      final response = await _repo.sendMessage(event.message, sessionId: _sessionId);
      _sessionId = response.sessionId;
      final botMsg = ChatMessage(role: 'bot', text: response.response ?? '...');
      emit(ChatReady(messages: [...withUser, botMsg]));
    } catch (e) {
      final errMsg = ChatMessage(role: 'bot', text: parseApiError(e));
      emit(ChatReady(messages: [...withUser, errMsg]));
    }
  }
}
