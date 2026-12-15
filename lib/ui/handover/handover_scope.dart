import 'package:material_ui/material_ui.dart';

import '../../handover/handover.dart';
import '../../storage/storage.dart';

/// Gives the Mer tab the [HandoverService] for the QR handover (Issue #11).
///
/// Wrap the app in it where the database, step list and library version are
/// known. Without it, the QR entries in Mer stay disabled.
class HandoverScope extends InheritedWidget {
  const HandoverScope({
    super.key,
    required this.service,
    required this.onApplied,
    required super.child,
  });

  final HandoverService service;

  /// Called after a scanned code replaced this phone's status, with the
  /// saved profile. Reload the ticked steps and the profile shown in the app.
  final void Function(ShelterProfile profile) onApplied;

  static HandoverScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HandoverScope>();

  @override
  bool updateShouldNotify(HandoverScope old) =>
      service != old.service || onApplied != old.onApplied;
}

/// "2026-12-13 09:00", in the phone's local time.
String formatHandoverTime(DateTime t) {
  final l = t.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}
