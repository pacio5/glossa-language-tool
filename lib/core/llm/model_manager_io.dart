import 'dart:async';
import 'dart:io';

import 'package:glossa/core/llm/model_catalog.dart';
import 'package:glossa/core/llm/model_manager.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Native model manager (desktop + mobile: macOS, Linux, Windows, Android,
/// iOS). Downloads GGUF files to the app support directory and resolves a
/// local file path for the engine to load.
///
/// Downloads are owned by the manager (not the UI), so they keep running across
/// navigation, and a partial file (`*.part`) is kept on interruption so the
/// next attempt resumes via an HTTP Range request instead of restarting.
ModelManager createPlatformModelManager() => IoModelManager();

class IoModelManager implements ModelManager {
  IoModelManager({http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final http.Client _http;

  /// Live download progress per model id (0..1) while a download runs.
  final Map<String, double> _active = {};

  /// In-flight downloads, so repeated [download] calls rejoin instead of
  /// starting a second transfer.
  final Map<String, Future<void>> _inflight = {};

  final StreamController<void> _changes = StreamController<void>.broadcast();

  Directory? _dir;

  @override
  bool get supported => true;

  @override
  Stream<void> get changes => _changes.stream;

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  Future<Directory> _modelsDir() async {
    final cached = _dir;
    if (cached != null) return cached;
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/models');
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return _dir = dir;
  }

  Future<File> _fileFor(CatalogModel model) async =>
      File('${(await _modelsDir()).path}/${model.fileName}');

  @override
  Future<ModelStatus> statusOf(String id) async {
    final progress = _active[id];
    if (progress != null) {
      return ModelStatus(DownloadState.downloading, progress: progress);
    }
    final model = catalogModelById(id);
    if (model == null) return const ModelStatus(DownloadState.absent);
    final file = await _fileFor(model);
    if (file.existsSync() && await file.length() > 0) {
      return const ModelStatus(DownloadState.ready);
    }
    return const ModelStatus(DownloadState.absent);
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
  Future<void> download(String id) {
    final existing = _inflight[id];
    if (existing != null) return existing;
    final future = _run(id);
    _inflight[id] = future;
    // Drop the registry entry when finished; discard remove()'s return.
    unawaited(future.whenComplete(() => _inflight.remove(id)));
    return future;
  }

  Future<void> _run(String id) async {
    final model = catalogModelById(id);
    if (model == null) {
      throw ModelException('Unknown model: $id');
    }
    final target = await _fileFor(model);
    final part = File('${target.path}.part');

    _active[id] = 0;
    _notify();
    IOSink? sink;
    try {
      // Resume from a previous partial file via an HTTP Range request.
      var have = part.existsSync() ? await part.length() : 0;
      final request = http.Request('GET', Uri.parse(model.url));
      if (have > 0) request.headers['range'] = 'bytes=$have-';

      final response = await _http.send(request);
      final resuming = response.statusCode == 206;
      if (response.statusCode != 200 && response.statusCode != 206) {
        throw ModelException(
          'Download failed (HTTP ${response.statusCode}) for ${model.name}.',
        );
      }
      // Server ignored the Range (sent the whole file): start over.
      if (!resuming) have = 0;

      final total = (response.contentLength ?? model.sizeBytes) + have;
      var received = have;
      var lastPct = -1;
      sink = part.openWrite(
        mode: resuming ? FileMode.append : FileMode.write,
      );
      await for (final chunk in response.stream) {
        received += chunk.length;
        sink.add(chunk);
        final pct = total > 0 ? (received * 100 ~/ total) : 0;
        if (pct != lastPct) {
          lastPct = pct;
          _active[id] = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          _notify();
        }
      }
      await sink.close();
      sink = null;
      // Only a fully written file becomes the real model.
      if (target.existsSync()) await target.delete();
      await part.rename(target.path);
    } catch (e) {
      // Keep the .part on failure so a later attempt resumes via Range.
      await sink?.close();
      if (e is ModelException) rethrow;
      throw ModelException('Download of ${model.name} failed: $e');
    } finally {
      _active.remove(id);
      _notify();
    }
  }

  @override
  Future<void> delete(String id) async {
    final model = catalogModelById(id);
    if (model == null) return;
    final file = await _fileFor(model);
    final part = File('${file.path}.part');
    if (file.existsSync()) await file.delete();
    if (part.existsSync()) await part.delete();
    _notify();
  }

  @override
  Future<String> loadTarget(String id) async {
    final model = catalogModelById(id);
    if (model == null) {
      throw ModelException('Unknown model: $id');
    }
    final file = await _fileFor(model);
    if (!file.existsSync() || await file.length() == 0) {
      throw ModelException('Model "${model.name}" is not downloaded yet.');
    }
    return file.path;
  }
}
