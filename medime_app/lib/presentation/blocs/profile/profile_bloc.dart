import '../../../core/utils/error_parser.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/models/user_profile_dto.dart';

// ── Events ────────────────────────────────────────────────────────────────────
abstract class ProfileEvent {}

class LoadProfile extends ProfileEvent {}

class UpdateProfile extends ProfileEvent {
  final Map<String, dynamic> data;
  UpdateProfile(this.data);
}

class ChangePassword extends ProfileEvent {
  final String current;
  final String newPw;
  ChangePassword(this.current, this.newPw);
}

class RequestEmailChange extends ProfileEvent {
  final String newEmail;
  RequestEmailChange(this.newEmail);
}

class VerifyEmailChange extends ProfileEvent {
  final String code;
  VerifyEmailChange(this.code);
}

// ── States ────────────────────────────────────────────────────────────────────
abstract class ProfileState {}

class ProfileInitial extends ProfileState {}

class ProfileLoading extends ProfileState {}

class ProfileLoaded extends ProfileState {
  final UserProfileDto profile;
  ProfileLoaded(this.profile);
}

class ProfileUpdating extends ProfileState {
  final UserProfileDto profile;
  ProfileUpdating(this.profile);
}

class ProfileUpdated extends ProfileState {
  final UserProfileDto profile;
  ProfileUpdated(this.profile);
}

class ProfileError extends ProfileState {
  final String message;
  ProfileError(this.message);
}

class PasswordChanged extends ProfileState {}

class EmailChangePending extends ProfileState {}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final UserRepository _userRepo;

  ProfileBloc(this._userRepo) : super(ProfileInitial()) {
    on<LoadProfile>(_onLoad);
    on<UpdateProfile>(_onUpdate);
    on<ChangePassword>(_onChangePassword);
    on<RequestEmailChange>(_onRequestEmailChange);
    on<VerifyEmailChange>(_onVerifyEmailChange);
  }

  Future<void> _onLoad(LoadProfile event, Emitter<ProfileState> emit) async {
    emit(ProfileLoading());
    try {
      final profile = await _userRepo.getProfile();
      emit(ProfileLoaded(profile));
    } catch (e) {
      emit(ProfileError(parseApiError(e)));
    }
  }

  Future<void> _onUpdate(UpdateProfile event, Emitter<ProfileState> emit) async {
    final current = state is ProfileLoaded ? (state as ProfileLoaded).profile : null;
    if (current != null) emit(ProfileUpdating(current));
    try {
      await _userRepo.updateProfile(event.data);
      final profile = await _userRepo.getProfile();
      emit(ProfileUpdated(profile));
    } catch (e) {
      emit(ProfileError(parseApiError(e)));
    }
  }

  Future<void> _onChangePassword(ChangePassword event, Emitter<ProfileState> emit) async {
    if (state is ProfileLoaded) {
      emit(ProfileUpdating((state as ProfileLoaded).profile));
    }
    try {
      await _userRepo.changePassword(event.current, event.newPw);
      if (state is ProfileUpdating) {
        emit(ProfileUpdated((state as ProfileUpdating).profile));
      } else {
        emit(PasswordChanged());
      }
    } catch (e) {
      emit(ProfileError(parseApiError(e)));
    }
  }

  Future<void> _onRequestEmailChange(RequestEmailChange event, Emitter<ProfileState> emit) async {
    try {
      await _userRepo.requestEmailChange(event.newEmail);
      emit(EmailChangePending());
    } catch (e) {
      emit(ProfileError(parseApiError(e)));
    }
  }

  Future<void> _onVerifyEmailChange(VerifyEmailChange event, Emitter<ProfileState> emit) async {
    try {
      await _userRepo.verifyEmailChange(event.code);
      add(LoadProfile());
    } catch (e) {
      emit(ProfileError(parseApiError(e)));
    }
  }
}
