/// Consume-once holder for the DoctorBot triage context that pre-fills the
/// booking Notes field and links the appointment to its chat session.
///
/// The chatbot booking CTA calls [prime] right before navigating to the
/// booking flow; the time-slot page calls [take] exactly once when seeding
/// its notes controller. Because [take] clears both values, no retained page
/// on the navigation stack (back-stack re-entry, second doctor, abandoned
/// bot flow) can ever re-deliver stale data. Booking flows entered
/// directly (home, schedule, appointments, family, registration) never
/// prime the holder, so they always see `null`.
class BotPrefill {
  BotPrefill._();

  static String? _notes;
  static String? _sessionId;

  /// Stores [notes] (patient's symptom text) and [sessionId] so the next
  /// time-slot page can consume them once.
  static void prime(String? notes, {String? sessionId}) {
    _notes = notes;
    _sessionId = sessionId;
  }

  /// Returns the pending notes and session ID, then clears both — consume-once.
  static ({String? notes, String? sessionId}) take() {
    final notes = _notes;
    final sessionId = _sessionId;
    _notes = null;
    _sessionId = null;
    return (notes: notes, sessionId: sessionId);
  }

  /// Discards any unconsumed values.
  static void clear() {
    _notes = null;
    _sessionId = null;
  }
}
