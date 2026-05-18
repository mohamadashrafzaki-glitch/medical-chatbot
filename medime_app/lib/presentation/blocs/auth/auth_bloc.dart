import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../core/utils/error_handler.dart';
import '../../../data/repositories/auth_repository.dart';

// Events
abstract class AuthEvent extends Equatable {
  @override
  List<Object?> get props => [];
}
class CheckAuthStatus extends AuthEvent {}
class LoginRequested extends AuthEvent {
  final String email, password;
  LoginRequested(this.email, this.password);
  @override List<Object?> get props => [email, password];
}
class RegisterRequested extends AuthEvent {
  final Map<String, dynamic> data;
  RegisterRequested(this.data);
  @override List<Object?> get props => [data];
}
class LogoutRequested extends AuthEvent {}
class VerifyEmailRequested extends AuthEvent {
  final String email, code;
  VerifyEmailRequested(this.email, this.code);
  @override List<Object?> get props => [email, code];
}
class ResendVerificationRequested extends AuthEvent {
  final String email;
  ResendVerificationRequested(this.email);
  @override List<Object?> get props => [email];
}
class MfaVerifyRequested extends AuthEvent {
  final String mfaToken, totpCode;
  MfaVerifyRequested(this.mfaToken, this.totpCode);
  @override List<Object?> get props => [mfaToken, totpCode];
}
class SetupMfaRequested extends AuthEvent {}
class EnableMfaRequested extends AuthEvent {
  final String totpCode;
  EnableMfaRequested(this.totpCode);
  @override List<Object?> get props => [totpCode];
}
class DisableMfaRequested extends AuthEvent {}

// States
abstract class AuthState extends Equatable {
  @override List<Object?> get props => [];
}
class AuthInitial extends AuthState {}
class AuthLoading extends AuthState {}
class Authenticated extends AuthState {
  final Map<String, dynamic> user;
  Authenticated(this.user);
  @override List<Object?> get props => [user];
}
class Unauthenticated extends AuthState {}
class AuthError extends AuthState {
  final String message;
  AuthError(this.message);
  @override List<Object?> get props => [message];
}
class EmailVerificationRequired extends AuthState {
  final String email;
  EmailVerificationRequired(this.email);
  @override List<Object?> get props => [email];
}
class MfaRequired extends AuthState {
  final String mfaToken, mfaPreference;
  MfaRequired(this.mfaToken, this.mfaPreference);
  @override List<Object?> get props => [mfaToken, mfaPreference];
}
class MfaSetupReady extends AuthState {
  final String qrCodeDataUrl, manualEntryKey;
  MfaSetupReady(this.qrCodeDataUrl, this.manualEntryKey);
  @override List<Object?> get props => [qrCodeDataUrl, manualEntryKey];
}
class MfaEnabled extends AuthState {}
class MfaDisabled extends AuthState {}

// BLoC
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepo;
  final _storage = const FlutterSecureStorage();

  AuthBloc(this._authRepo) : super(AuthInitial()) {
    on<CheckAuthStatus>(_onCheckAuth);
    on<LoginRequested>(_onLogin);
    on<RegisterRequested>(_onRegister);
    on<LogoutRequested>(_onLogout);
    on<VerifyEmailRequested>(_onVerifyEmail);
    on<ResendVerificationRequested>(_onResendVerification);
    on<MfaVerifyRequested>(_onMfaVerify);
    on<SetupMfaRequested>(_onSetupMfa);
    on<EnableMfaRequested>(_onEnableMfa);
    on<DisableMfaRequested>(_onDisableMfa);
  }

  Future<void> _onCheckAuth(CheckAuthStatus event, Emitter<AuthState> emit) async {
    final token = await _storage.read(key: 'access_token');
    if (token != null) {
      try {
        final user = await _authRepo.getProfile();
        final normalized = {
          ...user,
          'firstName': user['first_name'] ?? user['firstName'],
          'lastName': user['last_name'] ?? user['lastName'],
        };
        final roles = List<String>.from(normalized['roles'] as List? ?? [normalized['role']]);
        if (!roles.contains('patient')) {
          await _storage.deleteAll();
          emit(Unauthenticated());
        } else if (normalized['is_email_verified'] == false) {
          await _storage.deleteAll();
          emit(EmailVerificationRequired(normalized['email'] as String? ?? ''));
        } else {
          emit(Authenticated(normalized));
        }
      } catch (e) {
        final msg = friendlyError(e);
        // 401/403 → session expired, clear and go to login
        if (msg.contains('session') || msg.contains('Incorrect email') ||
            msg.contains('permission')) {
          await _storage.deleteAll();
          emit(Unauthenticated());
        } else {
          // Network/server error — stay signed in only if tokens still present.
          // If the Dio interceptor cleared storage (refresh failed), redirect to login.
          final stillHasToken = await _storage.read(key: 'access_token') != null;
          if (stillHasToken) {
            emit(Authenticated({'firstName': 'User', 'role': 'patient'}));
          } else {
            emit(Unauthenticated());
          }
        }
      }
    } else {
      emit(Unauthenticated());
    }
  }

  Future<void> _onLogin(LoginRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final result = await _authRepo.login(event.email, event.password);
      if (result['requiresEmailVerification'] == true) {
        emit(EmailVerificationRequired(result['email'] as String));
        return;
      }
      if (result['requiresMfa'] == true) {
        emit(MfaRequired(result['mfaToken'] as String, result['mfaPreference'] as String? ?? 'totp'));
        return;
      }
      final user = result['user'] as Map<String, dynamic>;
      final roles = List<String>.from(user['roles'] as List? ?? [user['role']]);
      if (!roles.contains('patient')) {
        emit(AuthError('This app is for patients only. Healthcare providers should use the MediMe provider portal at medime.dev.'));
        return;
      }
      await _storage.write(key: 'access_token', value: result['accessToken']);
      await _storage.write(key: 'refresh_token', value: result['refreshToken']);
      emit(Authenticated(user));
    } catch (e) {
      final msg = friendlyError(e, fallback: 'Login failed. Please check your email and password.');
      if (msg.contains('email_not_verified') || msg.contains('not verified')) {
        emit(EmailVerificationRequired(event.email));
      } else {
        emit(AuthError(msg));
      }
    }
  }

  Future<void> _onRegister(RegisterRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final result = await _authRepo.register(event.data);
      if (result['requiresEmailVerification'] == true) {
        emit(EmailVerificationRequired(result['email'] as String));
        return;
      }
      await _storage.write(key: 'access_token', value: result['accessToken']);
      await _storage.write(key: 'refresh_token', value: result['refreshToken']);
      emit(Authenticated(result['user']));
    } catch (e) {
      emit(AuthError(friendlyError(e, fallback: 'Registration failed. Please check your details and try again.')));
    }
  }

  Future<void> _onLogout(LogoutRequested event, Emitter<AuthState> emit) async {
    await _authRepo.logout();
    await _storage.deleteAll();
    emit(Unauthenticated());
  }

  Future<void> _onVerifyEmail(VerifyEmailRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final result = await _authRepo.verifyEmail(event.email, event.code);
      final user = result['user'] as Map<String, dynamic>;
      await _storage.write(key: 'access_token', value: result['accessToken']);
      await _storage.write(key: 'refresh_token', value: result['refreshToken']);
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(friendlyError(e, fallback: 'Invalid or expired verification code.')));
    }
  }

  Future<void> _onResendVerification(ResendVerificationRequested event, Emitter<AuthState> emit) async {
    try {
      await _authRepo.sendVerification(event.email);
    } catch (_) {}
  }

  Future<void> _onMfaVerify(MfaVerifyRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final result = await _authRepo.verifyMfa(event.mfaToken, event.totpCode);
      final user = result['user'] as Map<String, dynamic>;
      await _storage.write(key: 'access_token', value: result['accessToken']);
      await _storage.write(key: 'refresh_token', value: result['refreshToken']);
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(friendlyError(e, fallback: 'Invalid authentication code.')));
    }
  }

  Future<void> _onSetupMfa(SetupMfaRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final result = await _authRepo.setupMfa();
      emit(MfaSetupReady(result['qrCodeDataUrl'] as String, result['manualEntryKey'] as String));
    } catch (e) {
      emit(AuthError(friendlyError(e, fallback: 'Failed to set up MFA.')));
    }
  }

  Future<void> _onEnableMfa(EnableMfaRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await _authRepo.enableMfa(event.totpCode);
      emit(MfaEnabled());
    } catch (e) {
      emit(AuthError(friendlyError(e, fallback: 'Invalid code. MFA not enabled.')));
    }
  }

  Future<void> _onDisableMfa(DisableMfaRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await _authRepo.disableMfa();
      emit(MfaDisabled());
    } catch (e) {
      emit(AuthError(friendlyError(e, fallback: 'Failed to disable MFA.')));
    }
  }
}
