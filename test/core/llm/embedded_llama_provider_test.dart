import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/core/llm/embedded_llama_provider.dart';
import 'package:glossa/core/llm/llm_models.dart';
import 'package:glossa/core/llm/model_manager.dart';
import 'package:glossa/features/settings/model/app_settings.dart';

/// ModelManager reporting nothing downloaded; never touches a filesystem.
/// Enough to exercise the provider's pre-engine guard paths.
class _StubModelManager implements ModelManager {
  @override
  bool get supported => true;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<ModelStatus> statusOf(String id) async =>
      const ModelStatus(DownloadState.absent);

  @override
  Future<Map<String, ModelStatus>> statuses() async => {};

  @override
  Future<void> download(String id) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  Future<String> loadTarget(String id) async =>
      throw const ModelException('not downloaded');
}

void main() {
  group('EmbeddedLlamaProvider', () {
    test('chat with no model selected throws before creating the engine', () {
      final provider = EmbeddedLlamaProvider(
        models: _StubModelManager(),
        // Engine must never be created on this path.
        engineFactory: () => throw StateError('engine must stay lazy'),
      );

      expect(
        () => provider.chat(
          const AppSettings(llmMode: LlmMode.embedded),
          const [ChatMessage('user', 'hi')],
        ),
        throwsA(isA<LlmException>()),
      );
    });

    test('testConnection without a selected model is not ok', () async {
      final provider = EmbeddedLlamaProvider(
        models: _StubModelManager(),
        engineFactory: () => throw StateError('engine must stay lazy'),
      );

      final result = await provider.testConnection(
        const AppSettings(llmMode: LlmMode.embedded),
      );

      expect(result.ok, isFalse);
      expect(result.message, 'No model selected');
    });

    test('testConnection when the model is not downloaded is not ok', () async {
      final provider = EmbeddedLlamaProvider(
        models: _StubModelManager(),
        engineFactory: () => throw StateError('engine must stay lazy'),
      );

      final result = await provider.testConnection(
        const AppSettings(
          llmMode: LlmMode.embedded,
          localModelId: 'qwen2.5-0.5b-instruct',
        ),
      );

      expect(result.ok, isFalse);
      expect(result.message, 'Not downloaded');
    });
  });
}
