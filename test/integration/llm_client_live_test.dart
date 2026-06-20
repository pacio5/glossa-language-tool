@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/core/llm/llm_client.dart';
import 'package:glossa/core/llm/llm_models.dart';
import 'package:glossa/features/settings/model/app_settings.dart';

/// Integration test against a real OpenAI-compatible endpoint.
/// Runs only if `LLM_LIVE_ENDPOINT` is set, otherwise it auto-skips:
///
///   LLM_LIVE_ENDPOINT=http://127.0.0.1:8080 \
///   LLM_LIVE_MODEL=unsloth/gemma-4-E2B-it-GGUF:UD-Q4_K_XL \
///   flutter test test/integration/llm_client_live_test.dart
void main() {
  final endpoint = Platform.environment['LLM_LIVE_ENDPOINT'];
  final model = Platform.environment['LLM_LIVE_MODEL'] ?? '';
  final skip = endpoint == null
      ? 'Set LLM_LIVE_ENDPOINT to run the live tests.'
      : null;

  group('LlmClient (live)', () {
    test('testConnection() responds ok', () async {
      final client = LlmClient();
      addTearDown(client.dispose);

      final result = await client.testConnection(
        AppSettings(endpointUrl: endpoint!, model: model),
      );

      expect(result.ok, isTrue, reason: result.detail);
    });

    test('chat() returns a non-empty response', () async {
      final client = LlmClient();
      addTearDown(client.dispose);

      final reply = await client.chat(
        AppSettings(endpointUrl: endpoint!, model: model),
        const [ChatMessage('user', 'Reply only with: hello')],
        maxTokens: 16,
      );

      expect(reply.trim(), isNotEmpty);
    });
  }, skip: skip);
}
