import 'dart:convert';

import 'package:glossa/core/llm/model_catalog.dart';
import 'package:glossa/core/llm/model_manager.dart' show ModelException;
import 'package:http/http.dart' as http;

/// One downloadable GGUF variant of a HuggingFace repo: a quantization with its
/// real file name, direct URL and size.
class GgufOption {
  const GgufOption({
    required this.quantization,
    required this.fileName,
    required this.url,
    required this.sizeBytes,
  });

  final String quantization;
  final String fileName;
  final String url;
  final int sizeBytes;

  String get sizeLabel {
    const gb = 1024 * 1024 * 1024;
    const mb = 1024 * 1024;
    if (sizeBytes <= 0) return '—';
    if (sizeBytes >= gb) return '${(sizeBytes / gb).toStringAsFixed(2)} GB';
    return '${(sizeBytes / mb).round()} MB';
  }
}

/// Inspects a HuggingFace GGUF repo and lists its quantization options.
class HuggingFaceResolver {
  HuggingFaceResolver({http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final http.Client _http;

  /// Lists the single-file GGUF variants in [repo] (e.g.
  /// `unsloth/Qwen3.5-2B-GGUF`), smallest first, with sizes pulled from the
  /// repo tree in a single request. Throws [ModelException] on failure.
  Future<List<GgufOption>> listOptions(String repo) async {
    final cleanRepo = repo.trim();
    if (cleanRepo.isEmpty || !cleanRepo.contains('/')) {
      throw const ModelException(
        'Enter a repo like "unsloth/Qwen3.5-2B-GGUF".',
      );
    }

    final api = Uri.parse(
      'https://huggingface.co/api/models/$cleanRepo/tree/main?recursive=true',
    );
    final http.Response resp;
    try {
      resp = await _http.get(api);
    } on Object catch (e) {
      throw ModelException('Could not reach HuggingFace: $e');
    }
    if (resp.statusCode == 404) {
      throw ModelException('Repository not found: $cleanRepo');
    }
    if (resp.statusCode != 200) {
      throw ModelException('HuggingFace error (HTTP ${resp.statusCode}).');
    }

    final data = jsonDecode(resp.body);
    if (data is! List) {
      throw const ModelException('Unexpected response from HuggingFace.');
    }

    final options = <GgufOption>[];
    for (final entry in data) {
      if (entry is! Map) continue;
      final path = entry['path'];
      if (path is! String) continue;
      final lower = path.toLowerCase();
      if (!lower.endsWith('.gguf')) continue;
      // Files in subfolders (e.g. "MTP/...") and auxiliary GGUFs that aren't
      // standalone text models: the multimodal projector (mmproj) and the
      // multi-token-prediction head (mtp).
      if (path.contains('/') ||
          lower.contains('mmproj') ||
          lower.contains('mtp')) {
        continue;
      }
      // Multi-part GGUF (e.g. "...-00001-of-00002.gguf") isn't supported.
      if (RegExp('-[0-9]+-of-[0-9]+').hasMatch(path)) continue;

      final lfs = entry['lfs'];
      final size =
          (lfs is Map ? (lfs['size'] as num?) : null)?.toInt() ??
          (entry['size'] as num?)?.toInt() ??
          0;

      options.add(
        GgufOption(
          quantization: _quantLabel(path),
          fileName: path,
          url: 'https://huggingface.co/$cleanRepo/resolve/main/$path',
          sizeBytes: size,
        ),
      );
    }

    if (options.isEmpty) {
      throw ModelException('No single-file GGUF models found in $cleanRepo.');
    }
    options.sort((a, b) => a.sizeBytes.compareTo(b.sizeBytes));
    // Keep one entry per quant label (defensive against duplicates).
    final seen = <String>{};
    return [
      for (final o in options)
        if (seen.add(o.quantization)) o,
    ];
  }

  /// Builds a custom [CatalogModel] for a chosen [option] of [repo].
  CatalogModel toCatalogModel(String repo, GgufOption option) {
    final cleanRepo = repo.trim();
    return CatalogModel(
      id: customModelId(cleanRepo, option.quantization),
      name: cleanRepo.split('/').last,
      params: '',
      quantization: option.quantization,
      sizeBytes: option.sizeBytes,
      url: option.url,
      webCapable: false,
      isBuiltIn: false,
    );
  }

  /// Extracts a quant label from a GGUF file name, covering plain
  /// (`Q4_K_M`), importance-matrix (`IQ4_XS`), Unsloth dynamic (`UD-Q4_K_XL`)
  /// and full-precision (`BF16`) names. Falls back to the bare file name.
  String _quantLabel(String fileName) {
    final base = fileName.replaceAll(
      RegExp(r'\.gguf$', caseSensitive: false),
      '',
    );
    final match = RegExp(
      '(UD-)?(IQ[0-9][A-Z0-9_]*|Q[0-9][A-Z0-9_]*|BF16|F16|F32)',
      caseSensitive: false,
    ).firstMatch(base);
    return match?.group(0) ?? base.split('/').last;
  }
}
