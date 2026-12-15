import 'package:material_ui/material_ui.dart';

import '../../ai/analyzer.dart';
import '../../ai/switching_analyzer.dart';
import '../../equipment/equipment_controller.dart';
import 'guide_controller.dart';
import 'model_status.dart';
import 'profile_controller.dart';

/// Gives every screen the app's shared state. The objects themselves are
/// notifiers; listen to them with [ValueListenableBuilder].
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.profile,
    required this.model,
    required this.guide,
    required this.libraryVersion,
    this.storageAvailable = true,
    this.analyzer,
    this.switching,
    this.equipment,
    required super.child,
  });

  final ProfileController profile;
  final ModelStatusController model;

  /// The step list, the library and the ticked steps.
  final GuideController guide;

  /// Version of the bundled library, or null while it isn't wired in.
  final String? libraryVersion;

  /// False when the database is only in memory and nothing is saved.
  final bool storageAvailable;

  /// The AI engine for Fråga källorna, or null when none is available
  /// (no key in this build, or the library didn't load).
  final Analyzer? analyzer;

  /// The analyzer when it switches between Gemini and Gemma. Feeds the AI
  /// status chip and the AI mode setting in Mer. Null: the chip follows the
  /// model status.
  final SwitchingAnalyzer? switching;

  /// The user's photos and documents, or null while they aren't ready
  /// (the step list is still loading) or in tests.
  final EquipmentController? equipment;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this widget.');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      profile != oldWidget.profile ||
      model != oldWidget.model ||
      guide != oldWidget.guide ||
      libraryVersion != oldWidget.libraryVersion ||
      storageAvailable != oldWidget.storageAvailable ||
      analyzer != oldWidget.analyzer ||
      switching != oldWidget.switching ||
      equipment != oldWidget.equipment;
}
