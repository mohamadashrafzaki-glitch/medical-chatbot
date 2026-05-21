// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'family_member_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$FamilyMemberDtoImpl _$$FamilyMemberDtoImplFromJson(
        Map<String, dynamic> json) =>
    _$FamilyMemberDtoImpl(
      id: json['id'] as String?,
      name: json['name'] as String?,
      relationship: json['relationship'] as String?,
      bloodType: json['blood_type'] as String?,
      dateOfBirth: json['date_of_birth'] as String?,
      primaryDoctor: json['primary_doctor'] as String?,
    );

Map<String, dynamic> _$$FamilyMemberDtoImplToJson(
        _$FamilyMemberDtoImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'relationship': instance.relationship,
      'blood_type': instance.bloodType,
      'date_of_birth': instance.dateOfBirth,
      'primary_doctor': instance.primaryDoctor,
    };
