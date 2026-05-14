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

// BLoC
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepo;
  final _storage = const FlutterSecureStorage();

  AuthBloc(this._authRepo) : super(AuthInitial()) {
    on<CheckAuthStatus>(_onCheckAuth);
    on<LoginRequested>(_onLogin);
    on<RegisterRequested>(_onRegister);
    on<LogoutRequested>(_onLogout);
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
        if (normalized['role'] != 'patient') {
          await _storage.deleteAll();
          emit(Unauthenticated());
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
          // Network/server error — keep user signed in with cached name
          emit(Authenticated({'firstName': 'User', 'role': 'patient'}));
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
      final user = result['user'] as Map<String, dynamic>;
      if (user['role'] != 'patient') {
        emit(AuthError('This app is for patients only. Healthcare providers should use the MediMe provider portal at medime.dev.'));
        return;
      }
      await _storage.write(key: 'access_token', value: result['accessToken']);
      await _storage.write(key: 'refresh_token', value: result['refreshToken']);
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(friendlyError(e, fallback: 'Login failed. Please check your email and password.')));
    }
  }

  Future<void> _onRegister(RegisterRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final result = await _authRepo.register(event.data);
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
}
