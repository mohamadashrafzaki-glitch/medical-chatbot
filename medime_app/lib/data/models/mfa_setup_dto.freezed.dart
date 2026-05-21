// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'mfa_setup_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

MfaSetupDto _$MfaSetupDtoFromJson(Map<String, dynamic> json) {
  return _MfaSetupDto.fromJson(json);
}

/// @nodoc
mixin _$MfaSetupDto {
  String get qrCodeDataUrl => throw _privateConstructorUsedError;
  String get manualEntryKey => throw _privateConstructorUsedError;

  /// Serializes this MfaSetupDto to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of MfaSetupDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $MfaSetupDtoCopyWith<MfaSetupDto> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $MfaSetupDtoCopyWith<$Res> {
  factory $MfaSetupDtoCopyWith(
          MfaSetupDto value, $Res Function(MfaSetupDto) then) =
      _$MfaSetupDtoCopyWithImpl<$Res, MfaSetupDto>;
  @useResult
  $Res call({String qrCodeDataUrl, String manualEntryKey});
}

/// @nodoc
class _$MfaSetupDtoCopyWithImpl<$Res, $Val extends MfaSetupDto>
    implements $MfaSetupDtoCopyWith<$Res> {
  _$MfaSetupDtoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of MfaSetupDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? qrCodeDataUrl = null,
    Object? manualEntryKey = null,
  }) {
    return _then(_value.copyWith(
      qrCodeDataUrl: null == qrCodeDataUrl
          ? _value.qrCodeDataUrl
          : qrCodeDataUrl // ignore: cast_nullable_to_non_nullable
              as String,
      manualEntryKey: null == manualEntryKey
          ? _value.manualEntryKey
          : manualEntryKey // ignore: cast_nullable_to_non_nullable
              as String,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$MfaSetupDtoImplCopyWith<$Res>
    implements $MfaSetupDtoCopyWith<$Res> {
  factory _$$MfaSetupDtoImplCopyWith(
          _$MfaSetupDtoImpl value, $Res Function(_$MfaSetupDtoImpl) then) =
      __$$MfaSetupDtoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({String qrCodeDataUrl, String manualEntryKey});
}

/// @nodoc
class __$$MfaSetupDtoImplCopyWithImpl<$Res>
    extends _$MfaSetupDtoCopyWithImpl<$Res, _$MfaSetupDtoImpl>
    implements _$$MfaSetupDtoImplCopyWith<$Res> {
  __$$MfaSetupDtoImplCopyWithImpl(
      _$MfaSetupDtoImpl _value, $Res Function(_$MfaSetupDtoImpl) _then)
      : super(_value, _then);

  /// Create a copy of MfaSetupDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? qrCodeDataUrl = null,
    Object? manualEntryKey = null,
  }) {
    return _then(_$MfaSetupDtoImpl(
      qrCodeDataUrl: null == qrCodeDataUrl
          ? _value.qrCodeDataUrl
          : qrCodeDataUrl // ignore: cast_nullable_to_non_nullable
              as String,
      manualEntryKey: null == manualEntryKey
          ? _value.manualEntryKey
          : manualEntryKey // ignore: cast_nullable_to_non_nullable
              as String,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$MfaSetupDtoImpl implements _MfaSetupDto {
  const _$MfaSetupDtoImpl(
      {required this.qrCodeDataUrl, required this.manualEntryKey});

  factory _$MfaSetupDtoImpl.fromJson(Map<String, dynamic> json) =>
      _$$MfaSetupDtoImplFromJson(json);

  @override
  final String qrCodeDataUrl;
  @override
  final String manualEntryKey;

  @override
  String toString() {
    return 'MfaSetupDto(qrCodeDataUrl: $qrCodeDataUrl, manualEntryKey: $manualEntryKey)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$MfaSetupDtoImpl &&
            (identical(other.qrCodeDataUrl, qrCodeDataUrl) ||
                other.qrCodeDataUrl == qrCodeDataUrl) &&
            (identical(other.manualEntryKey, manualEntryKey) ||
                other.manualEntryKey == manualEntryKey));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, qrCodeDataUrl, manualEntryKey);

  /// Create a copy of MfaSetupDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$MfaSetupDtoImplCopyWith<_$MfaSetupDtoImpl> get copyWith =>
      __$$MfaSetupDtoImplCopyWithImpl<_$MfaSetupDtoImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$MfaSetupDtoImplToJson(
      this,
    );
  }
}

abstract class _MfaSetupDto implements MfaSetupDto {
  const factory _MfaSetupDto(
      {required final String qrCodeDataUrl,
      required final String manualEntryKey}) = _$MfaSetupDtoImpl;

  factory _MfaSetupDto.fromJson(Map<String, dynamic> json) =
      _$MfaSetupDtoImpl.fromJson;

  @override
  String get qrCodeDataUrl;
  @override
  String get manualEntryKey;

  /// Create a copy of MfaSetupDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$MfaSetupDtoImplCopyWith<_$MfaSetupDtoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
