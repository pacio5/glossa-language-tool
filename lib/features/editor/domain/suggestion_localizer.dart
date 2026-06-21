import 'package:glossa/features/editor/model/editor_models.dart';

/// Re-localizes in the text the `original` strings of the still-open items.
///
/// The offsets returned by the model are unreliable (§2 of the project):
/// only the `original` string is trusted and is found again app-side.
/// Resolution happens **in document order**, so multiple occurrences of the
/// same string are anchored to different positions: each item starts
/// searching from the end of the previous item.
class SuggestionLocalizer {
  const SuggestionLocalizer._();

  static List<LocatedSuggestion> locate(
    String text,
    List<Suggestion> suggestions,
  ) {
    final located = <LocatedSuggestion>[];
    var searchFrom = 0;

    for (final s in suggestions) {
      if (s.status != SuggestionStatus.open || s.original.isEmpty) continue;

      var index = text.indexOf(s.original, searchFrom);
      if (index < 0) {
        // Not found ahead of the cursor: the item is out of order relative to
        // the text, so retry from the start. If it's still missing it is no
        // longer present (edited/deleted) and is discarded.
        index = text.indexOf(s.original);
        if (index < 0) continue;
      }

      located.add(
        LocatedSuggestion(
          suggestion: s,
          start: index,
          end: index + s.original.length,
        ),
      );
      searchFrom = index + s.original.length;
    }

    located.sort((a, b) => a.start.compareTo(b.start));
    return _dropOverlaps(located);
  }

  /// Removes overlapping spans (keeps the first in position order), so the
  /// underline painting stays consistent.
  static List<LocatedSuggestion> _dropOverlaps(List<LocatedSuggestion> sorted) {
    final out = <LocatedSuggestion>[];
    var lastEnd = -1;
    for (final l in sorted) {
      if (l.start < lastEnd) continue;
      out.add(l);
      lastEnd = l.end;
    }
    return out;
  }
}
