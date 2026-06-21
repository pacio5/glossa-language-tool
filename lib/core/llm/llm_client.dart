import 'dart:async';
import 'dart:convert';

import 'package:glossa/core/llm/llm_models.dart';
import 'package:glossa/core/llm/llm_provider.dart';
import 'package:glossa/features/settings/model/app_settings.dart';
import 'package:http/http.dart' as http;

/// Single client toward an OpenAI-compatible endpoint (local or cloud).
/// Same code for Ollama/llama.cpp and for OpenAI/Claude.
///
/// This is the remote [LlmProvider]: it is the default backend and stays
/// available on every platform (the URL + API key path).
class LlmClient extends LlmProvider {
  LlmClient({
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 30),
  }) : _http = httpClient ?? http.Client();

  final http.Client _http;
  final Duration timeout;

  /// Builds the `/chat/completions` URL from the user endpoint, tolerating
  /// variants: with/without `/v1`, with/without trailing slash, and the case
  /// where the user already pasted the full path.
  static Uri chatCompletionsUri(String endpointUrl) {
    var base = endpointUrl.trim();
    if (base.isEmpty) {
      throw const LlmException('Endpoint URL not configured.');
    }
    // Adds the scheme if missing (default http for local endpoints).
    if (!base.startsWith('http://') && !base.startsWith('https://')) {
      base = 'http://$base';
    }
    base = base.replaceAll(RegExp(r'/+$'), ''); // removes trailing slashes

    if (base.endsWith('/chat/completions')) {
      // already complete
    } else if (base.endsWith('/v1')) {
      base = '$base/chat/completions';
    } else {
      base = '$base/v1/chat/completions';
    }

    final uri = Uri.tryParse(base);
    if (uri == null || !uri.hasAuthority) {
      throw LlmException('Invalid endpoint URL: $endpointUrl');
    }
    return uri;
  }

  Map<String, String> _headers(AppSettings s) => {
    'Content-Type': 'application/json',
    if (s.apiKey.trim().isNotEmpty)
      'Authorization': 'Bearer ${s.apiKey.trim()}',
  };

  /// Non-stream chat completion call. Returns the content of the first
  /// assistant message.
  @override
  Future<String> chat(
    AppSettings settings,
    List<ChatMessage> messages, {
    double temperature = 0.2,
    int? maxTokens,
    bool jsonMode = false,
  }) async {
    final uri = chatCompletionsUri(settings.endpointUrl);
    final body = jsonEncode({
      'model': settings.model.trim().isEmpty
          ? 'default'
          : settings.model.trim(),
      'messages': messages.map((m) => m.toJson()).toList(),
      'temperature': temperature,
      'max_tokens': ?maxTokens,
      // JSON mode (OpenAI-compatible): forces a valid JSON response.
      if (jsonMode) 'response_format': const {'type': 'json_object'},
      'stream': false,
    });

    final resp = await _http
        .post(uri, headers: _headers(settings), body: body)
        .timeout(timeout);

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw LlmException('HTTP ${resp.statusCode}: ${_shorten(resp.body)}');
    }

    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const LlmException('Response is not a JSON object.');
    }
    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const LlmException('Response without the choices field.');
    }
    final first = choices.first;
    final message = first is Map ? first['message'] : null;
    final content = message is Map ? message['content'] : null;
    if (content is! String) {
      throw const LlmException(
        'Response without choices[0].message.content field.',
      );
    }
    return content;
  }

  /// Checks reachability + authentication with a tiny real request.
  /// Maps the most common errors to actionable messages.
  @override
  Future<ConnectionResult> testConnection(AppSettings settings) async {
    try {
      final reply = await chat(
        settings,
        const [ChatMessage('user', 'ping')],
        maxTokens: 1,
      );
      return ConnectionResult(
        ok: true,
        message: 'Connection succeeded.',
        detail:
            'The model responded correctly.'
            '${reply.trim().isNotEmpty ? ' (“${_shorten(reply, 40)}”)' : ''}',
      );
    } on LlmException catch (e) {
      return ConnectionResult(ok: false, message: 'Error', detail: e.message);
    } on TimeoutException {
      return ConnectionResult(
        ok: false,
        message: 'Timeout',
        detail:
            'No response within ${timeout.inSeconds}s. '
            'Is the endpoint reachable? (tunnel/VPN active?)',
      );
    } on Object catch (e) {
      // On web a network failure is often CORS, indistinguishable app-side.
      return ConnectionResult(
        ok: false,
        message: 'Connection failed',
        detail:
            'Unable to reach the endpoint. '
            'Check the URL, network and, on web, the CORS configuration '
            'of the endpoint. Detail: $e',
      );
    }
  }

  @override
  void dispose() => _http.close();

  static String _shorten(String s, [int max = 200]) {
    final t = s.replaceAll('\n', ' ').trim();
    return t.length <= max ? t : '${t.substring(0, max)}…';
  }
}
