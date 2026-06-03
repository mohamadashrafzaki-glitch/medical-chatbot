import 'package:freezed_annotation/freezed_annotation.dart';

part 'doctor_dto.freezed.dart';
part 'doctor_dto.g.dart';

num? _numFromDynamic(dynamic v) => v == null ? null : num.tryParse(v.toString());

@freezed
class DoctorDto with _$DoctorDto {
  const DoctorDto._();

  const factory DoctorDto({
    String? id,
    @JsonKey(name: 'first_name') String? firstName,
    @JsonKey(name: 'last_name') String? lastName,
    String? specialization,
    @JsonKey(name: 'facility_name') String? facilityName,
    @JsonKey(name: 'consultation_price', fromJson: _numFromDynamic) num? consultationPrice,
    @JsonKey(name: 'is_available_today') bool? isAvailableToday,
    String? education,
    String? fellowship,
    @JsonKey(name: 'experience_years') int? experienceYears,
    String? bio,
    String? city,
    String? country,
  }) = _DoctorDto;

  factory DoctorDto.fromJson(Map<String, dynamic> json) =>
      _$DoctorDtoFromJson(json);

  String get fullName =>
      'Dr. ${[firstName, lastName].whereType<String>().join(' ')}'.trim();
}
