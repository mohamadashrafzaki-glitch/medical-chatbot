// Doctor-domain DTOs — plain Dart, no code generation required.

class DoctorDto {
  final String? id;
  final String? firstName;
  final String? lastName;
  final String? specialization;
  final String? education;
  final String? fellowship;
  final int experienceYears;
  final num consultationPrice;
  final String? bio;
  final String? city;
  final String? country;

  const DoctorDto({
    this.id,
    this.firstName,
    this.lastName,
    this.specialization,
    this.education,
    this.fellowship,
    this.experienceYears = 0,
    this.consultationPrice = 0,
    this.bio,
    this.city,
    this.country,
  });

  factory DoctorDto.fromJson(Map<String, dynamic> json) => DoctorDto(
        id: json['id']?.toString(),
        firstName: (json['firstName'] ?? json['first_name']) as String?,
        lastName: (json['lastName'] ?? json['last_name']) as String?,
        specialization: json['specialization'] as String?,
        education: json['education'] as String?,
        fellowship: json['fellowship'] as String?,
        experienceYears: (json['experience_years'] ?? json['experienceYears'] ?? 0) as int,
        consultationPrice: (json['consultation_price'] ?? json['consultationPrice'] ?? 0) as num,
        bio: json['bio'] as String?,
        city: json['city'] as String?,
        country: json['country'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'first_name': firstName,
        'last_name': lastName,
        'specialization': specialization,
        'education': education,
        'fellowship': fellowship,
        'experience_years': experienceYears,
        'consultation_price': consultationPrice,
        'bio': bio,
        'city': city,
        'country': country,
      };
}

class DoctorAvailabilityDto {
  final String doctorId;
  final String date;
  final List<String> availableSlots;

  const DoctorAvailabilityDto({
    required this.doctorId,
    required this.date,
    required this.availableSlots,
  });

  factory DoctorAvailabilityDto.fromJson(Map<String, dynamic> json) => DoctorAvailabilityDto(
        doctorId: json['doctorId']?.toString() ?? '',
        date: json['date'] as String? ?? '',
        availableSlots: json['availableSlots'] is List
            ? List<String>.from(json['availableSlots'] as List)
            : const [],
      );

  Map<String, dynamic> toJson() => {
        'doctorId': doctorId,
        'date': date,
        'availableSlots': availableSlots,
      };
}
