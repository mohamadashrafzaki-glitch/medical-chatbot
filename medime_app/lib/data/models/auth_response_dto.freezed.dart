// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'auth_response_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

AuthResponseDto _$AuthResponseDtoFromJson(Map<String, dynamic> json) {
  return _AuthResponseDto.fromJson(json);
}

/// @nodoc
mixin _$AuthResponseDto {
  String? get accessToken => throw _privateConstructorUsedError;
  String? get refreshToken => throw _privateConstructorUsedError;
  UserProfileDto? get user => throw _privateConstructorUsedError;
  bool? get requiresEmailVerification => throw _privateConstructorUsedError;
  String? get email => throw _privateConstructorUsedError;
  bool? get requiresMfa => throw _privateConstructorUsedError;
  String? get mfaToken => throw _privateConstructorUsedError;
  String? get mfaPreference => throw _privateConstructorUsedError;
  bool? get requiresApproval => throw _privateConstructorUsedError;
  String? get approvalId => throw _privateConstructorUsedError;

  /// Serializes this AuthResponseDto to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of AuthResponseDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $AuthResponseDtoCopyWith<AuthResponseDto> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $AuthResponseDtoCopyWith<$Res> {
  factory $AuthResponseDtoCopyWith(
          AuthResponseDto value, $Res Function(AuthResponseDto) then) =
      _$AuthResponseDtoCopyWithImpl<$Res, AuthResponseDto>;
  @useResult
  $Res call(
      {String? accessToken,
      String? refreshToken,
      UserProfileDto? user,
      bool? requiresEmailVerification,
      String? email,
      bool? requiresMfa,
      String? mfaToken,
      String? mfaPreference,
      bool? requiresApproval,
      String? approvalId});

  $UserProfileDtoCopyWith<$Res>? get user;
}

/// @nodoc
class _$AuthResponseDtoCopyWithImpl<$Res, $Val extends AuthResponseDto>
    implements $AuthResponseDtoCopyWith<$Res> {
  _$AuthResponseDtoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of AuthResponseDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? accessToken = freezed,
    Object? refreshToken = freezed,
    Object? user = freezed,
    Object? requiresEmailVerification = freezed,
    Object? email = freezed,
    Object? requiresMfa = freezed,
    Object? mfaToken = freezed,
    Object? mfaPreference = freezed,
    Object? requiresApproval = freezed,
    Object? approvalId = freezed,
  }) {
    return _then(_value.copyWith(
      accessToken: freezed == accessToken
          ? _value.accessToken
          : accessToken // ignore: cast_nullable_to_non_nullable
              as String?,
      refreshToken: freezed == refreshToken
          ? _value.refreshToken
          : refreshToken // ignore: cast_nullable_to_non_nullable
              as String?,
      user: freezed == user
          ? _value.user
          : user // ignore: cast_nullable_to_non_nullable
              as UserProfileDto?,
      requiresEmailVerification: freezed == requiresEmailVerification
          ? _value.requiresEmailVerification
          : requiresEmailVerification // ignore: cast_nullable_to_non_nullable
              as bool?,
      email: freezed == email
          ? _value.email
          : email // ignore: cast_nullable_to_non_nullable
              as String?,
      requiresMfa: freezed == requiresMfa
          ? _value.requiresMfa
          : requiresMfa // ignore: cast_nullable_to_non_nullable
              as bool?,
      mfaToken: freezed == mfaToken
          ? _value.mfaToken
          : mfaToken // ignore: cast_nullable_to_non_nullable
              as String?,
      mfaPreference: freezed == mfaPreference
          ? _value.mfaPreference
          : mfaPreference // ignore: cast_nullable_to_non_nullable
              as String?,
      requiresApproval: freezed == requiresApproval
          ? _value.requiresApproval
          : requiresApproval // ignore: cast_nullable_to_non_nullable
              as bool?,
      approvalId: freezed == approvalId
          ? _value.approvalId
          : approvalId // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }

  /// Create a copy of AuthResponseDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserProfileDtoCopyWith<$Res>? get user {
    if (_value.user == null) {
      return null;
    }

    return $UserProfileDtoCopyWith<$Res>(_value.user!, (value) {
      return _then(_value.copyWith(user: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$AuthResponseDtoImplCopyWith<$Res>
    implements $AuthResponseDtoCopyWith<$Res> {
  factory _$$AuthResponseDtoImplCopyWith(_$AuthResponseDtoImpl value,
          $Res Function(_$AuthResponseDtoImpl) then) =
      __$$AuthResponseDtoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String? accessToken,
      String? refreshToken,
      UserProfileDto? user,
      bool? requiresEmailVerification,
      String? email,
      bool? requiresMfa,
      String? mfaToken,
      String? mfaPreference,
      bool? requiresApproval,
      String? approvalId});

  @override
  $UserProfileDtoCopyWith<$Res>? get user;
}

/// @nodoc
class __$$AuthResponseDtoImplCopyWithImpl<$Res>
    extends _$AuthResponseDtoCopyWithImpl<$Res, _$AuthResponseDtoImpl>
    implements _$$AuthResponseDtoImplCopyWith<$Res> {
  __$$AuthResponseDtoImplCopyWithImpl(
      _$AuthResponseDtoImpl _value, $Res Function(_$AuthResponseDtoImpl) _then)
      : super(_value, _then);

  /// Create a copy of AuthResponseDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? accessToken = freezed,
    Object? refreshToken = freezed,
    Object? user = freezed,
    Object? requiresEmailVerification = freezed,
    Object? email = freezed,
    Object? requiresMfa = freezed,
    Object? mfaToken = freezed,
    Object? mfaPreference = freezed,
    Object? requiresApproval = freezed,
    Object? approvalId = freezed,
  }) {
    return _then(_$AuthResponseDtoImpl(
      accessToken: freezed == accessToken
          ? _value.accessToken
          : accessToken // ignore: cast_nullable_to_non_nullable
              as String?,
      refreshToken: freezed == refreshToken
          ? _value.refreshToken
          : refreshToken // ignore: cast_nullable_to_non_nullable
              as String?,
      user: freezed == user
          ? _value.user
          : user // ignore: cast_nullable_to_non_nullable
              as UserProfileDto?,
      requiresEmailVerification: freezed == requiresEmailVerification
          ? _value.requiresEmailVerification
          : requiresEmailVerification // ignore: cast_nullable_to_non_nullable
              as bool?,
      email: freezed == email
          ? _value.email
          : email // ignore: cast_nullable_to_non_nullable
              as String?,
      requiresMfa: freezed == requiresMfa
          ? _value.requiresMfa
          : requiresMfa // ignore: cast_nullable_to_non_nullable
              as bool?,
      mfaToken: freezed == mfaToken
          ? _value.mfaToken
          : mfaToken // ignore: cast_nullable_to_non_nullable
              as String?,
      mfaPreference: freezed == mfaPreference
          ? _value.mfaPreference
          : mfaPreference // ignore: cast_nullable_to_non_nullable
              as String?,
      requiresApproval: freezed == requiresApproval
          ? _value.requiresApproval
          : requiresApproval // ignore: cast_nullable_to_non_nullable
              as bool?,
      approvalId: freezed == approvalId
          ? _value.approvalId
          : approvalId // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$AuthResponseDtoImpl implements _AuthResponseDto {
  const _$AuthResponseDtoImpl(
      {this.accessToken,
      this.refreshToken,
      this.user,
      this.requiresEmailVerification,
      this.email,
      this.requiresMfa,
      this.mfaToken,
      this.mfaPreference,
      this.requiresApproval,
      this.approvalId});

  factory _$AuthResponseDtoImpl.fromJson(Map<String, dynamic> json) =>
      _$$AuthResponseDtoImplFromJson(json);

  @override
  final String? accessToken;
  @override
  final String? refreshToken;
  @override
  final UserProfileDto? user;
  @override
  final bool? requiresEmailVerification;
  @override
  final String? email;
  @override
  final bool? requiresMfa;
  @override
  final String? mfaToken;
  @override
  final String? mfaPreference;
  @override
  final bool? requiresApproval;
  @override
  final String? approvalId;

  @override
  String toString() {
    return 'AuthResponseDto(accessToken: $accessToken, refreshToken: $refreshToken, user: $user, requiresEmailVerification: $requiresEmailVerification, email: $email, requiresMfa: $requiresMfa, mfaToken: $mfaToken, mfaPreference: $mfaPreference, requiresApproval: $requiresApproval, approvalId: $approvalId)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$AuthResponseDtoImpl &&
            (identical(other.accessToken, accessToken) ||
                other.accessToken == accessToken) &&
            (identical(other.refreshToken, refreshToken) ||
                other.refreshToken == refreshToken) &&
            (identical(other.user, user) || other.user == user) &&
            (identical(other.requiresEmailVerification,
                    requiresEmailVerification) ||
                other.requiresEmailVerification == requiresEmailVerification) &&
            (identical(other.email, email) || other.email == email) &&
            (identical(other.requiresMfa, requiresMfa) ||
                other.requiresMfa == requiresMfa) &&
            (identical(other.mfaToken, mfaToken) ||
                other.mfaToken == mfaToken) &&
            (identical(other.mfaPreference, mfaPreference) ||
                other.mfaPreference == mfaPreference) &&
            (identical(other.requiresApproval, requiresApproval) ||
                other.requiresApproval == requiresApproval) &&
            (identical(other.approvalId, approvalId) ||
                other.approvalId == approvalId));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType,
      accessToken,
      refreshToken,
      user,
      requiresEmailVerification,
      email,
      requiresMfa,
      mfaToken,
      mfaPreference,
      requiresApproval,
      approvalId);

  /// Create a copy of AuthResponseDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$AuthResponseDtoImplCopyWith<_$AuthResponseDtoImpl> get copyWith =>
      __$$AuthResponseDtoImplCopyWithImpl<_$AuthResponseDtoImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$AuthResponseDtoImplToJson(
      this,
    );
  }
}

abstract class _AuthResponseDto implements AuthResponseDto {
  const factory _AuthResponseDto(
      {final String? accessToken,
      final String? refreshToken,
      final UserProfileDto? user,
      final bool? requiresEmailVerification,
      final String? email,
      final bool? requiresMfa,
      final String? mfaToken,
      final String? mfaPreference,
      final bool? requiresApproval,
      final String? approvalId}) = _$AuthResponseDtoImpl;

  factory _AuthResponseDto.fromJson(Map<String, dynamic> json) =
      _$AuthResponseDtoImpl.fromJson;

  @override
  String? get accessToken;
  @override
  String? get refreshToken;
  @override
  UserProfileDto? get user;
  @override
  bool? get requiresEmailVerification;
  @override
  String? get email;
  @override
  bool? get requiresMfa;
  @override
  String? get mfaToken;
  @override
  String? get mfaPreference;
  @override
  bool? get requiresApproval;
  @override
  String? get approvalId;

  /// Create a copy of AuthResponseDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$AuthResponseDtoImplCopyWith<_$AuthResponseDtoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
