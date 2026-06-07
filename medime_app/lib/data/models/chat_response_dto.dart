import 'package:freezed_annotation/freezed_annotation.dart';

part 'chat_response_dto.freezed.dart';
part 'chat_response_dto.g.dart';

@freezed
class ChatResponseDto with _$ChatResponseDto {
  const factory ChatResponseDto({
    String? sessionId,
    String? response,
  }) = _ChatResponseDto;

  factory ChatResponseDto.fromJson(Map<String, dynamic> json) =>
      _$ChatResponseDtoFromJson(json);
}

/// Response from the on-prem triage engine (proxied via /chat/triage).
/// Plain class (no codegen) — keys mix camelCase (backend) + snake_case (engine).
class TriageResponseDto {
  final String? sessionId;
  final String status; // "looping" | "complete" | "emergency"
  final String responseText;
  final List<String> differentials;
  final String? specialty;
  final String? urgency;

  const TriageResponseDto({
    this.sessionId,
    required this.status,
    required this.responseText,
    this.differentials = const [],
    this.specialty,
    this.urgency,
  });

  bool get isEmergency => status == 'emergency';
  bool get isComplete => status == 'complete';

  factory TriageResponseDto.fromJson(Map<String, dynamic> json) {
    final diffs = json['differentials'];
    return TriageResponseDto(
      sessionId: json['sessionId'] as String?,
      status: (json['status'] as String?) ?? 'looping',
      responseText: (json['response_text'] as String?) ?? '...',
      differentials: diffs is List
          ? diffs.map((e) => e.toString()).toList()
          : const [],
      specialty: json['specialty'] as String?,
      urgency: json['urgency'] as String?,
    );
  }
}
