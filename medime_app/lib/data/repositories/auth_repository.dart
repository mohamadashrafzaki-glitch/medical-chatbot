import '../../core/cache/cache_reader.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/device_id.dart';
import '../models/appointment_dto.dart';
import '../models/auth_response_dto.dart';
import '../models/chat_response_dto.dart';
import '../models/chat_session_dto.dart';
import '../models/chat_summary_dto.dart';
import '../models/doctor_availability_dto.dart';
import '../models/doctor_dto.dart';
import '../models/family_invitation_dto.dart';
import '../models/family_member_dto.dart';
import '../models/insurance_dto.dart';
import '../models/medication_dto.dart';
import '../models/mfa_setup_dto.dart';
import '../models/notification_dto.dart';
import '../models/report_dto.dart';
import '../models/schedule_item_dto.dart';
import '../models/user_profile_dto.dart';

class AuthRepository {
  final ApiClient _api;
  AuthRepository(this._api);

  Future<AuthResponseDto> login(String email, String password) async {
    final response = await _api.post('/auth/login', data: {
      'email': email,
      'password': password,
      // Stable device identity — lets the backend match an existing live
      // session for this device and skip the device-approval gate.
      'deviceId': await getDeviceId(),
    });
    return AuthResponseDto.fromJson(response.data as Map<String, dynamic>);
  }

  Future<AuthResponseDto> register(Map<String, dynamic> data) async {
    final response = await _api.post('/auth/register', data: data);
    return AuthResponseDto.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> logout() async {
    try { await _api.post('/auth/logout'); } catch (_) {}
  }

  Future<void> forgotPassword(String email) async {
    await _api.post('/auth/forgot-password', data: {
      'email': email,
    });
  }

  /// Complete a password reset using the emailed token.
  /// Backend: POST /api/auth/reset-password { token, newPassword }.
  /// A non-2xx (e.g. 400 invalid/expired token) surfaces as a DioException.
  Future<void> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    await _api.post('/auth/reset-password', data: {
      'token': token,
      'newPassword': newPassword,
    });
  }

  Future<UserProfileDto> getProfile() async {
    final response = await _api.get('/users/profile');
    return UserProfileDto.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> sendVerification(String email) async {
    await _api.post('/auth/send-verification', data: {'email': email});
  }

  Future<AuthResponseDto> verifyEmail(String email, String code) async {
    final r = await _api.post('/auth/verify-email', data: {'email': email, 'code': code});
    return AuthResponseDto.fromJson(r.data as Map<String, dynamic>);
  }

  Future<MfaSetupDto> setupMfa() async {
    final r = await _api.post('/auth/mfa/setup');
    return MfaSetupDto.fromJson(r.data as Map<String, dynamic>);
  }

  Future<void> enableMfa(String totpCode) async {
    await _api.post('/auth/mfa/enable', data: {'totpCode': totpCode});
  }

  Future<AuthResponseDto> verifyMfa(String mfaToken, String totpCode) async {
    final r = await _api.post('/auth/mfa/verify', data: {
      'mfaToken': mfaToken,
      'totpCode': totpCode,
      'deviceId': await getDeviceId(),
    });
    return AuthResponseDto.fromJson(r.data as Map<String, dynamic>);
  }

  // ── Device-approval login ────────────────────────────────────────────────
  // A new sign-in awaiting approval polls this UNauthenticated endpoint.
  // Returns one of: {status:'pending'|'denied'|'expired'} or
  // {status:'approved', accessToken, refreshToken, user:{...}} (single-use).
  Future<Map<String, dynamic>> pollLoginApproval(String id) async {
    final r = await _api.get('/auth/login-approval/$id');
    return Map<String, dynamic>.from(r.data as Map);
  }

  // Existing-device approver actions (authenticated session).
  Future<void> approveLogin(String id) async {
    await _api.post('/auth/login-approval/$id/approve');
  }

  Future<void> denyLogin(String id) async {
    await _api.post('/auth/login-approval/$id/deny');
  }

  Future<void> disableMfa() async {
    await _api.delete('/auth/mfa');
  }

  Future<void> deleteAccount() async {
    await _api.delete('/users/me');
  }
}

class UserRepository {
  final ApiClient _api;
  UserRepository(this._api);

  Future<UserProfileDto> getProfile() async {
    final r = await _api.get('/users/profile');
    return UserProfileDto.fromJson(r.data as Map<String, dynamic>);
  }

  Future<void> updateProfile(Map<String, dynamic> data) async {
    await _api.put('/users/profile', data: data);
  }

  Future<List<InsurancePolicyDto>> getInsurance() async {
    final r = await _api.get('/users/insurance');
    return (r.data as List)
        .map((e) => InsurancePolicyDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<InsurancePolicyDto> updateInsurance(String id, Map<String, dynamic> data) async {
    final r = await _api.put('/users/insurance/$id', data: data);
    return InsurancePolicyDto.fromJson(r.data as Map<String, dynamic>);
  }

  // UNUSED: not wired to any BLoC/page (YAGNI candidate)
  Future<List<PaymentMethodDto>> getPaymentMethods() async {
    final r = await _api.get('/users/payment-methods');
    return (r.data as List)
        .map((e) => PaymentMethodDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> changePassword(String current, String newPw) async {
    await _api.put('/users/change-password',
        data: {'currentPassword': current, 'newPassword': newPw});
  }

  Future<void> requestEmailChange(String newEmail, {String? targetUserId}) async {
    await _api.patch('/users/email', data: {
      'newEmail': newEmail,
      if (targetUserId != null) 'targetUserId': targetUserId,
    });
  }

  Future<String> verifyEmailChange(String code, {String? targetUserId}) async {
    final r = await _api.post('/users/verify-email-change', data: {
      'code': code,
      if (targetUserId != null) 'targetUserId': targetUserId,
    });
    return (r.data as Map<String, dynamic>)['email'] as String;
  }

  Future<List<AppointmentDto>> getAppointments({
    String? status,
    String? from,
    String? to,
    bool? upcoming,
    int? limit,
  }) async {
    final r = await _api.get('/appointments', queryParams: {
      if (status != null) 'status': status,
      if (from != null) 'from': from,
      if (to != null) 'to': to,
      if (upcoming != null) 'upcoming': upcoming.toString(),
      if (limit != null) 'limit': limit.toString(),
    });
    return (r.data as List)
        .map((e) => AppointmentDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AppointmentDto> bookAppointment({
    required String doctorId,
    required String appointmentDate,
    required String startTime,
    String? notes,
    String? chatSessionId,
    String? appointmentType,
    String? locationId,
  }) async {
    final r = await _api.post('/appointments/book', data: {
      'doctorId': doctorId,
      'appointmentDate': appointmentDate,
      'startTime': startTime,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
      if (chatSessionId != null) 'chatSessionId': chatSessionId,
      if (appointmentType != null) 'appointmentType': appointmentType,
      if (locationId != null) 'locationId': locationId,
    });
    return AppointmentDto.fromJson(r.data as Map<String, dynamic>);
  }

  // F-173: patient cancel endpoint — distinct from doctor status change
  Future<void> cancelAppointment(String id) async {
    await _api.put('/appointments/$id/cancel');
  }

  Future<void> joinAppointment(String id) async {
    await _api.put('/appointments/$id/patient-join');
  }

  Future<void> updateRequireJoinNow(bool value) async {
    await _api.put('/users/profile', data: {'requireJoinNow': value});
  }

  /// Move an existing appointment to a new date/time.
  /// Backend looks up the doctor from the appointment row, so only the new
  /// slot is sent. Throws DioException(409) when the slot is already taken.
  ///
  /// [notes] is optional: when null the field is omitted from the body and
  /// the backend keeps the existing notes (`notes = COALESCE($4, notes)`);
  /// any non-null string — including '' — replaces them.
  Future<void> rescheduleAppointment({
    required String id,
    required String newDate,
    required String newTime,
    String? notes,
  }) async {
    await _api.post('/appointments/$id/reschedule', data: {
      'newDate': newDate,
      'newTime': newTime,
      if (notes != null) 'notes': notes,
    });
  }

  Future<List<Map<String, dynamic>>> getMedicalHistory() async {
    final r = await _api.get('/medical-history');
    // Backend returns a paginated envelope { data, total, page, limit }.
    final body = r.data;
    final list = body is Map ? (body['data'] as List? ?? const []) : (body as List? ?? const []);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Records split into the three categories shown on the Medical History page.
  Future<MedicalHistoryBundle> getMedicalHistoryGrouped() async {
    final r = await _api.get('/medical-history/grouped');
    final body = Map<String, dynamic>.from(r.data as Map);
    List<Map<String, dynamic>> pick(String key) =>
        (body[key] as List? ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
    return MedicalHistoryBundle(
      prescriptions: pick('prescriptions'),
      labResults: pick('labResults'),
      pendingReferrals: pick('pendingReferrals'),
    );
  }

  /// Upcoming (not-yet-fired) follow-ups for the authenticated patient.
  /// Backend: GET /api/followups → JSON array of
  /// [{fire_at, appointment_id, first_name, last_name}] where the name is the
  /// referring DOCTOR. Empty → []. Returns raw maps; the UI parses fire_at.
  Future<List<Map<String, dynamic>>> getFollowups() async {
    final r = await _api.get('/followups');
    return (r.data as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  /// Flat list of labs the patient can redirect a referral to.
  /// Backend: GET /api/lab/directory → [{id, name, city, address, phone}].
  Future<List<Map<String, dynamic>>> getLabDirectory() async {
    final r = await _api.get('/lab/directory');
    return (r.data as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  /// Redirect a pending referral to a different lab.
  /// 200 → {message, labId, labName}; DioException propagates (409 when the
  /// referral is no longer modifiable, 400 for an invalid lab).
  Future<Map<String, dynamic>> changeReferralDestination({
    required String referralId,
    required String labId,
  }) async {
    final r = await _api.put(
      '/medical-history/referrals/$referralId/destination',
      data: {'labId': labId},
    );
    return Map<String, dynamic>.from(r.data as Map);
  }
}

class MedicalHistoryBundle {
  final List<Map<String, dynamic>> prescriptions;
  final List<Map<String, dynamic>> labResults;
  final List<Map<String, dynamic>> pendingReferrals;
  final List<Map<String, dynamic>> followups;

  const MedicalHistoryBundle({
    required this.prescriptions,
    required this.labResults,
    required this.pendingReferrals,
    this.followups = const [],
  });
}

class DoctorRepository {
  final ApiClient _api;
  DoctorRepository(this._api);

  Future<List<DoctorDto>> searchDoctors({String? specialty, String? city, String? country}) async {
    final r = await _api.get('/doctors', queryParams: {
      if (specialty != null) 'specialty': specialty,
      if (city != null) 'city': city,
      if (country != null) 'country': country,
    });
    return (r.data as List)
        .map((e) => DoctorDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<String>> getSpecialties() async {
    final r = await _api.get('/doctors/specialties');
    return List<String>.from(r.data as List);
  }

  Future<DoctorDto> getDoctorDetail(String id) async {
    final r = await _api.get('/doctors/$id');
    return DoctorDto.fromJson(r.data as Map<String, dynamic>);
  }

  Future<DoctorAvailabilityDto> getAvailability(String id, String date) async {
    final r = await _api.get('/doctors/$id/availability', queryParams: {'date': date});
    return DoctorAvailabilityDto.fromJson(r.data as Map<String, dynamic>);
  }
}

class MedicationRepository {
  final ApiClient _api;
  MedicationRepository(this._api);

  // Cache-then-network: when [onCache] is supplied, the cached list (if any)
  // is delivered synchronously-ish for instant paint, then the fresh network
  // list is returned and overwrites the cache via OfflineCacheInterceptor.
  Future<List<MedicationDto>> getMedications(
      {void Function(List<MedicationDto>)? onCache}) async {
    if (onCache != null) {
      final cached = await CacheReader.read('/medications', _parseMeds);
      if (cached != null && cached.isNotEmpty) onCache(cached);
    }
    final r = await _api.get('/medications');
    return _parseMeds(r.data);
  }

  static List<MedicationDto> _parseMeds(dynamic json) => (json as List)
      .map((e) => MedicationDto.fromJson(e as Map<String, dynamic>))
      .toList();

  Future<MedicationDto> addMedication(Map<String, dynamic> data) async {
    final r = await _api.post('/medications', data: data);
    return MedicationDto.fromJson(r.data as Map<String, dynamic>);
  }

  Future<void> toggleTaken(String id) async {
    await _api.put('/medications/$id/toggle-taken');
  }

  // UNUSED: not wired to any BLoC/page (YAGNI candidate)
  Future<void> updateMedicationDoses(String id, int stockDoses, int totalDoses) async {
    await _api.put('/medications/$id', data: {'stockDoses': stockDoses, 'totalDoses': totalDoses});
  }

  Future<void> deleteMedication(String id) async {
    await _api.delete('/medications/$id');
  }

  /// Active pharmacies the patient can order a refill from.
  /// Backend: GET /api/pharmacy/directory → [{id, name, address, city, phone, inventory}].
  Future<List<Map<String, dynamic>>> getPharmacyDirectory() async {
    final r = await _api.get('/pharmacy/directory');
    return (r.data as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  /// Place a real medication order with an explicit per-item quantity.
  /// Backend: POST /api/pharmacy/patient-order accepts
  /// { pharmacyId, items:[{name,dosage,quantity,price}], deliveryAddress, notes }.
  /// The server computes total = Σ(price × quantity), persists each item's
  /// quantity, notifies the patient, and returns { orderId, orderNumber, total }
  /// on 201. A non-2xx surfaces as a DioException for the caller to show.
  Future<Map<String, dynamic>> orderRefill({
    required String pharmacyId,
    required String medicationName,
    required int quantity,
    String dosage = '',
    double price = 0,
    String deliveryAddress = '',
    String notes = '',
  }) {
    return orderRefillBatch(
      pharmacyId: pharmacyId,
      items: [
        {
          'name': medicationName,
          'dosage': dosage,
          'quantity': quantity,
          'price': price,
        }
      ],
      deliveryAddress: deliveryAddress,
      notes: notes,
    );
  }

  /// Place a real medication order for MULTIPLE medications in ONE order.
  /// Backend: POST /api/pharmacy/patient-order accepts the full items array
  /// { pharmacyId, items:[{name,dosage,quantity,price}], deliveryAddress, notes }
  /// and loops the inserts server-side. Same 201 contract as orderRefill.
  Future<Map<String, dynamic>> orderRefillBatch({
    required String pharmacyId,
    required List<Map<String, dynamic>> items,
    String deliveryAddress = '',
    String notes = '',
  }) async {
    final r = await _api.post('/pharmacy/patient-order', data: {
      'pharmacyId': pharmacyId,
      'items': items,
      'deliveryAddress': deliveryAddress,
      'notes': notes,
    });
    return Map<String, dynamic>.from(r.data as Map);
  }

  /// Patient's own medication orders with status + items.
  /// Backend: GET /api/pharmacy/my-orders → [{order_number, status, total,
  /// pharmacy_name, items:[{name,dosage,qty,price}], created_at}].
  Future<List<Map<String, dynamic>>> getMyOrders() async {
    final r = await _api.get('/pharmacy/my-orders');
    return (r.data as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }
}

/// Dynamic medication scheduling: lifestyle rhythm profile + dose lifecycle.
class LifestyleRepository {
  final ApiClient _api;
  LifestyleRepository(this._api);

  /// Returns decrypted rhythm map, or null when not onboarded yet (404).
  Future<Map<String, dynamic>?> getProfile() async {
    try {
      final r = await _api.get('/med-schedule/lifestyle-profile');
      return r.data as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Upsert rhythm. times = {wake,breakfast,lunch,dinner,bedtime} as "HH:MM".
  Future<void> saveProfile({
    required Map<String, String> times,
    required String timezone,
    required int mealOffsetMinutes,
  }) async {
    await _api.post('/med-schedule/lifestyle-profile', data: {
      'times': times,
      'timezone': timezone,
      'mealOffsetMinutes': mealOffsetMinutes,
    });
  }
}

class ScheduleRepository {
  final ApiClient _api;
  ScheduleRepository(this._api);

  // Cache-then-network. NOTE: the cache is keyed by path ('/schedule'), so all
  // dates share one entry — the last-fetched date's payload is what paints
  // instantly. Acceptable for the today-centric dashboard; revisit if
  // per-date offline history is ever required.
  Future<List<ScheduleItemDto>> getSchedule(
      {DateTime? date, void Function(List<ScheduleItemDto>)? onCache}) async {
    if (onCache != null) {
      final cached = await CacheReader.read('/schedule', _parseSchedule);
      if (cached != null && cached.isNotEmpty) onCache(cached);
    }
    final dateStr = date?.toIso8601String().split('T').first;
    final r = await _api.get('/schedule', queryParams: {if (dateStr != null) 'date': dateStr});
    return _parseSchedule(r.data);
  }

  static List<ScheduleItemDto> _parseSchedule(dynamic json) => (json as List)
      .map((e) => ScheduleItemDto.fromJson(e as Map<String, dynamic>))
      .toList();

  Future<void> toggleItem(String id) async {
    await _api.put('/schedule/$id/toggle');
  }
}

class ChatRepository {
  final ApiClient _api;
  ChatRepository(this._api);

  Future<ChatResponseDto> sendMessage(String message, {String? sessionId}) async {
    final r = await _api.post('/chat/message', data: {
      'message': message,
      if (sessionId != null) 'sessionId': sessionId,
    }, options: ApiClient.llmOptions);
    return ChatResponseDto.fromJson(r.data as Map<String, dynamic>);
  }

  Future<TriageResponseDto> sendTriage(String message, {String? sessionId}) async {
    final r = await _api.post('/chat/triage', data: {
      'message': message,
      if (sessionId != null) 'sessionId': sessionId,
    }, options: ApiClient.llmOptions);
    return TriageResponseDto.fromJson(r.data as Map<String, dynamic>);
  }

  Future<List<ChatSessionDto>> getSessions() async {
    final r = await _api.get('/chat/sessions');
    return (r.data as List)
        .map((e) => ChatSessionDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // UNUSED: not wired to any BLoC/page (YAGNI candidate)
  Future<List<ChatMessageDto>> getMessages(String sessionId) async {
    final r = await _api.get('/chat/sessions/$sessionId/messages');
    return (r.data as List)
        .map((e) => ChatMessageDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ChatSummaryDto>> getSummaries() async {
    final r = await _api.get('/chat/summaries');
    return (r.data as List)
        .map((e) => ChatSummaryDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> deleteSummary(String id) async {
    await _api.delete('/chat/summaries/$id');
  }

  // Fire-and-forget: generate an AI summary when patient leaves the chat.
  // Best-effort — failures are swallowed, never surfaced to the user.
  Future<void> summarizeSession(String sessionId) async {
    try {
      await _api.post('/chat/sessions/$sessionId/summarize', options: ApiClient.llmOptions);
    } catch (_) {
      // best-effort: summary is non-critical background work
    }
  }
}

class FamilyRepository {
  final ApiClient _api;
  FamilyRepository(this._api);

  Future<List<FamilyMemberDto>> getMembers() async {
    final r = await _api.get('/family/members');
    return (r.data as List)
        .map((e) => FamilyMemberDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // UNUSED: not wired to any BLoC/page (YAGNI candidate)
  Future<void> addMember(Map<String, dynamic> data) async {
    await _api.post('/family/members', data: data);
  }

  Future<void> sendInvitation(String contact, String relationship) async {
    await _api.post('/family/invite', data: {'contact': contact, 'relationship': relationship});
  }

  Future<List<FamilyInvitationDto>> getReceivedInvitations() async {
    final r = await _api.get('/family/invitations/received');
    return (r.data as List)
        .map((e) => FamilyInvitationDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> acceptInvitation(String token) async {
    await _api.post('/family/accept-invitation', data: {'token': token});
  }

  Future<void> declineInvitation(String token) async {
    await _api.post('/family/decline-invitation', data: {'token': token});
  }

  // UNUSED: not wired to any BLoC/page (YAGNI candidate)
  Future<List<FamilyInvitationDto>> getSentInvitations() async {
    final r = await _api.get('/family/invitations/sent');
    return (r.data as List)
        .map((e) => FamilyInvitationDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // UNUSED: not wired to any BLoC/page (YAGNI candidate)
  Future<void> cancelInvitation(String id) async {
    await _api.delete('/family/invitations/$id/cancel');
  }
}

class ReportRepository {
  final ApiClient _api;
  ReportRepository(this._api);

  // Cache-then-network: paints cached reports instantly, then revalidates.
  Future<List<ReportDto>> getReports(
      {void Function(List<ReportDto>)? onCache}) async {
    if (onCache != null) {
      final cached = await CacheReader.read('/reports', _parseReports);
      if (cached != null && cached.isNotEmpty) onCache(cached);
    }
    final r = await _api.get('/reports');
    return _parseReports(r.data);
  }

  static List<ReportDto> _parseReports(dynamic json) => (json as List)
      .map((e) => ReportDto.fromJson(e as Map<String, dynamic>))
      .toList();

  // UNUSED: not wired to any BLoC/page (YAGNI candidate)
  Future<ReportDto> getReportDetail(String id) async {
    final r = await _api.get('/reports/$id');
    return ReportDto.fromJson(r.data as Map<String, dynamic>);
  }
}

class NotificationRepository {
  final ApiClient _api;
  NotificationRepository(this._api);

  Future<List<NotificationDto>> getNotifications() async {
    final r = await _api.get('/notifications');
    return (r.data as List)
        .map((e) => NotificationDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<int> getUnreadCount() async {
    final r = await _api.get('/notifications/unread-count');
    return (r.data as Map<String, dynamic>)['count'] as int;
  }

  Future<void> markAsRead(String id) async {
    await _api.put('/notifications/$id/read');
  }

  Future<void> markAllRead() async {
    await _api.put('/notifications/mark-all-read');
  }
}
