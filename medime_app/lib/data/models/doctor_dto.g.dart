// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'doctor_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$DoctorDtoImpl _$$DoctorDtoImplFromJson(Map<String, dynamic> json) =>
    _$DoctorDtoImpl(
      id: json['id'] as String?,
      firstName: json['first_name'] as String?,
      lastName: json['last_name'] as String?,
      specialization: json['specialization'] as String?,
      facilityName: json['facility_name'] as String?,
      consultationPrice: _numFromDynamic(json['consultation_price']),
      isAvailableToday: json['is_available_today'] as bool?,
      education: json['education'] as String?,
      fellowship: json['fellowship'] as String?,
      experienceYears: (json['experience_years'] as num?)?.toInt(),
      bio: json['bio'] as String?,
      city: json['city'] as String?,
      country: json['country'] as String?,
    );

Map<String, dynamic> _$$DoctorDtoImplToJson(_$DoctorDtoImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'first_name': instance.firstName,
      'last_name': instance.lastName,
      'specialization': instance.specialization,
      'facility_name': instance.facilityName,
      'consultation_price': instance.consultationPrice,
      'is_available_today': instance.isAvailableToday,
      'education': instance.education,
      'fellowship': instance.fellowship,
      'experience_years': instance.experienceYears,
      'bio': instance.bio,
      'city': instance.city,
      'country': instance.country,
    };
