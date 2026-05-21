import 'package:freezed_annotation/freezed_annotation.dart';

part 'report_dto.freezed.dart';
part 'report_dto.g.dart';

@freezed
class ReportDto with _$ReportDto {
  const factory ReportDto({
    String? id,
    String? title,
    @JsonKey(name: 'doctor_name') String? doctorName,
    @JsonKey(name: 'report_date') String? reportDate,
    String? location,
    String? symptoms,
    String? diagnosis,
    List<dynamic>? medications,
  }) = _ReportDto;

  factory ReportDto.fromJson(Map<String, dynamic> json) =>
      _$ReportDtoFromJson(json);
}
