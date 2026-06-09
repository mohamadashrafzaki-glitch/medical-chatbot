// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_summary_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$ChatSummaryDtoImpl _$$ChatSummaryDtoImplFromJson(Map<String, dynamic> json) =>
    _$ChatSummaryDtoImpl(
      id: json['id'] as String?,
      title: json['title'] as String?,
      symptoms: json['symptoms'] as String?,
      recommendations: json['recommendations'] as String?,
      alertMessage: json['alert_message'] as String?,
      generatedAt: json['generated_at'] as String?,
    );

Map<String, dynamic> _$$ChatSummaryDtoImplToJson(
        _$ChatSummaryDtoImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'symptoms': instance.symptoms,
      'recommendations': instance.recommendations,
      'alert_message': instance.alertMessage,
      'generated_at': instance.generatedAt,
    };
