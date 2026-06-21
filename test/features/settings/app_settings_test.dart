import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/features/settings/model/app_settings.dart';

void main() {
  group('AppSettings.isConfigured is backend-exclusive', () {
    test('remote needs an endpoint, ignores the local model', () {
      const a = AppSettings(endpointUrl: 'http://x/v1', localModelId: 'm');
      expect(a.isConfigured, isTrue);

      const b = AppSettings(localModelId: 'm'); // remote, no endpoint
      expect(b.isConfigured, isFalse);
    });

    test('embedded needs a selected model, ignores the endpoint', () {
      const a = AppSettings(
        llmMode: LlmMode.embedded,
        localModelId: 'gemma',
        endpointUrl: 'http://x/v1',
      );
      expect(a.isConfigured, isTrue);

      const b = AppSettings(
        llmMode: LlmMode.embedded,
        endpointUrl: 'http://x/v1',
      ); // no model selected
      expect(b.isConfigured, isFalse);
    });
  });
}
