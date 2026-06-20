import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/core/llm/llm_client.dart';
import 'package:glossa/features/settings/cubit/settings_cubit.dart';
import 'package:glossa/features/settings/data/settings_repository.dart';
import 'package:glossa/features/settings/model/app_settings.dart';
import 'package:glossa/features/settings/model/prompt_templates.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

SettingsCubit _buildCubit(http.Client httpClient) {
  return SettingsCubit(
    repository: SettingsRepository(),
    client: LlmClient(httpClient: httpClient),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('SettingsCubit', () {
    test('savePrompts persists; resetPrompts restores defaults', () async {
      final cubit = _buildCubit(
        MockClient((_) async => http.Response('', 200)),
      );

      await cubit.savePrompts(const PromptTemplates(grammar: 'CUSTOM'));
      expect(cubit.state.templates.grammar, 'CUSTOM');

      final reloaded = await SettingsRepository().loadPrompts();
      expect(reloaded.grammar, 'CUSTOM');

      await cubit.resetPrompts();
      expect(cubit.state.templates, PromptTemplates.defaults);
    });

    test('addLanguage adds and persists; removeLanguage removes', () async {
      final cubit = _buildCubit(
        MockClient((_) async => http.Response('', 200)),
      );

      await cubit.addLanguage('Français');
      expect(cubit.state.settings.languages, contains('Français'));

      final reloaded = await SettingsRepository().load();
      expect(reloaded.languages, contains('Français'));

      await cubit.removeLanguage('Français');
      expect(cubit.state.settings.languages, isNot(contains('Français')));
    });

    test('addLanguage ignores duplicates (case-insensitive)', () async {
      final cubit = _buildCubit(
        MockClient((_) async => http.Response('', 200)),
      );
      await cubit.load();
      final before = cubit.state.settings.languages.length;

      await cubit.addLanguage('italiano'); // already 'Italiano'
      expect(cubit.state.settings.languages.length, before);
    });

    test(
      'removing the active correction language falls back to automatic',
      () async {
        SharedPreferences.setMockInitialValues({
          'correction_language': 'Español',
          'languages': '["Español"]',
        });
        final cubit = _buildCubit(
          MockClient((_) async => http.Response('', 200)),
        );
        await cubit.load();
        expect(cubit.state.settings.correctionLanguage, 'Español');

        await cubit.removeLanguage('Español');
        expect(cubit.state.settings.correctionLanguage, '');
      },
    );

    test('load() loads the persisted settings', () async {
      SharedPreferences.setMockInitialValues({
        'endpoint_url': 'http://localhost:11434/v1',
        'model': 'llama-3.1-70b',
      });
      final cubit = _buildCubit(
        MockClient((_) async => http.Response('', 200)),
      );

      await cubit.load();

      expect(cubit.state.loaded, isTrue);
      expect(cubit.state.settings.endpointUrl, 'http://localhost:11434/v1');
      expect(cubit.state.settings.model, 'llama-3.1-70b');
    });

    test('save() persists and updates the state', () async {
      final cubit = _buildCubit(
        MockClient((_) async => http.Response('', 200)),
      );

      const draft = AppSettings(endpointUrl: 'http://host:8080');
      await cubit.save(draft);

      expect(cubit.state.saving, isFalse);
      expect(cubit.state.settings.endpointUrl, 'http://host:8080');

      // Re-read from a new repository: it must persist.
      final reloaded = await SettingsRepository().load();
      expect(reloaded.endpointUrl, 'http://host:8080');
    });

    test('testConnection() with a valid response → ok outcome', () async {
      final mock = MockClient((req) async {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'pong'},
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final cubit = _buildCubit(mock);

      await cubit.testConnection(
        const AppSettings(endpointUrl: 'http://localhost:11434/v1'),
      );

      expect(cubit.state.testStatus, TestStatus.done);
      expect(cubit.state.testResult?.ok, isTrue);
    });

    test('successful testConnection() saves the settings', () async {
      final mock = MockClient((req) async {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'pong'},
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final cubit = _buildCubit(mock);

      await cubit.testConnection(
        const AppSettings(endpointUrl: 'http://127.0.0.1:8080/v1'),
      );

      final reloaded = await SettingsRepository().load();
      expect(reloaded.endpointUrl, 'http://127.0.0.1:8080/v1');
      expect(cubit.state.settings.endpointUrl, 'http://127.0.0.1:8080/v1');
    });

    test('testConnection() with an HTTP error → not ok outcome', () async {
      final mock = MockClient((_) async => http.Response('nope', 500));
      final cubit = _buildCubit(mock);

      await cubit.testConnection(
        const AppSettings(endpointUrl: 'http://localhost:11434/v1'),
      );

      expect(cubit.state.testResult?.ok, isFalse);
    });
  });
}
