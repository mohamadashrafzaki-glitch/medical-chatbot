// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'doctor_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

DoctorDto _$DoctorDtoFromJson(Map<String, dynamic> json) {
  return _DoctorDto.fromJson(json);
}

/// @nodoc
mixin _$DoctorDto {
  String? get id => throw _privateConstructorUsedError;
  @JsonKey(name: 'first_name')
  String? get firstName => throw _privateConstructorUsedError;
  @JsonKey(name: 'last_name')
  String? get lastName => throw _privateConstructorUsedError;
  String? get specialization => throw _privateConstructorUsedError;
  @JsonKey(name: 'facility_name')
  String? get facilityName => throw _privateConstructorUsedError;
  @JsonKey(name: 'consultation_price', fromJson: _numFromDynamic)
  num? get consultationPrice => throw _privateConstructorUsedError;
  @JsonKey(name: 'is_available_today')
  bool? get isAvailableToday => throw _privateConstructorUsedError;
  String? get education => throw _privateConstructorUsedError;
  String? get fellowship => throw _privateConstructorUsedError;
  @JsonKey(name: 'experience_years')
  int? get experienceYears => throw _privateConstructorUsedError;
  String? get bio => throw _privateConstructorUsedError;
  String? get city => throw _privateConstructorUsedError;
  String? get country => throw _privateConstructorUsedError;

  /// Serializes this DoctorDto to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of DoctorDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $DoctorDtoCopyWith<DoctorDto> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $DoctorDtoCopyWith<$Res> {
  factory $DoctorDtoCopyWith(DoctorDto value, $Res Function(DoctorDto) then) =
      _$DoctorDtoCopyWithImpl<$Res, DoctorDto>;
  @useResult
  $Res call(
      {String? id,
      @JsonKey(name: 'first_name') String? firstName,
      @JsonKey(name: 'last_name') String? lastName,
      String? specialization,
      @JsonKey(name: 'facility_name') String? facilityName,
      @JsonKey(name: 'consultation_price', fromJson: _numFromDynamic)
      num? consultationPrice,
      @JsonKey(name: 'is_available_today') bool? isAvailableToday,
      String? education,
      String? fellowship,
      @JsonKey(name: 'experience_years') int? experienceYears,
      String? bio,
      String? city,
      String? country});
}

/// @nodoc
class _$DoctorDtoCopyWithImpl<$Res, $Val extends DoctorDto>
    implements $DoctorDtoCopyWith<$Res> {
  _$DoctorDtoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of DoctorDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? firstName = freezed,
    Object? lastName = freezed,
    Object? specialization = freezed,
    Object? facilityName = freezed,
    Object? consultationPrice = freezed,
    Object? isAvailableToday = freezed,
    Object? education = freezed,
    Object? fellowship = freezed,
    Object? experienceYears = freezed,
    Object? bio = freezed,
    Object? city = freezed,
    Object? country = freezed,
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
      specialization: freezed == specialization
          ? _value.specialization
          : specialization // ignore: cast_nullable_to_non_nullable
              as String?,
      facilityName: freezed == facilityName
          ? _value.facilityName
          : facilityName // ignore: cast_nullable_to_non_nullable
              as String?,
      consultationPrice: freezed == consultationPrice
          ? _value.consultationPrice
          : consultationPrice // ignore: cast_nullable_to_non_nullable
              as num?,
      isAvailableToday: freezed == isAvailableToday
          ? _value.isAvailableToday
          : isAvailableToday // ignore: cast_nullable_to_non_nullable
              as bool?,
      education: freezed == education
          ? _value.education
          : education // ignore: cast_nullable_to_non_nullable
              as String?,
      fellowship: freezed == fellowship
          ? _value.fellowship
          : fellowship // ignore: cast_nullable_to_non_nullable
              as String?,
      experienceYears: freezed == experienceYears
          ? _value.experienceYears
          : experienceYears // ignore: cast_nullable_to_non_nullable
              as int?,
      bio: freezed == bio
          ? _value.bio
          : bio // ignore: cast_nullable_to_non_nullable
              as String?,
      city: freezed == city
          ? _value.city
          : city // ignore: cast_nullable_to_non_nullable
              as String?,
      country: freezed == country
          ? _value.country
          : country // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$DoctorDtoImplCopyWith<$Res>
    implements $DoctorDtoCopyWith<$Res> {
  factory _$$DoctorDtoImplCopyWith(
          _$DoctorDtoImpl value, $Res Function(_$DoctorDtoImpl) then) =
      __$$DoctorDtoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String? id,
      @JsonKey(name: 'first_name') String? firstName,
      @JsonKey(name: 'last_name') String? lastName,
      String? specialization,
      @JsonKey(name: 'facility_name') String? facilityName,
      @JsonKey(name: 'consultation_price', fromJson: _numFromDynamic)
      num? consultationPrice,
      @JsonKey(name: 'is_available_today') bool? isAvailableToday,
      String? education,
      String? fellowship,
      @JsonKey(name: 'experience_years') int? experienceYears,
      String? bio,
      String? city,
      String? country});
}

/// @nodoc
class __$$DoctorDtoImplCopyWithImpl<$Res>
    extends _$DoctorDtoCopyWithImpl<$Res, _$DoctorDtoImpl>
    implements _$$DoctorDtoImplCopyWith<$Res> {
  __$$DoctorDtoImplCopyWithImpl(
      _$DoctorDtoImpl _value, $Res Function(_$DoctorDtoImpl) _then)
      : super(_value, _then);

  /// Create a copy of DoctorDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? firstName = freezed,
    Object? lastName = freezed,
    Object? specialization = freezed,
    Object? facilityName = freezed,
    Object? consultationPrice = freezed,
    Object? isAvailableToday = freezed,
    Object? education = freezed,
    Object? fellowship = freezed,
    Object? experienceYears = freezed,
    Object? bio = freezed,
    Object? city = freezed,
    Object? country = freezed,
  }) {
    return _then(_$DoctorDtoImpl(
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
      specialization: freezed == specialization
          ? _value.specialization
          : specialization // ignore: cast_nullable_to_non_nullable
              as String?,
      facilityName: freezed == facilityName
          ? _value.facilityName
          : facilityName // ignore: cast_nullable_to_non_nullable
              as String?,
      consultationPrice: freezed == consultationPrice
          ? _value.consultationPrice
          : consultationPrice // ignore: cast_nullable_to_non_nullable
              as num?,
      isAvailableToday: freezed == isAvailableToday
          ? _value.isAvailableToday
          : isAvailableToday // ignore: cast_nullable_to_non_nullable
              as bool?,
      education: freezed == education
          ? _value.education
          : education // ignore: cast_nullable_to_non_nullable
              as String?,
      fellowship: freezed == fellowship
          ? _value.fellowship
          : fellowship // ignore: cast_nullable_to_non_nullable
              as String?,
      experienceYears: freezed == experienceYears
          ? _value.experienceYears
          : experienceYears // ignore: cast_nullable_to_non_nullable
              as int?,
      bio: freezed == bio
          ? _value.bio
          : bio // ignore: cast_nullable_to_non_nullable
              as String?,
      city: freezed == city
          ? _value.city
          : city // ignore: cast_nullable_to_non_nullable
              as String?,
      country: freezed == country
          ? _value.country
          : country // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$DoctorDtoImpl extends _DoctorDto {
  const _$DoctorDtoImpl(
      {this.id,
      @JsonKey(name: 'first_name') this.firstName,
      @JsonKey(name: 'last_name') this.lastName,
      this.specialization,
      @JsonKey(name: 'facility_name') this.facilityName,
      @JsonKey(name: 'consultation_price', fromJson: _numFromDynamic)
      this.consultationPrice,
      @JsonKey(name: 'is_available_today') this.isAvailableToday,
      this.education,
      this.fellowship,
      @JsonKey(name: 'experience_years') this.experienceYears,
      this.bio,
      this.city,
      this.country})
      : super._();

  factory _$DoctorDtoImpl.fromJson(Map<String, dynamic> json) =>
      _$$DoctorDtoImplFromJson(json);

  @override
  final String? id;
  @override
  @JsonKey(name: 'first_name')
  final String? firstName;
  @override
  @JsonKey(name: 'last_name')
  final String? lastName;
  @override
  final String? specialization;
  @override
  @JsonKey(name: 'facility_name')
  final String? facilityName;
  @override
  @JsonKey(name: 'consultation_price', fromJson: _numFromDynamic)
  final num? consultationPrice;
  @override
  @JsonKey(name: 'is_available_today')
  final bool? isAvailableToday;
  @override
  final String? education;
  @override
  final String? fellowship;
  @override
  @JsonKey(name: 'experience_years')
  final int? experienceYears;
  @override
  final String? bio;
  @override
  final String? city;
  @override
  final String? country;

  @override
  String toString() {
    return 'DoctorDto(id: $id, firstName: $firstName, lastName: $lastName, specialization: $specialization, facilityName: $facilityName, consultationPrice: $consultationPrice, isAvailableToday: $isAvailableToday, education: $education, fellowship: $fellowship, experienceYears: $experienceYears, bio: $bio, city: $city, country: $country)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$DoctorDtoImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.firstName, firstName) ||
                other.firstName == firstName) &&
            (identical(other.lastName, lastName) ||
                other.lastName == lastName) &&
            (identical(other.specialization, specialization) ||
                other.specialization == specialization) &&
            (identical(other.facilityName, facilityName) ||
                other.facilityName == facilityName) &&
            (identical(other.consultationPrice, consultationPrice) ||
                other.consultationPrice == consultationPrice) &&
            (identical(other.isAvailableToday, isAvailableToday) ||
                other.isAvailableToday == isAvailableToday) &&
            (identical(other.education, education) ||
                other.education == education) &&
            (identical(other.fellowship, fellowship) ||
                other.fellowship == fellowship) &&
            (identical(other.experienceYears, experienceYears) ||
                other.experienceYears == experienceYears) &&
            (identical(other.bio, bio) || other.bio == bio) &&
            (identical(other.city, city) || other.city == city) &&
            (identical(other.country, country) || other.country == country));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType,
      id,
      firstName,
      lastName,
      specialization,
      facilityName,
      consultationPrice,
      isAvailableToday,
      education,
      fellowship,
      experienceYears,
      bio,
      city,
      country);

  /// Create a copy of DoctorDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$DoctorDtoImplCopyWith<_$DoctorDtoImpl> get copyWith =>
      __$$DoctorDtoImplCopyWithImpl<_$DoctorDtoImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$DoctorDtoImplToJson(
      this,
    );
  }
}

abstract class _DoctorDto extends DoctorDto {
  const factory _DoctorDto(
      {final String? id,
      @JsonKey(name: 'first_name') final String? firstName,
      @JsonKey(name: 'last_name') final String? lastName,
      final String? specialization,
      @JsonKey(name: 'facility_name') final String? facilityName,
      @JsonKey(name: 'consultation_price', fromJson: _numFromDynamic)
      final num? consultationPrice,
      @JsonKey(name: 'is_available_today') final bool? isAvailableToday,
      final String? education,
      final String? fellowship,
      @JsonKey(name: 'experience_years') final int? experienceYears,
      final String? bio,
      final String? city,
      final String? country}) = _$DoctorDtoImpl;
  const _DoctorDto._() : super._();

  factory _DoctorDto.fromJson(Map<String, dynamic> json) =
      _$DoctorDtoImpl.fromJson;

  @override
  String? get id;
  @override
  @JsonKey(name: 'first_name')
  String? get firstName;
  @override
  @JsonKey(name: 'last_name')
  String? get lastName;
  @override
  String? get specialization;
  @override
  @JsonKey(name: 'facility_name')
  String? get facilityName;
  @override
  @JsonKey(name: 'consultation_price', fromJson: _numFromDynamic)
  num? get consultationPrice;
  @override
  @JsonKey(name: 'is_available_today')
  bool? get isAvailableToday;
  @override
  String? get education;
  @override
  String? get fellowship;
  @override
  @JsonKey(name: 'experience_years')
  int? get experienceYears;
  @override
  String? get bio;
  @override
  String? get city;
  @override
  String? get country;

  /// Create a copy of DoctorDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$DoctorDtoImplCopyWith<_$DoctorDtoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
