part of 'settings_cubit.dart';

/// State of the connection test.
enum TestStatus { idle, testing, done }

class SettingsState extends Equatable {
  const SettingsState({
    this.settings = const AppSettings(),
    this.templates = PromptTemplates.defaults,
    this.loaded = false,
    this.saving = false,
    this.testStatus = TestStatus.idle,
    this.testResult,
  });

  /// Current persisted settings.
  final AppSettings settings;

  /// User-editable prompt templates (persisted).
  final PromptTemplates templates;

  /// True when the initial load from disk is complete.
  final bool loaded;

  /// True during a save.
  final bool saving;

  final TestStatus testStatus;

  /// Outcome of the last test (null until one is run).
  final ConnectionResult? testResult;

  SettingsState copyWith({
    AppSettings? settings,
    PromptTemplates? templates,
    bool? loaded,
    bool? saving,
    TestStatus? testStatus,
    ConnectionResult? testResult,
    bool clearTestResult = false,
  }) {
    return SettingsState(
      settings: settings ?? this.settings,
      templates: templates ?? this.templates,
      loaded: loaded ?? this.loaded,
      saving: saving ?? this.saving,
      testStatus: testStatus ?? this.testStatus,
      testResult: clearTestResult ? null : (testResult ?? this.testResult),
    );
  }

  @override
  List<Object?> get props => [
    settings,
    templates,
    loaded,
    saving,
    testStatus,
    testResult,
  ];
}
