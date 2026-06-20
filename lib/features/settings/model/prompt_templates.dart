import 'package:equatable/equatable.dart';

/// User-editable prompt instructions, one per action. These are the "task"
/// parts of the prompts; the JSON envelope and the language rule stay fixed in
/// code (see `AnalysisService`) to keep parsing and language behavior safe.
class PromptTemplates extends Equatable {
  const PromptTemplates({
    this.grammar = _grammar,
    this.synonyms = _synonyms,
    this.advice = _advice,
    this.summary = _summary,
    this.transform = _transform,
  });

  factory PromptTemplates.fromJson(Map<String, dynamic> json) {
    String pick(String key, String fallback) {
      final value = json[key];
      return value is String && value.trim().isNotEmpty ? value : fallback;
    }

    return PromptTemplates(
      grammar: pick('grammar', _grammar),
      synonyms: pick('synonyms', _synonyms),
      advice: pick('advice', _advice),
      summary: pick('summary', _summary),
      transform: pick('transform', _transform),
    );
  }

  /// Instruction for the grammar/syntax mode.
  final String grammar;

  /// Instruction for the synonyms/repetitions mode.
  final String synonyms;

  /// Instruction for the advice mode.
  final String advice;

  /// Instruction for the summary mode (block output).
  final String summary;

  /// Instruction for the free-prompt transform mode (block output).
  final String transform;

  static const _grammar = 'Find ONLY grammar, spelling and syntax errors.';
  static const _synonyms =
      'Find repetitions and weak words; propose synonyms/alternatives.';
  static const _advice =
      'Give writing advice (clarity, tone, structure). These are not errors: '
      '"replacement" may equal "original".';
  static const _summary =
      "Summarize the user's text concisely. Reply ONLY with the summary, no "
      'preamble.';
  static const _transform =
      "Transform the user's text following the instruction. Reply ONLY with "
      'the transformed text, no explanations or quotes.';

  static const defaults = PromptTemplates();

  Map<String, dynamic> toJson() => {
    'grammar': grammar,
    'synonyms': synonyms,
    'advice': advice,
    'summary': summary,
    'transform': transform,
  };

  PromptTemplates copyWith({
    String? grammar,
    String? synonyms,
    String? advice,
    String? summary,
    String? transform,
  }) {
    return PromptTemplates(
      grammar: grammar ?? this.grammar,
      synonyms: synonyms ?? this.synonyms,
      advice: advice ?? this.advice,
      summary: summary ?? this.summary,
      transform: transform ?? this.transform,
    );
  }

  @override
  List<Object?> get props => [grammar, synonyms, advice, summary, transform];
}
