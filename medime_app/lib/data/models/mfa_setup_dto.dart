import 'package:freezed_annotation/freezed_annotation.dart';

part 'mfa_setup_dto.freezed.dart';
part 'mfa_setup_dto.g.dart';

@freezed
class MfaSetupDto with _$MfaSetupDto {
  const factory MfaSetupDto({
    required String qrCodeDataUrl,
    required String manualEntryKey,
  }) = _MfaSetupDto;

  factory MfaSetupDto.fromJson(Map<String, dynamic> json) =>
      _$MfaSetupDtoFromJson(json);
}
