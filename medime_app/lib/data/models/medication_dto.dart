// Medication-domain DTOs — plain Dart, no code generation required.

class MedicationDto {
  final String? id;
  final String? name;
  final String? dosage;
  final String? frequency;
  final bool taken;
  final int stockDoses;
  final int totalDoses;
  final String? startDate;
  final String? endDate;
  final String? notes;

  const MedicationDto({
    this.id,
    this.name,
    this.dosage,
    this.frequency,
    this.taken = false,
    this.stockDoses = 0,
    this.totalDoses = 0,
    this.startDate,
    this.endDate,
    this.notes,
  });

  factory MedicationDto.fromJson(Map<String, dynamic> json) => MedicationDto(
        id: json['id']?.toString(),
        name: json['name'] as String?,
        dosage: json['dosage'] as String?,
        frequency: json['frequency'] as String?,
        taken: json['taken'] == true,
        stockDoses: (json['stockDoses'] ?? json['stock_doses'] ?? 0) as int,
        totalDoses: (json['totalDoses'] ?? json['total_doses'] ?? 0) as int,
        startDate: (json['startDate'] ?? json['start_date']) as String?,
        endDate: (json['endDate'] ?? json['end_date']) as String?,
        notes: json['notes'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'dosage': dosage,
        'frequency': frequency,
        'taken': taken,
        'stockDoses': stockDoses,
        'totalDoses': totalDoses,
        'startDate': startDate,
        'endDate': endDate,
        'notes': notes,
      };
}
