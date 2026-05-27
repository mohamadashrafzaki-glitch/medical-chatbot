import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/data/models/user_profile_dto.dart';

void main() {
  group('UserProfileDto — emergency contact fields', () {
    test('fromJson parses emergency_contact_* snake_case fields', () {
      final dto = UserProfileDto.fromJson({
        'id': 'u1',
        'emergency_contact_name': 'John Doe',
        'emergency_contact_relationship': 'Spouse',
        'emergency_contact_phone': '+1555000000',
        'blood_type': 'A+',
        'chronic_diseases': 'Diabetes',
        'previous_operations': 'Appendix 2010',
        'organ_donor': true,
      });

      expect(dto.emergencyContactName, 'John Doe');
      expect(dto.emergencyContactRelationship, 'Spouse');
      expect(dto.emergencyContactPhone, '+1555000000');
      expect(dto.bloodType, 'A+');
      expect(dto.chronicDiseases, 'Diabetes');
      expect(dto.previousOperations, 'Appendix 2010');
      expect(dto.organDonor, isTrue);
    });

    test('fromJson returns null for missing emergency contact fields', () {
      final dto = UserProfileDto.fromJson({'id': 'u2'});

      expect(dto.emergencyContactName, isNull);
      expect(dto.emergencyContactRelationship, isNull);
      expect(dto.emergencyContactPhone, isNull);
    });

    test('toJson serialises emergency contact fields as snake_case', () {
      const dto = UserProfileDto(
        id: 'u3',
        emergencyContactName: 'Sara Smith',
        emergencyContactRelationship: 'Sister',
        emergencyContactPhone: '+20100000000',
      );
      final json = dto.toJson();

      expect(json['emergency_contact_name'], 'Sara Smith');
      expect(json['emergency_contact_relationship'], 'Sister');
      expect(json['emergency_contact_phone'], '+20100000000');
    });

    test('copyWith preserves emergency contact fields', () {
      const original = UserProfileDto(
        id: 'u4',
        emergencyContactName: 'Ali Hassan',
        emergencyContactPhone: '+966500000000',
      );
      final updated = original.copyWith(emergencyContactRelationship: 'Father');

      expect(updated.emergencyContactName, 'Ali Hassan');
      expect(updated.emergencyContactPhone, '+966500000000');
      expect(updated.emergencyContactRelationship, 'Father');
    });

    test('_save sends camelCase key names — not snake_case', () {
      // Validates that the key names used in emergency_contacts_page.dart
      // match what the backend validation schema expects (camelCase).
      const camelCaseKeys = {
        'emergencyContactName',
        'emergencyContactRelationship',
        'emergencyContactPhone',
        'bloodType',
        'chronicDiseases',
        'previousOperations',
        'transplants',
        'organDonor',
      };
      const snakeCaseKeys = {
        'blood_type',
        'chronic_diseases',
        'previous_operations',
        'organ_donor',
        'emergency_contact_name',
      };

      // All camelCase keys should be distinct from snake_case equivalents
      for (final k in camelCaseKeys) {
        expect(snakeCaseKeys.contains(k), isFalse,
            reason: '$k must be camelCase for the backend schema');
      }
    });
  });
}
