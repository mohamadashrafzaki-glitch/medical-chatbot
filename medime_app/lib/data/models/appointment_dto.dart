// Booking/appointment-domain DTO — plain Dart, no code generation required.

class AppointmentDto {
  final String? id;
  final String? doctorId;
  final String? doctorFirst;
  final String? doctorLast;
  final String? specialization;
  final String? appointmentDate;
  final String? startTime;
  final String? endTime;
  final String? status;
  final String? appointmentType;
  final num? consultationFee;
  final num? totalDue;
  final String? confirmationId;
  final String? notes;
  final String? patientJoinedAt;
  final bool? requireJoinNow;

  const AppointmentDto({
    this.id,
    this.doctorId,
    this.doctorFirst,
    this.doctorLast,
    this.specialization,
    this.appointmentDate,
    this.startTime,
    this.endTime,
    this.status,
    this.appointmentType,
    this.consultationFee,
    this.totalDue,
    this.confirmationId,
    this.notes,
    this.patientJoinedAt,
    this.requireJoinNow,
  });

  factory AppointmentDto.fromJson(Map<String, dynamic> json) => AppointmentDto(
        id: json['id']?.toString(),
        doctorId: (json['doctor_id'] ?? json['doctorId'])?.toString(),
        doctorFirst: (json['doctor_first'] ?? json['doctorFirst']) as String?,
        doctorLast: (json['doctor_last'] ?? json['doctorLast']) as String?,
        specialization: json['specialization'] as String?,
        appointmentDate: (json['appointment_date'] ?? json['appointmentDate']) as String?,
        startTime: (json['start_time'] ?? json['startTime']) as String?,
        endTime: (json['end_time'] ?? json['endTime']) as String?,
        status: json['status'] as String?,
        appointmentType: (json['appointment_type'] ?? json['appointmentType']) as String?,
        consultationFee: _parseNum(json['consultation_fee'] ?? json['consultationFee']),
        totalDue: _parseNum(json['total_due'] ?? json['totalDue']),
        confirmationId: (json['confirmation_id'] ?? json['confirmationId']) as String?,
        notes: json['notes'] as String?,
        patientJoinedAt: (json['patient_joined_at'] ?? json['patientJoinedAt']) as String?,
        requireJoinNow: (json['require_join_now'] ?? json['requireJoinNow']) as bool?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'doctor_id': doctorId,
        'doctor_first': doctorFirst,
        'doctor_last': doctorLast,
        'specialization': specialization,
        'appointment_date': appointmentDate,
        'start_time': startTime,
        'end_time': endTime,
        'status': status,
        'appointment_type': appointmentType,
        'consultation_fee': consultationFee,
        'total_due': totalDue,
        'confirmation_id': confirmationId,
        'notes': notes,
        'patient_joined_at': patientJoinedAt,
        'require_join_now': requireJoinNow,
      };
}

num? _parseNum(dynamic v) => v == null ? null : num.tryParse(v.toString());
