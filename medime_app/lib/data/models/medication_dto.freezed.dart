// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'medication_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

MedicationDto _$MedicationDtoFromJson(Map<String, dynamic> json) {
  return _MedicationDto.fromJson(json);
}

/// @nodoc
mixin _$MedicationDto {
  String? get id => throw _privateConstructorUsedError;
  String? get name => throw _privateConstructorUsedError;
  String? get dosage => throw _privateConstructorUsedError;
  String? get frequency => throw _privateConstructorUsedError;
  @JsonKey(name: 'schedule_times')
  List<String>? get scheduleTimes => throw _privateConstructorUsedError;
  @JsonKey(name: 'stock_doses')
  int? get stockDoses => throw _privateConstructorUsedError;
  @JsonKey(name: 'total_doses')
  int? get totalDoses => throw _privateConstructorUsedError;
  @JsonKey(name: 'is_taken')
  bool? get isTaken => throw _privateConstructorUsedError;
  @JsonKey(name: 'last_taken_at')
  String? get lastTakenAt =>
      throw _privateConstructorUsedError; // Postgres returns DECIMAL as a string (no global pg type parser), so parse
// defensively from string|num. Unit price per medication, used for orders.
  @JsonKey(name: 'price', fromJson: _priceFromJson)
  double? get price => throw _privateConstructorUsedError;

  /// Serializes this MedicationDto to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of MedicationDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $MedicationDtoCopyWith<MedicationDto> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $MedicationDtoCopyWith<$Res> {
  factory $MedicationDtoCopyWith(
          MedicationDto value, $Res Function(MedicationDto) then) =
      _$MedicationDtoCopyWithImpl<$Res, MedicationDto>;
  @useResult
  $Res call(
      {String? id,
      String? name,
      String? dosage,
      String? frequency,
      @JsonKey(name: 'schedule_times') List<String>? scheduleTimes,
      @JsonKey(name: 'stock_doses') int? stockDoses,
      @JsonKey(name: 'total_doses') int? totalDoses,
      @JsonKey(name: 'is_taken') bool? isTaken,
      @JsonKey(name: 'last_taken_at') String? lastTakenAt,
      @JsonKey(name: 'price', fromJson: _priceFromJson) double? price});
}

/// @nodoc
class _$MedicationDtoCopyWithImpl<$Res, $Val extends MedicationDto>
    implements $MedicationDtoCopyWith<$Res> {
  _$MedicationDtoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of MedicationDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? name = freezed,
    Object? dosage = freezed,
    Object? frequency = freezed,
    Object? scheduleTimes = freezed,
    Object? stockDoses = freezed,
    Object? totalDoses = freezed,
    Object? isTaken = freezed,
    Object? lastTakenAt = freezed,
    Object? price = freezed,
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
      dosage: freezed == dosage
          ? _value.dosage
          : dosage // ignore: cast_nullable_to_non_nullable
              as String?,
      frequency: freezed == frequency
          ? _value.frequency
          : frequency // ignore: cast_nullable_to_non_nullable
              as String?,
      scheduleTimes: freezed == scheduleTimes
          ? _value.scheduleTimes
          : scheduleTimes // ignore: cast_nullable_to_non_nullable
              as List<String>?,
      stockDoses: freezed == stockDoses
          ? _value.stockDoses
          : stockDoses // ignore: cast_nullable_to_non_nullable
              as int?,
      totalDoses: freezed == totalDoses
          ? _value.totalDoses
          : totalDoses // ignore: cast_nullable_to_non_nullable
              as int?,
      isTaken: freezed == isTaken
          ? _value.isTaken
          : isTaken // ignore: cast_nullable_to_non_nullable
              as bool?,
      lastTakenAt: freezed == lastTakenAt
          ? _value.lastTakenAt
          : lastTakenAt // ignore: cast_nullable_to_non_nullable
              as String?,
      price: freezed == price
          ? _value.price
          : price // ignore: cast_nullable_to_non_nullable
              as double?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$MedicationDtoImplCopyWith<$Res>
    implements $MedicationDtoCopyWith<$Res> {
  factory _$$MedicationDtoImplCopyWith(
          _$MedicationDtoImpl value, $Res Function(_$MedicationDtoImpl) then) =
      __$$MedicationDtoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String? id,
      String? name,
      String? dosage,
      String? frequency,
      @JsonKey(name: 'schedule_times') List<String>? scheduleTimes,
      @JsonKey(name: 'stock_doses') int? stockDoses,
      @JsonKey(name: 'total_doses') int? totalDoses,
      @JsonKey(name: 'is_taken') bool? isTaken,
      @JsonKey(name: 'last_taken_at') String? lastTakenAt,
      @JsonKey(name: 'price', fromJson: _priceFromJson) double? price});
}

/// @nodoc
class __$$MedicationDtoImplCopyWithImpl<$Res>
    extends _$MedicationDtoCopyWithImpl<$Res, _$MedicationDtoImpl>
    implements _$$MedicationDtoImplCopyWith<$Res> {
  __$$MedicationDtoImplCopyWithImpl(
      _$MedicationDtoImpl _value, $Res Function(_$MedicationDtoImpl) _then)
      : super(_value, _then);

  /// Create a copy of MedicationDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? name = freezed,
    Object? dosage = freezed,
    Object? frequency = freezed,
    Object? scheduleTimes = freezed,
    Object? stockDoses = freezed,
    Object? totalDoses = freezed,
    Object? isTaken = freezed,
    Object? lastTakenAt = freezed,
    Object? price = freezed,
  }) {
    return _then(_$MedicationDtoImpl(
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String?,
      name: freezed == name
          ? _value.name
          : name // ignore: cast_nullable_to_non_nullable
              as String?,
      dosage: freezed == dosage
          ? _value.dosage
          : dosage // ignore: cast_nullable_to_non_nullable
              as String?,
      frequency: freezed == frequency
          ? _value.frequency
          : frequency // ignore: cast_nullable_to_non_nullable
              as String?,
      scheduleTimes: freezed == scheduleTimes
          ? _value._scheduleTimes
          : scheduleTimes // ignore: cast_nullable_to_non_nullable
              as List<String>?,
      stockDoses: freezed == stockDoses
          ? _value.stockDoses
          : stockDoses // ignore: cast_nullable_to_non_nullable
              as int?,
      totalDoses: freezed == totalDoses
          ? _value.totalDoses
          : totalDoses // ignore: cast_nullable_to_non_nullable
              as int?,
      isTaken: freezed == isTaken
          ? _value.isTaken
          : isTaken // ignore: cast_nullable_to_non_nullable
              as bool?,
      lastTakenAt: freezed == lastTakenAt
          ? _value.lastTakenAt
          : lastTakenAt // ignore: cast_nullable_to_non_nullable
              as String?,
      price: freezed == price
          ? _value.price
          : price // ignore: cast_nullable_to_non_nullable
              as double?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$MedicationDtoImpl implements _MedicationDto {
  const _$MedicationDtoImpl(
      {this.id,
      this.name,
      this.dosage,
      this.frequency,
      @JsonKey(name: 'schedule_times') final List<String>? scheduleTimes,
      @JsonKey(name: 'stock_doses') this.stockDoses,
      @JsonKey(name: 'total_doses') this.totalDoses,
      @JsonKey(name: 'is_taken') this.isTaken,
      @JsonKey(name: 'last_taken_at') this.lastTakenAt,
      @JsonKey(name: 'price', fromJson: _priceFromJson) this.price})
      : _scheduleTimes = scheduleTimes;

  factory _$MedicationDtoImpl.fromJson(Map<String, dynamic> json) =>
      _$$MedicationDtoImplFromJson(json);

  @override
  final String? id;
  @override
  final String? name;
  @override
  final String? dosage;
  @override
  final String? frequency;
  final List<String>? _scheduleTimes;
  @override
  @JsonKey(name: 'schedule_times')
  List<String>? get scheduleTimes {
    final value = _scheduleTimes;
    if (value == null) return null;
    if (_scheduleTimes is EqualUnmodifiableListView) return _scheduleTimes;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(value);
  }

  @override
  @JsonKey(name: 'stock_doses')
  final int? stockDoses;
  @override
  @JsonKey(name: 'total_doses')
  final int? totalDoses;
  @override
  @JsonKey(name: 'is_taken')
  final bool? isTaken;
  @override
  @JsonKey(name: 'last_taken_at')
  final String? lastTakenAt;
// Postgres returns DECIMAL as a string (no global pg type parser), so parse
// defensively from string|num. Unit price per medication, used for orders.
  @override
  @JsonKey(name: 'price', fromJson: _priceFromJson)
  final double? price;

  @override
  String toString() {
    return 'MedicationDto(id: $id, name: $name, dosage: $dosage, frequency: $frequency, scheduleTimes: $scheduleTimes, stockDoses: $stockDoses, totalDoses: $totalDoses, isTaken: $isTaken, lastTakenAt: $lastTakenAt, price: $price)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$MedicationDtoImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.name, name) || other.name == name) &&
            (identical(other.dosage, dosage) || other.dosage == dosage) &&
            (identical(other.frequency, frequency) ||
                other.frequency == frequency) &&
            const DeepCollectionEquality()
                .equals(other._scheduleTimes, _scheduleTimes) &&
            (identical(other.stockDoses, stockDoses) ||
                other.stockDoses == stockDoses) &&
            (identical(other.totalDoses, totalDoses) ||
                other.totalDoses == totalDoses) &&
            (identical(other.isTaken, isTaken) || other.isTaken == isTaken) &&
            (identical(other.lastTakenAt, lastTakenAt) ||
                other.lastTakenAt == lastTakenAt) &&
            (identical(other.price, price) || other.price == price));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType,
      id,
      name,
      dosage,
      frequency,
      const DeepCollectionEquality().hash(_scheduleTimes),
      stockDoses,
      totalDoses,
      isTaken,
      lastTakenAt,
      price);

  /// Create a copy of MedicationDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$MedicationDtoImplCopyWith<_$MedicationDtoImpl> get copyWith =>
      __$$MedicationDtoImplCopyWithImpl<_$MedicationDtoImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$MedicationDtoImplToJson(
      this,
    );
  }
}

abstract class _MedicationDto implements MedicationDto {
  const factory _MedicationDto(
      {final String? id,
      final String? name,
      final String? dosage,
      final String? frequency,
      @JsonKey(name: 'schedule_times') final List<String>? scheduleTimes,
      @JsonKey(name: 'stock_doses') final int? stockDoses,
      @JsonKey(name: 'total_doses') final int? totalDoses,
      @JsonKey(name: 'is_taken') final bool? isTaken,
      @JsonKey(name: 'last_taken_at') final String? lastTakenAt,
      @JsonKey(name: 'price', fromJson: _priceFromJson)
      final double? price}) = _$MedicationDtoImpl;

  factory _MedicationDto.fromJson(Map<String, dynamic> json) =
      _$MedicationDtoImpl.fromJson;

  @override
  String? get id;
  @override
  String? get name;
  @override
  String? get dosage;
  @override
  String? get frequency;
  @override
  @JsonKey(name: 'schedule_times')
  List<String>? get scheduleTimes;
  @override
  @JsonKey(name: 'stock_doses')
  int? get stockDoses;
  @override
  @JsonKey(name: 'total_doses')
  int? get totalDoses;
  @override
  @JsonKey(name: 'is_taken')
  bool? get isTaken;
  @override
  @JsonKey(name: 'last_taken_at')
  String?
      get lastTakenAt; // Postgres returns DECIMAL as a string (no global pg type parser), so parse
// defensively from string|num. Unit price per medication, used for orders.
  @override
  @JsonKey(name: 'price', fromJson: _priceFromJson)
  double? get price;

  /// Create a copy of MedicationDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$MedicationDtoImplCopyWith<_$MedicationDtoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
