import 'package:freezed_annotation/freezed_annotation.dart';

part 'family_invitation_dto.freezed.dart';
part 'family_invitation_dto.g.dart';

@freezed
class FamilyInvitationDto with _$FamilyInvitationDto {
  const factory FamilyInvitationDto({
    String? id,
    String? token,
    @JsonKey(name: 'first_name') String? firstName,
    @JsonKey(name: 'last_name') String? lastName,
    @JsonKey(name: 'inviter_email') String? inviterEmail,
    String? email,
    String? relationship,
    String? status,
  }) = _FamilyInvitationDto;

  factory FamilyInvitationDto.fromJson(Map<String, dynamic> json) =>
      _$FamilyInvitationDtoFromJson(json);
}
