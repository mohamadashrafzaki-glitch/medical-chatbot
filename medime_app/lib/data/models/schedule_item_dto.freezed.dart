// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'schedule_item_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

ScheduleItemDto _$ScheduleItemDtoFromJson(Map<String, dynamic> json) {
  return _ScheduleItemDto.fromJson(json);
}

/// @nodoc
mixin _$ScheduleItemDto {
  String? get id => throw _privateConstructorUsedError;
  @JsonKey(name: 'is_appointment_only')
  bool? get isAppointmentOnly => throw _privateConstructorUsedError;
  @JsonKey(name: 'is_completed')
  bool? get isCompleted => throw _privateConstructorUsedError;
  @JsonKey(name: 'color_class')
  String? get colorClass => throw _privateConstructorUsedError;
  @JsonKey(name: 'item_type')
  String? get itemType => throw _privateConstructorUsedError;
  String? get title => throw _privateConstructorUsedError;
  @JsonKey(name: 'item_time')
  String? get itemTime => throw _privateConstructorUsedError;
  String? get detail => throw _privateConstructorUsedError;
  String? get status => throw _privateConstructorUsedError;

  /// Serializes this ScheduleItemDto to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of ScheduleItemDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $ScheduleItemDtoCopyWith<ScheduleItemDto> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $ScheduleItemDtoCopyWith<$Res> {
  factory $ScheduleItemDtoCopyWith(
          ScheduleItemDto value, $Res Function(ScheduleItemDto) then) =
      _$ScheduleItemDtoCopyWithImpl<$Res, ScheduleItemDto>;
  @useResult
  $Res call(
      {String? id,
      @JsonKey(name: 'is_appointment_only') bool? isAppointmentOnly,
      @JsonKey(name: 'is_completed') bool? isCompleted,
      @JsonKey(name: 'color_class') String? colorClass,
      @JsonKey(name: 'item_type') String? itemType,
      String? title,
      @JsonKey(name: 'item_time') String? itemTime,
      String? detail,
      String? status});
}

/// @nodoc
class _$ScheduleItemDtoCopyWithImpl<$Res, $Val extends ScheduleItemDto>
    implements $ScheduleItemDtoCopyWith<$Res> {
  _$ScheduleItemDtoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of ScheduleItemDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? isAppointmentOnly = freezed,
    Object? isCompleted = freezed,
    Object? colorClass = freezed,
    Object? itemType = freezed,
    Object? title = freezed,
    Object? itemTime = freezed,
    Object? detail = freezed,
    Object? status = freezed,
  }) {
    return _then(_value.copyWith(
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String?,
      isAppointmentOnly: freezed == isAppointmentOnly
          ? _value.isAppointmentOnly
          : isAppointmentOnly // ignore: cast_nullable_to_non_nullable
              as bool?,
      isCompleted: freezed == isCompleted
          ? _value.isCompleted
          : isCompleted // ignore: cast_nullable_to_non_nullable
              as bool?,
      colorClass: freezed == colorClass
          ? _value.colorClass
          : colorClass // ignore: cast_nullable_to_non_nullable
              as String?,
      itemType: freezed == itemType
          ? _value.itemType
          : itemType // ignore: cast_nullable_to_non_nullable
              as String?,
      title: freezed == title
          ? _value.title
          : title // ignore: cast_nullable_to_non_nullable
              as String?,
      itemTime: freezed == itemTime
          ? _value.itemTime
          : itemTime // ignore: cast_nullable_to_non_nullable
              as String?,
      detail: freezed == detail
          ? _value.detail
          : detail // ignore: cast_nullable_to_non_nullable
              as String?,
      status: freezed == status
          ? _value.status
          : status // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$ScheduleItemDtoImplCopyWith<$Res>
    implements $ScheduleItemDtoCopyWith<$Res> {
  factory _$$ScheduleItemDtoImplCopyWith(_$ScheduleItemDtoImpl value,
          $Res Function(_$ScheduleItemDtoImpl) then) =
      __$$ScheduleItemDtoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String? id,
      @JsonKey(name: 'is_appointment_only') bool? isAppointmentOnly,
      @JsonKey(name: 'is_completed') bool? isCompleted,
      @JsonKey(name: 'color_class') String? colorClass,
      @JsonKey(name: 'item_type') String? itemType,
      String? title,
      @JsonKey(name: 'item_time') String? itemTime,
      String? detail,
      String? status});
}

/// @nodoc
class __$$ScheduleItemDtoImplCopyWithImpl<$Res>
    extends _$ScheduleItemDtoCopyWithImpl<$Res, _$ScheduleItemDtoImpl>
    implements _$$ScheduleItemDtoImplCopyWith<$Res> {
  __$$ScheduleItemDtoImplCopyWithImpl(
      _$ScheduleItemDtoImpl _value, $Res Function(_$ScheduleItemDtoImpl) _then)
      : super(_value, _then);

  /// Create a copy of ScheduleItemDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? isAppointmentOnly = freezed,
    Object? isCompleted = freezed,
    Object? colorClass = freezed,
    Object? itemType = freezed,
    Object? title = freezed,
    Object? itemTime = freezed,
    Object? detail = freezed,
    Object? status = freezed,
  }) {
    return _then(_$ScheduleItemDtoImpl(
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String?,
      isAppointmentOnly: freezed == isAppointmentOnly
          ? _value.isAppointmentOnly
          : isAppointmentOnly // ignore: cast_nullable_to_non_nullable
              as bool?,
      isCompleted: freezed == isCompleted
          ? _value.isCompleted
          : isCompleted // ignore: cast_nullable_to_non_nullable
              as bool?,
      colorClass: freezed == colorClass
          ? _value.colorClass
          : colorClass // ignore: cast_nullable_to_non_nullable
              as String?,
      itemType: freezed == itemType
          ? _value.itemType
          : itemType // ignore: cast_nullable_to_non_nullable
              as String?,
      title: freezed == title
          ? _value.title
          : title // ignore: cast_nullable_to_non_nullable
              as String?,
      itemTime: freezed == itemTime
          ? _value.itemTime
          : itemTime // ignore: cast_nullable_to_non_nullable
              as String?,
      detail: freezed == detail
          ? _value.detail
          : detail // ignore: cast_nullable_to_non_nullable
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
class _$ScheduleItemDtoImpl implements _ScheduleItemDto {
  const _$ScheduleItemDtoImpl(
      {this.id,
      @JsonKey(name: 'is_appointment_only') this.isAppointmentOnly,
      @JsonKey(name: 'is_completed') this.isCompleted,
      @JsonKey(name: 'color_class') this.colorClass,
      @JsonKey(name: 'item_type') this.itemType,
      this.title,
      @JsonKey(name: 'item_time') this.itemTime,
      this.detail,
      this.status});

  factory _$ScheduleItemDtoImpl.fromJson(Map<String, dynamic> json) =>
      _$$ScheduleItemDtoImplFromJson(json);

  @override
  final String? id;
  @override
  @JsonKey(name: 'is_appointment_only')
  final bool? isAppointmentOnly;
  @override
  @JsonKey(name: 'is_completed')
  final bool? isCompleted;
  @override
  @JsonKey(name: 'color_class')
  final String? colorClass;
  @override
  @JsonKey(name: 'item_type')
  final String? itemType;
  @override
  final String? title;
  @override
  @JsonKey(name: 'item_time')
  final String? itemTime;
  @override
  final String? detail;
  @override
  final String? status;

  @override
  String toString() {
    return 'ScheduleItemDto(id: $id, isAppointmentOnly: $isAppointmentOnly, isCompleted: $isCompleted, colorClass: $colorClass, itemType: $itemType, title: $title, itemTime: $itemTime, detail: $detail, status: $status)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$ScheduleItemDtoImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.isAppointmentOnly, isAppointmentOnly) ||
                other.isAppointmentOnly == isAppointmentOnly) &&
            (identical(other.isCompleted, isCompleted) ||
                other.isCompleted == isCompleted) &&
            (identical(other.colorClass, colorClass) ||
                other.colorClass == colorClass) &&
            (identical(other.itemType, itemType) ||
                other.itemType == itemType) &&
            (identical(other.title, title) || other.title == title) &&
            (identical(other.itemTime, itemTime) ||
                other.itemTime == itemTime) &&
            (identical(other.detail, detail) || other.detail == detail) &&
            (identical(other.status, status) || other.status == status));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, id, isAppointmentOnly,
      isCompleted, colorClass, itemType, title, itemTime, detail, status);

  /// Create a copy of ScheduleItemDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$ScheduleItemDtoImplCopyWith<_$ScheduleItemDtoImpl> get copyWith =>
      __$$ScheduleItemDtoImplCopyWithImpl<_$ScheduleItemDtoImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$ScheduleItemDtoImplToJson(
      this,
    );
  }
}

abstract class _ScheduleItemDto implements ScheduleItemDto {
  const factory _ScheduleItemDto(
      {final String? id,
      @JsonKey(name: 'is_appointment_only') final bool? isAppointmentOnly,
      @JsonKey(name: 'is_completed') final bool? isCompleted,
      @JsonKey(name: 'color_class') final String? colorClass,
      @JsonKey(name: 'item_type') final String? itemType,
      final String? title,
      @JsonKey(name: 'item_time') final String? itemTime,
      final String? detail,
      final String? status}) = _$ScheduleItemDtoImpl;

  factory _ScheduleItemDto.fromJson(Map<String, dynamic> json) =
      _$ScheduleItemDtoImpl.fromJson;

  @override
  String? get id;
  @override
  @JsonKey(name: 'is_appointment_only')
  bool? get isAppointmentOnly;
  @override
  @JsonKey(name: 'is_completed')
  bool? get isCompleted;
  @override
  @JsonKey(name: 'color_class')
  String? get colorClass;
  @override
  @JsonKey(name: 'item_type')
  String? get itemType;
  @override
  String? get title;
  @override
  @JsonKey(name: 'item_time')
  String? get itemTime;
  @override
  String? get detail;
  @override
  String? get status;

  /// Create a copy of ScheduleItemDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$ScheduleItemDtoImplCopyWith<_$ScheduleItemDtoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
