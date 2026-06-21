import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart' show ThemeMode;

/// Where the LLM runs.
///
/// [remote] talks to an OpenAI-compatible endpoint (URL + API key) and is the
/// default, always available on every platform. [embedded] runs a model
/// directly inside the app (see the local model providers).
enum LlmMode { remote, embedded }

/// App settings: a single endpoint type (OpenAI-compatible), no account.
/// Persisted locally (see `SettingsRepository`).
///
/// Languages are free-form names the user manages (e.g. "Italiano", "Deutsch",
/// "日本語"). An empty correction language means "follow the text" (automatic).
class AppSettings extends Equatable {
  const AppSettings({
    this.llmMode = LlmMode.remote,
    this.endpointUrl = '',
    this.apiKey = '',
    this.model = '',
    this.localModelId = '',
    this.correctionLanguage = '',
    this.themeMode = ThemeMode.system,
    this.languages = defaultLanguages,
  });

  /// Languages available out of the box; the user can add/remove freely.
  static const List<String> defaultLanguages = [
    'Italiano',
    'English',
    'Español',
  ];

  /// Whether the LLM runs remotely (endpoint) or embedded in the app.
  final LlmMode llmMode;

  /// Base URL of the OpenAI-compatible endpoint
  /// (e.g. http://localhost:11434/v1).
  final String endpointUrl;

  /// Optional key (cloud). Empty for local endpoints without auth.
  final String apiKey;

  /// Name of the model to pass in the payload (e.g. llama-3.1-70b).
  final String model;

  /// Id (from the model catalog) of the model to run in [LlmMode.embedded].
  /// Empty means none selected yet.
  final String localModelId;

  /// Correction language name; empty means automatic (follow the text).
  final String correctionLanguage;

  /// Light/dark/system theme.
  final ThemeMode themeMode;

  /// User-managed pool of languages (corrections + translator).
  final List<String> languages;

  bool get isConfigured => llmMode == LlmMode.embedded
      ? localModelId.trim().isNotEmpty
      : endpointUrl.trim().isNotEmpty;

  bool get isAutoCorrection => correctionLanguage.trim().isEmpty;

  AppSettings copyWith({
    LlmMode? llmMode,
    String? endpointUrl,
    String? apiKey,
    String? model,
    String? localModelId,
    String? correctionLanguage,
    ThemeMode? themeMode,
    List<String>? languages,
  }) {
    return AppSettings(
      llmMode: llmMode ?? this.llmMode,
      endpointUrl: endpointUrl ?? this.endpointUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      localModelId: localModelId ?? this.localModelId,
      correctionLanguage: correctionLanguage ?? this.correctionLanguage,
      themeMode: themeMode ?? this.themeMode,
      languages: languages ?? this.languages,
    );
  }

  @override
  List<Object?> get props => [
    llmMode,
    endpointUrl,
    apiKey,
    model,
    localModelId,
    correctionLanguage,
    themeMode,
    languages,
  ];
}
