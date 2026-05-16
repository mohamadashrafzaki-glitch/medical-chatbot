import 'package:dio/dio.dart';

/// Formats a PostgreSQL TIME string "HH:MM:SS" → "10:00 AM"
String formatTime(String? t) {
  if (t == null || t.isEmpty) return '';
  final parts = t.split(':');
  if (parts.length < 2) return t;
  final h = int.tryParse(parts[0]) ?? 0;
  final m = int.tryParse(parts[1]) ?? 0;
  final ampm = h >= 12 ? 'PM' : 'AM';
  return '${(h % 12 == 0 ? 12 : h % 12)}:${m.toString().padLeft(2, '0')} $ampm';
}

/// Converts any exception into a short, user-friendly message.
/// Never leaks raw Dio internals or stack traces.
String friendlyError(dynamic e, {String fallback = 'Something went wrong. Please try again.'}) {
  if (e is DioException) {
    // 1. Prefer the server's own error message
    final data = e.response?.data;
    if (data is Map) {
      final msg = data['error'] ?? data['message'] ?? data['detail'];
      if (msg != null && msg.toString().isNotEmpty) {
        return _humanise(msg.toString(), e.response?.statusCode);
      }
    }
    // 2. Fall back to status-code descriptions
    final status = e.response?.statusCode;
    if (status != null) return _statusMessage(status);
    // 3. Network-level errors
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Connection timed out. Check your internet and try again.';
      case DioExceptionType.connectionError:
        return 'Cannot reach the server. Check your internet connection.';
      case DioExceptionType.cancel:
        return 'Request was cancelled.';
      default:
        return fallback;
    }
  }
  return fallback;
}

/// Maps a raw server message to something a patient would understand.
String _humanise(String raw, int? status) {
  final lower = raw.toLowerCase();
  if (lower.contains('invalid credentials') || lower.contains('wrong password')) {
    return 'Incorrect email or password. Please try again.';
  }
  if (lower.contains('account') && lower.contains('lock')) {
    return 'Your account has been temporarily locked after too many failed attempts. Try again in 15 minutes.';
  }
  if (lower.contains('account') && lower.contains('deactivat')) {
    return 'Your account has been deactivated. Contact support for help.';
  }
  if (lower.contains('email already')) {
    return 'An account with this email already exists. Try logging in instead.';
  }
  if (lower.contains('token') && (lower.contains('expired') || lower.contains('invalid'))) {
    return 'Your session has expired. Please log in again.';
  }
  if (lower.contains('not found')) {
    return status == 404 ? 'The requested information could not be found.' : raw;
  }
  if (lower.contains('providers only') || lower.contains('provider portal')) {
    return 'This app is for patients only. Healthcare providers should use the MediMe provider portal.';
  }
  // If the message is already short and readable, keep it
  if (raw.length < 120 && !raw.startsWith('DioException')) return raw;
  return _statusMessage(status ?? 0);
}

String _statusMessage(int status) {
  switch (status) {
    case 400: return 'Invalid request. Please check your input and try again.';
    case 401: return 'Incorrect email or password. Please try again.';
    case 403: return 'You do not have permission to perform this action.';
    case 404: return 'The requested information could not be found.';
    case 409: return 'An account with this email already exists. Try logging in instead.';
    case 422: return 'Some information is missing or invalid. Please review and try again.';
    case 429: return 'Too many attempts. Please wait a moment and try again.';
    case 500:
    case 502:
    case 503: return 'The server is temporarily unavailable. Please try again shortly.';
    default:  return 'Something went wrong (error $status). Please try again.';
  }
}
