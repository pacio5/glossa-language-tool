import 'dart:async';

import 'package:glossa/core/llm/model_catalog.dart';
import 'package:glossa/core/llm/model_manager.dart';

/// Web model manager (WebGPU). On web there is no app file system to download
/// into: the llamadart runtime fetches and caches the model itself when the
/// engine loads it from a URL. So here "download" just marks the model as
/// chosen, and `loadTarget` returns the model URL for `loadModelFromUrl`.
///
/// Best-effort: only web-capable catalog models are offered, and the real
/// fetch/progress happens at load time inside the runtime.
ModelManager createPlatformModelManager() => WebModelManager();

class WebModelManager implements ModelManager {
  final Set<String> _chosen = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  bool get supported => true;

  @override
  Stream<void> get changes => _changes.stream;

  bool _isWebCapable(String id) => catalogModelById(id)?.webCapable ?? false;

  @override
  Future<ModelStatus> statusOf(String id) async {
    if (!_isWebCapable(id)) return const ModelStatus(DownloadState.absent);
    return ModelStatus(
      _chosen.contains(id) ? DownloadState.ready : DownloadState.absent,
    );
  }

  @override
  Future<Map<String, ModelStatus>> statuses() async {
    final out = <String, ModelStatus>{};
    for (final m in allModels) {
      out[m.id] = await statusOf(m.id);
    }
    return out;
  }

  @override
  Future<void> download(String id) async {
    if (!_isWebCapable(id)) {
      throw const ModelException('This model is too large to run on web.');
    }
    // No real download here: the runtime streams the model on first load.
    _chosen.add(id);
    if (!_changes.isClosed) _changes.add(null);
  }

  @override
  Future<void> delete(String id) async {
    _chosen.remove(id);
    if (!_changes.isClosed) _changes.add(null);
  }

  @override
  Future<String> loadTarget(String id) async {
    final model = catalogModelById(id);
    if (model == null || !model.webCapable) {
      throw const ModelException('Model not available on web.');
    }
    return model.url;
  }
}
