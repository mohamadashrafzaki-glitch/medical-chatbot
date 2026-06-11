// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'user_profile_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

UserProfileDto _$UserProfileDtoFromJson(Map<String, dynamic> json) {
  return _UserProfileDto.fromJson(json);
}

/// @nodoc
mixin _$UserProfileDto {
  String? get id => throw _privateConstructorUsedError;
  @JsonKey(name: 'first_name')
  String? get firstName => throw _privateConstructorUsedError;
  @JsonKey(name: 'last_name')
  String? get lastName => throw _privateConstructorUsedError;
  String? get email => throw _privateConstructorUsedError;
  String? get phone => throw _privateConstructorUsedError;
  String? get city => throw _privateConstructorUsedError;
  String? get country => throw _privateConstructorUsedError;
  String? get gender => throw _privateConstructorUsedError;
  @JsonKey(name: 'blood_type')
  String? get bloodType => throw _privateConstructorUsedError;
  @JsonKey(name: 'date_of_birth')
  String? get dateOfBirth => throw _privateConstructorUsedError;
  @JsonKey(name: 'chronic_diseases')
  String? get chronicDiseases => throw _privateConstructorUsedError;
  @JsonKey(name: 'previous_operations')
  String? get previousOperations => throw _privateConstructorUsedError;
  String? get transplants => throw _privateConstructorUsedError;
  @JsonKey(name: 'organ_donor')
  bool? get organDonor => throw _privateConstructorUsedError;
  @JsonKey(name: 'emergency_contact_name')
  String? get emergencyContactName => throw _privateConstructorUsedError;
  @JsonKey(name: 'emergency_contact_relationship')
  String? get emergencyContactRelationship =>
      throw _privateConstructorUsedError;
  @JsonKey(name: 'emergency_contact_phone')
  String? get emergencyContactPhone => throw _privateConstructorUsedError;
  @JsonKey(name: 'marital_status')
  String? get maritalStatus => throw _privateConstructorUsedError;
  String? get role => throw _privateConstructorUsedError;
  List<String>? get roles => throw _privateConstructorUsedError;
  @JsonKey(name: 'is_email_verified')
  bool? get isEmailVerified => throw _privateConstructorUsedError;
  @JsonKey(name: 'mfa_enabled')
  bool? get mfaEnabled => throw _privateConstructorUsedError;
  @JsonKey(name: 'national_id_last4')
  String? get nationalIdLast4 => throw _privateConstructorUsedError;
  @JsonKey(name: 'id_type')
  String? get idType => throw _privateConstructorUsedError;
  @JsonKey(name: 'require_join_now')
  bool? get requireJoinNow => throw _privateConstructorUsedError;

  /// Serializes this UserProfileDto to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserProfileDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserProfileDtoCopyWith<UserProfileDto> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserProfileDtoCopyWith<$Res> {
  factory $UserProfileDtoCopyWith(
          UserProfileDto value, $Res Function(UserProfileDto) then) =
      _$UserProfileDtoCopyWithImpl<$Res, UserProfileDto>;
  @useResult
  $Res call(
      {String? id,
      @JsonKey(name: 'first_name') String? firstName,
      @JsonKey(name: 'last_name') String? lastName,
      String? email,
      String? phone,
      String? city,
      String? country,
      String? gender,
      @JsonKey(name: 'blood_type') String? bloodType,
      @JsonKey(name: 'date_of_birth') String? dateOfBirth,
      @JsonKey(name: 'chronic_diseases') String? chronicDiseases,
      @JsonKey(name: 'previous_operations') String? previousOperations,
      String? transplants,
      @JsonKey(name: 'organ_donor') bool? organDonor,
      @JsonKey(name: 'emergency_contact_name') String? emergencyContactName,
      @JsonKey(name: 'emergency_contact_relationship')
      String? emergencyContactRelationship,
      @JsonKey(name: 'emergency_contact_phone') String? emergencyContactPhone,
      @JsonKey(name: 'marital_status') String? maritalStatus,
      String? role,
      List<String>? roles,
      @JsonKey(name: 'is_email_verified') bool? isEmailVerified,
      @JsonKey(name: 'mfa_enabled') bool? mfaEnabled,
      @JsonKey(name: 'national_id_last4') String? nationalIdLast4,
      @JsonKey(name: 'id_type') String? idType,
      @JsonKey(name: 'require_join_now') bool? requireJoinNow});
}

/// @nodoc
class _$UserProfileDtoCopyWithImpl<$Res, $Val extends UserProfileDto>
    implements $UserProfileDtoCopyWith<$Res> {
  _$UserProfileDtoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserProfileDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? firstName = freezed,
    Object? lastName = freezed,
    Object? email = freezed,
    Object? phone = freezed,
    Object? city = freezed,
    Object? country = freezed,
    Object? gender = freezed,
    Object? bloodType = freezed,
    Object? dateOfBirth = freezed,
    Object? chronicDiseases = freezed,
    Object? previousOperations = freezed,
    Object? transplants = freezed,
    Object? organDonor = freezed,
    Object? emergencyContactName = freezed,
    Object? emergencyContactRelationship = freezed,
    Object? emergencyContactPhone = freezed,
    Object? maritalStatus = freezed,
    Object? role = freezed,
    Object? roles = freezed,
    Object? isEmailVerified = freezed,
    Object? mfaEnabled = freezed,
    Object? nationalIdLast4 = freezed,
    Object? idType = freezed,
    Object? requireJoinNow = freezed,
  }) {
    return _then(_value.copyWith(
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String?,
      firstName: freezed == firstName
          ? _value.firstName
          : firstName // ignore: cast_nullable_to_non_nullable
              as String?,
      lastName: freezed == lastName
          ? _value.lastName
          : lastName // ignore: cast_nullable_to_non_nullable
              as String?,
      email: freezed == email
          ? _value.email
          : email // ignore: cast_nullable_to_non_nullable
              as String?,
      phone: freezed == phone
          ? _value.phone
          : phone // ignore: cast_nullable_to_non_nullable
              as String?,
      city: freezed == city
          ? _value.city
          : city // ignore: cast_nullable_to_non_nullable
              as String?,
      country: freezed == country
          ? _value.country
          : country // ignore: cast_nullable_to_non_nullable
              as String?,
      gender: freezed == gender
          ? _value.gender
          : gender // ignore: cast_nullable_to_non_nullable
              as String?,
      bloodType: freezed == bloodType
          ? _value.bloodType
          : bloodType // ignore: cast_nullable_to_non_nullable
              as String?,
      dateOfBirth: freezed == dateOfBirth
          ? _value.dateOfBirth
          : dateOfBirth // ignore: cast_nullable_to_non_nullable
              as String?,
      chronicDiseases: freezed == chronicDiseases
          ? _value.chronicDiseases
          : chronicDiseases // ignore: cast_nullable_to_non_nullable
              as String?,
      previousOperations: freezed == previousOperations
          ? _value.previousOperations
          : previousOperations // ignore: cast_nullable_to_non_nullable
              as String?,
      transplants: freezed == transplants
          ? _value.transplants
          : transplants // ignore: cast_nullable_to_non_nullable
              as String?,
      organDonor: freezed == organDonor
          ? _value.organDonor
          : organDonor // ignore: cast_nullable_to_non_nullable
              as bool?,
      emergencyContactName: freezed == emergencyContactName
          ? _value.emergencyContactName
          : emergencyContactName // ignore: cast_nullable_to_non_nullable
              as String?,
      emergencyContactRelationship: freezed == emergencyContactRelationship
          ? _value.emergencyContactRelationship
          : emergencyContactRelationship // ignore: cast_nullable_to_non_nullable
              as String?,
      emergencyContactPhone: freezed == emergencyContactPhone
          ? _value.emergencyContactPhone
          : emergencyContactPhone // ignore: cast_nullable_to_non_nullable
              as String?,
      maritalStatus: freezed == maritalStatus
          ? _value.maritalStatus
          : maritalStatus // ignore: cast_nullable_to_non_nullable
              as String?,
      role: freezed == role
          ? _value.role
          : role // ignore: cast_nullable_to_non_nullable
              as String?,
      roles: freezed == roles
          ? _value.roles
          : roles // ignore: cast_nullable_to_non_nullable
              as List<String>?,
      isEmailVerified: freezed == isEmailVerified
          ? _value.isEmailVerified
          : isEmailVerified // ignore: cast_nullable_to_non_nullable
              as bool?,
      mfaEnabled: freezed == mfaEnabled
          ? _value.mfaEnabled
          : mfaEnabled // ignore: cast_nullable_to_non_nullable
              as bool?,
      nationalIdLast4: freezed == nationalIdLast4
          ? _value.nationalIdLast4
          : nationalIdLast4 // ignore: cast_nullable_to_non_nullable
              as String?,
      idType: freezed == idType
          ? _value.idType
          : idType // ignore: cast_nullable_to_non_nullable
              as String?,
      requireJoinNow: freezed == requireJoinNow
          ? _value.requireJoinNow
          : requireJoinNow // ignore: cast_nullable_to_non_nullable
              as bool?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$UserProfileDtoImplCopyWith<$Res>
    implements $UserProfileDtoCopyWith<$Res> {
  factory _$$UserProfileDtoImplCopyWith(_$UserProfileDtoImpl value,
          $Res Function(_$UserProfileDtoImpl) then) =
      __$$UserProfileDtoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String? id,
      @JsonKey(name: 'first_name') String? firstName,
      @JsonKey(name: 'last_name') String? lastName,
      String? email,
      String? phone,
      String? city,
      String? country,
      String? gender,
      @JsonKey(name: 'blood_type') String? bloodType,
      @JsonKey(name: 'date_of_birth') String? dateOfBirth,
      @JsonKey(name: 'chronic_diseases') String? chronicDiseases,
      @JsonKey(name: 'previous_operations') String? previousOperations,
      String? transplants,
      @JsonKey(name: 'organ_donor') bool? organDonor,
      @JsonKey(name: 'emergency_contact_name') String? emergencyContactName,
      @JsonKey(name: 'emergency_contact_relationship')
      String? emergencyContactRelationship,
      @JsonKey(name: 'emergency_contact_phone') String? emergencyContactPhone,
      @JsonKey(name: 'marital_status') String? maritalStatus,
      String? role,
      List<String>? roles,
      @JsonKey(name: 'is_email_verified') bool? isEmailVerified,
      @JsonKey(name: 'mfa_enabled') bool? mfaEnabled,
      @JsonKey(name: 'national_id_last4') String? nationalIdLast4,
      @JsonKey(name: 'id_type') String? idType,
      @JsonKey(name: 'require_join_now') bool? requireJoinNow});
}

/// @nodoc
class __$$UserProfileDtoImplCopyWithImpl<$Res>
    extends _$UserProfileDtoCopyWithImpl<$Res, _$UserProfileDtoImpl>
    implements _$$UserProfileDtoImplCopyWith<$Res> {
  __$$UserProfileDtoImplCopyWithImpl(
      _$UserProfileDtoImpl _value, $Res Function(_$UserProfileDtoImpl) _then)
      : super(_value, _then);

  /// Create a copy of UserProfileDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? firstName = freezed,
    Object? lastName = freezed,
    Object? email = freezed,
    Object? phone = freezed,
    Object? city = freezed,
    Object? country = freezed,
    Object? gender = freezed,
    Object? bloodType = freezed,
    Object? dateOfBirth = freezed,
    Object? chronicDiseases = freezed,
    Object? previousOperations = freezed,
    Object? transplants = freezed,
    Object? organDonor = freezed,
    Object? emergencyContactName = freezed,
    Object? emergencyContactRelationship = freezed,
    Object? emergencyContactPhone = freezed,
    Object? maritalStatus = freezed,
    Object? role = freezed,
    Object? roles = freezed,
    Object? isEmailVerified = freezed,
    Object? mfaEnabled = freezed,
    Object? nationalIdLast4 = freezed,
    Object? idType = freezed,
    Object? requireJoinNow = freezed,
  }) {
    return _then(_$UserProfileDtoImpl(
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String?,
      firstName: freezed == firstName
          ? _value.firstName
          : firstName // ignore: cast_nullable_to_non_nullable
              as String?,
      lastName: freezed == lastName
          ? _value.lastName
          : lastName // ignore: cast_nullable_to_non_nullable
              as String?,
      email: freezed == email
          ? _value.email
          : email // ignore: cast_nullable_to_non_nullable
              as String?,
      phone: freezed == phone
          ? _value.phone
          : phone // ignore: cast_nullable_to_non_nullable
              as String?,
      city: freezed == city
          ? _value.city
          : city // ignore: cast_nullable_to_non_nullable
              as String?,
      country: freezed == country
          ? _value.country
          : country // ignore: cast_nullable_to_non_nullable
              as String?,
      gender: freezed == gender
          ? _value.gender
          : gender // ignore: cast_nullable_to_non_nullable
              as String?,
      bloodType: freezed == bloodType
          ? _value.bloodType
          : bloodType // ignore: cast_nullable_to_non_nullable
              as String?,
      dateOfBirth: freezed == dateOfBirth
          ? _value.dateOfBirth
          : dateOfBirth // ignore: cast_nullable_to_non_nullable
              as String?,
      chronicDiseases: freezed == chronicDiseases
          ? _value.chronicDiseases
          : chronicDiseases // ignore: cast_nullable_to_non_nullable
              as String?,
      previousOperations: freezed == previousOperations
          ? _value.previousOperations
          : previousOperations // ignore: cast_nullable_to_non_nullable
              as String?,
      transplants: freezed == transplants
          ? _value.transplants
          : transplants // ignore: cast_nullable_to_non_nullable
              as String?,
      organDonor: freezed == organDonor
          ? _value.organDonor
          : organDonor // ignore: cast_nullable_to_non_nullable
              as bool?,
      emergencyContactName: freezed == emergencyContactName
          ? _value.emergencyContactName
          : emergencyContactName // ignore: cast_nullable_to_non_nullable
              as String?,
      emergencyContactRelationship: freezed == emergencyContactRelationship
          ? _value.emergencyContactRelationship
          : emergencyContactRelationship // ignore: cast_nullable_to_non_nullable
              as String?,
      emergencyContactPhone: freezed == emergencyContactPhone
          ? _value.emergencyContactPhone
          : emergencyContactPhone // ignore: cast_nullable_to_non_nullable
              as String?,
      maritalStatus: freezed == maritalStatus
          ? _value.maritalStatus
          : maritalStatus // ignore: cast_nullable_to_non_nullable
              as String?,
      role: freezed == role
          ? _value.role
          : role // ignore: cast_nullable_to_non_nullable
              as String?,
      roles: freezed == roles
          ? _value._roles
          : roles // ignore: cast_nullable_to_non_nullable
              as List<String>?,
      isEmailVerified: freezed == isEmailVerified
          ? _value.isEmailVerified
          : isEmailVerified // ignore: cast_nullable_to_non_nullable
              as bool?,
      mfaEnabled: freezed == mfaEnabled
          ? _value.mfaEnabled
          : mfaEnabled // ignore: cast_nullable_to_non_nullable
              as bool?,
      nationalIdLast4: freezed == nationalIdLast4
          ? _value.nationalIdLast4
          : nationalIdLast4 // ignore: cast_nullable_to_non_nullable
              as String?,
      idType: freezed == idType
          ? _value.idType
          : idType // ignore: cast_nullable_to_non_nullable
              as String?,
      requireJoinNow: freezed == requireJoinNow
          ? _value.requireJoinNow
          : requireJoinNow // ignore: cast_nullable_to_non_nullable
              as bool?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$UserProfileDtoImpl implements _UserProfileDto {
  const _$UserProfileDtoImpl(
      {this.id,
      @JsonKey(name: 'first_name') this.firstName,
      @JsonKey(name: 'last_name') this.lastName,
      this.email,
      this.phone,
      this.city,
      this.country,
      this.gender,
      @JsonKey(name: 'blood_type') this.bloodType,
      @JsonKey(name: 'date_of_birth') this.dateOfBirth,
      @JsonKey(name: 'chronic_diseases') this.chronicDiseases,
      @JsonKey(name: 'previous_operations') this.previousOperations,
      this.transplants,
      @JsonKey(name: 'organ_donor') this.organDonor,
      @JsonKey(name: 'emergency_contact_name') this.emergencyContactName,
      @JsonKey(name: 'emergency_contact_relationship')
      this.emergencyContactRelationship,
      @JsonKey(name: 'emergency_contact_phone') this.emergencyContactPhone,
      @JsonKey(name: 'marital_status') this.maritalStatus,
      this.role,
      final List<String>? roles,
      @JsonKey(name: 'is_email_verified') this.isEmailVerified,
      @JsonKey(name: 'mfa_enabled') this.mfaEnabled,
      @JsonKey(name: 'national_id_last4') this.nationalIdLast4,
      @JsonKey(name: 'id_type') this.idType,
      @JsonKey(name: 'require_join_now') this.requireJoinNow})
      : _roles = roles;

  factory _$UserProfileDtoImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserProfileDtoImplFromJson(json);

  @override
  final String? id;
  @override
  @JsonKey(name: 'first_name')
  final String? firstName;
  @override
  @JsonKey(name: 'last_name')
  final String? lastName;
  @override
  final String? email;
  @override
  final String? phone;
  @override
  final String? city;
  @override
  final String? country;
  @override
  final String? gender;
  @override
  @JsonKey(name: 'blood_type')
  final String? bloodType;
  @override
  @JsonKey(name: 'date_of_birth')
  final String? dateOfBirth;
  @override
  @JsonKey(name: 'chronic_diseases')
  final String? chronicDiseases;
  @override
  @JsonKey(name: 'previous_operations')
  final String? previousOperations;
  @override
  final String? transplants;
  @override
  @JsonKey(name: 'organ_donor')
  final bool? organDonor;
  @override
  @JsonKey(name: 'emergency_contact_name')
  final String? emergencyContactName;
  @override
  @JsonKey(name: 'emergency_contact_relationship')
  final String? emergencyContactRelationship;
  @override
  @JsonKey(name: 'emergency_contact_phone')
  final String? emergencyContactPhone;
  @override
  @JsonKey(name: 'marital_status')
  final String? maritalStatus;
  @override
  final String? role;
  final List<String>? _roles;
  @override
  List<String>? get roles {
    final value = _roles;
    if (value == null) return null;
    if (_roles is EqualUnmodifiableListView) return _roles;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(value);
  }

  @override
  @JsonKey(name: 'is_email_verified')
  final bool? isEmailVerified;
  @override
  @JsonKey(name: 'mfa_enabled')
  final bool? mfaEnabled;
  @override
  @JsonKey(name: 'national_id_last4')
  final String? nationalIdLast4;
  @override
  @JsonKey(name: 'id_type')
  final String? idType;
  @override
  @JsonKey(name: 'require_join_now')
  final bool? requireJoinNow;

  @override
  String toString() {
    return 'UserProfileDto(id: $id, firstName: $firstName, lastName: $lastName, email: $email, phone: $phone, city: $city, country: $country, gender: $gender, bloodType: $bloodType, dateOfBirth: $dateOfBirth, chronicDiseases: $chronicDiseases, previousOperations: $previousOperations, transplants: $transplants, organDonor: $organDonor, emergencyContactName: $emergencyContactName, emergencyContactRelationship: $emergencyContactRelationship, emergencyContactPhone: $emergencyContactPhone, maritalStatus: $maritalStatus, role: $role, roles: $roles, isEmailVerified: $isEmailVerified, mfaEnabled: $mfaEnabled, nationalIdLast4: $nationalIdLast4, idType: $idType, requireJoinNow: $requireJoinNow)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserProfileDtoImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.firstName, firstName) ||
                other.firstName == firstName) &&
            (identical(other.lastName, lastName) ||
                other.lastName == lastName) &&
            (identical(other.email, email) || other.email == email) &&
            (identical(other.phone, phone) || other.phone == phone) &&
            (identical(other.city, city) || other.city == city) &&
            (identical(other.country, country) || other.country == country) &&
            (identical(other.gender, gender) || other.gender == gender) &&
            (identical(other.bloodType, bloodType) ||
                other.bloodType == bloodType) &&
            (identical(other.dateOfBirth, dateOfBirth) ||
                other.dateOfBirth == dateOfBirth) &&
            (identical(other.chronicDiseases, chronicDiseases) ||
                other.chronicDiseases == chronicDiseases) &&
            (identical(other.previousOperations, previousOperations) ||
                other.previousOperations == previousOperations) &&
            (identical(other.transplants, transplants) ||
                other.transplants == transplants) &&
            (identical(other.organDonor, organDonor) ||
                other.organDonor == organDonor) &&
            (identical(other.emergencyContactName, emergencyContactName) ||
                other.emergencyContactName == emergencyContactName) &&
            (identical(other.emergencyContactRelationship,
                    emergencyContactRelationship) ||
                other.emergencyContactRelationship ==
                    emergencyContactRelationship) &&
            (identical(other.emergencyContactPhone, emergencyContactPhone) ||
                other.emergencyContactPhone == emergencyContactPhone) &&
            (identical(other.maritalStatus, maritalStatus) ||
                other.maritalStatus == maritalStatus) &&
            (identical(other.role, role) || other.role == role) &&
            const DeepCollectionEquality().equals(other._roles, _roles) &&
            (identical(other.isEmailVerified, isEmailVerified) ||
                other.isEmailVerified == isEmailVerified) &&
            (identical(other.mfaEnabled, mfaEnabled) ||
                other.mfaEnabled == mfaEnabled) &&
            (identical(other.nationalIdLast4, nationalIdLast4) ||
                other.nationalIdLast4 == nationalIdLast4) &&
            (identical(other.idType, idType) || other.idType == idType) &&
            (identical(other.requireJoinNow, requireJoinNow) ||
                other.requireJoinNow == requireJoinNow));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hashAll([
        runtimeType,
        id,
        firstName,
        lastName,
        email,
        phone,
        city,
        country,
        gender,
        bloodType,
        dateOfBirth,
        chronicDiseases,
        previousOperations,
        transplants,
        organDonor,
        emergencyContactName,
        emergencyContactRelationship,
        emergencyContactPhone,
        maritalStatus,
        role,
        const DeepCollectionEquality().hash(_roles),
        isEmailVerified,
        mfaEnabled,
        nationalIdLast4,
        idType,
        requireJoinNow
      ]);

  /// Create a copy of UserProfileDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserProfileDtoImplCopyWith<_$UserProfileDtoImpl> get copyWith =>
      __$$UserProfileDtoImplCopyWithImpl<_$UserProfileDtoImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$UserProfileDtoImplToJson(
      this,
    );
  }
}

abstract class _UserProfileDto implements UserProfileDto {
  const factory _UserProfileDto(
      {final String? id,
      @JsonKey(name: 'first_name') final String? firstName,
      @JsonKey(name: 'last_name') final String? lastName,
      final String? email,
      final String? phone,
      final String? city,
      final String? country,
      final String? gender,
      @JsonKey(name: 'blood_type') final String? bloodType,
      @JsonKey(name: 'date_of_birth') final String? dateOfBirth,
      @JsonKey(name: 'chronic_diseases') final String? chronicDiseases,
      @JsonKey(name: 'previous_operations') final String? previousOperations,
      final String? transplants,
      @JsonKey(name: 'organ_donor') final bool? organDonor,
      @JsonKey(name: 'emergency_contact_name')
      final String? emergencyContactName,
      @JsonKey(name: 'emergency_contact_relationship')
      final String? emergencyContactRelationship,
      @JsonKey(name: 'emergency_contact_phone')
      final String? emergencyContactPhone,
      @JsonKey(name: 'marital_status') final String? maritalStatus,
      final String? role,
      final List<String>? roles,
      @JsonKey(name: 'is_email_verified') final bool? isEmailVerified,
      @JsonKey(name: 'mfa_enabled') final bool? mfaEnabled,
      @JsonKey(name: 'national_id_last4') final String? nationalIdLast4,
      @JsonKey(name: 'id_type') final String? idType,
      @JsonKey(name: 'require_join_now') final bool? requireJoinNow}) = _$UserProfileDtoImpl;

  factory _UserProfileDto.fromJson(Map<String, dynamic> json) =
      _$UserProfileDtoImpl.fromJson;

  @override
  String? get id;
  @override
  @JsonKey(name: 'first_name')
  String? get firstName;
  @override
  @JsonKey(name: 'last_name')
  String? get lastName;
  @override
  String? get email;
  @override
  String? get phone;
  @override
  String? get city;
  @override
  String? get country;
  @override
  String? get gender;
  @override
  @JsonKey(name: 'blood_type')
  String? get bloodType;
  @override
  @JsonKey(name: 'date_of_birth')
  String? get dateOfBirth;
  @override
  @JsonKey(name: 'chronic_diseases')
  String? get chronicDiseases;
  @override
  @JsonKey(name: 'previous_operations')
  String? get previousOperations;
  @override
  String? get transplants;
  @override
  @JsonKey(name: 'organ_donor')
  bool? get organDonor;
  @override
  @JsonKey(name: 'emergency_contact_name')
  String? get emergencyContactName;
  @override
  @JsonKey(name: 'emergency_contact_relationship')
  String? get emergencyContactRelationship;
  @override
  @JsonKey(name: 'emergency_contact_phone')
  String? get emergencyContactPhone;
  @override
  @JsonKey(name: 'marital_status')
  String? get maritalStatus;
  @override
  String? get role;
  @override
  List<String>? get roles;
  @override
  @JsonKey(name: 'is_email_verified')
  bool? get isEmailVerified;
  @override
  @JsonKey(name: 'mfa_enabled')
  bool? get mfaEnabled;
  @override
  @JsonKey(name: 'national_id_last4')
  String? get nationalIdLast4;
  @override
  @JsonKey(name: 'id_type')
  String? get idType;
  @override
  @JsonKey(name: 'require_join_now')
  bool? get requireJoinNow;

  /// Create a copy of UserProfileDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserProfileDtoImplCopyWith<_$UserProfileDtoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
