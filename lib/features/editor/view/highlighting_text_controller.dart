import 'package:flutter/material.dart';
import 'package:glossa/features/editor/model/editor_models.dart';

/// Controller for an editable text field that paints the item underlines
/// over the spans [start, end). It is the idiomatic Flutter approach for
/// inline styling of an editor (override of [buildTextSpan]).
class HighlightingTextController extends TextEditingController {
  HighlightingTextController({super.text});

  List<LocatedSuggestion> _highlights = const [];
  String? _focusedId;

  /// Updates the spans to highlight without touching the text.
  void setHighlights(List<LocatedSuggestion> highlights, {String? focusedId}) {
    _highlights = highlights;
    _focusedId = focusedId;
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    final base = style ?? const TextStyle();
    final value = text;
    if (_highlights.isEmpty) return TextSpan(text: value, style: base);

    // Walk the text left-to-right, alternating plain spans (text between
    // highlights) with styled spans (the underlined items). `cursor` tracks how
    // far we have emitted; clamps guard against stale spans after fast edits.
    final sorted = [..._highlights]..sort((a, b) => a.start.compareTo(b.start));
    final spans = <InlineSpan>[];
    final length = value.length;
    var cursor = 0;

    for (final h in sorted) {
      final start = h.start.clamp(0, length);
      final end = h.end.clamp(0, length);
      if (start < cursor || start >= end) continue; // overlap/invalid

      // Plain text segment before this highlight.
      if (start > cursor) {
        spans.add(TextSpan(text: value.substring(cursor, start), style: base));
      }

      final color = h.suggestion.category.color;
      final focused = h.suggestion.id == _focusedId;
      spans.add(
        TextSpan(
          text: value.substring(start, end),
          style: base.copyWith(
            decoration: TextDecoration.underline,
            decorationColor: color,
            decorationStyle: h.suggestion.severity.underlineStyle,
            decorationThickness: 2,
            backgroundColor: focused ? color.withValues(alpha: 0.16) : null,
          ),
        ),
      );
      cursor = end;
    }

    if (cursor < length) {
      spans.add(TextSpan(text: value.substring(cursor), style: base));
    }
    return TextSpan(style: base, children: spans);
  }
}
