// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'chat_response_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

ChatResponseDto _$ChatResponseDtoFromJson(Map<String, dynamic> json) {
  return _ChatResponseDto.fromJson(json);
}

/// @nodoc
mixin _$ChatResponseDto {
  String? get sessionId => throw _privateConstructorUsedError;
  String? get response => throw _privateConstructorUsedError;
  String? get status => throw _privateConstructorUsedError;
  bool get book => throw _privateConstructorUsedError;
  @JsonKey(name: 'book_specialty')
  String? get bookSpecialty => throw _privateConstructorUsedError;
  @JsonKey(name: 'response_text')
  String? get responseText => throw _privateConstructorUsedError;

  /// Serializes this ChatResponseDto to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of ChatResponseDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $ChatResponseDtoCopyWith<ChatResponseDto> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $ChatResponseDtoCopyWith<$Res> {
  factory $ChatResponseDtoCopyWith(
          ChatResponseDto value, $Res Function(ChatResponseDto) then) =
      _$ChatResponseDtoCopyWithImpl<$Res, ChatResponseDto>;
  @useResult
  $Res call(
      {String? sessionId,
      String? response,
      String? status,
      bool book,
      @JsonKey(name: 'book_specialty') String? bookSpecialty,
      @JsonKey(name: 'response_text') String? responseText});
}

/// @nodoc
class _$ChatResponseDtoCopyWithImpl<$Res, $Val extends ChatResponseDto>
    implements $ChatResponseDtoCopyWith<$Res> {
  _$ChatResponseDtoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of ChatResponseDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? sessionId = freezed,
    Object? response = freezed,
    Object? status = freezed,
    Object? book = null,
    Object? bookSpecialty = freezed,
    Object? responseText = freezed,
  }) {
    return _then(_value.copyWith(
      sessionId: freezed == sessionId
          ? _value.sessionId
          : sessionId // ignore: cast_nullable_to_non_nullable
              as String?,
      response: freezed == response
          ? _value.response
          : response // ignore: cast_nullable_to_non_nullable
              as String?,
      status: freezed == status
          ? _value.status
          : status // ignore: cast_nullable_to_non_nullable
              as String?,
      book: null == book
          ? _value.book
          : book // ignore: cast_nullable_to_non_nullable
              as bool,
      bookSpecialty: freezed == bookSpecialty
          ? _value.bookSpecialty
          : bookSpecialty // ignore: cast_nullable_to_non_nullable
              as String?,
      responseText: freezed == responseText
          ? _value.responseText
          : responseText // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$ChatResponseDtoImplCopyWith<$Res>
    implements $ChatResponseDtoCopyWith<$Res> {
  factory _$$ChatResponseDtoImplCopyWith(_$ChatResponseDtoImpl value,
          $Res Function(_$ChatResponseDtoImpl) then) =
      __$$ChatResponseDtoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String? sessionId,
      String? response,
      String? status,
      bool book,
      @JsonKey(name: 'book_specialty') String? bookSpecialty,
      @JsonKey(name: 'response_text') String? responseText});
}

/// @nodoc
class __$$ChatResponseDtoImplCopyWithImpl<$Res>
    extends _$ChatResponseDtoCopyWithImpl<$Res, _$ChatResponseDtoImpl>
    implements _$$ChatResponseDtoImplCopyWith<$Res> {
  __$$ChatResponseDtoImplCopyWithImpl(
      _$ChatResponseDtoImpl _value, $Res Function(_$ChatResponseDtoImpl) _then)
      : super(_value, _then);

  /// Create a copy of ChatResponseDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? sessionId = freezed,
    Object? response = freezed,
    Object? status = freezed,
    Object? book = null,
    Object? bookSpecialty = freezed,
    Object? responseText = freezed,
  }) {
    return _then(_$ChatResponseDtoImpl(
      sessionId: freezed == sessionId
          ? _value.sessionId
          : sessionId // ignore: cast_nullable_to_non_nullable
              as String?,
      response: freezed == response
          ? _value.response
          : response // ignore: cast_nullable_to_non_nullable
              as String?,
      status: freezed == status
          ? _value.status
          : status // ignore: cast_nullable_to_non_nullable
              as String?,
      book: null == book
          ? _value.book
          : book // ignore: cast_nullable_to_non_nullable
              as bool,
      bookSpecialty: freezed == bookSpecialty
          ? _value.bookSpecialty
          : bookSpecialty // ignore: cast_nullable_to_non_nullable
              as String?,
      responseText: freezed == responseText
          ? _value.responseText
          : responseText // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$ChatResponseDtoImpl implements _ChatResponseDto {
  const _$ChatResponseDtoImpl(
      {this.sessionId,
      this.response,
      this.status,
      this.book = false,
      @JsonKey(name: 'book_specialty') this.bookSpecialty,
      @JsonKey(name: 'response_text') this.responseText});

  factory _$ChatResponseDtoImpl.fromJson(Map<String, dynamic> json) =>
      _$$ChatResponseDtoImplFromJson(json);

  @override
  final String? sessionId;
  @override
  final String? response;
  @override
  final String? status;
  @override
  @JsonKey()
  final bool book;
  @override
  @JsonKey(name: 'book_specialty')
  final String? bookSpecialty;
  @override
  @JsonKey(name: 'response_text')
  final String? responseText;

  @override
  String toString() {
    return 'ChatResponseDto(sessionId: $sessionId, response: $response, status: $status, book: $book, bookSpecialty: $bookSpecialty, responseText: $responseText)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$ChatResponseDtoImpl &&
            (identical(other.sessionId, sessionId) ||
                other.sessionId == sessionId) &&
            (identical(other.response, response) ||
                other.response == response) &&
            (identical(other.status, status) || other.status == status) &&
            (identical(other.book, book) || other.book == book) &&
            (identical(other.bookSpecialty, bookSpecialty) ||
                other.bookSpecialty == bookSpecialty) &&
            (identical(other.responseText, responseText) ||
                other.responseText == responseText));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, sessionId, response, status,
      book, bookSpecialty, responseText);

  /// Create a copy of ChatResponseDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$ChatResponseDtoImplCopyWith<_$ChatResponseDtoImpl> get copyWith =>
      __$$ChatResponseDtoImplCopyWithImpl<_$ChatResponseDtoImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$ChatResponseDtoImplToJson(
      this,
    );
  }
}

abstract class _ChatResponseDto implements ChatResponseDto {
  const factory _ChatResponseDto(
          {final String? sessionId,
          final String? response,
          final String? status,
          final bool book,
          @JsonKey(name: 'book_specialty') final String? bookSpecialty,
          @JsonKey(name: 'response_text') final String? responseText}) =
      _$ChatResponseDtoImpl;

  factory _ChatResponseDto.fromJson(Map<String, dynamic> json) =
      _$ChatResponseDtoImpl.fromJson;

  @override
  String? get sessionId;
  @override
  String? get response;
  @override
  String? get status;
  @override
  bool get book;
  @override
  @JsonKey(name: 'book_specialty')
  String? get bookSpecialty;
  @override
  @JsonKey(name: 'response_text')
  String? get responseText;

  /// Create a copy of ChatResponseDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$ChatResponseDtoImplCopyWith<_$ChatResponseDtoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
