import 'package:equatable/equatable.dart';

/// Message in OpenAI chat format.
class ChatMessage extends Equatable {
  const ChatMessage(this.role, this.content);

  final String role; // 'system' | 'user' | 'assistant'
  final String content;

  Map<String, dynamic> toJson() => {'role': role, 'content': content};

  @override
  List<Object?> get props => [role, content];
}

/// Outcome of a test call, designed for clear UI messages.
class ConnectionResult extends Equatable {
  const ConnectionResult({
    required this.ok,
    required this.message,
    this.detail,
  });

  final bool ok;
  final String message;
  final String? detail;

  @override
  List<Object?> get props => [ok, message, detail];
}

/// Application-level LLM error, with a message already suited to the UI.
class LlmException implements Exception {
  const LlmException(this.message);

  final String message;

  @override
  String toString() => message;
}
