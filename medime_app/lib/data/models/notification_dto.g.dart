// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$NotificationDtoImpl _$$NotificationDtoImplFromJson(
        Map<String, dynamic> json) =>
    _$NotificationDtoImpl(
      id: json['id'] as String?,
      title: json['title'] as String?,
      message: json['message'] as String?,
      isRead: json['is_read'] as bool?,
      type: json['type'] as String?,
      bgClass: json['bg_class'] as String?,
      colorClass: json['color_class'] as String?,
      iconName: json['icon_name'] as String?,
    );

Map<String, dynamic> _$$NotificationDtoImplToJson(
        _$NotificationDtoImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'message': instance.message,
      'is_read': instance.isRead,
      'type': instance.type,
      'bg_class': instance.bgClass,
      'color_class': instance.colorClass,
      'icon_name': instance.iconName,
    };
