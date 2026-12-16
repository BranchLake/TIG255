import 'package:material_ui/material_ui.dart';

import '../../equipment/equipment_pickers.dart';
import '../../library/library.dart';
import '../../vision/figure_index.dart';
import '../../vision/own_photo_index.dart';

/// What the Kamerakoll page needs: the figure index (null when no
/// embedder is wired in) and the photo pickers. Put above the app's
/// navigator; without it the page says "Stöds inte på den här enheten".
class CameraScope extends InheritedWidget {
  const CameraScope({
    super.key,
    required this.index,
    required this.pickers,
    this.ownPhotos,
    this.library,
    required super.child,
  });

  final FigureIndex? index;
  final EquipmentPickers pickers;

  /// The user's own photos, to compare with. Null: no "Dina bilder".
  final OwnPhotoIndex? ownPhotos;

  /// For the source chips. Without it the results show no chip.
  final LibraryRepository? library;

  static CameraScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CameraScope>();

  @override
  bool updateShouldNotify(CameraScope old) =>
      index != old.index ||
      pickers != old.pickers ||
      ownPhotos != old.ownPhotos;
}
