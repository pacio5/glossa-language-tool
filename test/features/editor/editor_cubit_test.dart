import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/core/llm/llm_client.dart';
import 'package:glossa/features/editor/cubit/editor_cubit.dart';
import 'package:glossa/features/editor/domain/analysis_service.dart';
import 'package:glossa/features/editor/model/editor_models.dart';
import 'package:glossa/features/settings/model/app_settings.dart';
import 'package:glossa/features/settings/model/prompt_templates.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

AnalysisService _analysisReturning(List<Map<String, String>> items) {
  return _analysisWithContent(jsonEncode({'items': items}));
}

/// Analysis whose model always responds with [content] as text.
AnalysisService _analysisWithContent(String content) {
  final client = LlmClient(
    httpClient: MockClient((_) async {
      return http.Response(
        jsonEncode({
          'choices': [
            {
              'message': {'content': content},
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
  return AnalysisService(client: client);
}

const _text = 'We should of sended it';

const _suggestions = [
  Suggestion(
    id: 'g1',
    category: SuggestionCategory.grammar,
    severity: Severity.error,
    original: 'should of',
    replacement: 'should have',
    explanation: '',
  ),
  Suggestion(
    id: 'g2',
    category: SuggestionCategory.grammar,
    severity: Severity.error,
    original: 'sended',
    replacement: 'sent',
    explanation: '',
  ),
  Suggestion(
    id: 'a1',
    category: SuggestionCategory.advice,
    severity: Severity.suggestion,
    original: 'it',
    replacement: 'it',
    explanation: '',
  ),
];

EditorCubit _cubit({AnalysisService? analysis}) => EditorCubit(
  analysisService: analysis ?? _analysisReturning(const []),
  initialText: _text,
  initialSuggestions: _suggestions,
);

void main() {
  group('EditorCubit', () {
    test('locates the open items in the initial state', () {
      final c = _cubit();
      expect(c.state.located, hasLength(3));
    });

    test('score: 100 minus the weights, advice excluded', () {
      final c = _cubit();
      // two grammar errors (7+7) open, advice has no effect → 100-14 = 86
      expect(c.state.score, 86);
    });

    test('accept applies the replacement and raises the score', () {
      final c = _cubit()..accept('g1');

      expect(c.state.text, 'We should have sended it');
      expect(c.state.score, 93); // removed an error worth 7
      final ids = c.state.located.map((l) => l.suggestion.id);
      expect(ids, isNot(contains('g1')));
    });

    test('the offsets hold after a text edit', () {
      // The user inserts text at the head: the spans re-localize.
      final c = _cubit()..onTextChanged('Note: $_text');

      final sended = c.state.located.firstWhere(
        (l) => l.suggestion.id == 'g2',
      );
      expect(c.state.text.substring(sended.start, sended.end), 'sended');
    });

    test('reject removes the item from located without touching the text', () {
      final c = _cubit()..reject('g2');

      expect(c.state.text, _text);
      final ids = c.state.located.map((l) => l.suggestion.id);
      expect(ids, isNot(contains('g2')));
    });

    test('setMode filters the visible items by category', () {
      final c = _cubit()..setMode(EditorMode.advice);

      expect(c.state.visible.map((l) => l.suggestion.id), ['a1']);
    });

    test('summarize populates the summary', () {
      final c = _cubit(analysis: _analysisWithContent('Short summary.'))
        ..setMode(EditorMode.summary);

      return c
          .summarize(
            const AppSettings(endpointUrl: 'http://x/v1'),
            PromptTemplates.defaults,
          )
          .then((
            _,
          ) {
            expect(c.state.summary, 'Short summary.');
            expect(c.state.analyzing, isFalse);
          });
    });

    test('insertSummary appends the summary at the end of the text', () {
      final c = _cubit(analysis: _analysisWithContent('SUM'))
        ..setMode(EditorMode.summary);

      return c
          .summarize(
            const AppSettings(endpointUrl: 'http://x/v1'),
            PromptTemplates.defaults,
          )
          .then((
            _,
          ) {
            c.insertSummary();
            expect(c.state.text.endsWith('SUM'), isTrue);
          });
    });

    test('transform prepares preview and applyPreview replaces the text', () {
      final c = _cubit(analysis: _analysisWithContent('Transformed text.'))
        ..setMode(EditorMode.freeform);

      return c
          .transform(
            const AppSettings(endpointUrl: 'http://x/v1'),
            'formal',
            PromptTemplates.defaults,
          )
          .then((_) {
            expect(c.state.preview, 'Transformed text.');
            c.applyPreview();
            expect(c.state.text, 'Transformed text.');
            expect(c.state.preview, isNull);
          });
    });

    test('translate populates translation; applyTranslation replaces text', () {
      final c = _cubit(analysis: _analysisWithContent('Hola mundo'))
        ..setMode(EditorMode.translate);

      return c
          .translate(
            const AppSettings(endpointUrl: 'http://x/v1'),
            '',
            'Spanish',
          )
          .then((_) {
            expect(c.state.translation, 'Hola mundo');
            c.applyTranslation();
            expect(c.state.text, 'Hola mundo');
          });
    });

    test('a rejected item does not reappear on a re-analysis (memory §7)', () {
      final analysis = _analysisReturning(const [
        {
          'original': 'sended',
          'replacement': 'sent',
          'severity': 'error',
          'explanation': '',
        },
      ]);
      // g2 is exactly "sended" → "sent": rejecting it stores the signature.
      final c = _cubit(analysis: analysis)..reject('g2');

      return c
          .analyze(
            const AppSettings(endpointUrl: 'http://x/v1'),
            PromptTemplates.defaults,
          )
          .then((_) {
            expect(
              c.state.suggestions.any((s) => s.original == 'sended'),
              isFalse,
            );
          });
    });

    test('manual analyze (resetMemory) recovers a wrongly rejected item', () {
      final analysis = _analysisReturning(const [
        {
          'original': 'sended',
          'replacement': 'sent',
          'severity': 'error',
          'explanation': '',
        },
      ]);
      final c = _cubit(analysis: analysis)..reject('g2');

      return c
          .analyze(
            const AppSettings(endpointUrl: 'http://x/v1'),
            PromptTemplates.defaults,
            resetMemory: true,
          )
          .then((_) {
            expect(
              c.state.suggestions.any((s) => s.original == 'sended'),
              isTrue,
            );
          });
    });

    test('analyze replaces the active category items and locates them', () {
      final analysis = _analysisReturning(const [
        {
          'original': 'sended',
          'replacement': 'sent',
          'severity': 'error',
          'explanation': 'irregular past',
        },
      ]);
      final c = _cubit(analysis: analysis);

      return c
          .analyze(
            const AppSettings(endpointUrl: 'http://x/v1'),
            PromptTemplates.defaults,
          )
          .then((_) {
            // The previous grammar items are replaced by the new ones; advice
            // remains.
            final grammar = c.state.suggestions.where(
              (s) => s.category == SuggestionCategory.grammar,
            );
            expect(grammar, hasLength(1));
            expect(grammar.first.original, 'sended');
            expect(c.state.analyzing, isFalse);
            expect(
              c.state.located.any((l) => l.suggestion.original == 'sended'),
              isTrue,
            );
            // The advice item ('a1') is not touched by the grammar analysis.
            expect(
              c.state.suggestions.any((s) => s.id == 'a1'),
              isTrue,
            );
          });
    });
  });
}
