// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'medication_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$MedicationDtoImpl _$$MedicationDtoImplFromJson(Map<String, dynamic> json) =>
    _$MedicationDtoImpl(
      id: json['id'] as String?,
      name: json['name'] as String?,
      dosage: json['dosage'] as String?,
      frequency: json['frequency'] as String?,
      scheduleTimes: (json['schedule_times'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      stockDoses: (json['stock_doses'] as num?)?.toInt(),
      totalDoses: (json['total_doses'] as num?)?.toInt(),
      isTaken: json['is_taken'] as bool?,
      lastTakenAt: json['last_taken_at'] as String?,
      price: _priceFromJson(json['price']),
    );

Map<String, dynamic> _$$MedicationDtoImplToJson(_$MedicationDtoImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'dosage': instance.dosage,
      'frequency': instance.frequency,
      'schedule_times': instance.scheduleTimes,
      'stock_doses': instance.stockDoses,
      'total_doses': instance.totalDoses,
      'is_taken': instance.isTaken,
      'last_taken_at': instance.lastTakenAt,
      'price': instance.price,
    };
