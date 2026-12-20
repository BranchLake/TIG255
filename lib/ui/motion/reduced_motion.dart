import 'package:material_ui/material_ui.dart';

/// True when the user has asked the phone for fewer animations
/// (Android: "Ta bort animationer"). Changes are then instant; haptics
/// still fire.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// [duration], or zero when [reduceMotion] is on.
Duration motionDuration(BuildContext context, Duration duration) =>
    reduceMotion(context) ? Duration.zero : duration;
