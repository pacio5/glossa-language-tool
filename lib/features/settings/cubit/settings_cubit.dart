import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:glossa/core/llm/llm_models.dart';
import 'package:glossa/core/llm/llm_provider.dart';
import 'package:glossa/features/settings/data/settings_repository.dart';
import 'package:glossa/features/settings/model/app_settings.dart';
import 'package:glossa/features/settings/model/prompt_templates.dart';

part 'settings_state.dart';

/// Manages loading, saving and connection testing of the settings.
class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit({
    required SettingsRepository repository,
    required LlmProvider client,
  }) : _repository = repository,
       _client = client,
       super(const SettingsState());

  final SettingsRepository _repository;
  final LlmProvider _client;

  /// Loads the persisted settings and prompt templates on startup.
  Future<void> load() async {
    final settings = await _repository.load();
    final templates = await _repository.loadPrompts();
    emit(
      state.copyWith(
        settings: settings,
        templates: templates,
        loaded: true,
      ),
    );
  }

  /// Saves and applies the user-edited prompt templates.
  Future<void> savePrompts(PromptTemplates templates) async {
    emit(state.copyWith(templates: templates));
    await _repository.savePrompts(templates);
  }

  /// Restores the default prompt templates.
  Future<void> resetPrompts() => savePrompts(PromptTemplates.defaults);

  /// Sets and persists the light/dark theme.
  Future<void> setThemeMode(ThemeMode mode) async {
    final updated = state.settings.copyWith(themeMode: mode);
    emit(state.copyWith(settings: updated));
    await _repository.save(updated);
  }

  /// Sets and persists the correction language (empty = automatic).
  Future<void> setCorrectionLanguage(String language) =>
      _persist(state.settings.copyWith(correctionLanguage: language));

  /// Adds a free-form language to the pool (trimmed, de-duplicated).
  Future<void> addLanguage(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final exists = state.settings.languages.any(
      (l) => l.toLowerCase() == trimmed.toLowerCase(),
    );
    if (exists) return;
    await _persist(
      state.settings.copyWith(
        languages: [...state.settings.languages, trimmed],
      ),
    );
  }

  /// Removes a language from the pool; if it was the active correction
  /// language, falls back to automatic.
  Future<void> removeLanguage(String name) async {
    final languages = state.settings.languages.where((l) => l != name).toList();
    var updated = state.settings.copyWith(languages: languages);
    if (updated.correctionLanguage == name) {
      updated = updated.copyWith(correctionLanguage: '');
    }
    await _persist(updated);
  }

  /// Switches the active backend live. Selecting remote also deselects the
  /// in-app model so exactly one backend is ever "configured".
  Future<void> setLlmMode(LlmMode mode) {
    final s = state.settings;
    return _persist(
      mode == LlmMode.remote
          ? s.copyWith(llmMode: mode, localModelId: '')
          : s.copyWith(llmMode: mode),
    );
  }

  /// Selects an in-app model and makes it the active backend (live).
  Future<void> selectLocalModel(String id) => _persist(
    state.settings.copyWith(llmMode: LlmMode.embedded, localModelId: id),
  );

  /// Deselects the in-app model (stops it being used); stays in in-app mode.
  Future<void> clearLocalModel() =>
      _persist(state.settings.copyWith(localModelId: ''));

  Future<void> _persist(AppSettings settings) async {
    emit(state.copyWith(settings: settings));
    await _repository.save(settings);
  }

  /// Saves the passed settings (the form draft).
  Future<void> save(AppSettings settings) async {
    emit(state.copyWith(saving: true));
    await _repository.save(settings);
    emit(state.copyWith(settings: settings, saving: false));
  }

  /// Tests the connection against the passed settings. If the test succeeds,
  /// saves the configuration (so a working endpoint is not lost).
  Future<void> testConnection(AppSettings settings) async {
    emit(state.copyWith(testStatus: TestStatus.testing, clearTestResult: true));
    try {
      final result = await _client.testConnection(settings);
      if (result.ok) {
        await _repository.save(settings);
        emit(
          state.copyWith(
            settings: settings,
            testStatus: TestStatus.done,
            testResult: result,
          ),
        );
      } else {
        emit(state.copyWith(testStatus: TestStatus.done, testResult: result));
      }
    } on Object catch (e) {
      // Never leave the UI stuck on "testing": surface any failure as a result.
      emit(
        state.copyWith(
          testStatus: TestStatus.done,
          testResult: ConnectionResult(
            ok: false,
            message: 'Error',
            detail: '$e',
          ),
        ),
      );
    }
  }
}
