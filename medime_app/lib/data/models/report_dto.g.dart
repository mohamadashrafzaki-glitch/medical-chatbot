// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'report_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$ReportDtoImpl _$$ReportDtoImplFromJson(Map<String, dynamic> json) =>
    _$ReportDtoImpl(
      id: json['id'] as String?,
      title: json['title'] as String?,
      doctorName: json['doctor_name'] as String?,
      reportDate: json['report_date'] as String?,
      location: json['location'] as String?,
      symptoms: json['symptoms'] as String?,
      diagnosis: json['diagnosis'] as String?,
      medications: json['medications'] as List<dynamic>?,
    );

Map<String, dynamic> _$$ReportDtoImplToJson(_$ReportDtoImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'doctor_name': instance.doctorName,
      'report_date': instance.reportDate,
      'location': instance.location,
      'symptoms': instance.symptoms,
      'diagnosis': instance.diagnosis,
      'medications': instance.medications,
    };
