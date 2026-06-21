import 'package:glossa/core/llm/model_manager.dart';

/// Fallback used only on platforms that are neither dart:io nor web. In a
/// Flutter app this is never reached; it exists to satisfy the conditional
/// import in `model_manager.dart`.
ModelManager createPlatformModelManager() => _UnsupportedModelManager();

class _UnsupportedModelManager implements ModelManager {
  @override
  bool get supported => false;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<ModelStatus> statusOf(String id) async =>
      const ModelStatus(DownloadState.absent);

  @override
  Future<Map<String, ModelStatus>> statuses() async => {};

  @override
  Future<void> download(String id) async =>
      throw const ModelException('In-app models are not supported here.');

  @override
  Future<void> delete(String id) async {}

  @override
  Future<String> loadTarget(String id) async =>
      throw const ModelException('In-app models are not supported here.');
}
