// Auth-domain DTOs — plain Dart, no code generation required.
import 'user_dto.dart';

class LoginResponseDto {
  final String? accessToken;
  final String? refreshToken;
  final bool requiresEmailVerification;
  final String? email;
  final bool requiresMfa;
  final String? mfaToken;
  final String? mfaPreference;
  final UserDto? user;

  const LoginResponseDto({
    this.accessToken,
    this.refreshToken,
    this.requiresEmailVerification = false,
    this.email,
    this.requiresMfa = false,
    this.mfaToken,
    this.mfaPreference,
    this.user,
  });

  factory LoginResponseDto.fromJson(Map<String, dynamic> json) => LoginResponseDto(
        accessToken: json['accessToken'] as String?,
        refreshToken: json['refreshToken'] as String?,
        requiresEmailVerification: json['requiresEmailVerification'] == true,
        email: json['email'] as String?,
        requiresMfa: json['requiresMfa'] == true,
        mfaToken: json['mfaToken'] as String?,
        mfaPreference: json['mfaPreference'] as String?,
        user: json['user'] is Map<String, dynamic>
            ? UserDto.fromJson(json['user'] as Map<String, dynamic>)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'requiresEmailVerification': requiresEmailVerification,
        'email': email,
        'requiresMfa': requiresMfa,
        'mfaToken': mfaToken,
        'mfaPreference': mfaPreference,
        'user': user?.toJson(),
      };
}

class RegisterResponseDto {
  final String? accessToken;
  final String? refreshToken;
  final bool requiresEmailVerification;
  final String? email;
  final UserDto? user;

  const RegisterResponseDto({
    this.accessToken,
    this.refreshToken,
    this.requiresEmailVerification = false,
    this.email,
    this.user,
  });

  factory RegisterResponseDto.fromJson(Map<String, dynamic> json) => RegisterResponseDto(
        accessToken: json['accessToken'] as String?,
        refreshToken: json['refreshToken'] as String?,
        requiresEmailVerification: json['requiresEmailVerification'] == true,
        email: json['email'] as String?,
        user: json['user'] is Map<String, dynamic>
            ? UserDto.fromJson(json['user'] as Map<String, dynamic>)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'requiresEmailVerification': requiresEmailVerification,
        'email': email,
        'user': user?.toJson(),
      };
}

class VerifyEmailResponseDto {
  final String? accessToken;
  final String? refreshToken;
  final UserDto? user;

  const VerifyEmailResponseDto({this.accessToken, this.refreshToken, this.user});

  factory VerifyEmailResponseDto.fromJson(Map<String, dynamic> json) => VerifyEmailResponseDto(
        accessToken: json['accessToken'] as String?,
        refreshToken: json['refreshToken'] as String?,
        user: json['user'] is Map<String, dynamic>
            ? UserDto.fromJson(json['user'] as Map<String, dynamic>)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'user': user?.toJson(),
      };
}

class MfaVerifyResponseDto {
  final String? accessToken;
  final String? refreshToken;
  final UserDto? user;

  const MfaVerifyResponseDto({this.accessToken, this.refreshToken, this.user});

  factory MfaVerifyResponseDto.fromJson(Map<String, dynamic> json) => MfaVerifyResponseDto(
        accessToken: json['accessToken'] as String?,
        refreshToken: json['refreshToken'] as String?,
        user: json['user'] is Map<String, dynamic>
            ? UserDto.fromJson(json['user'] as Map<String, dynamic>)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'user': user?.toJson(),
      };
}

class MfaSetupDto {
  final String qrCodeDataUrl;
  final String manualEntryKey;

  const MfaSetupDto({required this.qrCodeDataUrl, required this.manualEntryKey});

  factory MfaSetupDto.fromJson(Map<String, dynamic> json) => MfaSetupDto(
        qrCodeDataUrl: json['qrCodeDataUrl'] as String? ?? '',
        manualEntryKey: json['manualEntryKey'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'qrCodeDataUrl': qrCodeDataUrl,
        'manualEntryKey': manualEntryKey,
      };
}
