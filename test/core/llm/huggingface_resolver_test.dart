import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:glossa/core/llm/huggingface_resolver.dart';
import 'package:glossa/core/llm/model_manager.dart' show ModelException;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Mocks the HuggingFace tree API with the given files (path -> size).
http.Client _client(Map<String, int> files) {
  return MockClient((req) async {
    if (req.url.path.contains('/tree/main')) {
      return http.Response(
        jsonEncode([
          {'type': 'file', 'path': 'README.md', 'size': 1024},
          for (final e in files.entries)
            {
              'type': 'file',
              'path': e.key,
              'size': e.value,
              'lfs': {'size': e.value},
            },
        ]),
        200,
      );
    }
    return http.Response('not found', 404);
  });
}

void main() {
  group('HuggingFaceResolver.listOptions', () {
    test('lists GGUF variants with sizes, smallest first', () async {
      final resolver = HuggingFaceResolver(
        httpClient: _client({
          'Qwen3.5-2B-Q8_0.gguf': 2010000000,
          'Qwen3.5-2B-Q4_K_M.gguf': 1280000000,
          'Qwen3.5-2B-UD-IQ2_XXS.gguf': 768000000,
          'Qwen3.5-2B-BF16.gguf': 3780000000,
        }),
      );

      final options = await resolver.listOptions('unsloth/Qwen3.5-2B-GGUF');

      expect(
        options.map((o) => o.quantization).toList(),
        ['UD-IQ2_XXS', 'Q4_K_M', 'Q8_0', 'BF16'],
      );
      expect(options.first.sizeBytes, 768000000);
      expect(
        options[1].url,
        'https://huggingface.co/unsloth/Qwen3.5-2B-GGUF/resolve/main/'
        'Qwen3.5-2B-Q4_K_M.gguf',
      );
    });

    test('skips auxiliary GGUFs (mmproj, mtp, subfolders)', () async {
      final resolver = HuggingFaceResolver(
        httpClient: _client({
          'gemma-4-E2B-it-Q4_K_M.gguf': 2890000000,
          'mmproj-F16.gguf': 920000000,
          'mtp-gemma-4-E2B-it.gguf': 90000000,
          'MTP/gemma-4-E2B-it-Q8_0-MTP.gguf': 90000000,
        }),
      );

      final options = await resolver.listOptions('unsloth/gemma-4-E2B-it-GGUF');
      expect(options, hasLength(1));
      expect(options.single.quantization, 'Q4_K_M');
    });

    test('skips multi-part (split) GGUF files', () async {
      final resolver = HuggingFaceResolver(
        httpClient: _client({
          'big-Q4_K_M-00001-of-00002.gguf': 5000000000,
          'big-Q4_K_M-00002-of-00002.gguf': 5000000000,
          'small-Q4_K_M.gguf': 1000000000,
        }),
      );

      final options = await resolver.listOptions('org/big-GGUF');
      expect(options, hasLength(1));
      expect(options.single.fileName, 'small-Q4_K_M.gguf');
    });

    test('rejects a repo without a slash', () {
      final resolver = HuggingFaceResolver(httpClient: _client({}));
      expect(
        () => resolver.listOptions('not-a-repo'),
        throwsA(isA<ModelException>()),
      );
    });

    test('errors when the repo has no GGUF files', () async {
      final resolver = HuggingFaceResolver(httpClient: _client({}));
      await expectLater(
        resolver.listOptions('org/empty'),
        throwsA(isA<ModelException>()),
      );
    });

    test('toCatalogModel builds a custom model from an option', () async {
      final resolver = HuggingFaceResolver(
        httpClient: _client({'Qwen3.5-2B-Q4_K_M.gguf': 1280000000}),
      );
      final options = await resolver.listOptions('unsloth/Qwen3.5-2B-GGUF');
      final model = resolver.toCatalogModel(
        'unsloth/Qwen3.5-2B-GGUF',
        options.single,
      );

      expect(model.isBuiltIn, isFalse);
      expect(model.quantization, 'Q4_K_M');
      expect(model.id, 'unsloth_Qwen3.5-2B-GGUF_Q4_K_M');
      expect(model.sizeBytes, 1280000000);
    });
  });
}
