import 'package:freezed_annotation/freezed_annotation.dart';
import 'user_profile_dto.dart';

part 'auth_response_dto.freezed.dart';
part 'auth_response_dto.g.dart';

@freezed
class AuthResponseDto with _$AuthResponseDto {
  const factory AuthResponseDto({
    String? accessToken,
    String? refreshToken,
    UserProfileDto? user,
    bool? requiresEmailVerification,
    String? email,
    bool? requiresMfa,
    String? mfaToken,
    String? mfaPreference,
    bool? requiresApproval,
    String? approvalId,
  }) = _AuthResponseDto;

  factory AuthResponseDto.fromJson(Map<String, dynamic> json) =>
      _$AuthResponseDtoFromJson(json);
}
