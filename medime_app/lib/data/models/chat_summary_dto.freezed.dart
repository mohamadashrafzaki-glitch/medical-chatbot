// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'chat_summary_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

ChatSummaryDto _$ChatSummaryDtoFromJson(Map<String, dynamic> json) {
  return _ChatSummaryDto.fromJson(json);
}

/// @nodoc
mixin _$ChatSummaryDto {
  String? get id => throw _privateConstructorUsedError;
  String? get title => throw _privateConstructorUsedError;
  String? get symptoms => throw _privateConstructorUsedError;
  String? get recommendations => throw _privateConstructorUsedError;
  @JsonKey(name: 'alert_message')
  String? get alertMessage => throw _privateConstructorUsedError;
  @JsonKey(name: 'generated_at')
  String? get generatedAt => throw _privateConstructorUsedError;

  /// Serializes this ChatSummaryDto to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of ChatSummaryDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $ChatSummaryDtoCopyWith<ChatSummaryDto> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $ChatSummaryDtoCopyWith<$Res> {
  factory $ChatSummaryDtoCopyWith(
          ChatSummaryDto value, $Res Function(ChatSummaryDto) then) =
      _$ChatSummaryDtoCopyWithImpl<$Res, ChatSummaryDto>;
  @useResult
  $Res call(
      {String? id,
      String? title,
      String? symptoms,
      String? recommendations,
      @JsonKey(name: 'alert_message') String? alertMessage,
      @JsonKey(name: 'generated_at') String? generatedAt});
}

/// @nodoc
class _$ChatSummaryDtoCopyWithImpl<$Res, $Val extends ChatSummaryDto>
    implements $ChatSummaryDtoCopyWith<$Res> {
  _$ChatSummaryDtoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of ChatSummaryDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? title = freezed,
    Object? symptoms = freezed,
    Object? recommendations = freezed,
    Object? alertMessage = freezed,
    Object? generatedAt = freezed,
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
      symptoms: freezed == symptoms
          ? _value.symptoms
          : symptoms // ignore: cast_nullable_to_non_nullable
              as String?,
      recommendations: freezed == recommendations
          ? _value.recommendations
          : recommendations // ignore: cast_nullable_to_non_nullable
              as String?,
      alertMessage: freezed == alertMessage
          ? _value.alertMessage
          : alertMessage // ignore: cast_nullable_to_non_nullable
              as String?,
      generatedAt: freezed == generatedAt
          ? _value.generatedAt
          : generatedAt // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$ChatSummaryDtoImplCopyWith<$Res>
    implements $ChatSummaryDtoCopyWith<$Res> {
  factory _$$ChatSummaryDtoImplCopyWith(_$ChatSummaryDtoImpl value,
          $Res Function(_$ChatSummaryDtoImpl) then) =
      __$$ChatSummaryDtoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String? id,
      String? title,
      String? symptoms,
      String? recommendations,
      @JsonKey(name: 'alert_message') String? alertMessage,
      @JsonKey(name: 'generated_at') String? generatedAt});
}

/// @nodoc
class __$$ChatSummaryDtoImplCopyWithImpl<$Res>
    extends _$ChatSummaryDtoCopyWithImpl<$Res, _$ChatSummaryDtoImpl>
    implements _$$ChatSummaryDtoImplCopyWith<$Res> {
  __$$ChatSummaryDtoImplCopyWithImpl(
      _$ChatSummaryDtoImpl _value, $Res Function(_$ChatSummaryDtoImpl) _then)
      : super(_value, _then);

  /// Create a copy of ChatSummaryDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = freezed,
    Object? title = freezed,
    Object? symptoms = freezed,
    Object? recommendations = freezed,
    Object? alertMessage = freezed,
    Object? generatedAt = freezed,
  }) {
    return _then(_$ChatSummaryDtoImpl(
      id: freezed == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String?,
      title: freezed == title
          ? _value.title
          : title // ignore: cast_nullable_to_non_nullable
              as String?,
      symptoms: freezed == symptoms
          ? _value.symptoms
          : symptoms // ignore: cast_nullable_to_non_nullable
              as String?,
      recommendations: freezed == recommendations
          ? _value.recommendations
          : recommendations // ignore: cast_nullable_to_non_nullable
              as String?,
      alertMessage: freezed == alertMessage
          ? _value.alertMessage
          : alertMessage // ignore: cast_nullable_to_non_nullable
              as String?,
      generatedAt: freezed == generatedAt
          ? _value.generatedAt
          : generatedAt // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$ChatSummaryDtoImpl implements _ChatSummaryDto {
  const _$ChatSummaryDtoImpl(
      {this.id,
      this.title,
      this.symptoms,
      this.recommendations,
      @JsonKey(name: 'alert_message') this.alertMessage,
      @JsonKey(name: 'generated_at') this.generatedAt});

  factory _$ChatSummaryDtoImpl.fromJson(Map<String, dynamic> json) =>
      _$$ChatSummaryDtoImplFromJson(json);

  @override
  final String? id;
  @override
  final String? title;
  @override
  final String? symptoms;
  @override
  final String? recommendations;
  @override
  @JsonKey(name: 'alert_message')
  final String? alertMessage;
  @override
  @JsonKey(name: 'generated_at')
  final String? generatedAt;

  @override
  String toString() {
    return 'ChatSummaryDto(id: $id, title: $title, symptoms: $symptoms, recommendations: $recommendations, alertMessage: $alertMessage, generatedAt: $generatedAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$ChatSummaryDtoImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.title, title) || other.title == title) &&
            (identical(other.symptoms, symptoms) ||
                other.symptoms == symptoms) &&
            (identical(other.recommendations, recommendations) ||
                other.recommendations == recommendations) &&
            (identical(other.alertMessage, alertMessage) ||
                other.alertMessage == alertMessage) &&
            (identical(other.generatedAt, generatedAt) ||
                other.generatedAt == generatedAt));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, id, title, symptoms,
      recommendations, alertMessage, generatedAt);

  /// Create a copy of ChatSummaryDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$ChatSummaryDtoImplCopyWith<_$ChatSummaryDtoImpl> get copyWith =>
      __$$ChatSummaryDtoImplCopyWithImpl<_$ChatSummaryDtoImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$ChatSummaryDtoImplToJson(
      this,
    );
  }
}

abstract class _ChatSummaryDto implements ChatSummaryDto {
  const factory _ChatSummaryDto(
          {final String? id,
          final String? title,
          final String? symptoms,
          final String? recommendations,
          @JsonKey(name: 'alert_message') final String? alertMessage,
          @JsonKey(name: 'generated_at') final String? generatedAt}) =
      _$ChatSummaryDtoImpl;

  factory _ChatSummaryDto.fromJson(Map<String, dynamic> json) =
      _$ChatSummaryDtoImpl.fromJson;

  @override
  String? get id;
  @override
  String? get title;
  @override
  String? get symptoms;
  @override
  String? get recommendations;
  @override
  @JsonKey(name: 'alert_message')
  String? get alertMessage;
  @override
  @JsonKey(name: 'generated_at')
  String? get generatedAt;

  /// Create a copy of ChatSummaryDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$ChatSummaryDtoImplCopyWith<_$ChatSummaryDtoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
