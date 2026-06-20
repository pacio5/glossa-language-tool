import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/core/llm/llm_client.dart';
import 'package:glossa/core/llm/llm_models.dart';

void main() {
  group('chatCompletionsUri normalizes the endpoint', () {
    test('adds /v1/chat/completions to a bare base', () {
      expect(
        LlmClient.chatCompletionsUri('http://localhost:11434').toString(),
        'http://localhost:11434/v1/chat/completions',
      );
    });

    test('adds only /chat/completions if it ends with /v1', () {
      expect(
        LlmClient.chatCompletionsUri('http://localhost:11434/v1').toString(),
        'http://localhost:11434/v1/chat/completions',
      );
    });

    test('leaves an already complete path unchanged', () {
      expect(
        LlmClient.chatCompletionsUri(
          'https://api.openai.com/v1/chat/completions',
        ).toString(),
        'https://api.openai.com/v1/chat/completions',
      );
    });

    test('adds the http scheme if missing and ignores trailing slashes', () {
      expect(
        LlmClient.chatCompletionsUri('localhost:11434/v1/').toString(),
        'http://localhost:11434/v1/chat/completions',
      );
    });

    test('empty URL throws an exception', () {
      expect(
        () => LlmClient.chatCompletionsUri('  '),
        throwsA(isA<LlmException>()),
      );
    });
  });
}
