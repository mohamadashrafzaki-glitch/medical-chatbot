import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/di/service_locator.dart';
import '../../../data/repositories/auth_repository.dart';

class ChatbotPage extends StatefulWidget {
  const ChatbotPage({super.key});
  @override State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  final _chatRepo = getIt<ChatRepository>();
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<Map<String, String>> _messages = [];
  String? _sessionId;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _messages.add({'role': 'assistant', 'content': 'Hello! I am DoctorBot, your AI health assistant. Please remember I am not a substitute for a licensed medical professional. How can I help you today?\n\n**Try asking:** *What are common symptoms of the flu?* or *How can I manage seasonal allergies?*'});
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    setState(() { _messages.add({'role': 'user', 'content': text}); _isLoading = true; });
    _scrollToBottom();

    try {
      final result = await _chatRepo.sendMessage(text, sessionId: _sessionId);
      _sessionId = result['sessionId'];
      setState(() { _messages.add({'role': 'assistant', 'content': result['response']}); _isLoading = false; });
    } catch (e) {
      setState(() { _messages.add({'role': 'assistant', 'content': 'Sorry, I encountered an error. Please try again.'}); _isLoading = false; });
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(_scrollController.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: AppColors.cardPink, borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.smart_toy, color: Colors.white, size: 20)),
          const SizedBox(width: 10),
          const Text('DoctorBot'),
        ]),
      ),
      body: Column(children: [
        // Chat messages
        Expanded(child: ListView.builder(
          controller: _scrollController, padding: const EdgeInsets.all(16),
          itemCount: _messages.length + (_isLoading ? 1 : 0),
          itemBuilder: (_, i) {
            if (i == _messages.length && _isLoading) {
              return Align(alignment: Alignment.centerLeft, child: Container(
                margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(16)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
                  const SizedBox(width: 8), const Text('Thinking...', style: TextStyle(fontSize: 13)),
                ]),
              ));
            }
            final msg = _messages[i];
            final isUser = msg['role'] == 'user';
            return Align(
              alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                decoration: BoxDecoration(
                  color: isUser ? AppColors.primary : AppColors.background,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isUser ? 16 : 4),
                    bottomRight: Radius.circular(isUser ? 4 : 16),
                  ),
                ),
                child: Text(msg['content']!, style: TextStyle(
                  color: isUser ? Colors.white : AppColors.textPrimary, fontSize: 14, height: 1.4)),
              ),
            );
          },
        )),

        // Input bar
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -2))]),
          child: SafeArea(child: Row(children: [
            Expanded(child: TextField(
              controller: _controller, textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
              decoration: InputDecoration(
                hintText: 'Ask DoctorBot a health question...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                filled: true, fillColor: AppColors.background,
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            )),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _sendMessage,
              child: Container(width: 44, height: 44,
                decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                child: const Icon(Icons.send_rounded, color: Colors.white, size: 20)),
            ),
          ])),
        ),
      ]),
    );
  }
}
