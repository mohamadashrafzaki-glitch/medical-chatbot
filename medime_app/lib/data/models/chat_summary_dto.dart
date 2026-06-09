import 'package:freezed_annotation/freezed_annotation.dart';

part 'chat_summary_dto.freezed.dart';
part 'chat_summary_dto.g.dart';

@freezed
class ChatSummaryDto with _$ChatSummaryDto {
  const factory ChatSummaryDto({
    String? id,
    String? title,
    String? symptoms,
    String? recommendations,
    @JsonKey(name: 'alert_message') String? alertMessage,
    @JsonKey(name: 'generated_at') String? generatedAt,
  }) = _ChatSummaryDto;

  factory ChatSummaryDto.fromJson(Map<String, dynamic> json) =>
      _$ChatSummaryDtoFromJson(json);
}
