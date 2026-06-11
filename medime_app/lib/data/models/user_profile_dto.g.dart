// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_profile_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$UserProfileDtoImpl _$$UserProfileDtoImplFromJson(Map<String, dynamic> json) =>
    _$UserProfileDtoImpl(
      id: json['id'] as String?,
      firstName: json['first_name'] as String?,
      lastName: json['last_name'] as String?,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      city: json['city'] as String?,
      country: json['country'] as String?,
      gender: json['gender'] as String?,
      bloodType: json['blood_type'] as String?,
      dateOfBirth: json['date_of_birth'] as String?,
      chronicDiseases: json['chronic_diseases'] as String?,
      previousOperations: json['previous_operations'] as String?,
      transplants: json['transplants'] as String?,
      organDonor: json['organ_donor'] as bool?,
      emergencyContactName: json['emergency_contact_name'] as String?,
      emergencyContactRelationship:
          json['emergency_contact_relationship'] as String?,
      emergencyContactPhone: json['emergency_contact_phone'] as String?,
      maritalStatus: json['marital_status'] as String?,
      role: json['role'] as String?,
      roles:
          (json['roles'] as List<dynamic>?)?.map((e) => e as String).toList(),
      isEmailVerified: json['is_email_verified'] as bool?,
      mfaEnabled: json['mfa_enabled'] as bool?,
      nationalIdLast4: json['national_id_last4'] as String?,
      idType: json['id_type'] as String?,
      requireJoinNow: json['require_join_now'] as bool?,
    );

Map<String, dynamic> _$$UserProfileDtoImplToJson(
        _$UserProfileDtoImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'first_name': instance.firstName,
      'last_name': instance.lastName,
      'email': instance.email,
      'phone': instance.phone,
      'city': instance.city,
      'country': instance.country,
      'gender': instance.gender,
      'blood_type': instance.bloodType,
      'date_of_birth': instance.dateOfBirth,
      'chronic_diseases': instance.chronicDiseases,
      'previous_operations': instance.previousOperations,
      'transplants': instance.transplants,
      'organ_donor': instance.organDonor,
      'emergency_contact_name': instance.emergencyContactName,
      'emergency_contact_relationship': instance.emergencyContactRelationship,
      'emergency_contact_phone': instance.emergencyContactPhone,
      'marital_status': instance.maritalStatus,
      'role': instance.role,
      'roles': instance.roles,
      'is_email_verified': instance.isEmailVerified,
      'mfa_enabled': instance.mfaEnabled,
      'national_id_last4': instance.nationalIdLast4,
      'id_type': instance.idType,
      'require_join_now': instance.requireJoinNow,
    };
