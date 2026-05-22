// Chat session and message DTOs — plain Dart, no code generation required.

class ChatSessionDto {
  final String? id;
  final String? createdAt;
  final String? updatedAt;
  final int? messageCount;

  const ChatSessionDto({
    this.id,
    this.createdAt,
    this.updatedAt,
    this.messageCount,
  });

  factory ChatSessionDto.fromJson(Map<String, dynamic> json) => ChatSessionDto(
        id: json['id']?.toString(),
        createdAt: (json['created_at'] ?? json['createdAt']) as String?,
        updatedAt: (json['updated_at'] ?? json['updatedAt']) as String?,
        messageCount: (json['message_count'] ?? json['messageCount']) as int?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'message_count': messageCount,
      };
}

class ChatMessageDto {
  final String? id;
  final String? role;
  final String? content;
  final String? createdAt;

  const ChatMessageDto({
    this.id,
    this.role,
    this.content,
    this.createdAt,
  });

  factory ChatMessageDto.fromJson(Map<String, dynamic> json) => ChatMessageDto(
        id: json['id']?.toString(),
        role: json['role'] as String?,
        content: json['content'] as String?,
        createdAt: (json['created_at'] ?? json['createdAt']) as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role,
        'content': content,
        'created_at': createdAt,
      };
}
