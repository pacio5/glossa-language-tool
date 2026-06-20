import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/features/editor/domain/suggestion_localizer.dart';
import 'package:glossa/features/editor/model/editor_models.dart';

Suggestion _s(
  String id,
  String original, {
  SuggestionStatus status = SuggestionStatus.open,
  SuggestionCategory category = SuggestionCategory.grammar,
}) {
  return Suggestion(
    id: id,
    category: category,
    severity: Severity.error,
    original: original,
    replacement: '$original!',
    explanation: '',
    status: status,
  );
}

void main() {
  group('SuggestionLocalizer', () {
    test('locates the string regardless of the model offsets', () {
      const text = 'the black cat';
      final located = SuggestionLocalizer.locate(text, [_s('a', 'black')]);

      expect(located, hasLength(1));
      expect(located.first.start, 4);
      expect(located.first.end, 9);
    });

    test('multiple occurrences: anchors in document order', () {
      const text = 'no no no';
      final located = SuggestionLocalizer.locate(text, [
        _s('a', 'no'),
        _s('b', 'no'),
      ]);

      expect(located.map((l) => l.start), [0, 3]);
    });

    test('ignores items no longer present in the text', () {
      const text = 'edited text';
      final located = SuggestionLocalizer.locate(text, [_s('a', 'absent')]);

      expect(located, isEmpty);
    });

    test('considers only the open items', () {
      const text = 'one two three';
      final located = SuggestionLocalizer.locate(text, [
        _s('a', 'one', status: SuggestionStatus.accepted),
        _s('b', 'two', status: SuggestionStatus.rejected),
        _s('c', 'three'),
      ]);

      expect(located.map((l) => l.suggestion.id), ['c']);
    });

    test('discards overlapping spans', () {
      const text = 'abcdef';
      final located = SuggestionLocalizer.locate(text, [
        _s('a', 'abcd'),
        _s('b', 'bcde'),
      ]);

      // The second overlaps the first → only one is kept.
      expect(located, hasLength(1));
    });
  });
}
