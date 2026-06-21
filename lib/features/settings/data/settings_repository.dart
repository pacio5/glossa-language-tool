import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:glossa/features/settings/model/app_settings.dart';
import 'package:glossa/features/settings/model/prompt_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local persistence of the settings. No backend, no account.
///
/// Non-sensitive values live in `shared_preferences`; the API key is kept in
/// the platform secure storage (Keychain / Keystore / Credential Locker)
/// instead of plain text. See `FlutterSecureStorage`.
class SettingsRepository {
  SettingsRepository({SharedPreferences? prefs, FlutterSecureStorage? secure})
    : _secure = secure ?? _defaultSecureStorage {
    _prefs = prefs;
  }

  /// On macOS the data-protection keychain (`kSecUseDataProtectionKeychain`)
  /// requires a `keychain-access-groups` entitlement, which in turn forces
  /// development-certificate signing — breaking local ad-hoc builds with
  /// errSecMissingEntitlement (-34018). Using the legacy keychain avoids that
  /// while keeping the key out of plain text. Other platforms ignore this.
  static const _defaultSecureStorage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  static const _kLlmMode = 'llm_mode';
  static const _kEndpoint = 'endpoint_url';
  static const _kApiKey = 'api_key';
  static const _kModel = 'model';
  static const _kLocalModelId = 'local_model_id';
  static const _kCorrectionLang = 'correction_language';
  static const _kThemeMode = 'theme_mode';
  static const _kLanguages = 'languages';
  static const _kPrompts = 'prompt_templates';

  SharedPreferences? _prefs;
  final FlutterSecureStorage _secure;

  Future<SharedPreferences> get _instance async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<AppSettings> load() async {
    final prefs = await _instance;
    return AppSettings(
      llmMode: _llmModeFromName(prefs.getString(_kLlmMode)),
      endpointUrl: prefs.getString(_kEndpoint) ?? '',
      // Read the key from secure storage; fall back to the legacy plain-text
      // value so users from older builds keep their key (it is moved to secure
      // storage on the next save, then deleted from prefs).
      apiKey: await _readApiKey(prefs),
      model: prefs.getString(_kModel) ?? '',
      localModelId: prefs.getString(_kLocalModelId) ?? '',
      correctionLanguage: prefs.getString(_kCorrectionLang) ?? '',
      themeMode: _themeModeFromName(prefs.getString(_kThemeMode)),
      languages: _languagesFrom(prefs.getString(_kLanguages)),
    );
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await _instance;
    await prefs.setString(_kLlmMode, settings.llmMode.name);
    await prefs.setString(_kEndpoint, settings.endpointUrl.trim());
    await prefs.setString(_kModel, settings.model.trim());
    await prefs.setString(_kLocalModelId, settings.localModelId.trim());
    await prefs.setString(_kCorrectionLang, settings.correctionLanguage.trim());
    await prefs.setString(_kThemeMode, settings.themeMode.name);
    await prefs.setString(_kLanguages, jsonEncode(settings.languages));

    // API key → secure storage (delete when empty). Drop any legacy plain-text
    // copy left in shared_preferences by older builds. Secure storage can be
    // unavailable on some local/unsigned macOS builds (Keychain entitlement,
    // errSecMissingEntitlement); don't let that abort saving the rest.
    try {
      final apiKey = settings.apiKey.trim();
      if (apiKey.isEmpty) {
        await _secure.delete(key: _kApiKey);
      } else {
        await _secure.write(key: _kApiKey, value: apiKey);
      }
      await prefs.remove(_kApiKey);
    } on PlatformException catch (e) {
      debugPrint('Secure storage unavailable; API key not persisted: $e');
    }
  }

  /// Reads the API key from secure storage, degrading to the legacy plain-text
  /// value (and an empty string) if the Keychain is unavailable.
  Future<String> _readApiKey(SharedPreferences prefs) async {
    try {
      return await _secure.read(key: _kApiKey) ??
          prefs.getString(_kApiKey) ??
          '';
    } on PlatformException catch (e) {
      debugPrint('Secure storage read failed; falling back to prefs: $e');
      return prefs.getString(_kApiKey) ?? '';
    }
  }

  Future<PromptTemplates> loadPrompts() async {
    final prefs = await _instance;
    final raw = prefs.getString(_kPrompts);
    if (raw == null || raw.isEmpty) return PromptTemplates.defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return PromptTemplates.fromJson(decoded);
      }
    } on FormatException {
      // Corrupted value: fall back to defaults.
    }
    return PromptTemplates.defaults;
  }

  Future<void> savePrompts(PromptTemplates templates) async {
    final prefs = await _instance;
    await prefs.setString(_kPrompts, jsonEncode(templates.toJson()));
  }

  ThemeMode _themeModeFromName(String? name) => ThemeMode.values.firstWhere(
    (m) => m.name == name,
    orElse: () => ThemeMode.system,
  );

  LlmMode _llmModeFromName(String? name) => LlmMode.values.firstWhere(
    (m) => m.name == name,
    orElse: () => LlmMode.remote,
  );

  List<String> _languagesFrom(String? raw) {
    if (raw == null) return AppSettings.defaultLanguages;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        // An empty list is valid (user removed everything).
        return decoded.whereType<String>().toList();
      }
    } on FormatException {
      // Corrupted value: fall back to defaults.
    }
    return AppSettings.defaultLanguages;
  }
}
