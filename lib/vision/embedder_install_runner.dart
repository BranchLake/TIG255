import 'dart:async';

/// Runs one embedder download at a time. Concurrent [run] calls share the
/// running download (and all get its progress); once it ends, successfully or
/// not, the next call starts a clean new one. Without this, several callers
/// enqueued the same background task and the system stopped it.
class EmbedderInstallRunner {
  EmbedderInstallRunner(this._install);

  final Future<void> Function(void Function(int percent) onProgress) _install;
  Future<void>? _running;
  final _listeners = <void Function(int)>[];
  int _last = 0;

  bool get isRunning => _running != null;

  Future<void> run(void Function(int percent) onProgress) {
    _listeners.add(onProgress);
    if (_running != null) {
      onProgress(_last);
      return _running!;
    }
    _last = 0;
    final future = _install((p) {
      _last = p;
      for (final l in List.of(_listeners)) {
        l(p);
      }
    });
    late final Future<void> tracked;
    tracked = future.whenComplete(() {
      if (identical(_running, tracked)) {
        _running = null;
        _listeners.clear();
      }
    });
    _running = tracked;
    return tracked;
  }
}
