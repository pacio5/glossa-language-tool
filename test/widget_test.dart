import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/app.dart';
import 'package:glossa/core/llm/custom_model_store.dart';
import 'package:glossa/core/llm/llm_client.dart';
import 'package:glossa/features/settings/data/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_model_manager.dart';

void main() {
  testWidgets('the editor shows the Glossa title and the settings action', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(
      GlossaApp(
        settingsRepository: SettingsRepository(),
        llmClient: LlmClient(),
        modelManager: FakeModelManager(),
        customModelStore: CustomModelStore(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Glossa'), findsOneWidget);
    expect(find.byTooltip('Settings'), findsOneWidget);
  });
}
