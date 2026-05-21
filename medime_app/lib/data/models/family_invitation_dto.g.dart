// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'family_invitation_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$FamilyInvitationDtoImpl _$$FamilyInvitationDtoImplFromJson(
        Map<String, dynamic> json) =>
    _$FamilyInvitationDtoImpl(
      id: json['id'] as String?,
      token: json['token'] as String?,
      firstName: json['first_name'] as String?,
      lastName: json['last_name'] as String?,
      inviterEmail: json['inviter_email'] as String?,
      email: json['email'] as String?,
      relationship: json['relationship'] as String?,
      status: json['status'] as String?,
    );

Map<String, dynamic> _$$FamilyInvitationDtoImplToJson(
        _$FamilyInvitationDtoImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'token': instance.token,
      'first_name': instance.firstName,
      'last_name': instance.lastName,
      'inviter_email': instance.inviterEmail,
      'email': instance.email,
      'relationship': instance.relationship,
      'status': instance.status,
    };
