import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/data/models/user_profile_dto.dart';
import 'package:medime_app/data/repositories/auth_repository.dart';
import 'package:medime_app/presentation/blocs/profile/profile_bloc.dart';

// ---------------------------------------------------------------------------
// Fake UserRepository
// ---------------------------------------------------------------------------
class _FakeUserRepository implements UserRepository {
  UserProfileDto? profileToReturn;
  Exception? errorToThrow;

  // Track the last payload sent to updateProfile
  Map<String, dynamic>? lastUpdatePayload;

  @override
  Future<UserProfileDto> getProfile() async {
    if (errorToThrow != null) throw errorToThrow!;
    return profileToReturn!;
  }

  @override
  Future<void> updateProfile(Map<String, dynamic> data) async {
    if (errorToThrow != null) throw errorToThrow!;
    lastUpdatePayload = Map.unmodifiable(data);
  }

  // Unused stubs
  @override
  Future<void> changePassword(String current, String newPw) async {}
  @override
  Future<void> requestEmailChange(String newEmail, {String? targetUserId}) async {}
  @override
  Future<String> verifyEmailChange(String code, {String? targetUserId}) async => '';
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------
UserProfileDto _profile({
  String id = 'uid-1',
  String firstName = 'Jane',
  String lastName = 'Doe',
  String email = 'jane@example.com',
  String? maritalStatus,
}) =>
    UserProfileDto(
      id: id,
      firstName: firstName,
      lastName: lastName,
      email: email,
      maritalStatus: maritalStatus,
    );

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------
void main() {
  group('ProfileBloc', () {
    late _FakeUserRepository repo;
    late ProfileBloc bloc;

    setUp(() {
      repo = _FakeUserRepository();
      bloc = ProfileBloc(repo);
    });

    tearDown(() => bloc.close());

    // ── LoadProfile ──────────────────────────────────────────────────────────

    test('emits ProfileLoaded on success', () async {
      repo.profileToReturn = _profile();

      bloc.add(LoadProfile());

      await expectLater(
        bloc.stream,
        emitsInOrder([
          isA<ProfileLoading>(),
          isA<ProfileLoaded>(),
        ]),
      );
    });

    test('emits ProfileError when repository throws', () async {
      repo.errorToThrow = Exception('Network error');

      bloc.add(LoadProfile());

      await expectLater(
        bloc.stream,
        emitsInOrder([
          isA<ProfileLoading>(),
          isA<ProfileError>(),
        ]),
      );

      final state = bloc.state as ProfileError;
      expect(state.message, contains('Network error'));
    });

    // ── UpdateProfile — key casing (regression for BUG-APP-002) ─────────────

    test('UpdateProfile sends camelCase keys to repository', () async {
      repo.profileToReturn = _profile();
      bloc.add(LoadProfile());
      await expectLater(bloc.stream, emitsInOrder([isA<ProfileLoading>(), isA<ProfileLoaded>()]));

      bloc.add(UpdateProfile({
        'firstName': 'John',
        'lastName': 'Smith',
        'phone': '0501234567',
        'dateOfBirth': '1990-01-01',
        'gender': 'male',
        'bloodType': 'O+',
        'city': 'Cairo',
        'country': 'Egypt',
        'maritalStatus': 'married',
      }));

      await expectLater(
        bloc.stream,
        emitsInOrder([
          isA<ProfileUpdating>(),
          isA<ProfileUpdated>(),
        ]),
      );

      final payload = repo.lastUpdatePayload!;

      // Assert camelCase keys are present
      expect(payload.containsKey('firstName'), isTrue);
      expect(payload.containsKey('lastName'), isTrue);
      expect(payload.containsKey('dateOfBirth'), isTrue);
      expect(payload.containsKey('bloodType'), isTrue);
      expect(payload.containsKey('maritalStatus'), isTrue);

      // Assert snake_case keys are NOT present (the old bug)
      expect(payload.containsKey('first_name'), isFalse);
      expect(payload.containsKey('last_name'), isFalse);
      expect(payload.containsKey('date_of_birth'), isFalse);
      expect(payload.containsKey('blood_type'), isFalse);
      expect(payload.containsKey('marital_status'), isFalse);
    });

    test('UpdateProfile emits ProfileError when save fails', () async {
      repo.profileToReturn = _profile();
      bloc.add(LoadProfile());
      await expectLater(bloc.stream, emitsInOrder([isA<ProfileLoading>(), isA<ProfileLoaded>()]));

      repo.errorToThrow = Exception('Save failed');
      bloc.add(UpdateProfile({'firstName': 'John'}));

      await expectLater(
        bloc.stream,
        emitsInOrder([
          isA<ProfileUpdating>(),
          isA<ProfileError>(),
        ]),
      );
    });

    // ── ProfileLoaded state carries profile data ─────────────────────────────

    test('ProfileLoaded state exposes loaded profile', () async {
      final expected = _profile(firstName: 'Alice', maritalStatus: 'single');
      repo.profileToReturn = expected;

      bloc.add(LoadProfile());

      await expectLater(
        bloc.stream,
        emitsInOrder([isA<ProfileLoading>(), isA<ProfileLoaded>()]),
      );

      final loaded = bloc.state as ProfileLoaded;
      expect(loaded.profile.firstName, 'Alice');
      expect(loaded.profile.maritalStatus, 'single');
    });
  });
}
