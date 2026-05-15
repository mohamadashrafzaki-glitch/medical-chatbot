import '../../core/network/api_client.dart';

class AuthRepository {
  final ApiClient _api;
  AuthRepository(this._api);

  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await _api.post('/auth/login', data: {'email': email, 'password': password});
    return response.data;
  }

  Future<Map<String, dynamic>> register(Map<String, dynamic> data) async {
    final response = await _api.post('/auth/register', data: data);
    return response.data;
  }

  Future<void> logout() async {
    try { await _api.post('/auth/logout'); } catch (_) {}
  }

  Future<void> forgotPassword(String email) async {
    await _api.post('/auth/forgot-password', data: {
      'email': email,
      'portalUrl': 'https://admin.medime.dev',
    });
  }

  Future<Map<String, dynamic>> getProfile() async {
    final response = await _api.get('/users/profile');
    return response.data;
  }

  Future<void> sendVerification(String email) async {
    await _api.post('/auth/send-verification', data: {'email': email});
  }

  Future<Map<String, dynamic>> verifyEmail(String email, String code) async {
    final r = await _api.post('/auth/verify-email', data: {'email': email, 'code': code});
    return r.data;
  }

  Future<Map<String, dynamic>> setupMfa() async {
    final r = await _api.post('/auth/mfa/setup');
    return r.data;
  }

  Future<void> enableMfa(String totpCode) async {
    await _api.post('/auth/mfa/enable', data: {'totpCode': totpCode});
  }

  Future<Map<String, dynamic>> verifyMfa(String mfaToken, String totpCode) async {
    final r = await _api.post('/auth/mfa/verify', data: {'mfaToken': mfaToken, 'totpCode': totpCode});
    return r.data;
  }

  Future<void> disableMfa() async {
    await _api.delete('/auth/mfa');
  }
}

class UserRepository {
  final ApiClient _api;
  UserRepository(this._api);

  Future<Map<String, dynamic>> getProfile() async {
    final r = await _api.get('/users/profile');
    return r.data;
  }

  Future<void> updateProfile(Map<String, dynamic> data) async {
    await _api.put('/users/profile', data: data);
  }

  Future<List> getInsurance() async {
    final r = await _api.get('/users/insurance');
    return r.data;
  }

  Future<List> getPaymentMethods() async {
    final r = await _api.get('/users/payment-methods');
    return r.data;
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

  Future<void> verifyEmailChange(String code, {String? targetUserId}) async {
    await _api.post('/users/verify-email-change', data: {
      'code': code,
      if (targetUserId != null) 'targetUserId': targetUserId,
    });
  }

  Future<List> getAppointments({String? status}) async {
    final r = await _api.get('/appointments', queryParams: {
      if (status != null) 'status': status,
    });
    return r.data;
  }

  Future<List> getReports() async {
    final r = await _api.get('/reports');
    return r.data;
  }
}

class DoctorRepository {
  final ApiClient _api;
  DoctorRepository(this._api);

  Future<List> searchDoctors({String? specialty, String? city, String? country}) async {
    final r = await _api.get('/doctors', queryParams: {
      if (specialty != null) 'specialty': specialty,
      if (city != null) 'city': city,
      if (country != null) 'country': country,
    });
    return r.data;
  }

  Future<List<String>> getSpecialties() async {
    final r = await _api.get('/doctors/specialties');
    return List<String>.from(r.data);
  }

  Future<Map<String, dynamic>> getDoctorDetail(String id) async {
    final r = await _api.get('/doctors/$id');
    return r.data;
  }

  Future<Map<String, dynamic>> getAvailability(String id, String date) async {
    final r = await _api.get('/doctors/$id/availability', queryParams: {'date': date});
    return r.data;
  }
}

class MedicationRepository {
  final ApiClient _api;
  MedicationRepository(this._api);

  Future<List> getMedications() async {
    final r = await _api.get('/medications');
    return r.data;
  }

  Future<Map<String, dynamic>> addMedication(Map<String, dynamic> data) async {
    final r = await _api.post('/medications', data: data);
    return r.data;
  }

  Future<void> toggleTaken(String id) async {
    await _api.put('/medications/$id/toggle-taken');
  }

  Future<void> updateMedicationDoses(String id, int stockDoses, int totalDoses) async {
    await _api.put('/medications/$id', data: {'stockDoses': stockDoses, 'totalDoses': totalDoses});
  }

  Future<void> deleteMedication(String id) async {
    await _api.delete('/medications/$id');
  }
}

class ScheduleRepository {
  final ApiClient _api;
  ScheduleRepository(this._api);

  Future<List> getSchedule({String? date}) async {
    final r = await _api.get('/schedule', queryParams: {if (date != null) 'date': date});
    return r.data;
  }

  Future<void> toggleItem(String id) async {
    await _api.put('/schedule/$id/toggle');
  }
}

class ChatRepository {
  final ApiClient _api;
  ChatRepository(this._api);

  Future<Map<String, dynamic>> sendMessage(String message, {String? sessionId}) async {
    final r = await _api.post('/chat/message', data: {
      'message': message,
      if (sessionId != null) 'sessionId': sessionId,
    });
    return r.data;
  }

  Future<List> getSessions() async {
    final r = await _api.get('/chat/sessions');
    return r.data;
  }

  Future<List> getMessages(String sessionId) async {
    final r = await _api.get('/chat/sessions/$sessionId/messages');
    return r.data;
  }

  Future<List> getSummaries() async {
    final r = await _api.get('/chat/summaries');
    return r.data;
  }
}

class FamilyRepository {
  final ApiClient _api;
  FamilyRepository(this._api);

  Future<List> getMembers() async {
    final r = await _api.get('/family/members');
    return r.data;
  }

  Future<void> addMember(Map<String, dynamic> data) async {
    await _api.post('/family/members', data: data);
  }

  Future<void> sendInvitation(String contact, String relationship) async {
    await _api.post('/family/invite', data: {'contact': contact, 'relationship': relationship});
  }

  Future<List> getReceivedInvitations() async {
    final r = await _api.get('/family/invitations/received');
    return r.data;
  }

  Future<void> acceptInvitation(String token) async {
    await _api.post('/family/accept-invitation', data: {'token': token});
  }

  Future<void> declineInvitation(String token) async {
    await _api.post('/family/decline-invitation', data: {'token': token});
  }

  Future<List> getSentInvitations() async {
    final r = await _api.get('/family/invitations/sent');
    return r.data;
  }

  Future<void> cancelInvitation(String id) async {
    await _api.delete('/family/invitations/$id/cancel');
  }
}

class ReportRepository {
  final ApiClient _api;
  ReportRepository(this._api);

  Future<List> getReports() async {
    final r = await _api.get('/reports');
    return r.data;
  }

  Future<Map<String, dynamic>> getReportDetail(String id) async {
    final r = await _api.get('/reports/$id');
    return r.data;
  }
}

class NotificationRepository {
  final ApiClient _api;
  NotificationRepository(this._api);

  Future<List> getNotifications() async {
    final r = await _api.get('/notifications');
    return r.data;
  }

  Future<int> getUnreadCount() async {
    final r = await _api.get('/notifications/unread-count');
    return r.data['count'];
  }

  Future<void> markAsRead(String id) async {
    await _api.put('/notifications/$id/read');
  }

  Future<void> markAllRead() async {
    await _api.put('/notifications/mark-all-read');
  }
}
