import 'dart:async';

import 'package:glossa/core/llm/llm_models.dart';
import 'package:glossa/core/llm/llm_provider.dart';
import 'package:glossa/core/llm/model_catalog.dart';
import 'package:glossa/core/llm/model_manager.dart';
import 'package:glossa/features/settings/model/app_settings.dart';
import 'package:llamadart/llamadart.dart' as llama;

/// [LlmProvider] backed by an LLM running inside the app via llama.cpp
/// (llamadart). The selected model ([AppSettings.localModelId]) is resolved
/// through a [ModelManager] and loaded lazily; switching models reloads the
/// engine.
///
/// All engine operations are serialized: llama.cpp keeps a single context, so
/// loads and generations must never interleave.
class EmbeddedLlamaProvider extends LlmProvider {
  EmbeddedLlamaProvider({
    required ModelManager models,
    llama.LlamaEngine Function()? engineFactory,
  }) : _models = models,
       _engineFactory =
           engineFactory ?? (() => llama.LlamaEngine(llama.LlamaBackend()));

  final ModelManager _models;

  /// The engine is created lazily so app startup (and remote-only users) never
  /// touch the native backend until an in-app model is actually used.
  final llama.LlamaEngine Function() _engineFactory;
  llama.LlamaEngine? _engineInstance;
  llama.LlamaEngine get _engine => _engineInstance ??= _engineFactory();

  /// Id of the model currently loaded in the engine (null = none).
  String? _loadedModelId;

  /// Tail of the serialization chain; each op awaits the previous one.
  Future<void> _lock = Future<void>.value();

  @override
  Future<String> chat(
    AppSettings settings,
    List<ChatMessage> messages, {
    double temperature = 0.2,
    int? maxTokens,
    bool jsonMode = false,
  }) {
    return chatStream(
      settings,
      messages,
      temperature: temperature,
      maxTokens: maxTokens,
      jsonMode: jsonMode,
    ).join();
  }

  @override
  Stream<String> chatStream(
    AppSettings settings,
    List<ChatMessage> messages, {
    double temperature = 0.2,
    int? maxTokens,
    bool jsonMode = false,
  }) async* {
    // Hold the lock for the whole load+generation so nothing interleaves.
    final previous = _lock;
    final gate = Completer<void>();
    _lock = gate.future;
    try {
      await previous;
      await _ensureLoaded(settings);
      final stream = _engine.create(
        _mapMessages(messages),
        params: _genParams(temperature, maxTokens),
        responseFormat: jsonMode ? const {'type': 'json_object'} : null,
      );
      await for (final chunk in stream) {
        final content = chunk.choices.first.delta.content;
        if (content != null && content.isNotEmpty) yield content;
      }
    } on llama.LlamaException catch (e) {
      throw LlmException('In-app model error: $e');
    } finally {
      gate.complete();
    }
  }

  @override
  Future<ConnectionResult> testConnection(AppSettings settings) async {
    final id = settings.localModelId.trim();
    if (id.isEmpty) {
      return const ConnectionResult(
        ok: false,
        message: 'No model selected',
        detail: 'Pick an in-app model in Settings first.',
      );
    }
    final status = await _models.statusOf(id);
    if (!status.isReady) {
      return const ConnectionResult(
        ok: false,
        message: 'Not downloaded',
        detail: 'Download the selected model before testing it.',
      );
    }
    try {
      final reply = await chat(
        settings,
        const [ChatMessage('user', 'ping')],
        maxTokens: 1,
      );
      return ConnectionResult(
        ok: true,
        message: 'Model ready',
        detail: reply.trim().isNotEmpty
            ? 'The model loaded and responded.'
            : 'The model loaded.',
      );
    } on LlmException catch (e) {
      return ConnectionResult(ok: false, message: 'Error', detail: e.message);
    } on Object catch (e) {
      return ConnectionResult(ok: false, message: 'Error', detail: '$e');
    }
  }

  @override
  void dispose() {
    final engine = _engineInstance;
    if (engine != null) unawaited(engine.dispose());
  }

  @override
  Future<void> shutdown() async {
    // Tear the native engine down and wait for it: this frees the llama.cpp /
    // Metal context cleanly while the app is still alive, instead of letting
    // C++ static destructors race a background Metal init at process exit.
    final engine = _engineInstance;
    _engineInstance = null;
    if (engine != null) await engine.dispose();
  }

  Future<void> _ensureLoaded(AppSettings settings) async {
    final id = settings.localModelId.trim();
    if (id.isEmpty) {
      throw const LlmException(
        'No in-app model selected. Choose one in Settings.',
      );
    }
    if (catalogModelById(id) == null) {
      throw LlmException('Unknown in-app model: $id');
    }
    if (_loadedModelId == id) return;

    final String target;
    try {
      target = await _models.loadTarget(id);
    } on ModelException catch (e) {
      throw LlmException(e.message);
    }

    if (_loadedModelId != null) {
      await _engine.unloadModel();
      _loadedModelId = null;
    }
    // loadModel loads a local path on native and, on a URL-capable backend
    // (web), transparently fetches from the URL.
    await _engine.loadModel(target);
    _loadedModelId = id;
  }

  List<llama.LlamaChatMessage> _mapMessages(List<ChatMessage> messages) => [
    for (final m in messages)
      llama.LlamaChatMessage(role: m.role, content: m.content),
  ];

  llama.GenerationParams _genParams(double temperature, int? maxTokens) =>
      llama.GenerationParams(
        temp: temperature,
        maxTokens: maxTokens ?? 4096,
      );
}
