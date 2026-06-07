// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_response_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$ChatResponseDtoImpl _$$ChatResponseDtoImplFromJson(
        Map<String, dynamic> json) =>
    _$ChatResponseDtoImpl(
      sessionId: json['sessionId'] as String?,
      response: json['response'] as String?,
      status: json['status'] as String?,
      book: json['book'] as bool? ?? false,
      bookSpecialty: json['book_specialty'] as String?,
      responseText: json['response_text'] as String?,
    );

Map<String, dynamic> _$$ChatResponseDtoImplToJson(
        _$ChatResponseDtoImpl instance) =>
    <String, dynamic>{
      'sessionId': instance.sessionId,
      'response': instance.response,
      'status': instance.status,
      'book': instance.book,
      'book_specialty': instance.bookSpecialty,
      'response_text': instance.responseText,
    };
