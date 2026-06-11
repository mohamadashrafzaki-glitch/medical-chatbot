import 'package:freezed_annotation/freezed_annotation.dart';

part 'user_profile_dto.freezed.dart';
part 'user_profile_dto.g.dart';

@freezed
class UserProfileDto with _$UserProfileDto {
  const factory UserProfileDto({
    String? id,
    @JsonKey(name: 'first_name') String? firstName,
    @JsonKey(name: 'last_name') String? lastName,
    String? email,
    String? phone,
    String? city,
    String? country,
    String? gender,
    @JsonKey(name: 'blood_type') String? bloodType,
    @JsonKey(name: 'date_of_birth') String? dateOfBirth,
    @JsonKey(name: 'chronic_diseases') String? chronicDiseases,
    @JsonKey(name: 'previous_operations') String? previousOperations,
    String? transplants,
    @JsonKey(name: 'organ_donor') bool? organDonor,
    @JsonKey(name: 'emergency_contact_name') String? emergencyContactName,
    @JsonKey(name: 'emergency_contact_relationship') String? emergencyContactRelationship,
    @JsonKey(name: 'emergency_contact_phone') String? emergencyContactPhone,
    @JsonKey(name: 'marital_status') String? maritalStatus,
    String? role,
    List<String>? roles,
    @JsonKey(name: 'is_email_verified') bool? isEmailVerified,
    @JsonKey(name: 'mfa_enabled') bool? mfaEnabled,
    @JsonKey(name: 'national_id_last4') String? nationalIdLast4,
    @JsonKey(name: 'id_type') String? idType,
    @JsonKey(name: 'require_join_now') bool? requireJoinNow,
  }) = _UserProfileDto;

  factory UserProfileDto.fromJson(Map<String, dynamic> json) =>
      _$UserProfileDtoFromJson(json);
}
