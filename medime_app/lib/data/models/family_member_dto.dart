import 'package:freezed_annotation/freezed_annotation.dart';

part 'family_member_dto.freezed.dart';
part 'family_member_dto.g.dart';

@freezed
class FamilyMemberDto with _$FamilyMemberDto {
  const factory FamilyMemberDto({
    String? id,
    String? name,
    String? relationship,
    @JsonKey(name: 'blood_type') String? bloodType,
    @JsonKey(name: 'date_of_birth') String? dateOfBirth,
    @JsonKey(name: 'primary_doctor') String? primaryDoctor,
  }) = _FamilyMemberDto;

  factory FamilyMemberDto.fromJson(Map<String, dynamic> json) =>
      _$FamilyMemberDtoFromJson(json);
}
