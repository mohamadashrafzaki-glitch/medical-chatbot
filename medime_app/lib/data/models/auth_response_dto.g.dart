// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_response_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$AuthResponseDtoImpl _$$AuthResponseDtoImplFromJson(
        Map<String, dynamic> json) =>
    _$AuthResponseDtoImpl(
      accessToken: json['accessToken'] as String?,
      refreshToken: json['refreshToken'] as String?,
      user: json['user'] == null
          ? null
          : UserProfileDto.fromJson(json['user'] as Map<String, dynamic>),
      requiresEmailVerification: json['requiresEmailVerification'] as bool?,
      email: json['email'] as String?,
      requiresMfa: json['requiresMfa'] as bool?,
      mfaToken: json['mfaToken'] as String?,
      mfaPreference: json['mfaPreference'] as String?,
      requiresApproval: json['requiresApproval'] as bool?,
      approvalId: json['approvalId'] as String?,
    );

Map<String, dynamic> _$$AuthResponseDtoImplToJson(
        _$AuthResponseDtoImpl instance) =>
    <String, dynamic>{
      'accessToken': instance.accessToken,
      'refreshToken': instance.refreshToken,
      'user': instance.user,
      'requiresEmailVerification': instance.requiresEmailVerification,
      'email': instance.email,
      'requiresMfa': instance.requiresMfa,
      'mfaToken': instance.mfaToken,
      'mfaPreference': instance.mfaPreference,
      'requiresApproval': instance.requiresApproval,
      'approvalId': instance.approvalId,
    };
