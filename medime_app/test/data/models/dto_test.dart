import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/data/models/appointment_dto.dart';
import 'package:medime_app/data/models/insurance_dto.dart';
import 'package:medime_app/data/models/doctor_availability_dto.dart';
import 'package:medime_app/data/models/chat_session_dto.dart';
import 'package:medime_app/data/models/medication_dto.dart';

void main() {
  group('AppointmentDto', () {
    test('fromJson parses snake_case fields', () {
      final dto = AppointmentDto.fromJson({
        'id': '1',
        'doctor_first': 'Adam',
        'doctor_last': 'Smith',
        'specialization': 'Cardiology',
        'appointment_date': '2026-06-10',
        'start_time': '09:00',
        'end_time': '09:30',
        'status': 'confirmed',
        'appointment_type': 'Consultation',
        'consultation_fee': 150,
      });
      expect(dto.id, '1');
      expect(dto.doctorFirst, 'Adam');
      expect(dto.doctorLast, 'Smith');
      expect(dto.specialization, 'Cardiology');
      expect(dto.appointmentDate, '2026-06-10');
      expect(dto.startTime, '09:00');
      expect(dto.endTime, '09:30');
      expect(dto.status, 'confirmed');
      expect(dto.appointmentType, 'Consultation');
      expect(dto.consultationFee, 150);
    });

    test('fromJson accepts camelCase fields', () {
      final dto = AppointmentDto.fromJson({
        'doctorFirst': 'Sarah',
        'doctorLast': 'Jones',
        'appointmentDate': '2026-07-01',
        'startTime': '10:00',
        'status': 'pending',
      });
      expect(dto.doctorFirst, 'Sarah');
      expect(dto.doctorLast, 'Jones');
      expect(dto.appointmentDate, '2026-07-01');
      expect(dto.startTime, '10:00');
      expect(dto.status, 'pending');
    });

    test('fromJson handles missing fields with nulls', () {
      final dto = AppointmentDto.fromJson({});
      expect(dto.id, isNull);
      expect(dto.doctorFirst, isNull);
      expect(dto.status, isNull);
    });

    test('toJson round-trips correctly', () {
      final original = AppointmentDto.fromJson({
        'id': '42',
        'doctor_first': 'Ali',
        'doctor_last': 'Hassan',
        'status': 'confirmed',
        'appointment_date': '2026-08-15',
        'start_time': '14:00',
      });
      final json = original.toJson();
      expect(json['doctor_first'], 'Ali');
      expect(json['status'], 'confirmed');
    });
  });

  group('InsurancePolicyDto', () {
    test('fromJson parses snake_case fields', () {
      final dto = InsurancePolicyDto.fromJson({
        'id': '10',
        'provider': 'BlueCross',
        'policy_number': 'BC-9988',
        'expiry_date': '2027-12-31',
        'status': 'active',
        'coverage_type': 'comprehensive',
      });
      expect(dto.id, '10');
      expect(dto.provider, 'BlueCross');
      expect(dto.policyNumber, 'BC-9988');
      expect(dto.expiryDate, '2027-12-31');
      expect(dto.status, 'active');
      expect(dto.coverageType, 'comprehensive');
    });

    test('fromJson maps member_id from backend DB response', () {
      final dto = InsurancePolicyDto.fromJson({
        'id': '20',
        'provider': 'Aetna',
        'member_id': 'AE-12345',
        'coverage_percentage': 80.0,
        'is_primary': true,
      });
      expect(dto.id, '20');
      expect(dto.provider, 'Aetna');
      expect(dto.policyNumber, 'AE-12345');
      expect(dto.coveragePercentage, '80.0');
      expect(dto.isPrimary, true);
    });

    test('member_id takes precedence over policy_number', () {
      final dto = InsurancePolicyDto.fromJson({
        'member_id': 'MID-001',
        'policy_number': 'POL-999',
      });
      expect(dto.policyNumber, 'MID-001');
    });

    test('fromJson handles empty map', () {
      final dto = InsurancePolicyDto.fromJson({});
      expect(dto.id, isNull);
      expect(dto.provider, isNull);
      expect(dto.coveragePercentage, isNull);
      expect(dto.isPrimary, isNull);
    });
  });

  group('PaymentMethodDto', () {
    test('fromJson parses all fields', () {
      final dto = PaymentMethodDto.fromJson({
        'id': '5',
        'type': 'card',
        'last4': '4242',
        'brand': 'visa',
        'expiry_month': 12,
        'expiry_year': 2028,
        'is_default': true,
      });
      expect(dto.id, '5');
      expect(dto.type, 'card');
      expect(dto.last4, '4242');
      expect(dto.brand, 'visa');
      expect(dto.expiryMonth, 12);
      expect(dto.expiryYear, 2028);
      expect(dto.isDefault, isTrue);
    });

    test('isDefault defaults to false when absent', () {
      final dto = PaymentMethodDto.fromJson({'id': '1'});
      expect(dto.isDefault, isFalse);
    });
  });

  group('DoctorAvailabilityDto', () {
    test('fromJson parses slots list', () {
      final dto = DoctorAvailabilityDto.fromJson({
        'date': '2026-06-15',
        'slots': ['09:00', '09:30', '10:00'],
      });
      expect(dto.date, '2026-06-15');
      expect(dto.slots, ['09:00', '09:30', '10:00']);
    });

    test('slots defaults to empty list when absent', () {
      final dto = DoctorAvailabilityDto.fromJson({'date': '2026-06-15'});
      expect(dto.slots, isEmpty);
    });
  });

  group('ChatSessionDto', () {
    test('fromJson parses snake_case fields', () {
      final dto = ChatSessionDto.fromJson({
        'id': 'sess-1',
        'created_at': '2026-05-01T10:00:00Z',
        'updated_at': '2026-05-01T10:30:00Z',
        'message_count': 8,
      });
      expect(dto.id, 'sess-1');
      expect(dto.createdAt, '2026-05-01T10:00:00Z');
      expect(dto.updatedAt, '2026-05-01T10:30:00Z');
      expect(dto.messageCount, 8);
    });

    test('fromJson handles empty map', () {
      final dto = ChatSessionDto.fromJson({});
      expect(dto.id, isNull);
      expect(dto.messageCount, isNull);
    });
  });

  group('ChatMessageDto', () {
    test('fromJson parses all fields', () {
      final dto = ChatMessageDto.fromJson({
        'id': 'msg-1',
        'role': 'assistant',
        'content': 'Hello, how can I help?',
        'created_at': '2026-05-01T10:00:00Z',
      });
      expect(dto.id, 'msg-1');
      expect(dto.role, 'assistant');
      expect(dto.content, 'Hello, how can I help?');
      expect(dto.createdAt, '2026-05-01T10:00:00Z');
    });

    test('fromJson accepts camelCase createdAt', () {
      final dto = ChatMessageDto.fromJson({
        'role': 'user',
        'content': 'What are flu symptoms?',
        'createdAt': '2026-05-01T10:01:00Z',
      });
      expect(dto.role, 'user');
      expect(dto.createdAt, '2026-05-01T10:01:00Z');
    });
  });

  group('MedicationDto', () {
    test('fromJson parses fields and stringly-typed DECIMAL price', () {
      // Postgres returns DECIMAL columns as strings (no global type parser),
      // so price arrives as "12.50" and must coerce to a double.
      final dto = MedicationDto.fromJson({
        'id': 'med-1',
        'name': 'Amoxicillin',
        'dosage': '500 mg',
        'stock_doses': 3,
        'price': '12.50',
      });
      expect(dto.id, 'med-1');
      expect(dto.name, 'Amoxicillin');
      expect(dto.dosage, '500 mg');
      expect(dto.stockDoses, 3);
      expect(dto.price, 12.5);
    });

    test('fromJson accepts numeric price', () {
      final dto = MedicationDto.fromJson({'name': 'Ibuprofen', 'price': 5});
      expect(dto.price, 5.0);
    });

    test('fromJson leaves price null when absent', () {
      final dto = MedicationDto.fromJson({'name': 'Paracetamol'});
      expect(dto.price, isNull);
    });
  });
}
