/// A model that can be run in-app (the embedded LLM mode).
///
/// The catalog is intentionally small and curated toward instruction-tuned
/// GGUF models that are realistic to run on a laptop/phone. [sizeBytes] is
/// approximate (used only for display) and [url] points at a direct GGUF
/// download. [webCapable] marks models small enough to be worth offering on
/// web (WebGPU), where RAM and download are tightly constrained.
class CatalogModel {
  const CatalogModel({
    required this.id,
    required this.name,
    required this.params,
    required this.quantization,
    required this.sizeBytes,
    required this.url,
    required this.webCapable,
    this.isBuiltIn = true,
  });

  /// Rebuilds a user-added model from persisted JSON.
  factory CatalogModel.fromJson(Map<String, dynamic> json) => CatalogModel(
    id: json['id'] as String,
    name: json['name'] as String,
    params: (json['params'] as String?) ?? '',
    quantization: (json['quantization'] as String?) ?? '',
    sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
    url: json['url'] as String,
    webCapable: (json['webCapable'] as bool?) ?? false,
    isBuiltIn: false,
  );

  final String id;
  final String name;
  final String params;
  final String quantization;
  final int sizeBytes;
  final String url;
  final bool webCapable;

  /// Built-in (curated) vs user-added. Only user-added models are persisted
  /// and removable from the catalog.
  final bool isBuiltIn;

  /// Local file name the model is stored under (native download).
  String get fileName => '$id.gguf';

  String get sizeLabel {
    const gb = 1024 * 1024 * 1024;
    const mb = 1024 * 1024;
    if (sizeBytes <= 0) return '—';
    if (sizeBytes >= gb) {
      return '${(sizeBytes / gb).toStringAsFixed(1)} GB';
    }
    return '${(sizeBytes / mb).round()} MB';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'params': params,
    'quantization': quantization,
    'sizeBytes': sizeBytes,
    'url': url,
    'webCapable': webCapable,
  };
}

/// Curated catalog. URLs/sizes are best-effort and easy to edit; the first
/// real download validates them. Quantization is Q4_K_M (good size/quality
/// trade-off) across the board.
const kModelCatalog = <CatalogModel>[
  CatalogModel(
    id: 'gemma-4-e2b-it',
    name: 'Gemma 4 E2B Instruct',
    params: 'E2B',
    quantization: 'Q4_K_M',
    sizeBytes: 3106736256,
    url:
        'https://huggingface.co/unsloth/gemma-4-E2B-it-GGUF/resolve/main/'
        'gemma-4-E2B-it-Q4_K_M.gguf',
    webCapable: false,
  ),
  CatalogModel(
    id: 'qwen2.5-0.5b-instruct',
    name: 'Qwen2.5 0.5B Instruct',
    params: '0.5B',
    quantization: 'Q4_K_M',
    sizeBytes: 491 * 1024 * 1024,
    url:
        'https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/'
        'qwen2.5-0.5b-instruct-q4_k_m.gguf',
    webCapable: true,
  ),
  CatalogModel(
    id: 'llama-3.2-1b-instruct',
    name: 'Llama 3.2 1B Instruct',
    params: '1B',
    quantization: 'Q4_K_M',
    sizeBytes: 808 * 1024 * 1024,
    url:
        'https://huggingface.co/bartowski/Llama-3.2-1B-Instruct-GGUF/resolve/'
        'main/Llama-3.2-1B-Instruct-Q4_K_M.gguf',
    webCapable: true,
  ),
  CatalogModel(
    id: 'qwen2.5-1.5b-instruct',
    name: 'Qwen2.5 1.5B Instruct',
    params: '1.5B',
    quantization: 'Q4_K_M',
    sizeBytes: 1024 * 1024 * 1024,
    url:
        'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/'
        'qwen2.5-1.5b-instruct-q4_k_m.gguf',
    webCapable: false,
  ),
  CatalogModel(
    id: 'llama-3.2-3b-instruct',
    name: 'Llama 3.2 3B Instruct',
    params: '3B',
    quantization: 'Q4_K_M',
    sizeBytes: 2 * 1024 * 1024 * 1024,
    url:
        'https://huggingface.co/bartowski/Llama-3.2-3B-Instruct-GGUF/resolve/'
        'main/Llama-3.2-3B-Instruct-Q4_K_M.gguf',
    webCapable: false,
  ),
];

/// User-added models, kept in a runtime registry and persisted separately (see
/// `CustomModelStore`). Initialized once at startup via [setCustomModels].
final List<CatalogModel> _customModels = [];

/// Built-in models plus user-added ones, in display order.
List<CatalogModel> get allModels => [...kModelCatalog, ..._customModels];

/// The user-added models only.
List<CatalogModel> get customModels => List.unmodifiable(_customModels);

/// Replaces the custom registry (e.g. after loading from storage).
void setCustomModels(Iterable<CatalogModel> models) {
  _customModels
    ..clear()
    ..addAll(models);
}

/// Adds (or replaces, by id) a custom model in the runtime registry.
void addCustomModel(CatalogModel model) {
  _customModels
    ..removeWhere((m) => m.id == model.id)
    ..add(model);
}

/// Removes a custom model from the runtime registry.
void removeCustomModelById(String id) {
  _customModels.removeWhere((m) => m.id == id);
}

/// A filesystem/registry-safe id derived from a HuggingFace repo and quant,
/// e.g. ('unsloth/Qwen3.5-2B-GGUF', 'Q4_K_M') -> 'unsloth_Qwen3.5-2B-GGUF_Q4_K_M'.
String customModelId(String repo, String quantization) =>
    '${repo}_$quantization'.replaceAll(RegExp('[^A-Za-z0-9._-]'), '_');

CatalogModel? catalogModelById(String id) {
  for (final m in allModels) {
    if (m.id == id) return m;
  }
  return null;
}
