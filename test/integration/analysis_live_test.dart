@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/core/llm/llm_client.dart';
import 'package:glossa/features/editor/domain/analysis_service.dart';
import 'package:glossa/features/editor/model/editor_models.dart';
import 'package:glossa/features/settings/model/app_settings.dart';
import 'package:glossa/features/settings/model/prompt_templates.dart';

/// Verifies that the real analysis produces valid JSON and locatable items.
/// Run with the local endpoint:
///
///   LLM_LIVE_ENDPOINT=http://127.0.0.1:8080 \
///   LLM_LIVE_MODEL=unsloth/gemma-4-E2B-it-GGUF:UD-Q4_K_XL \
///   flutter test test/integration/analysis_live_test.dart
void main() {
  final endpoint = Platform.environment['LLM_LIVE_ENDPOINT'];
  final model = Platform.environment['LLM_LIVE_MODEL'] ?? '';
  final skip = endpoint == null
      ? 'Set LLM_LIVE_ENDPOINT to run the live tests.'
      : null;

  group('AnalysisService (live)', () {
    test('grammar: valid JSON and "original" present in the text', () async {
      final service = AnalysisService(client: LlmClient());
      const text =
          'Yesterday me and my brother goed to the market and buyed '
          'three very good red apples.';

      final items = await service.analyze(
        settings: AppSettings(endpointUrl: endpoint!, model: model),
        text: text,
        mode: EditorMode.grammar,
        templates: PromptTemplates.defaults,
      );

      // Each "original" must be findable in the text (key requirement).
      for (final s in items) {
        expect(
          text.contains(s.original),
          isTrue,
          reason: '"${s.original}" is not a substring of the text',
        );
      }
    });
  }, skip: skip);
}
