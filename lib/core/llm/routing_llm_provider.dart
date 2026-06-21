import 'package:glossa/core/llm/llm_models.dart';
import 'package:glossa/core/llm/llm_provider.dart';
import 'package:glossa/features/settings/model/app_settings.dart';

/// The [LlmProvider] injected app-wide. On every call it dispatches to the
/// remote or the embedded backend based on [AppSettings.llmMode], so the rest
/// of the app stays unaware of which backend is active.
///
/// The embedded backend may be null on platforms/builds where the in-app model
/// is not available yet; selecting [LlmMode.embedded] in that case fails with a
/// clear, actionable message instead of silently falling back.
class RoutingLlmProvider extends LlmProvider {
  RoutingLlmProvider({required LlmProvider remote, LlmProvider? embedded})
    : _remote = remote,
      _embedded = embedded;

  final LlmProvider _remote;
  final LlmProvider? _embedded;

  static const _embeddedUnavailableMsg =
      'The in-app model backend is not available in this build. '
      'Switch to a remote endpoint in Settings.';

  LlmProvider _select(AppSettings settings) {
    if (settings.llmMode == LlmMode.embedded) {
      final embedded = _embedded;
      if (embedded == null) throw const LlmException(_embeddedUnavailableMsg);
      return embedded;
    }
    return _remote;
  }

  @override
  Future<String> chat(
    AppSettings settings,
    List<ChatMessage> messages, {
    double temperature = 0.2,
    int? maxTokens,
    bool jsonMode = false,
  }) => _select(settings).chat(
    settings,
    messages,
    temperature: temperature,
    maxTokens: maxTokens,
    jsonMode: jsonMode,
  );

  @override
  Stream<String> chatStream(
    AppSettings settings,
    List<ChatMessage> messages, {
    double temperature = 0.2,
    int? maxTokens,
    bool jsonMode = false,
  }) => _select(settings).chatStream(
    settings,
    messages,
    temperature: temperature,
    maxTokens: maxTokens,
    jsonMode: jsonMode,
  );

  @override
  Future<ConnectionResult> testConnection(AppSettings settings) {
    if (settings.llmMode == LlmMode.embedded && _embedded == null) {
      return Future.value(
        const ConnectionResult(
          ok: false,
          message: 'Unavailable',
          detail: _embeddedUnavailableMsg,
        ),
      );
    }
    return _select(settings).testConnection(settings);
  }

  @override
  void dispose() {
    _remote.dispose();
    _embedded?.dispose();
  }

  @override
  Future<void> shutdown() async {
    await _remote.shutdown();
    await _embedded?.shutdown();
  }
}
