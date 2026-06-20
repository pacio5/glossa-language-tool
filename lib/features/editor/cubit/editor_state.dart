part of 'editor_cubit.dart';

class EditorState extends Equatable {
  const EditorState({
    required this.text,
    required this.mode,
    required this.suggestions,
    required this.located,
    required this.score,
    this.focusedId,
    this.analyzing = false,
    this.error,
    this.summary,
    this.preview,
    this.translation,
    this.rejectedKeys = const <String>{},
  });

  /// Current document text.
  final String text;

  /// Active mode (filters the category of items shown).
  final EditorMode mode;

  /// Master list of items with their status (open/accepted/rejected).
  final List<Suggestion> suggestions;

  /// Open items already re-localized in the current text (all categories).
  final List<LocatedSuggestion> located;

  /// Text score (0–100), computed app-side from the open items.
  final int score;

  /// Item currently highlighted (e.g. after a click on the text).
  final String? focusedId;

  /// True while an LLM analysis is in progress.
  final bool analyzing;

  /// Error message of the last analysis (null if none).
  final String? error;

  /// Generated summary (Summary mode), null if not yet produced.
  final String? summary;

  /// Transformation preview (Free prompt mode), null if absent.
  final String? preview;

  /// Translation output (Translate mode), null if not yet produced.
  final String? translation;

  /// Signatures of rejected items: decision memory, so a discarded item does
  /// not reappear on a re-analysis (§7).
  final Set<String> rejectedKeys;

  /// Items visible in the current mode.
  List<LocatedSuggestion> get visible =>
      located.where((l) => l.suggestion.category == mode.category).toList();

  EditorState copyWith({
    String? text,
    EditorMode? mode,
    List<Suggestion>? suggestions,
    List<LocatedSuggestion>? located,
    int? score,
    String? focusedId,
    bool clearFocus = false,
    bool? analyzing,
    String? error,
    bool clearError = false,
    String? summary,
    bool clearSummary = false,
    String? preview,
    bool clearPreview = false,
    String? translation,
    bool clearTranslation = false,
    Set<String>? rejectedKeys,
  }) {
    return EditorState(
      text: text ?? this.text,
      mode: mode ?? this.mode,
      suggestions: suggestions ?? this.suggestions,
      located: located ?? this.located,
      score: score ?? this.score,
      focusedId: clearFocus ? null : (focusedId ?? this.focusedId),
      analyzing: analyzing ?? this.analyzing,
      error: clearError ? null : (error ?? this.error),
      summary: clearSummary ? null : (summary ?? this.summary),
      preview: clearPreview ? null : (preview ?? this.preview),
      translation: clearTranslation ? null : (translation ?? this.translation),
      rejectedKeys: rejectedKeys ?? this.rejectedKeys,
    );
  }

  @override
  List<Object?> get props => [
    text,
    mode,
    suggestions,
    located,
    score,
    focusedId,
    analyzing,
    error,
    summary,
    preview,
    translation,
    rejectedKeys,
  ];
}
