// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'schedule_item_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$ScheduleItemDtoImpl _$$ScheduleItemDtoImplFromJson(
        Map<String, dynamic> json) =>
    _$ScheduleItemDtoImpl(
      id: json['id'] as String?,
      isAppointmentOnly: json['is_appointment_only'] as bool?,
      isCompleted: json['is_completed'] as bool?,
      colorClass: json['color_class'] as String?,
      itemType: json['item_type'] as String?,
      title: json['title'] as String?,
      itemTime: json['item_time'] as String?,
      detail: json['detail'] as String?,
      status: json['status'] as String?,
    );

Map<String, dynamic> _$$ScheduleItemDtoImplToJson(
        _$ScheduleItemDtoImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'is_appointment_only': instance.isAppointmentOnly,
      'is_completed': instance.isCompleted,
      'color_class': instance.colorClass,
      'item_type': instance.itemType,
      'title': instance.title,
      'item_time': instance.itemTime,
      'detail': instance.detail,
      'status': instance.status,
    };
