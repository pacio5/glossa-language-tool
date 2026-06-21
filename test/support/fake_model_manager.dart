import 'package:glossa/core/llm/model_manager.dart';

/// Inert [ModelManager] for widget tests: no filesystem, no models.
class FakeModelManager implements ModelManager {
  @override
  bool get supported => true;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<ModelStatus> statusOf(String id) async =>
      const ModelStatus(DownloadState.absent);

  @override
  Future<Map<String, ModelStatus>> statuses() async => {};

  @override
  Future<void> download(String id) async =>
      throw const ModelException('not in tests');

  @override
  Future<void> delete(String id) async {}

  @override
  Future<String> loadTarget(String id) async =>
      throw const ModelException('not in tests');
}
