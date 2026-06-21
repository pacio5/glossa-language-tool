@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/core/llm/embedded_llama_provider.dart';
import 'package:glossa/core/llm/llm_models.dart';
import 'package:glossa/core/llm/model_catalog.dart';
import 'package:glossa/core/llm/model_manager.dart';
import 'package:glossa/features/settings/model/app_settings.dart';
import 'package:http/http.dart' as http;
import 'package:llamadart/llamadart.dart' as llama;

/// Real end-to-end check of the in-app (llamadart) backend: downloads the
/// smallest catalog model and runs an inference. Heavy (network + CPU + RAM),
/// so it is gated behind an env var and not part of the normal suite.
///
/// Run with:
///   RUN_EMBEDDED_LIVE=1 flutter test test/integration/embedded_live_test.dart \
///     --timeout=none
void main() {
  final enabled = Platform.environment['RUN_EMBEDDED_LIVE'] == '1';

  group(
    'EmbeddedLlamaProvider (live)',
    skip: enabled ? false : 'set RUN_EMBEDDED_LIVE=1 to run',
    () {
      const modelId = 'qwen2.5-0.5b-instruct';
      final model = catalogModelById(modelId)!;
      final dir = Directory('${Directory.systemTemp.path}/glossa_models');
      final file = File('${dir.path}/${model.fileName}');

      test('native backend loads in flutter test', () async {
        final engine = llama.LlamaEngine(llama.LlamaBackend());
        final name = await engine.getBackendName();
        stdout.writeln('llamadart backend: $name');
        expect(name, isNotEmpty);
        await engine.dispose();
      });

      test('download the model (skipped if already present)', () async {
        if (file.existsSync() && await file.length() > 1024 * 1024) {
          stdout.writeln('Reusing ${file.path} (${await file.length()} bytes)');
          return;
        }
        if (!dir.existsSync()) dir.createSync(recursive: true);
        final part = File('${file.path}.part');
        final req = http.Request('GET', Uri.parse(model.url));
        final resp = await http.Client().send(req);
        expect(resp.statusCode, inInclusiveRange(200, 299));
        final total = resp.contentLength ?? model.sizeBytes;
        var received = 0;
        var lastPct = -1;
        final sink = part.openWrite();
        await for (final chunk in resp.stream) {
          received += chunk.length;
          sink.add(chunk);
          final pct = total > 0 ? (received * 100 ~/ total) : 0;
          if (pct != lastPct && pct % 10 == 0) {
            lastPct = pct;
            stdout.writeln('download $pct%');
          }
        }
        await sink.close();
        await part.rename(file.path);
        expect(await file.length(), greaterThan(1024 * 1024));
      });

      test('runs a JSON-mode inference', () async {
        final provider = EmbeddedLlamaProvider(models: _FileModelManager(file));
        final raw = await provider.chat(
          const AppSettings(llmMode: LlmMode.embedded, localModelId: modelId),
          const [
            ChatMessage(
              'system',
              'Reply ONLY with a JSON object of the shape {"items":[]}.',
            ),
            ChatMessage('user', 'The cat sat on the mat.'),
          ],
          temperature: 0,
          maxTokens: 128,
          jsonMode: true,
        );
        stdout.writeln('model output: $raw');
        expect(raw.trim(), isNotEmpty);
        // JSON mode should yield parseable JSON.
        expect(() => jsonDecode(raw), returnsNormally);
        provider.dispose();
      });
    },
  );
}

/// Minimal [ModelManager] that resolves to a fixed local file (no
/// path_provider, which is unavailable under `flutter test`).
class _FileModelManager implements ModelManager {
  _FileModelManager(this._file);

  final File _file;

  @override
  bool get supported => true;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<ModelStatus> statusOf(String id) async => ModelStatus(
    _file.existsSync() ? DownloadState.ready : DownloadState.absent,
  );

  @override
  Future<Map<String, ModelStatus>> statuses() async => {};

  @override
  Future<void> download(String id) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  Future<String> loadTarget(String id) async {
    if (!_file.existsSync()) {
      throw const ModelException('model file missing');
    }
    return _file.path;
  }
}
