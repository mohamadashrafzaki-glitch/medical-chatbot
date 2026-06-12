import 'package:freezed_annotation/freezed_annotation.dart';

part 'chat_response_dto.freezed.dart';
part 'chat_response_dto.g.dart';

@freezed
class ChatResponseDto with _$ChatResponseDto {
  const factory ChatResponseDto({
    String? sessionId,
    String? response,
    String? status,
    @Default(false) bool book,
    @JsonKey(name: 'book_specialty') String? bookSpecialty,
    @JsonKey(name: 'response_text') String? responseText,
  }) = _ChatResponseDto;

  factory ChatResponseDto.fromJson(Map<String, dynamic> json) =>
      _$ChatResponseDtoFromJson(json);
}

/// A single differential diagnosis with its weighted match score.
/// score is 0.0–1.0; multiply by 100 for display ("Migraine — 84% Match").
class DifferentialDto {
  final String diagnosis;
  final double score;

  const DifferentialDto({required this.diagnosis, required this.score});

  factory DifferentialDto.fromJson(Map<String, dynamic> json) {
    return DifferentialDto(
      diagnosis: (json['diagnosis'] as String?) ?? '',
      score: ((json['score'] as num?) ?? 0).toDouble(),
    );
  }

  /// Display label: "Migraine — 84% Match"
  String get displayLabel {
    final pct = (score * 100).round();
    return '$diagnosis — $pct% Match';
  }
}

/// Response from the on-prem triage engine (proxied via /chat/triage).
/// Plain class (no codegen) — keys mix camelCase (backend) + snake_case (engine).
class TriageResponseDto {
  final String? sessionId;
  final String status; // "looping" | "complete" | "emergency" | "assistant"
  final String responseText;
  final List<String> symptoms;

  /// Scored differentials. Each entry carries the condition name + weighted
  /// match score (0.0–1.0). Use [DifferentialDto.displayLabel] for UI text.
  final List<DifferentialDto> differentials;

  /// Top-10 condition scores map: {conditionName: 0.0–1.0}.
  /// Present on status=="complete"; null during looping turns.
  final Map<String, double>? matchScores;

  final String? specialty;
  final String? urgency;
  final bool book;
  final String? bookSpecialty;

  const TriageResponseDto({
    this.sessionId,
    required this.status,
    required this.responseText,
    this.symptoms = const [],
    this.differentials = const [],
    this.matchScores,
    this.specialty,
    this.urgency,
    this.book = false,
    this.bookSpecialty,
  });

  bool get isEmergency => status == 'emergency';
  bool get isComplete => status == 'complete';
  bool get isAssistant => status == 'assistant';

  /// Booking CTA only on completed triage with a target specialty.
  bool get shouldOfferBooking => book && bookSpecialty != null;

  factory TriageResponseDto.fromJson(Map<String, dynamic> json) {
    final syms = json['symptoms'];
    final diffs = json['differentials'];
    final scores = json['match_scores'];

    // differentials may be [{diagnosis, score}] objects (new) or plain strings
    // (legacy emergency branch). Both are handled gracefully.
    List<DifferentialDto> parsedDiffs = const [];
    if (diffs is List) {
      parsedDiffs = diffs.map((e) {
        if (e is Map<String, dynamic>) return DifferentialDto.fromJson(e);
        return DifferentialDto(diagnosis: e.toString(), score: 0.0);
      }).toList();
    }

    Map<String, double>? parsedScores;
    if (scores is Map) {
      parsedScores = scores.map(
        (k, v) => MapEntry(k.toString(), ((v as num?) ?? 0).toDouble()),
      );
    }

    return TriageResponseDto(
      sessionId:   json['sessionId'] as String?,
      status:      (json['status'] as String?) ?? 'looping',
      responseText:(json['response_text'] as String?) ?? '...',
      symptoms:    syms is List ? syms.map((e) => e.toString()).toList() : const [],
      differentials: parsedDiffs,
      matchScores: parsedScores,
      specialty:   json['specialty'] as String?,
      urgency:     json['urgency'] as String?,
      book:        (json['book'] as bool?) ?? false,
      bookSpecialty: json['book_specialty'] as String?,
    );
  }
}
