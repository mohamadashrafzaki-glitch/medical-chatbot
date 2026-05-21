import 'package:freezed_annotation/freezed_annotation.dart';

part 'notification_dto.freezed.dart';
part 'notification_dto.g.dart';

@freezed
class NotificationDto with _$NotificationDto {
  const factory NotificationDto({
    String? id,
    String? title,
    String? message,
    @JsonKey(name: 'is_read') bool? isRead,
    String? type,
    @JsonKey(name: 'bg_class') String? bgClass,
    @JsonKey(name: 'color_class') String? colorClass,
    @JsonKey(name: 'icon_name') String? iconName,
  }) = _NotificationDto;

  factory NotificationDto.fromJson(Map<String, dynamic> json) =>
      _$NotificationDtoFromJson(json);
}
