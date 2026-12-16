import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../guide/step_list.dart';
import '../../library/library.dart';
import '../../storage/storage.dart';

/// What the guide needs: the fixed step list and the bundled library.
class GuideContent {
  const GuideContent({required this.steps, required this.library});

  final StepList steps;
  final LibraryRepository library;

  /// Opens the library and loads the step list. Never throws: returns null
  /// if either fails, and the guide then shows an error state.
  static Future<GuideContent?> load({
    Future<LibraryRepository> Function() openLibrary =
        LibraryInstaller.openBundled,
    Future<StepList> Function() loadSteps = loadBundledSteps,
  }) async {
    LibraryRepository? library;
    try {
      library = await openLibrary();
      final steps = await loadSteps();
      return GuideContent(steps: steps, library: library);
    } catch (e) {
      debugPrint('Could not load the guide: $e');
      try {
        library?.close();
      } catch (_) {}
      return null;
    }
  }

  /// The bundled SR 15 step list.
  static Future<StepList> loadBundledSteps() => StepList.load(rootBundle);
}

/// The guide's shared state: its content and which steps are ticked.
///
/// Ticks are written to [ProgressStore] at once. Only library step ids are
/// stored; notes never get a checkmark.
class GuideController extends ChangeNotifier {
  /// Give either [content] (already loaded) or [pending] (still loading).
  /// With neither, the guide is in its error state.
  GuideController(
    this._progress, {
    GuideContent? content,
    Future<GuideContent?>? pending,
  }) : _content = content,
       _loading = content == null && pending != null {
    try {
      _done.addAll(_progress.asMap().keys);
    } catch (e) {
      debugPrint('Could not read progress: $e');
    }
    if (_loading) {
      pending!.then(_loaded, onError: (Object e) {
        debugPrint('Could not load the guide: $e');
        _loaded(null);
      });
    }
  }

  final ProgressStore _progress;
  GuideContent? _content;
  bool _loading;
  bool _disposed = false;

  /// Null while loading, or when the library or the step list could not
  /// be loaded.
  GuideContent? get content => _content;

  /// True until the library and the step list have been loaded or failed.
  bool get loading => _loading;

  final _done = <String>{};

  void _loaded(GuideContent? content) {
    if (_disposed) return;
    _content = content;
    _loading = false;
    notifyListeners();
  }

  /// Reads the ticked steps from the database again, e.g. after a QR
  /// handover replaced them.
  void reload() {
    try {
      _done
        ..clear()
        ..addAll(_progress.asMap().keys);
    } catch (e) {
      debugPrint('Could not read progress: $e');
    }
    notifyListeners();
  }

  bool isDone(String stepId) => _done.contains(stepId);

  /// How many of [steps] are ticked.
  int doneCount(Iterable<GuideStep> steps) =>
      steps.where((s) => isDone(s.id)).length;

  /// Ticks or unticks [stepId] and saves it. Returns false (and changes
  /// nothing) if the database write fails.
  bool setDone(String stepId, bool done) {
    if (isDone(stepId) == done) return true;
    try {
      if (done) {
        _progress.markDone(stepId);
      } else {
        _progress.markUndone(stepId);
      }
    } catch (e) {
      debugPrint('Could not save progress for $stepId: $e');
      return false;
    }
    if (done) {
      _done.add(stepId);
    } else {
      _done.remove(stepId);
    }
    notifyListeners();
    return true;
  }

  /// Unticks every step and saves it with one database write. Returns
  /// false (and changes nothing) if the write fails. Only the ticks are
  /// cleared: the profile, media and documents stay.
  bool resetAll() {
    try {
      _progress.clear();
    } catch (e) {
      debugPrint('Could not reset progress: $e');
      return false;
    }
    _done.clear();
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
