import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import '../platform_features.dart';

enum PhotoSource { camera, gallery }

/// A file the user chose. [path] is where it is now; it is copied into
/// app-private storage afterwards.
class PickedFile {
  const PickedFile({required this.name, required this.path});
  final String name;
  final String path;
}

/// What the Utrustning page needs from the system pickers. Tests use a fake.
abstract class EquipmentPickers {
  /// Photo bytes as the camera or gallery gives them (still with metadata),
  /// or null if the user cancelled.
  Future<Uint8List?> pickPhoto(PhotoSource source);

  /// A document, or null if the user cancelled.
  Future<PickedFile?> pickDocument();
}

class PluginEquipmentPickers implements EquipmentPickers {
  final _imagePicker = ImagePicker();

  /// Where the platform can't take a photo (the desktop), "camera" opens
  /// the file picker for an image instead.
  @override
  Future<Uint8List?> pickPhoto(PhotoSource source) async {
    final file = await _imagePicker.pickImage(
      source: source == PhotoSource.camera && PlatformFeatures.cameraCapture
          ? ImageSource.camera
          : ImageSource.gallery,
    );
    return file?.readAsBytes();
  }

  @override
  Future<PickedFile?> pickDocument() async {
    final result = await FilePicker.pickFiles();
    if (result.isEmpty) return null;
    final file = result.first;
    final path = file.path;
    if (path == null) return null;
    return PickedFile(name: file.name, path: path);
  }
}
