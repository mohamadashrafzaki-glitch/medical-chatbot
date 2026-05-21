// Notification-domain DTOs — plain Dart, no code generation required.

class NotificationDto {
  final String? id;
  final String? title;
  final String? body;
  final String? type;
  final bool isRead;
  final String? createdAt;
  final Map<String, dynamic> data;

  const NotificationDto({
    this.id,
    this.title,
    this.body,
    this.type,
    this.isRead = false,
    this.createdAt,
    this.data = const {},
  });

  factory NotificationDto.fromJson(Map<String, dynamic> json) => NotificationDto(
        id: json['id']?.toString(),
        title: json['title'] as String?,
        body: json['body'] as String?,
        type: json['type'] as String?,
        isRead: json['is_read'] == true || json['isRead'] == true,
        createdAt: (json['createdAt'] ?? json['created_at']) as String?,
        data: json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : const {},
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'type': type,
        'is_read': isRead,
        'createdAt': createdAt,
        'data': data,
      };
}
