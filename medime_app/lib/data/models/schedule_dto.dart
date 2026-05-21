// Schedule-domain DTOs — plain Dart, no code generation required.

class ScheduleItemDto {
  final String? id;
  final String? title;
  final String? type;
  final String? time;
  final bool completed;
  final String? date;
  final String? notes;

  const ScheduleItemDto({
    this.id,
    this.title,
    this.type,
    this.time,
    this.completed = false,
    this.date,
    this.notes,
  });

  factory ScheduleItemDto.fromJson(Map<String, dynamic> json) => ScheduleItemDto(
        id: json['id']?.toString(),
        title: json['title'] as String?,
        type: json['type'] as String?,
        time: json['time'] as String?,
        completed: json['completed'] == true,
        date: json['date'] as String?,
        notes: json['notes'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'time': time,
        'completed': completed,
        'date': date,
        'notes': notes,
      };
}
