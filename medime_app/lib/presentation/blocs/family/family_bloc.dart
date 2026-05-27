import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/models/family_member_dto.dart';
import '../../../data/models/family_invitation_dto.dart';

// ── Events ────────────────────────────────────────────────────────────────────
abstract class FamilyEvent {}

class LoadFamily extends FamilyEvent {}

class InviteMember extends FamilyEvent {
  final String contact;
  final String relationship;
  InviteMember(this.contact, this.relationship);
}

class AcceptInvitation extends FamilyEvent {
  final String token;
  AcceptInvitation(this.token);
}

class DeclineInvitation extends FamilyEvent {
  final String token;
  DeclineInvitation(this.token);
}

// ── States ────────────────────────────────────────────────────────────────────
abstract class FamilyState {}

class FamilyInitial extends FamilyState {}

class FamilyLoading extends FamilyState {}

class FamilyLoaded extends FamilyState {
  final List<FamilyMemberDto> members;
  final List<FamilyInvitationDto> pendingInvitations;
  FamilyLoaded({required this.members, required this.pendingInvitations});
}

class FamilyError extends FamilyState {
  final String message;
  FamilyError(this.message);
}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class FamilyBloc extends Bloc<FamilyEvent, FamilyState> {
  final FamilyRepository _repo;

  FamilyBloc(this._repo) : super(FamilyInitial()) {
    on<LoadFamily>(_onLoad);
    on<InviteMember>(_onInvite);
    on<AcceptInvitation>(_onAccept);
    on<DeclineInvitation>(_onDecline);
  }

  Future<void> _onLoad(LoadFamily event, Emitter<FamilyState> emit) async {
    emit(FamilyLoading());
    try {
      final results = await Future.wait([
        _repo.getMembers(),
        _repo.getReceivedInvitations(),
      ]);
      emit(FamilyLoaded(
        members: results[0] as List<FamilyMemberDto>,
        pendingInvitations: (results[1] as List<FamilyInvitationDto>)
            .where((i) => i.status == 'pending')
            .toList(),
      ));
    } catch (e) {
      emit(FamilyError(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  Future<void> _onInvite(InviteMember event, Emitter<FamilyState> emit) async {
    try {
      await _repo.sendInvitation(event.contact, event.relationship);
      add(LoadFamily());
    } catch (e) {
      emit(FamilyError(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  Future<void> _onAccept(AcceptInvitation event, Emitter<FamilyState> emit) async {
    try {
      await _repo.acceptInvitation(event.token);
      add(LoadFamily());
    } catch (e) {
      emit(FamilyError(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  Future<void> _onDecline(DeclineInvitation event, Emitter<FamilyState> emit) async {
    try {
      await _repo.declineInvitation(event.token);
      add(LoadFamily());
    } catch (e) {
      emit(FamilyError(e.toString().replaceFirst('Exception: ', '')));
    }
  }
}
