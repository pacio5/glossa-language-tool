import 'package:glossa/core/llm/model_manager_stub.dart'
    if (dart.library.io) 'package:glossa/core/llm/model_manager_io.dart'
    if (dart.library.js_interop) 'package:glossa/core/llm/model_manager_web.dart';

/// Expected runtime failure from a [ModelManager] (model missing, too large
/// for web, download failed). Distinct from programming errors so callers can
/// catch it without catching `Error`.
class ModelException implements Exception {
  const ModelException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Where a catalog model currently is on this device.
enum DownloadState { absent, downloading, ready }

/// Snapshot of a model's local availability.
class ModelStatus {
  const ModelStatus(this.state, {this.progress = 0});

  final DownloadState state;

  /// Download progress in 0..1 (meaningful only while downloading).
  final double progress;

  bool get isReady => state == DownloadState.ready;
  bool get isDownloading => state == DownloadState.downloading;
}

/// Manages the local lifecycle of in-app models: availability, download with
/// progress, deletion, and resolving the target to hand to the engine.
///
/// The native implementation downloads GGUF files to the app support directory;
/// the web implementation defers storage to the underlying runtime. Pick the
/// right one with [createModelManager].
abstract class ModelManager {
  /// Whether running models in-app is supported on this platform/build.
  bool get supported;

  /// Fires whenever any model's status changes (download progress, completion,
  /// deletion). The UI listens to this instead of driving downloads itself, so
  /// a download keeps running when the user leaves the page.
  Stream<void> get changes;

  /// Current status for a single catalog model id.
  Future<ModelStatus> statusOf(String id);

  /// Statuses for every catalog model id.
  Future<Map<String, ModelStatus>> statuses();

  /// Starts (or rejoins) a manager-owned download of [id]. The download is
  /// independent of any UI and survives navigation; progress is observed via
  /// [statusOf]/[changes]. Idempotent: calling it again while running rejoins
  /// the in-flight download. Resolves when the model is ready; throws
  /// [ModelException] on failure (a partial file is kept for later resume).
  Future<void> download(String id);

  /// Removes a downloaded (or partially downloaded) model (no-op if absent).
  Future<void> delete(String id);

  /// Target for `LlamaEngine.loadModel`: a local file path (native) or a URL
  /// (web). Throws [StateError] if the model is not available.
  Future<String> loadTarget(String id);
}

/// Builds the platform-appropriate [ModelManager].
ModelManager createModelManager() => createPlatformModelManager();
