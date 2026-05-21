// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'family_invitation_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

FamilyInvitationDto _$FamilyInvitationDtoFromJson(Map<String, dynamic> json) {
  return _FamilyInvitationDto.fromJson(json);
}

/// @nodoc
mixin _$FamilyInvitationDto {
  String? get id => throw _privateConstructorUsedError;
  String? get token => throw _privateConstructorUsedError;
  @JsonKey(name: 'first_name')
  String? get firstName => throw _privateConstructorUsedError;
  @JsonKey(name: 'last_name')
  String? get lastName => throw _privateConstructorUsedError;
  @JsonKey(name: 'inviter_email')
  String? get inviterEmail => throw _privateConstructorUsedError;
  String? get email => throw _privateConstructorUsedError;
  String? get relationship => throw _privateConstructorUsedError;
  String? get status => throw _privateConstructorUsedError;

  /// Serializes this FamilyInvitationDto to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of FamilyInvitationDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $FamilyInvitationDtoCopyWith<FamilyInvitationDto> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $FamilyInvitationDtoCopyWith<$Res> {
  factory $FamilyInvitationDtoCopyWith(
          FamilyInvitationDto value, $Res Function(FamilyInvitationDto) then) =
      _$FamilyInvitationDtoCopyWithImpl<$Res, FamilyInvitationDto>;
  @useResult
  $Res call(
      {String? id,
      String? token,
      @JsonKey(name: 'first_name') String? firstName,
      @JsonKey(name: 'last_name') String? lastName,
      @JsonKey(name: 'inviter_email') String? inviterEmail,
      String? email,
      String? relationship,
      String? status});
}

/// @nodoc
class _$FamilyInvitationDtoCopyWithImpl<$Res, $Val extends FamilyInvitationDto>
    implements $FamilyInvitationDtoCopyWith<$Res> {
  _$FamilyInvitationDtoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of FamilyInvitationDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? token = freezed,
    Object? firstName = freezed,
    Object? lastName = freezed,
    Object? inviterEmail = freezed,
    Object? email = freezed,
    Object? relationship = freezed,
    Object? status = freezed,
  }) {
    return _then(_value.copyWith(
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String?,
      token: freezed == token
          ? _value.token
          : token // ignore: cast_nullable_to_non_nullable
              as String?,
      firstName: freezed == firstName
          ? _value.firstName
          : firstName // ignore: cast_nullable_to_non_nullable
              as String?,
      lastName: freezed == lastName
          ? _value.lastName
          : lastName // ignore: cast_nullable_to_non_nullable
              as String?,
      inviterEmail: freezed == inviterEmail
          ? _value.inviterEmail
          : inviterEmail // ignore: cast_nullable_to_non_nullable
              as String?,
      email: freezed == email
          ? _value.email
          : email // ignore: cast_nullable_to_non_nullable
              as String?,
      relationship: freezed == relationship
          ? _value.relationship
          : relationship // ignore: cast_nullable_to_non_nullable
              as String?,
      status: freezed == status
          ? _value.status
          : status // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$FamilyInvitationDtoImplCopyWith<$Res>
    implements $FamilyInvitationDtoCopyWith<$Res> {
  factory _$$FamilyInvitationDtoImplCopyWith(_$FamilyInvitationDtoImpl value,
          $Res Function(_$FamilyInvitationDtoImpl) then) =
      __$$FamilyInvitationDtoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String? id,
      String? token,
      @JsonKey(name: 'first_name') String? firstName,
      @JsonKey(name: 'last_name') String? lastName,
      @JsonKey(name: 'inviter_email') String? inviterEmail,
      String? email,
      String? relationship,
      String? status});
}

/// @nodoc
class __$$FamilyInvitationDtoImplCopyWithImpl<$Res>
    extends _$FamilyInvitationDtoCopyWithImpl<$Res, _$FamilyInvitationDtoImpl>
    implements _$$FamilyInvitationDtoImplCopyWith<$Res> {
  __$$FamilyInvitationDtoImplCopyWithImpl(_$FamilyInvitationDtoImpl _value,
      $Res Function(_$FamilyInvitationDtoImpl) _then)
      : super(_value, _then);

  /// Create a copy of FamilyInvitationDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? token = freezed,
    Object? firstName = freezed,
    Object? lastName = freezed,
    Object? inviterEmail = freezed,
    Object? email = freezed,
    Object? relationship = freezed,
    Object? status = freezed,
  }) {
    return _then(_$FamilyInvitationDtoImpl(
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String?,
      token: freezed == token
          ? _value.token
          : token // ignore: cast_nullable_to_non_nullable
              as String?,
      firstName: freezed == firstName
          ? _value.firstName
          : firstName // ignore: cast_nullable_to_non_nullable
              as String?,
      lastName: freezed == lastName
          ? _value.lastName
          : lastName // ignore: cast_nullable_to_non_nullable
              as String?,
      inviterEmail: freezed == inviterEmail
          ? _value.inviterEmail
          : inviterEmail // ignore: cast_nullable_to_non_nullable
              as String?,
      email: freezed == email
          ? _value.email
          : email // ignore: cast_nullable_to_non_nullable
              as String?,
      relationship: freezed == relationship
          ? _value.relationship
          : relationship // ignore: cast_nullable_to_non_nullable
              as String?,
      status: freezed == status
          ? _value.status
          : status // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$FamilyInvitationDtoImpl implements _FamilyInvitationDto {
  const _$FamilyInvitationDtoImpl(
      {this.id,
      this.token,
      @JsonKey(name: 'first_name') this.firstName,
      @JsonKey(name: 'last_name') this.lastName,
      @JsonKey(name: 'inviter_email') this.inviterEmail,
      this.email,
      this.relationship,
      this.status});

  factory _$FamilyInvitationDtoImpl.fromJson(Map<String, dynamic> json) =>
      _$$FamilyInvitationDtoImplFromJson(json);

  @override
  final String? id;
  @override
  final String? token;
  @override
  @JsonKey(name: 'first_name')
  final String? firstName;
  @override
  @JsonKey(name: 'last_name')
  final String? lastName;
  @override
  @JsonKey(name: 'inviter_email')
  final String? inviterEmail;
  @override
  final String? email;
  @override
  final String? relationship;
  @override
  final String? status;

  @override
  String toString() {
    return 'FamilyInvitationDto(id: $id, token: $token, firstName: $firstName, lastName: $lastName, inviterEmail: $inviterEmail, email: $email, relationship: $relationship, status: $status)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$FamilyInvitationDtoImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.token, token) || other.token == token) &&
            (identical(other.firstName, firstName) ||
                other.firstName == firstName) &&
            (identical(other.lastName, lastName) ||
                other.lastName == lastName) &&
            (identical(other.inviterEmail, inviterEmail) ||
                other.inviterEmail == inviterEmail) &&
            (identical(other.email, email) || other.email == email) &&
            (identical(other.relationship, relationship) ||
                other.relationship == relationship) &&
            (identical(other.status, status) || other.status == status));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, id, token, firstName, lastName,
      inviterEmail, email, relationship, status);

  /// Create a copy of FamilyInvitationDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$FamilyInvitationDtoImplCopyWith<_$FamilyInvitationDtoImpl> get copyWith =>
      __$$FamilyInvitationDtoImplCopyWithImpl<_$FamilyInvitationDtoImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$FamilyInvitationDtoImplToJson(
      this,
    );
  }
}

abstract class _FamilyInvitationDto implements FamilyInvitationDto {
  const factory _FamilyInvitationDto(
      {final String? id,
      final String? token,
      @JsonKey(name: 'first_name') final String? firstName,
      @JsonKey(name: 'last_name') final String? lastName,
      @JsonKey(name: 'inviter_email') final String? inviterEmail,
      final String? email,
      final String? relationship,
      final String? status}) = _$FamilyInvitationDtoImpl;

  factory _FamilyInvitationDto.fromJson(Map<String, dynamic> json) =
      _$FamilyInvitationDtoImpl.fromJson;

  @override
  String? get id;
  @override
  String? get token;
  @override
  @JsonKey(name: 'first_name')
  String? get firstName;
  @override
  @JsonKey(name: 'last_name')
  String? get lastName;
  @override
  @JsonKey(name: 'inviter_email')
  String? get inviterEmail;
  @override
  String? get email;
  @override
  String? get relationship;
  @override
  String? get status;

  /// Create a copy of FamilyInvitationDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$FamilyInvitationDtoImplCopyWith<_$FamilyInvitationDtoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
