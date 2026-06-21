import 'package:glossa/core/llm/llm_models.dart';
import 'package:glossa/features/settings/model/app_settings.dart';

/// Abstraction over an LLM backend used by the whole app.
///
/// The app talks to LLMs only through this interface, so the concrete backend
/// can be a remote OpenAI-compatible endpoint (URL + API key) or an LLM run
/// directly inside the app. Implementations decide their own behavior from the
/// [AppSettings] passed on every call (which carries endpoint/key or the
/// selected local model).
abstract class LlmProvider {
  /// Non-stream chat completion. Returns the assistant message content.
  Future<String> chat(
    AppSettings settings,
    List<ChatMessage> messages, {
    double temperature = 0.2,
    int? maxTokens,
    bool jsonMode = false,
  });

  /// Token-by-token streaming variant. The default yields the full response in
  /// a single chunk by delegating to [chat]; backends that support real
  /// streaming (e.g. a local model) override this.
  Stream<String> chatStream(
    AppSettings settings,
    List<ChatMessage> messages, {
    double temperature = 0.2,
    int? maxTokens,
    bool jsonMode = false,
  }) async* {
    yield await chat(
      settings,
      messages,
      temperature: temperature,
      maxTokens: maxTokens,
      jsonMode: jsonMode,
    );
  }

  /// Checks that the backend is reachable/ready, mapping common errors to
  /// actionable messages. For a remote endpoint this is a tiny real request;
  /// for an embedded model it verifies the model is present and loads.
  Future<ConnectionResult> testConnection(AppSettings settings);

  /// Releases any held resources (HTTP client, native engine, …).
  void dispose() {}

  /// Awaitable shutdown for app termination: lets a backend tear down native
  /// resources (e.g. the llama.cpp/Metal engine) in a controlled way *before*
  /// the process exits, avoiding a crash from at-exit static destruction.
  /// Defaults to [dispose].
  Future<void> shutdown() async => dispose();
}
