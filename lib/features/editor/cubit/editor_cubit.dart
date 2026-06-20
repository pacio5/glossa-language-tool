import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:glossa/features/editor/domain/analysis_service.dart';
import 'package:glossa/features/editor/domain/suggestion_localizer.dart';
import 'package:glossa/features/editor/model/editor_models.dart';
import 'package:glossa/features/settings/model/app_settings.dart';
import 'package:glossa/features/settings/model/prompt_templates.dart';

part 'editor_state.dart';

/// Manages the editor text, items and score.
///
/// The real analysis comes from the [AnalysisService] (LLM). The mechanics
/// (re-localization, accept/reject, score, update after edits) are shared
/// with the initial seed data.
class EditorCubit extends Cubit<EditorState> {
  EditorCubit({
    required AnalysisService analysisService,
    String initialText = '',
    List<Suggestion> initialSuggestions = const [],
    EditorMode initialMode = EditorMode.grammar,
  }) : _analysis = analysisService,
       super(_rebuild(initialText, initialMode, initialSuggestions));

  final AnalysisService _analysis;

  /// Changes mode. Does not touch text/items, but resets the block state.
  void setMode(EditorMode mode) {
    if (mode == state.mode) return;
    emit(
      state.copyWith(
        mode: mode,
        clearFocus: true,
        clearSummary: true,
        clearPreview: true,
        clearTranslation: true,
        clearError: true,
      ),
    );
  }

  /// Analyzes the text in the current mode via LLM and merges the resulting
  /// items, replacing only those of the active category.
  ///
  /// [resetMemory] (manual "Analyze"): forgets the rejections of the current
  /// category, so a mistakenly rejected item can resurface if still valid.
  /// Auto re-check (typing) keeps the memory to avoid re-nagging (§7).
  Future<void> analyze(
    AppSettings settings,
    PromptTemplates templates, {
    bool resetMemory = false,
  }) async {
    if (state.analyzing) return;
    final category = state.mode.category;
    if (category == null) return;
    emit(state.copyWith(analyzing: true, clearError: true, clearFocus: true));
    try {
      final found = await _analysis.analyze(
        settings: settings,
        text: state.text,
        mode: state.mode,
        templates: templates,
      );
      final others = state.suggestions.where((s) => s.category != category);
      // On a manual analysis, clear this category's rejection memory.
      final prefix = '${category.name}|';
      final rejectedKeys = resetMemory
          ? state.rejectedKeys.where((k) => !k.startsWith(prefix)).toSet()
          : state.rejectedKeys;
      final fresh = found.where((s) => !rejectedKeys.contains(_key(s)));
      final merged = [...others, ...fresh];
      emit(
        _rebuild(
          state.text,
          state.mode,
          merged,
          rejectedKeys: rejectedKeys,
        ),
      );
    } on Object catch (e) {
      emit(state.copyWith(analyzing: false, error: e.toString()));
    }
  }

  /// Generates the text summary (Summary mode).
  Future<void> summarize(
    AppSettings settings,
    PromptTemplates templates,
  ) async {
    if (state.analyzing) return;
    emit(state.copyWith(analyzing: true, clearError: true, clearSummary: true));
    try {
      final summary = await _analysis.summarize(
        settings: settings,
        text: state.text,
        templates: templates,
      );
      emit(state.copyWith(analyzing: false, summary: summary));
    } on Object catch (e) {
      emit(state.copyWith(analyzing: false, error: e.toString()));
    }
  }

  /// Transforms the text following an instruction and prepares the preview.
  Future<void> transform(
    AppSettings settings,
    String instruction,
    PromptTemplates templates,
  ) async {
    if (state.analyzing || instruction.trim().isEmpty) return;
    emit(state.copyWith(analyzing: true, clearError: true, clearPreview: true));
    try {
      final preview = await _analysis.transform(
        settings: settings,
        text: state.text,
        instruction: instruction,
        templates: templates,
      );
      emit(state.copyWith(analyzing: false, preview: preview));
    } on Object catch (e) {
      emit(state.copyWith(analyzing: false, error: e.toString()));
    }
  }

  /// Translates the text from [from] (empty = auto-detected) into [to].
  Future<void> translate(
    AppSettings settings,
    String from,
    String to,
  ) async {
    if (state.analyzing) return;
    emit(
      state.copyWith(analyzing: true, clearError: true, clearTranslation: true),
    );
    try {
      final translation = await _analysis.translate(
        settings: settings,
        text: state.text,
        from: from,
        to: to,
      );
      emit(state.copyWith(analyzing: false, translation: translation));
    } on Object catch (e) {
      emit(state.copyWith(analyzing: false, error: e.toString()));
    }
  }

  /// Replaces the whole text with the current translation.
  void applyTranslation() {
    final translation = state.translation;
    if (translation == null || translation.isEmpty) return;
    emit(_rebuildKeep(translation, state.suggestions));
  }

  /// Applies the transformation preview: replaces the whole text.
  void applyPreview() {
    final preview = state.preview;
    if (preview == null) return;
    emit(_rebuildKeep(preview, state.suggestions));
  }

  /// Discards the transformation preview.
  void cancelPreview() => emit(state.copyWith(clearPreview: true));

  /// Appends the summary at the end of the document.
  void insertSummary() {
    final summary = state.summary;
    if (summary == null || summary.isEmpty) return;
    emit(_rebuildKeep('${state.text}\n\n$summary', state.suggestions));
  }

  /// Replaces the whole text and starts fresh (no items, no memory). Used to
  /// load the demo sample, which is then analyzed live.
  void loadText(String text) => emit(_rebuild(text, state.mode, const []));

  /// The text changed (typing): open items are re-localized.
  void onTextChanged(String text) {
    if (text == state.text) return;
    emit(_rebuildKeep(text, state.suggestions));
  }

  /// Accepts an item: applies the replacement in the text and marks it
  /// accepted.
  void accept(String id) {
    final loc = _locatedFor(id);
    var text = state.text;
    if (loc != null && loc.suggestion.hasReplacement) {
      text = text.replaceRange(loc.start, loc.end, loc.suggestion.replacement);
    }
    final updated = _withStatus(id, SuggestionStatus.accepted);
    emit(_rebuildKeep(text, updated));
  }

  /// Rejects an item: hides it and remembers its signature (it won't return).
  void reject(String id) {
    final target = _locatedFor(id)?.suggestion;
    final rejectedKeys = target == null
        ? state.rejectedKeys
        : {...state.rejectedKeys, _key(target)};
    emit(
      _rebuild(
        state.text,
        state.mode,
        _withStatus(id, SuggestionStatus.rejected),
        rejectedKeys: rejectedKeys,
      ),
    );
  }

  /// Highlights an item by id (e.g. click on a card).
  void focusById(String id) => emit(state.copyWith(focusedId: id));

  /// Highlights the item covering the given offset (e.g. click on the text).
  /// Returns the id found, or null.
  String? focusAtOffset(int offset) {
    for (final l in state.located) {
      if (l.suggestion.category != state.mode.category) continue;
      if (offset >= l.start && offset <= l.end) {
        emit(state.copyWith(focusedId: l.suggestion.id));
        return l.suggestion.id;
      }
    }
    if (state.focusedId != null) emit(state.copyWith(clearFocus: true));
    return null;
  }

  LocatedSuggestion? _locatedFor(String id) {
    for (final l in state.located) {
      if (l.suggestion.id == id) return l;
    }
    return null;
  }

  List<Suggestion> _withStatus(String id, SuggestionStatus status) {
    return [
      for (final s in state.suggestions)
        if (s.id == id) s.copyWith(status: status) else s,
    ];
  }

  /// Signature of an item for the decision memory (category + texts).
  static String _key(Suggestion s) =>
      '${s.category.name}|${s.original}|${s.replacement}';

  /// Like `_rebuild`, but preserves the decision memory of the current state.
  EditorState _rebuildKeep(
    String text,
    List<Suggestion> suggestions, {
    String? focusedId,
  }) {
    return _rebuild(
      text,
      state.mode,
      suggestions,
      focusedId: focusedId,
      rejectedKeys: state.rejectedKeys,
    );
  }

  static EditorState _rebuild(
    String text,
    EditorMode mode,
    List<Suggestion> suggestions, {
    String? focusedId,
    Set<String> rejectedKeys = const <String>{},
  }) {
    final located = SuggestionLocalizer.locate(text, suggestions);
    return EditorState(
      text: text,
      mode: mode,
      suggestions: suggestions,
      located: located,
      score: _score(located),
      focusedId: focusedId,
      rejectedKeys: rejectedKeys,
    );
  }

  /// Deterministic score (§6): 100 minus the sum of the weights of the open
  /// items. Advice (advice category) does not affect the score.
  static int _score(List<LocatedSuggestion> located) {
    var penalty = 0;
    for (final l in located) {
      if (l.suggestion.category == SuggestionCategory.advice) continue;
      penalty += l.suggestion.severity.penalty;
    }
    return (100 - penalty).clamp(0, 100);
  }
}
