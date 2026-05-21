// Report-domain DTOs — plain Dart, no code generation required.

class ReportDto {
  final String? id;
  final String? title;
  final String? type;
  final String? status;
  final String? createdAt;
  final String? fileUrl;
  final String? doctorName;
  final String? notes;

  const ReportDto({
    this.id,
    this.title,
    this.type,
    this.status,
    this.createdAt,
    this.fileUrl,
    this.doctorName,
    this.notes,
  });

  factory ReportDto.fromJson(Map<String, dynamic> json) => ReportDto(
        id: json['id']?.toString(),
        title: json['title'] as String?,
        type: json['type'] as String?,
        status: json['status'] as String?,
        createdAt: (json['createdAt'] ?? json['created_at']) as String?,
        fileUrl: (json['fileUrl'] ?? json['file_url']) as String?,
        doctorName: (json['doctorName'] ?? json['doctor_name']) as String?,
        notes: json['notes'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'status': status,
        'createdAt': createdAt,
        'fileUrl': fileUrl,
        'doctorName': doctorName,
        'notes': notes,
      };
}
