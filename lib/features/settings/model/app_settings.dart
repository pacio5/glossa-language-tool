import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart' show ThemeMode;

/// App settings: a single endpoint type (OpenAI-compatible), no account.
/// Persisted locally (see `SettingsRepository`).
///
/// Languages are free-form names the user manages (e.g. "Italiano", "Deutsch",
/// "日本語"). An empty correction language means "follow the text" (automatic).
class AppSettings extends Equatable {
  const AppSettings({
    this.endpointUrl = '',
    this.apiKey = '',
    this.model = '',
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

  /// Base URL of the OpenAI-compatible endpoint
  /// (e.g. http://localhost:11434/v1).
  final String endpointUrl;

  /// Optional key (cloud). Empty for local endpoints without auth.
  final String apiKey;

  /// Name of the model to pass in the payload (e.g. llama-3.1-70b).
  final String model;

  /// Correction language name; empty means automatic (follow the text).
  final String correctionLanguage;

  /// Light/dark/system theme.
  final ThemeMode themeMode;

  /// User-managed pool of languages (corrections + translator).
  final List<String> languages;

  bool get isConfigured => endpointUrl.trim().isNotEmpty;

  bool get isAutoCorrection => correctionLanguage.trim().isEmpty;

  AppSettings copyWith({
    String? endpointUrl,
    String? apiKey,
    String? model,
    String? correctionLanguage,
    ThemeMode? themeMode,
    List<String>? languages,
  }) {
    return AppSettings(
      endpointUrl: endpointUrl ?? this.endpointUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      correctionLanguage: correctionLanguage ?? this.correctionLanguage,
      themeMode: themeMode ?? this.themeMode,
      languages: languages ?? this.languages,
    );
  }

  @override
  List<Object?> get props => [
    endpointUrl,
    apiKey,
    model,
    correctionLanguage,
    themeMode,
    languages,
  ];
}
