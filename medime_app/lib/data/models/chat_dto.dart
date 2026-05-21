// Chat-domain DTOs — plain Dart, no code generation required.

class ChatResponseDto {
  final String? sessionId;
  final String? reply;
  final String? message;

  const ChatResponseDto({this.sessionId, this.reply, this.message});

  factory ChatResponseDto.fromJson(Map<String, dynamic> json) => ChatResponseDto(
        sessionId: json['sessionId'] as String?,
        reply: json['reply'] as String?,
        message: json['message'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'reply': reply,
        'message': message,
      };
}
