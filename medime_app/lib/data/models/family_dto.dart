// Family-domain DTOs — plain Dart, no code generation required.

class FamilyMemberDto {
  final String? id;
  final String? firstName;
  final String? lastName;
  final String? relationship;
  final String? email;
  final String? phone;
  final String? dateOfBirth;

  const FamilyMemberDto({
    this.id,
    this.firstName,
    this.lastName,
    this.relationship,
    this.email,
    this.phone,
    this.dateOfBirth,
  });

  factory FamilyMemberDto.fromJson(Map<String, dynamic> json) => FamilyMemberDto(
        id: json['id']?.toString(),
        firstName: (json['firstName'] ?? json['first_name']) as String?,
        lastName: (json['lastName'] ?? json['last_name']) as String?,
        relationship: json['relationship'] as String?,
        email: json['email'] as String?,
        phone: json['phone'] as String?,
        dateOfBirth: (json['dateOfBirth'] ?? json['date_of_birth']) as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'first_name': firstName,
        'last_name': lastName,
        'relationship': relationship,
        'email': email,
        'phone': phone,
        'date_of_birth': dateOfBirth,
      };
}

class FamilyInvitationDto {
  final String? id;
  final String? token;
  final String? contact;
  final String? relationship;
  final String? status;
  final String? createdAt;

  const FamilyInvitationDto({
    this.id,
    this.token,
    this.contact,
    this.relationship,
    this.status,
    this.createdAt,
  });

  factory FamilyInvitationDto.fromJson(Map<String, dynamic> json) => FamilyInvitationDto(
        id: json['id']?.toString(),
        token: json['token'] as String?,
        contact: json['contact'] as String?,
        relationship: json['relationship'] as String?,
        status: json['status'] as String?,
        createdAt: (json['createdAt'] ?? json['created_at']) as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'token': token,
        'contact': contact,
        'relationship': relationship,
        'status': status,
        'createdAt': createdAt,
      };
}
