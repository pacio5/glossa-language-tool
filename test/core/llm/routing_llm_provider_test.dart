import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/core/llm/llm_models.dart';
import 'package:glossa/core/llm/llm_provider.dart';
import 'package:glossa/core/llm/routing_llm_provider.dart';
import 'package:glossa/features/settings/model/app_settings.dart';

/// Records which backend handled the call, by tag.
class _FakeProvider extends LlmProvider {
  _FakeProvider(this.tag);

  final String tag;

  @override
  Future<String> chat(
    AppSettings settings,
    List<ChatMessage> messages, {
    double temperature = 0.2,
    int? maxTokens,
    bool jsonMode = false,
  }) async => tag;

  @override
  Future<ConnectionResult> testConnection(AppSettings settings) async =>
      ConnectionResult(ok: true, message: tag);
}

void main() {
  group('RoutingLlmProvider', () {
    final remote = _FakeProvider('remote');
    final embedded = _FakeProvider('embedded');

    test('routes to remote in LlmMode.remote', () async {
      final router = RoutingLlmProvider(remote: remote, embedded: embedded);
      final out = await router.chat(
        const AppSettings(),
        const [ChatMessage('user', 'hi')],
      );
      expect(out, 'remote');
    });

    test('routes to embedded in LlmMode.embedded', () async {
      final router = RoutingLlmProvider(remote: remote, embedded: embedded);
      final out = await router.chat(
        const AppSettings(llmMode: LlmMode.embedded),
        const [ChatMessage('user', 'hi')],
      );
      expect(out, 'embedded');
    });

    test('embedded selected but not wired → chat throws LlmException', () {
      final router = RoutingLlmProvider(remote: remote);
      expect(
        () => router.chat(
          const AppSettings(llmMode: LlmMode.embedded),
          const [ChatMessage('user', 'hi')],
        ),
        throwsA(isA<LlmException>()),
      );
    });

    test('embedded selected but not wired → testConnection not ok', () async {
      final router = RoutingLlmProvider(remote: remote);
      final result = await router.testConnection(
        const AppSettings(llmMode: LlmMode.embedded),
      );
      expect(result.ok, isFalse);
    });
  });
}
