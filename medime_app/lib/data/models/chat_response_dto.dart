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

/// Response from the on-prem triage engine (proxied via /chat/triage).
/// Plain class (no codegen) — keys mix camelCase (backend) + snake_case (engine).
class TriageResponseDto {
  final String? sessionId;
  final String status; // "looping" | "complete" | "emergency" | "assistant"
  final String responseText;
  final List<String> symptoms;
  final List<String> differentials;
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
    return TriageResponseDto(
      sessionId: json['sessionId'] as String?,
      status: (json['status'] as String?) ?? 'looping',
      responseText: (json['response_text'] as String?) ?? '...',
      symptoms: syms is List ? syms.map((e) => e.toString()).toList() : const [],
      differentials: diffs is List
          ? diffs.map((e) => e.toString()).toList()
          : const [],
      specialty: json['specialty'] as String?,
      urgency: json['urgency'] as String?,
      book: (json['book'] as bool?) ?? false,
      bookSpecialty: json['book_specialty'] as String?,
    );
  }
}
