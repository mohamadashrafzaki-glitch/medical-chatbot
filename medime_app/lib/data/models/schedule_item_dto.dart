import 'package:freezed_annotation/freezed_annotation.dart';

part 'schedule_item_dto.freezed.dart';
part 'schedule_item_dto.g.dart';

@freezed
class ScheduleItemDto with _$ScheduleItemDto {
  const factory ScheduleItemDto({
    String? id,
    @JsonKey(name: 'is_appointment_only') bool? isAppointmentOnly,
    @JsonKey(name: 'is_completed') bool? isCompleted,
    @JsonKey(name: 'color_class') String? colorClass,
    @JsonKey(name: 'item_type') String? itemType,
    String? title,
    @JsonKey(name: 'item_time') String? itemTime,
    String? detail,
    String? status,
  }) = _ScheduleItemDto;

  factory ScheduleItemDto.fromJson(Map<String, dynamic> json) =>
      _$ScheduleItemDtoFromJson(json);
}
