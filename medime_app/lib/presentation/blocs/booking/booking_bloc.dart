import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dio/dio.dart';
import '../../../data/models/doctor_dto.dart';
import '../../../data/models/appointment_dto.dart';
import '../../../data/repositories/auth_repository.dart';
import 'package:medime_app/core/utils/error_parser.dart';
import '../../../core/services/location_service.dart';

// ── Events ────────────────────────────────────────────────────────────────────

abstract class BookingEvent {}

class LoadSpecialties extends BookingEvent {
  /// When set (e.g. from DoctorBot final diagnosis), pre-filter the doctor
  /// list to this specialty and pre-select its chip on first load.
  final String? initialSpecialty;
  final String? city;
  LoadSpecialties({this.initialSpecialty, this.city});
}

class SearchDoctors extends BookingEvent {
  final String? specialty;
  final String? query;
  final String? city;
  SearchDoctors({this.specialty, this.query, this.city});
}

class ChangeCity extends BookingEvent {
  final String city;
  ChangeCity(this.city);
}

class SelectDoctor extends BookingEvent {
  final DoctorDto doctor;
  SelectDoctor(this.doctor);
}

class LoadAvailability extends BookingEvent {
  final String doctorId;
  final String date;
  LoadAvailability({required this.doctorId, required this.date});
}

class SelectDate extends BookingEvent {
  final String date;
  SelectDate(this.date);
}

class SelectTimeSlot extends BookingEvent {
  final String slot;
  SelectTimeSlot(this.slot);
}

class SubmitBooking extends BookingEvent {
  final String notes;
  final String? chatSessionId;
  SubmitBooking({required this.notes, this.chatSessionId});
}

class ResetBooking extends BookingEvent {}

// ── States ────────────────────────────────────────────────────────────────────

abstract class BookingState {}

class BookingInitial extends BookingState {}

class BookingLoading extends BookingState {}

class SpecialtiesLoaded extends BookingState {
  final List<String> specialties;
  final List<DoctorDto> doctors;
  final String? selectedSpecialty;
  final String? city;
  SpecialtiesLoaded(this.specialties, this.doctors, this.selectedSpecialty, {this.city});
}

class DoctorSelected extends BookingState {
  final DoctorDto doctor;
  DoctorSelected(this.doctor);
}

class AvailabilityLoaded extends BookingState {
  final DoctorDto doctor;
  final String selectedDate;
  final List<String> slots;
  final String? selectedSlot;
  AvailabilityLoaded({
    required this.doctor,
    required this.selectedDate,
    required this.slots,
    this.selectedSlot,
  });

  AvailabilityLoaded copyWith({String? selectedSlot}) => AvailabilityLoaded(
        doctor: doctor,
        selectedDate: selectedDate,
        slots: slots,
        selectedSlot: selectedSlot ?? this.selectedSlot,
      );
}

class BookingSubmitting extends BookingState {}

class BookingSuccess extends BookingState {
  final AppointmentDto appointment;
  BookingSuccess(this.appointment);
}

class BookingConflict extends BookingState {}

class BookingError extends BookingState {
  final String message;
  BookingError(this.message);
}

// ── BLoC ──────────────────────────────────────────────────────────────────────

class BookingBloc extends Bloc<BookingEvent, BookingState> {
  final DoctorRepository _doctorRepo;
  final UserRepository _userRepo;

  /// When set, SubmitBooking reschedules this existing appointment instead of
  /// creating a new one. Null = normal booking flow.
  final String? rescheduleAppointmentId;

  // Kept in memory so SubmitBooking can access them
  DoctorDto? _selectedDoctor;
  String? _selectedDate;
  String? _selectedSlot;
  List<String> _cachedSpecialties = [];
  String? _cachedCity;

  BookingBloc(
    this._doctorRepo,
    this._userRepo, {
    this.rescheduleAppointmentId,
  }) : super(BookingInitial()) {
    on<LoadSpecialties>(_onLoadSpecialties);
    on<SearchDoctors>(_onSearchDoctors);
    on<ChangeCity>(_onChangeCity);
    on<SelectDoctor>(_onSelectDoctor);
    on<LoadAvailability>(_onLoadAvailability);
    on<SelectDate>(_onSelectDate);
    on<SelectTimeSlot>(_onSelectTimeSlot);
    on<SubmitBooking>(_onSubmitBooking);
    on<ResetBooking>(_onReset);
  }

  Future<void> _onLoadSpecialties(LoadSpecialties event, Emitter<BookingState> emit) async {
    emit(BookingLoading());
    try {
      final pre = event.initialSpecialty;
      _cachedCity = event.city ?? await LocationService.getCity();
      final results = await Future.wait([
        _doctorRepo.getSpecialties(),
        _doctorRepo.searchDoctors(specialty: pre, city: _cachedCity),
      ]);
      _cachedSpecialties = results[0] as List<String>;
      final doctors = results[1] as List<DoctorDto>;
      // Resolve the preselected chip case-insensitively against the known
      // specialty list so the bot's free-text specialty highlights correctly.
      String? selected;
      if (pre != null && pre.trim().isNotEmpty) {
        selected = _cachedSpecialties.firstWhere(
          (s) => s.toLowerCase() == pre.toLowerCase(),
          orElse: () => pre,
        );
      }
      emit(SpecialtiesLoaded(_cachedSpecialties, doctors, selected, city: _cachedCity));
    } catch (e) {
      emit(BookingError(parseApiError(e)));
    }
  }

  Future<void> _onSearchDoctors(SearchDoctors event, Emitter<BookingState> emit) async {
    emit(BookingLoading());
    try {
      final city = event.city ?? _cachedCity;
      final doctors = await _doctorRepo.searchDoctors(specialty: event.specialty, city: city);
      emit(SpecialtiesLoaded(_cachedSpecialties, doctors, event.specialty, city: city));
    } catch (e) {
      emit(BookingError(parseApiError(e)));
    }
  }

  Future<void> _onChangeCity(ChangeCity event, Emitter<BookingState> emit) async {
    _cachedCity = event.city.isEmpty ? null : event.city;
    final currentSpecialty = state is SpecialtiesLoaded
        ? (state as SpecialtiesLoaded).selectedSpecialty
        : null;
    emit(BookingLoading());
    try {
      final doctors = await _doctorRepo.searchDoctors(
        specialty: currentSpecialty,
        city: _cachedCity,
      );
      emit(SpecialtiesLoaded(_cachedSpecialties, doctors, currentSpecialty, city: _cachedCity));
    } catch (e) {
      emit(BookingError(parseApiError(e)));
    }
  }

  void _onSelectDoctor(SelectDoctor event, Emitter<BookingState> emit) {
    _selectedDoctor = event.doctor;
    // TODO: DoctorSelected state is emitted but no page currently handles it;
    // wire up a booking page transition or merge into AvailabilityLoaded flow.
    emit(DoctorSelected(event.doctor));
  }

  Future<void> _onLoadAvailability(LoadAvailability event, Emitter<BookingState> emit) async {
    emit(BookingLoading());
    try {
      // Fetch doctor detail if not yet selected
      final doctor = _selectedDoctor?.id == event.doctorId
          ? _selectedDoctor!
          : await _doctorRepo.getDoctorDetail(event.doctorId);
      _selectedDoctor = doctor;
      _selectedDate = event.date;
      _selectedSlot = null;

      final availability = await _doctorRepo.getAvailability(event.doctorId, event.date);
      emit(AvailabilityLoaded(
        doctor: doctor,
        selectedDate: event.date,
        slots: availability.slots,
      ));
    } catch (e) {
      emit(BookingError(parseApiError(e)));
    }
  }

  void _onSelectDate(SelectDate event, Emitter<BookingState> emit) {
    if (_selectedDoctor != null) {
      add(LoadAvailability(doctorId: _selectedDoctor!.id!, date: event.date));
    }
  }

  void _onSelectTimeSlot(SelectTimeSlot event, Emitter<BookingState> emit) {
    final current = state;
    if (current is AvailabilityLoaded) {
      _selectedSlot = event.slot;
      emit(current.copyWith(selectedSlot: event.slot));
    }
  }

  Future<void> _onSubmitBooking(SubmitBooking event, Emitter<BookingState> emit) async {
    if (_selectedDoctor == null || _selectedDate == null || _selectedSlot == null) {
      emit(BookingError('Incomplete booking details.'));
      return;
    }
    emit(BookingSubmitting());
    try {
      if (rescheduleAppointmentId != null) {
        await _userRepo.rescheduleAppointment(
          id: rescheduleAppointmentId!,
          newDate: _selectedDate!,
          newTime: _selectedSlot!,
          // Mirrors the book branch: empty field means "don't touch notes".
          notes: event.notes.isNotEmpty ? event.notes : null,
        );
        emit(BookingSuccess(AppointmentDto(
          id: rescheduleAppointmentId,
          appointmentDate: _selectedDate,
          startTime: _selectedSlot,
        )));
        return;
      }
      final appointment = await _userRepo.bookAppointment(
        doctorId: _selectedDoctor!.id!,
        appointmentDate: _selectedDate!,
        startTime: _selectedSlot!,
        notes: event.notes.isNotEmpty ? event.notes : null,
        chatSessionId: event.chatSessionId,
      );
      emit(BookingSuccess(appointment));
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) {
        emit(BookingConflict());
      } else {
        emit(BookingError(parseApiError(e)));
      }
    } catch (e) {
      emit(BookingError(parseApiError(e)));
    }
  }

  void _onReset(ResetBooking event, Emitter<BookingState> emit) {
    _selectedDoctor = null;
    _selectedDate = null;
    _selectedSlot = null;
    emit(BookingInitial());
  }
}
