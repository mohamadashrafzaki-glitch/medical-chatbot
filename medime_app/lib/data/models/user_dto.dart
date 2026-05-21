// User-domain DTOs — plain Dart, no code generation required.

class UserDto {
  final String? id;
  final String? firstName;
  final String? lastName;
  final String? email;
  final String? role;
  final List<String> roles;
  final bool isEmailVerified;
  final String? phone;
  final String? dateOfBirth;
  final String? gender;
  final String? profilePicture;

  const UserDto({
    this.id,
    this.firstName,
    this.lastName,
    this.email,
    this.role,
    this.roles = const [],
    this.isEmailVerified = false,
    this.phone,
    this.dateOfBirth,
    this.gender,
    this.profilePicture,
  });

  factory UserDto.fromJson(Map<String, dynamic> json) => UserDto(
        id: json['id']?.toString(),
        firstName: (json['firstName'] ?? json['first_name']) as String?,
        lastName: (json['lastName'] ?? json['last_name']) as String?,
        email: json['email'] as String?,
        role: json['role'] as String?,
        roles: json['roles'] is List
            ? List<String>.from(json['roles'] as List)
            : (json['role'] != null ? [json['role'] as String] : const []),
        isEmailVerified: json['is_email_verified'] == true || json['isEmailVerified'] == true,
        phone: json['phone'] as String?,
        dateOfBirth: (json['dateOfBirth'] ?? json['date_of_birth']) as String?,
        gender: json['gender'] as String?,
        profilePicture: (json['profilePicture'] ?? json['profile_picture']) as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'firstName': firstName,
        'first_name': firstName,
        'lastName': lastName,
        'last_name': lastName,
        'email': email,
        'role': role,
        'roles': roles,
        'is_email_verified': isEmailVerified,
        'isEmailVerified': isEmailVerified,
        'phone': phone,
        'dateOfBirth': dateOfBirth,
        'date_of_birth': dateOfBirth,
        'gender': gender,
        'profilePicture': profilePicture,
        'profile_picture': profilePicture,
      };
}
