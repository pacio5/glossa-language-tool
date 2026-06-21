import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/app.dart';
import 'package:glossa/core/llm/custom_model_store.dart';
import 'package:glossa/core/llm/llm_client.dart';
import 'package:glossa/features/settings/data/settings_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_model_manager.dart';

int _countUnderlined(InlineSpan span) {
  var count = 0;
  void visit(InlineSpan s) {
    if (s is TextSpan) {
      if (s.style?.decoration == TextDecoration.underline) count++;
      s.children?.forEach(visit);
    }
  }

  visit(span);
  return count;
}

void main() {
  testWidgets('starts with a blank sheet (no demo text, no underlines)', (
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

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);

    final span = field.controller!.buildTextSpan(
      context: tester.element(find.byType(TextField)),
      withComposing: false,
    );
    expect(_countUnderlined(span), 0);
    // The empty sheet offers a way to load the demo.
    expect(find.text('Load demo text'), findsOneWidget);
  });

  testWidgets('on a narrow screen uses the dock layout without overflow', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

    expect(tester.takeException(), isNull);
    expect(find.text('Glossa'), findsOneWidget);
  });

  testWidgets('auto re-check does not call the LLM without text changes', (
    tester,
  ) async {
    var requests = 0;
    final client = LlmClient(
      httpClient: MockClient((req) async {
        requests++;
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({'items': <dynamic>[]}),
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    SharedPreferences.setMockInitialValues({'endpoint_url': 'http://x/v1'});
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(
      GlossaApp(
        settingsRepository: SettingsRepository(),
        llmClient: client,
        modelManager: FakeModelManager(),
        customModelStore: CustomModelStore(),
      ),
    );
    await tester.pumpAndSettle();

    // Editing the text triggers a debounced re-check (no manual step needed).
    await tester.enterText(
      find.byType(TextField).first,
      'A brand new sentence to analyze.',
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    final afterEdit = requests;
    expect(afterEdit, greaterThan(0));

    // Wait well past the debounce without touching the text: no extra calls.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(requests, afterEdit);
  });
}
