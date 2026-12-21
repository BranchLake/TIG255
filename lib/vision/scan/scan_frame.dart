import 'dart:typed_data';

/// How a camera frame's bytes are laid out.
enum FramePixelFormat {
  /// One plane (as CameraX gives it for `ImageFormatGroup.nv21`): the Y
  /// rows, then the interleaved V/U rows at half resolution. Two planes
  /// (Y, then VU) are accepted too.
  nv21,

  /// Three planes, Y, U and V, each with its own row stride and pixel
  /// stride (Android's YUV_420_888).
  yuv420,
}

/// One plane of a camera frame, as the `camera` package's `Plane` has it.
class FramePlane {
  const FramePlane({
    required this.bytes,
    required this.bytesPerRow,
    this.bytesPerPixel = 1,
  });

  final Uint8List bytes;
  final int bytesPerRow;

  /// Distance between two samples of a row: 1, or 2 for interleaved chroma.
  final int bytesPerPixel;
}

/// A raw camera frame, in the sensor's orientation. Plain data, so it can
/// be sent to an isolate.
class ScanFrame {
  const ScanFrame({
    required this.width,
    required this.height,
    required this.format,
    required this.planes,
    this.rotation = 0,
  });

  /// Sensor width and height, before [rotation].
  final int width;
  final int height;
  final FramePixelFormat format;
  final List<FramePlane> planes;

  /// Degrees to turn the frame clockwise to make it upright: 0, 90, 180 or
  /// 270. On Android it is the camera's `sensorOrientation` combined with
  /// the device orientation (90 for the back camera of a phone held
  /// upright).
  final int rotation;

  FramePlane get yPlane => planes.first;
}

/// Where a [ScanSession] gets its frames: the live camera in the app, a
/// list of recorded frames in tests.
abstract interface class FrameSource {
  /// Starts delivering frames. Cancelling the subscription stops them. The
  /// session may skip frames: it keeps one embedding in flight and drops
  /// what arrives meanwhile.
  Stream<ScanFrame> frames();
}
