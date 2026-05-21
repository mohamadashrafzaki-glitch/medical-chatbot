// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'family_member_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

FamilyMemberDto _$FamilyMemberDtoFromJson(Map<String, dynamic> json) {
  return _FamilyMemberDto.fromJson(json);
}

/// @nodoc
mixin _$FamilyMemberDto {
  String? get id => throw _privateConstructorUsedError;
  String? get name => throw _privateConstructorUsedError;
  String? get relationship => throw _privateConstructorUsedError;
  @JsonKey(name: 'blood_type')
  String? get bloodType => throw _privateConstructorUsedError;
  @JsonKey(name: 'date_of_birth')
  String? get dateOfBirth => throw _privateConstructorUsedError;
  @JsonKey(name: 'primary_doctor')
  String? get primaryDoctor => throw _privateConstructorUsedError;

  /// Serializes this FamilyMemberDto to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of FamilyMemberDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $FamilyMemberDtoCopyWith<FamilyMemberDto> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $FamilyMemberDtoCopyWith<$Res> {
  factory $FamilyMemberDtoCopyWith(
          FamilyMemberDto value, $Res Function(FamilyMemberDto) then) =
      _$FamilyMemberDtoCopyWithImpl<$Res, FamilyMemberDto>;
  @useResult
  $Res call(
      {String? id,
      String? name,
      String? relationship,
      @JsonKey(name: 'blood_type') String? bloodType,
      @JsonKey(name: 'date_of_birth') String? dateOfBirth,
      @JsonKey(name: 'primary_doctor') String? primaryDoctor});
}

/// @nodoc
class _$FamilyMemberDtoCopyWithImpl<$Res, $Val extends FamilyMemberDto>
    implements $FamilyMemberDtoCopyWith<$Res> {
  _$FamilyMemberDtoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of FamilyMemberDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? name = freezed,
    Object? relationship = freezed,
    Object? bloodType = freezed,
    Object? dateOfBirth = freezed,
    Object? primaryDoctor = freezed,
  }) {
    return _then(_value.copyWith(
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String?,
      name: freezed == name
          ? _value.name
          : name // ignore: cast_nullable_to_non_nullable
              as String?,
      relationship: freezed == relationship
          ? _value.relationship
          : relationship // ignore: cast_nullable_to_non_nullable
              as String?,
      bloodType: freezed == bloodType
          ? _value.bloodType
          : bloodType // ignore: cast_nullable_to_non_nullable
              as String?,
      dateOfBirth: freezed == dateOfBirth
          ? _value.dateOfBirth
          : dateOfBirth // ignore: cast_nullable_to_non_nullable
              as String?,
      primaryDoctor: freezed == primaryDoctor
          ? _value.primaryDoctor
          : primaryDoctor // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$FamilyMemberDtoImplCopyWith<$Res>
    implements $FamilyMemberDtoCopyWith<$Res> {
  factory _$$FamilyMemberDtoImplCopyWith(_$FamilyMemberDtoImpl value,
          $Res Function(_$FamilyMemberDtoImpl) then) =
      __$$FamilyMemberDtoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String? id,
      String? name,
      String? relationship,
      @JsonKey(name: 'blood_type') String? bloodType,
      @JsonKey(name: 'date_of_birth') String? dateOfBirth,
      @JsonKey(name: 'primary_doctor') String? primaryDoctor});
}

/// @nodoc
class __$$FamilyMemberDtoImplCopyWithImpl<$Res>
    extends _$FamilyMemberDtoCopyWithImpl<$Res, _$FamilyMemberDtoImpl>
    implements _$$FamilyMemberDtoImplCopyWith<$Res> {
  __$$FamilyMemberDtoImplCopyWithImpl(
      _$FamilyMemberDtoImpl _value, $Res Function(_$FamilyMemberDtoImpl) _then)
      : super(_value, _then);

  /// Create a copy of FamilyMemberDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? name = freezed,
    Object? relationship = freezed,
    Object? bloodType = freezed,
    Object? dateOfBirth = freezed,
    Object? primaryDoctor = freezed,
  }) {
    return _then(_$FamilyMemberDtoImpl(
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String?,
      name: freezed == name
          ? _value.name
          : name // ignore: cast_nullable_to_non_nullable
              as String?,
      relationship: freezed == relationship
          ? _value.relationship
          : relationship // ignore: cast_nullable_to_non_nullable
              as String?,
      bloodType: freezed == bloodType
          ? _value.bloodType
          : bloodType // ignore: cast_nullable_to_non_nullable
              as String?,
      dateOfBirth: freezed == dateOfBirth
          ? _value.dateOfBirth
          : dateOfBirth // ignore: cast_nullable_to_non_nullable
              as String?,
      primaryDoctor: freezed == primaryDoctor
          ? _value.primaryDoctor
          : primaryDoctor // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$FamilyMemberDtoImpl implements _FamilyMemberDto {
  const _$FamilyMemberDtoImpl(
      {this.id,
      this.name,
      this.relationship,
      @JsonKey(name: 'blood_type') this.bloodType,
      @JsonKey(name: 'date_of_birth') this.dateOfBirth,
      @JsonKey(name: 'primary_doctor') this.primaryDoctor});

  factory _$FamilyMemberDtoImpl.fromJson(Map<String, dynamic> json) =>
      _$$FamilyMemberDtoImplFromJson(json);

  @override
  final String? id;
  @override
  final String? name;
  @override
  final String? relationship;
  @override
  @JsonKey(name: 'blood_type')
  final String? bloodType;
  @override
  @JsonKey(name: 'date_of_birth')
  final String? dateOfBirth;
  @override
  @JsonKey(name: 'primary_doctor')
  final String? primaryDoctor;

  @override
  String toString() {
    return 'FamilyMemberDto(id: $id, name: $name, relationship: $relationship, bloodType: $bloodType, dateOfBirth: $dateOfBirth, primaryDoctor: $primaryDoctor)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$FamilyMemberDtoImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.name, name) || other.name == name) &&
            (identical(other.relationship, relationship) ||
                other.relationship == relationship) &&
            (identical(other.bloodType, bloodType) ||
                other.bloodType == bloodType) &&
            (identical(other.dateOfBirth, dateOfBirth) ||
                other.dateOfBirth == dateOfBirth) &&
            (identical(other.primaryDoctor, primaryDoctor) ||
                other.primaryDoctor == primaryDoctor));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, id, name, relationship,
      bloodType, dateOfBirth, primaryDoctor);

  /// Create a copy of FamilyMemberDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$FamilyMemberDtoImplCopyWith<_$FamilyMemberDtoImpl> get copyWith =>
      __$$FamilyMemberDtoImplCopyWithImpl<_$FamilyMemberDtoImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$FamilyMemberDtoImplToJson(
      this,
    );
  }
}

abstract class _FamilyMemberDto implements FamilyMemberDto {
  const factory _FamilyMemberDto(
          {final String? id,
          final String? name,
          final String? relationship,
          @JsonKey(name: 'blood_type') final String? bloodType,
          @JsonKey(name: 'date_of_birth') final String? dateOfBirth,
          @JsonKey(name: 'primary_doctor') final String? primaryDoctor}) =
      _$FamilyMemberDtoImpl;

  factory _FamilyMemberDto.fromJson(Map<String, dynamic> json) =
      _$FamilyMemberDtoImpl.fromJson;

  @override
  String? get id;
  @override
  String? get name;
  @override
  String? get relationship;
  @override
  @JsonKey(name: 'blood_type')
  String? get bloodType;
  @override
  @JsonKey(name: 'date_of_birth')
  String? get dateOfBirth;
  @override
  @JsonKey(name: 'primary_doctor')
  String? get primaryDoctor;

  /// Create a copy of FamilyMemberDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$FamilyMemberDtoImplCopyWith<_$FamilyMemberDtoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
