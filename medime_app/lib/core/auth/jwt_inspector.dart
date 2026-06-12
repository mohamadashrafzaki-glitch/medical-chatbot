import 'dart:convert';

/// Decodes JWT claims locally without a network round-trip.
///
/// Used in [CheckAuthStatus] to determine whether the stored access token
/// is still valid before deciding whether to go to the network, use a
/// cached profile, or require re-authentication.
class JwtInspector {
  /// Returns true if [token] has not expired.
  /// Uses a 60-second safety buffer so a token expiring imminently is
  /// treated as already expired, preventing a failed API call mid-session.
  static bool isAlive(String? token) {
    if (token == null || token.isEmpty) return false;
    try {
      final parts = token.split('.');
      if (parts.length != 3) return false;
      final payload = parts[1];
      final normalized = base64Url.normalize(payload);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final claims = jsonDecode(decoded) as Map<String, dynamic>;
      final exp = claims['exp'];
      if (exp == null) return false;
      final expiry = DateTime.fromMillisecondsSinceEpoch((exp as int) * 1000);
      return expiry.isAfter(DateTime.now().add(const Duration(seconds: 60)));
    } catch (_) {
      return false;
    }
  }
}
