// Doctor availability DTO — plain Dart, no code generation required.

class DoctorAvailabilityDto {
  final String? date;
  final List<String> slots;

  const DoctorAvailabilityDto({
    this.date,
    this.slots = const [],
  });

  factory DoctorAvailabilityDto.fromJson(Map<String, dynamic> json) => DoctorAvailabilityDto(
        date: json['date'] as String?,
        slots: (json['slots'] as List<dynamic>?)
                ?.map((s) => s.toString())
                .toList() ??
            const [],
      );

  Map<String, dynamic> toJson() => {
        'date': date,
        'slots': slots,
      };
}
