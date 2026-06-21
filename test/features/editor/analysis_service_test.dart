import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/core/llm/llm_client.dart';
import 'package:glossa/features/editor/domain/analysis_service.dart';
import 'package:glossa/features/editor/model/editor_models.dart';
import 'package:glossa/features/settings/model/app_settings.dart';
import 'package:glossa/features/settings/model/prompt_templates.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

AnalysisService _serviceReturning(String content) {
  return AnalysisService(
    client: LlmClient(
      httpClient: MockClient((_) async {
        return http.Response(
          '{"choices":[{"message":{"content":${_jsonString(content)}}}]}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    ),
  );
}

// Encodes a string as a JSON literal (with quotes and escapes).
String _jsonString(String s) {
  final escaped = s
      .replaceAll(r'\', r'\\')
      .replaceAll('"', r'\"')
      .replaceAll('\n', r'\n');
  return '"$escaped"';
}

const _settings = AppSettings(endpointUrl: 'http://x/v1');

void main() {
  group('AnalysisService', () {
    test('chunked analysis caches unchanged paragraphs (§7)', () async {
      var requests = 0;
      final service = AnalysisService(
        client: LlmClient(
          httpClient: MockClient((req) async {
            requests++;
            return http.Response(
              r'{"choices":[{"message":{"content":"{\"items\":[]}"}}]}',
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        ),
      );
      const text = 'First line.\nSecond line.\nThird line.';

      await service.analyze(
        settings: _settings,
        text: text,
        mode: EditorMode.grammar,
        templates: PromptTemplates.defaults,
      );
      expect(requests, 3, reason: 'one call per paragraph');

      // Same text again → all cached, no new calls.
      await service.analyze(
        settings: _settings,
        text: text,
        mode: EditorMode.grammar,
        templates: PromptTemplates.defaults,
      );
      expect(requests, 3, reason: 'unchanged paragraphs are cached');

      // Change one paragraph → only that one is re-analyzed.
      await service.analyze(
        settings: _settings,
        text: 'First line.\nSecond line CHANGED.\nThird line.',
        mode: EditorMode.grammar,
        templates: PromptTemplates.defaults,
      );
      expect(requests, 4, reason: 'only the edited paragraph hits the LLM');
    });

    test(
      'switching model re-runs the analysis (cache is per-backend)',
      () async {
        var requests = 0;
        final service = AnalysisService(
          client: LlmClient(
            httpClient: MockClient((req) async {
              requests++;
              return http.Response(
                r'{"choices":[{"message":{"content":"{\"items\":[]}"}}]}',
                200,
                headers: {'content-type': 'application/json'},
              );
            }),
          ),
        );
        const a = AppSettings(endpointUrl: 'http://x/v1', model: 'model-a');
        const b = AppSettings(endpointUrl: 'http://x/v1', model: 'model-b');

        await service.analyze(
          settings: a,
          text: 'One line.',
          mode: EditorMode.grammar,
          templates: PromptTemplates.defaults,
        );
        expect(requests, 1);

        // Same text, different model → must hit the LLM again, not the cache.
        await service.analyze(
          settings: b,
          text: 'One line.',
          mode: EditorMode.grammar,
          templates: PromptTemplates.defaults,
        );
        expect(requests, 2, reason: 'a different model is a cache miss');
      },
    );

    test('extracts the JSON even if wrapped in prose and fences', () async {
      const reply =
          'Here is the result:\n```json\n'
          '{"items":[{"original":"teh","replacement":"the",'
          '"severity":"error","explanation":"typo"}]}\n```\nDone.';
      final service = _serviceReturning(reply);

      final out = await service.analyze(
        settings: _settings,
        text: 'teh cat',
        mode: EditorMode.grammar,
        templates: PromptTemplates.defaults,
      );

      expect(out, hasLength(1));
      expect(out.first.original, 'teh');
      expect(out.first.replacement, 'the');
      expect(out.first.severity, Severity.error);
    });

    test('forces the category from the active mode', () async {
      const reply =
          '{"items":[{"original":"x","replacement":"y",'
          '"severity":"warning","explanation":""}]}';
      final service = _serviceReturning(reply);

      final out = await service.analyze(
        settings: _settings,
        text: 'x',
        mode: EditorMode.synonyms,
        templates: PromptTemplates.defaults,
      );

      expect(out.first.category, SuggestionCategory.variety);
    });

    test(
      'unknown severity → suggestion; empty replacement → original',
      () async {
        const reply = '{"items":[{"original":"sentence","severity":"dunno"}]}';
        final service = _serviceReturning(reply);

        final out = await service.analyze(
          settings: _settings,
          text: 'a sentence',
          mode: EditorMode.advice,
          templates: PromptTemplates.defaults,
        );

        expect(out.first.severity, Severity.suggestion);
        expect(out.first.replacement, 'sentence');
      },
    );

    test('empty list when the text is empty (no call)', () async {
      final service = _serviceReturning('{"items":[]}');

      final out = await service.analyze(
        settings: _settings,
        text: '   ',
        mode: EditorMode.grammar,
        templates: PromptTemplates.defaults,
      );

      expect(out, isEmpty);
    });

    test('translate targets the requested language', () async {
      var sentBody = '';
      final service = AnalysisService(
        client: LlmClient(
          httpClient: MockClient((req) async {
            sentBody = req.body;
            return http.Response(
              '{"choices":[{"message":{"content":"hola"}}]}',
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        ),
      );

      final out = await service.translate(
        settings: _settings,
        text: 'hello',
        from: '',
        to: 'Spanish',
      );

      expect(out, 'hola');
      expect(sentBody, contains('Spanish'));
    });

    test('uses the custom prompt instruction in the request', () async {
      var sentBody = '';
      final service = AnalysisService(
        client: LlmClient(
          httpClient: MockClient((req) async {
            sentBody = req.body;
            return http.Response(
              r'{"choices":[{"message":{"content":"{\"items\":[]}"}}]}',
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        ),
      );

      await service.analyze(
        settings: _settings,
        text: 'some text',
        mode: EditorMode.grammar,
        templates: const PromptTemplates(grammar: 'CUSTOM_GRAMMAR_RULE'),
      );

      expect(sentBody, contains('CUSTOM_GRAMMAR_RULE'));
    });
  });
}
