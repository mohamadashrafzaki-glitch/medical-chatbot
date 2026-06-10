/// Consume-once holder for the DoctorBot triage summary that pre-fills the
/// booking Notes field.
///
/// The chatbot booking CTA calls [prime] right before navigating to the
/// booking flow; the time-slot page calls [take] exactly once when seeding
/// its notes controller. Because [take] clears the value, no retained page
/// on the navigation stack (back-stack re-entry, second doctor, abandoned
/// bot flow) can ever re-deliver a stale summary. Booking flows entered
/// directly (home, schedule, appointments, family, registration) never
/// prime the holder, so they always see `null`.
class BotPrefill {
  BotPrefill._();

  static String? _notes;

  /// Stores [notes] so the next time-slot page can consume them once.
  static void prime(String? notes) => _notes = notes;

  /// Returns the pending notes and clears them — consume-once semantics.
  static String? take() {
    final notes = _notes;
    _notes = null;
    return notes;
  }

  /// Discards any unconsumed notes (e.g. when a bot-initiated booking flow
  /// is abandoned before reaching the time-slot page).
  static void clear() => _notes = null;
}
