// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'report_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

ReportDto _$ReportDtoFromJson(Map<String, dynamic> json) {
  return _ReportDto.fromJson(json);
}

/// @nodoc
mixin _$ReportDto {
  String? get id => throw _privateConstructorUsedError;
  String? get title => throw _privateConstructorUsedError;
  @JsonKey(name: 'doctor_name')
  String? get doctorName => throw _privateConstructorUsedError;
  @JsonKey(name: 'report_date')
  String? get reportDate => throw _privateConstructorUsedError;
  String? get location => throw _privateConstructorUsedError;
  String? get symptoms => throw _privateConstructorUsedError;
  String? get diagnosis => throw _privateConstructorUsedError;
  List<dynamic>? get medications => throw _privateConstructorUsedError;

  /// Serializes this ReportDto to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of ReportDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $ReportDtoCopyWith<ReportDto> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $ReportDtoCopyWith<$Res> {
  factory $ReportDtoCopyWith(ReportDto value, $Res Function(ReportDto) then) =
      _$ReportDtoCopyWithImpl<$Res, ReportDto>;
  @useResult
  $Res call(
      {String? id,
      String? title,
      @JsonKey(name: 'doctor_name') String? doctorName,
      @JsonKey(name: 'report_date') String? reportDate,
      String? location,
      String? symptoms,
      String? diagnosis,
      List<dynamic>? medications});
}

/// @nodoc
class _$ReportDtoCopyWithImpl<$Res, $Val extends ReportDto>
    implements $ReportDtoCopyWith<$Res> {
  _$ReportDtoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of ReportDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? title = freezed,
    Object? doctorName = freezed,
    Object? reportDate = freezed,
    Object? location = freezed,
    Object? symptoms = freezed,
    Object? diagnosis = freezed,
    Object? medications = freezed,
  }) {
    return _then(_value.copyWith(
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String?,
      title: freezed == title
          ? _value.title
          : title // ignore: cast_nullable_to_non_nullable
              as String?,
      doctorName: freezed == doctorName
          ? _value.doctorName
          : doctorName // ignore: cast_nullable_to_non_nullable
              as String?,
      reportDate: freezed == reportDate
          ? _value.reportDate
          : reportDate // ignore: cast_nullable_to_non_nullable
              as String?,
      location: freezed == location
          ? _value.location
          : location // ignore: cast_nullable_to_non_nullable
              as String?,
      symptoms: freezed == symptoms
          ? _value.symptoms
          : symptoms // ignore: cast_nullable_to_non_nullable
              as String?,
      diagnosis: freezed == diagnosis
          ? _value.diagnosis
          : diagnosis // ignore: cast_nullable_to_non_nullable
              as String?,
      medications: freezed == medications
          ? _value.medications
          : medications // ignore: cast_nullable_to_non_nullable
              as List<dynamic>?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$ReportDtoImplCopyWith<$Res>
    implements $ReportDtoCopyWith<$Res> {
  factory _$$ReportDtoImplCopyWith(
          _$ReportDtoImpl value, $Res Function(_$ReportDtoImpl) then) =
      __$$ReportDtoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String? id,
      String? title,
      @JsonKey(name: 'doctor_name') String? doctorName,
      @JsonKey(name: 'report_date') String? reportDate,
      String? location,
      String? symptoms,
      String? diagnosis,
      List<dynamic>? medications});
}

/// @nodoc
class __$$ReportDtoImplCopyWithImpl<$Res>
    extends _$ReportDtoCopyWithImpl<$Res, _$ReportDtoImpl>
    implements _$$ReportDtoImplCopyWith<$Res> {
  __$$ReportDtoImplCopyWithImpl(
      _$ReportDtoImpl _value, $Res Function(_$ReportDtoImpl) _then)
      : super(_value, _then);

  /// Create a copy of ReportDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? title = freezed,
    Object? doctorName = freezed,
    Object? reportDate = freezed,
    Object? location = freezed,
    Object? symptoms = freezed,
    Object? diagnosis = freezed,
    Object? medications = freezed,
  }) {
    return _then(_$ReportDtoImpl(
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String?,
      title: freezed == title
          ? _value.title
          : title // ignore: cast_nullable_to_non_nullable
              as String?,
      doctorName: freezed == doctorName
          ? _value.doctorName
          : doctorName // ignore: cast_nullable_to_non_nullable
              as String?,
      reportDate: freezed == reportDate
          ? _value.reportDate
          : reportDate // ignore: cast_nullable_to_non_nullable
              as String?,
      location: freezed == location
          ? _value.location
          : location // ignore: cast_nullable_to_non_nullable
              as String?,
      symptoms: freezed == symptoms
          ? _value.symptoms
          : symptoms // ignore: cast_nullable_to_non_nullable
              as String?,
      diagnosis: freezed == diagnosis
          ? _value.diagnosis
          : diagnosis // ignore: cast_nullable_to_non_nullable
              as String?,
      medications: freezed == medications
          ? _value._medications
          : medications // ignore: cast_nullable_to_non_nullable
              as List<dynamic>?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$ReportDtoImpl implements _ReportDto {
  const _$ReportDtoImpl(
      {this.id,
      this.title,
      @JsonKey(name: 'doctor_name') this.doctorName,
      @JsonKey(name: 'report_date') this.reportDate,
      this.location,
      this.symptoms,
      this.diagnosis,
      final List<dynamic>? medications})
      : _medications = medications;

  factory _$ReportDtoImpl.fromJson(Map<String, dynamic> json) =>
      _$$ReportDtoImplFromJson(json);

  @override
  final String? id;
  @override
  final String? title;
  @override
  @JsonKey(name: 'doctor_name')
  final String? doctorName;
  @override
  @JsonKey(name: 'report_date')
  final String? reportDate;
  @override
  final String? location;
  @override
  final String? symptoms;
  @override
  final String? diagnosis;
  final List<dynamic>? _medications;
  @override
  List<dynamic>? get medications {
    final value = _medications;
    if (value == null) return null;
    if (_medications is EqualUnmodifiableListView) return _medications;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(value);
  }

  @override
  String toString() {
    return 'ReportDto(id: $id, title: $title, doctorName: $doctorName, reportDate: $reportDate, location: $location, symptoms: $symptoms, diagnosis: $diagnosis, medications: $medications)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$ReportDtoImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.title, title) || other.title == title) &&
            (identical(other.doctorName, doctorName) ||
                other.doctorName == doctorName) &&
            (identical(other.reportDate, reportDate) ||
                other.reportDate == reportDate) &&
            (identical(other.location, location) ||
                other.location == location) &&
            (identical(other.symptoms, symptoms) ||
                other.symptoms == symptoms) &&
            (identical(other.diagnosis, diagnosis) ||
                other.diagnosis == diagnosis) &&
            const DeepCollectionEquality()
                .equals(other._medications, _medications));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType,
      id,
      title,
      doctorName,
      reportDate,
      location,
      symptoms,
      diagnosis,
      const DeepCollectionEquality().hash(_medications));

  /// Create a copy of ReportDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$ReportDtoImplCopyWith<_$ReportDtoImpl> get copyWith =>
      __$$ReportDtoImplCopyWithImpl<_$ReportDtoImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$ReportDtoImplToJson(
      this,
    );
  }
}

abstract class _ReportDto implements ReportDto {
  const factory _ReportDto(
      {final String? id,
      final String? title,
      @JsonKey(name: 'doctor_name') final String? doctorName,
      @JsonKey(name: 'report_date') final String? reportDate,
      final String? location,
      final String? symptoms,
      final String? diagnosis,
      final List<dynamic>? medications}) = _$ReportDtoImpl;

  factory _ReportDto.fromJson(Map<String, dynamic> json) =
      _$ReportDtoImpl.fromJson;

  @override
  String? get id;
  @override
  String? get title;
  @override
  @JsonKey(name: 'doctor_name')
  String? get doctorName;
  @override
  @JsonKey(name: 'report_date')
  String? get reportDate;
  @override
  String? get location;
  @override
  String? get symptoms;
  @override
  String? get diagnosis;
  @override
  List<dynamic>? get medications;

  /// Create a copy of ReportDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$ReportDtoImplCopyWith<_$ReportDtoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
