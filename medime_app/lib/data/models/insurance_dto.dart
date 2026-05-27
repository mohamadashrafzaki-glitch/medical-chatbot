// User financial/insurance-domain DTOs — plain Dart, no code generation required.

class InsurancePolicyDto {
  final String? id;
  final String? provider;
  final String? policyNumber;
  final String? coveragePercentage;
  final bool? isPrimary;
  final String? expiryDate;
  final String? status;
  final String? coverageType;

  const InsurancePolicyDto({
    this.id,
    this.provider,
    this.policyNumber,
    this.coveragePercentage,
    this.isPrimary,
    this.expiryDate,
    this.status,
    this.coverageType,
  });

  factory InsurancePolicyDto.fromJson(Map<String, dynamic> json) => InsurancePolicyDto(
        id: json['id']?.toString(),
        provider: json['provider'] as String?,
        // Backend returns member_id; legacy JSON may use policy_number / policyNumber
        policyNumber: (json['member_id'] ?? json['policy_number'] ?? json['policyNumber']) as String?,
        coveragePercentage: (json['coverage_percentage'] ?? json['coveragePercentage'])?.toString(),
        isPrimary: json['is_primary'] as bool?,
        expiryDate: (json['expiry_date'] ?? json['expiryDate']) as String?,
        status: json['status'] as String?,
        coverageType: (json['coverage_type'] ?? json['coverageType']) as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'provider': provider,
        'member_id': policyNumber,
        'coverage_percentage': coveragePercentage,
        'is_primary': isPrimary,
        'expiry_date': expiryDate,
        'status': status,
        'coverage_type': coverageType,
      };
}

class PaymentMethodDto {
  final String? id;
  final String? type;
  final String? last4;
  final String? brand;
  final int? expiryMonth;
  final int? expiryYear;
  final bool isDefault;

  const PaymentMethodDto({
    this.id,
    this.type,
    this.last4,
    this.brand,
    this.expiryMonth,
    this.expiryYear,
    this.isDefault = false,
  });

  factory PaymentMethodDto.fromJson(Map<String, dynamic> json) => PaymentMethodDto(
        id: json['id']?.toString(),
        type: json['type'] as String?,
        last4: json['last4'] as String?,
        brand: json['brand'] as String?,
        expiryMonth: (json['expiry_month'] ?? json['expiryMonth']) as int?,
        expiryYear: (json['expiry_year'] ?? json['expiryYear']) as int?,
        isDefault: (json['is_default'] ?? json['isDefault']) == true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'last4': last4,
        'brand': brand,
        'expiry_month': expiryMonth,
        'expiry_year': expiryYear,
        'is_default': isDefault,
      };
}
