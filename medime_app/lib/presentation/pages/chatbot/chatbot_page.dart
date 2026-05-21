import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/color_extensions.dart';
import '../../../data/models/chat_response_dto.dart';
import '../../../data/repositories/auth_repository.dart';

class ChatbotPage extends StatefulWidget {
  const ChatbotPage({super.key});
  @override State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  final _chatRepo = getIt<ChatRepository>();
  final _api = getIt<ApiClient>();
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _stt = SpeechToText();
  final List<Map<String, String>> _messages = [];
  String? _sessionId;
  bool _isLoading = false;
  bool _consentGranted = false;
  bool _isListening = false;

  @override
  void initState() {
    super.initState();
    _messages.add({'role': 'assistant', 'content': 'Hello! I am DoctorBot, your AI health assistant. Please remember I am not a substitute for a licensed medical professional. How can I help you today?\n\n**Try asking:** *What are common symptoms of the flu?* or *How can I manage seasonal allergies?*'});
    _checkConsent();
  }

  Future<void> _checkConsent() async {
    final prefs = await SharedPreferences.getInstance();
    final granted = prefs.getBool('ai_consent_granted');
    if (granted == true) {
      setState(() => _consentGranted = true);
    } else if (granted == false) {
      if (mounted) context.pop();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showConsentDialog());
    }
  }

  Future<void> _showConsentDialog() async {
    if (!mounted) return;
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('AI Data Sharing Consent'),
        content: const Text(
          'DoctorBot is powered by Google Gemini AI. Your health questions '
          'will be processed by Google\'s servers.\n\n'
          'We do not share your personal identity — only your questions.\n\n'
          'Do you consent to this data sharing?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Decline', style: TextStyle(color: Colors.red)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Accept'),
          ),
        ],
      ),
    );

    final prefs = await SharedPreferences.getInstance();
    if (result == true) {
      await prefs.setBool('ai_consent_granted', true);
      try {
        await _api.post('/gdpr/consent', data: {
          'consentType': 'ai_data_sharing',
          'granted': true,
        });
      } catch (_) {}
      if (mounted) setState(() => _consentGranted = true);
    } else {
      await prefs.setBool('ai_consent_granted', false);
      if (mounted) context.pop();
    }
  }

  @override
  void dispose() {
    _stt.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _stt.stop();
      setState(() => _isListening = false);
      return;
    }
    final localeId = Localizations.localeOf(context).languageCode == 'ar' ? 'ar_SA' : 'en_US';
    final available = await _stt.initialize(
      onError: (_) => setState(() => _isListening = false),
    );
    if (!available) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone not available or permission denied')));
      }
      return;
    }
    setState(() => _isListening = true);
    await _stt.listen(
      onResult: (result) {
        setState(() => _controller.text = result.recognizedWords);
        if (result.finalResult) {
          setState(() => _isListening = false);
          if (_controller.text.trim().isNotEmpty) _sendMessage();
        }
      },
      localeId: localeId,
      cancelOnError: true,
    );
  }

  Future<void> _sendMessage() async {
    if (!_consentGranted) {
      _showConsentDialog();
      return;
    }
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    setState(() { _messages.add({'role': 'user', 'content': text}); _isLoading = true; });
    _scrollToBottom();

    try {
      final ChatResponseDto result = await _chatRepo.sendMessage(text, sessionId: _sessionId);
      _sessionId = result.sessionId;
      setState(() { _messages.add({'role': 'assistant', 'content': result.response ?? ''}); _isLoading = false; });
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
          Text(AppLocalizations.of(context).t('doctorBotTitle')),
        ]),
      ),
      body: Column(children: [
        // Chat messages
        Expanded(child: ListView.builder(
          controller: _scrollController, padding: const EdgeInsets.all(16),
          itemCount: _messages.length + (_isLoading ? 1 : 0),
          itemBuilder: (_, i) {
            if (i == _messages.length && _isLoading) {
              return Align(alignment: AlignmentDirectional.centerStart, child: Container(
                margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: context.appCanvas, borderRadius: BorderRadius.circular(16)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
                  const SizedBox(width: 8), const Text('Thinking...', style: TextStyle(fontSize: 13)),
                ]),
              ));
            }
            final msg = _messages[i];
            final isUser = msg['role'] == 'user';
            return Align(
              alignment: isUser ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                decoration: BoxDecoration(
                  color: isUser ? AppColors.primary : context.appCanvas,
                  borderRadius: BorderRadiusDirectional.only(
                    topStart: const Radius.circular(16), topEnd: const Radius.circular(16),
                    bottomStart: Radius.circular(isUser ? 16 : 4),
                    bottomEnd: Radius.circular(isUser ? 4 : 16),
                  ),
                ),
                child: Text(msg['content']!, style: TextStyle(
                  color: isUser ? Colors.white : context.appOnSurface, fontSize: 14, height: 1.4)),
              ),
            );
          },
        )),

        // Input bar
        Container(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
          decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -2))]),
          child: SafeArea(child: Row(children: [
            Expanded(child: TextField(
              controller: _controller, textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
              decoration: InputDecoration(
                hintText: _isListening
                    ? 'Listening...'
                    : AppLocalizations.of(context).t('askDoctorBot'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                filled: true, fillColor: context.appCanvas,
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            )),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _toggleListening,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44, height: 44,
                decoration: BoxDecoration(
                  color: _isListening ? AppColors.error : context.appCanvas,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                  color: _isListening ? Colors.white : context.appOnSurfaceMuted, size: 20),
              ),
            ),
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

