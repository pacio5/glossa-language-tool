import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/core/llm/model_catalog.dart';

void main() {
  setUp(() => setCustomModels(const []));

  test('customModelId is filesystem/registry safe', () {
    expect(
      customModelId('unsloth/Qwen3.5-2B-GGUF', 'Q4_K_M'),
      'unsloth_Qwen3.5-2B-GGUF_Q4_K_M',
    );
  });

  test('custom models join the catalog and resolve by id', () {
    const custom = CatalogModel(
      id: 'org_x_Q4_K_M',
      name: 'X',
      params: '',
      quantization: 'Q4_K_M',
      sizeBytes: 0,
      url: 'https://example.com/x.gguf',
      webCapable: false,
      isBuiltIn: false,
    );
    addCustomModel(custom);

    expect(allModels.length, kModelCatalog.length + 1);
    expect(catalogModelById('org_x_Q4_K_M')?.name, 'X');
    expect(customModels, hasLength(1));

    removeCustomModelById('org_x_Q4_K_M');
    expect(catalogModelById('org_x_Q4_K_M'), isNull);
    expect(allModels.length, kModelCatalog.length);
  });

  test('custom model survives a JSON round-trip', () {
    const custom = CatalogModel(
      id: 'org_y_Q5_K_M',
      name: 'Y',
      params: '',
      quantization: 'Q5_K_M',
      sizeBytes: 42,
      url: 'https://example.com/y.gguf',
      webCapable: false,
      isBuiltIn: false,
    );
    final restored = CatalogModel.fromJson(custom.toJson());
    expect(restored.id, custom.id);
    expect(restored.url, custom.url);
    expect(restored.sizeBytes, 42);
    expect(restored.isBuiltIn, isFalse);
  });
}
