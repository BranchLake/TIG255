import 'package:material_ui/material_ui.dart';

import 'model_status.dart';
import 'profile_controller.dart';

/// Gives every screen the app's shared state. The objects themselves are
/// notifiers; listen to them with [ValueListenableBuilder].
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.profile,
    required this.model,
    required this.libraryVersion,
    this.storageAvailable = true,
    required super.child,
  });

  final ProfileController profile;
  final ModelStatusController model;

  /// Version of the bundled library, or null while it isn't wired in.
  final String? libraryVersion;

  /// False when the database is only in memory and nothing is saved.
  final bool storageAvailable;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this widget.');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      profile != oldWidget.profile ||
      model != oldWidget.model ||
      libraryVersion != oldWidget.libraryVersion ||
      storageAvailable != oldWidget.storageAvailable;
}
