import 'package:freezed_annotation/freezed_annotation.dart';

part 'medication_dto.freezed.dart';
part 'medication_dto.g.dart';

@freezed
class MedicationDto with _$MedicationDto {
  const factory MedicationDto({
    String? id,
    String? name,
    String? dosage,
    String? frequency,
    @JsonKey(name: 'schedule_times') List<String>? scheduleTimes,
    @JsonKey(name: 'stock_doses') int? stockDoses,
    @JsonKey(name: 'total_doses') int? totalDoses,
    @JsonKey(name: 'is_taken') bool? isTaken,
    @JsonKey(name: 'last_taken_at') String? lastTakenAt,
    // Postgres returns DECIMAL as a string (no global pg type parser), so parse
    // defensively from string|num. Unit price per medication, used for orders.
    @JsonKey(name: 'price', fromJson: _priceFromJson) double? price,
  }) = _MedicationDto;

  factory MedicationDto.fromJson(Map<String, dynamic> json) =>
      _$MedicationDtoFromJson(json);
}

double? _priceFromJson(Object? v) =>
    v == null ? null : double.tryParse(v.toString());
