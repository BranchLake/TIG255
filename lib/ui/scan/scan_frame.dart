import 'package:flutter/foundation.dart';

/// One plane of a raw camera frame.
@immutable
class ScanFramePlane {
  const ScanFramePlane({
    required this.bytes,
    required this.bytesPerRow,
    this.bytesPerPixel,
  });

  final Uint8List bytes;
  final int bytesPerRow;
  final int? bytesPerPixel;
}

/// A raw frame from the live camera, as the camera gave it.
///
/// On Android the format is NV21: one plane, the Y (luma) values for
/// [width] × [height] pixels, followed by interleaved V/U values at half
/// resolution. Nothing is decoded or encoded here, and no metadata (EXIF,
/// GPS) exists in a raw frame.
@immutable
class ScanFrame {
  const ScanFrame({
    required this.planes,
    required this.width,
    required this.height,
    required this.rotationDegrees,
  });

  final List<ScanFramePlane> planes;

  /// Size of the frame in the sensor's orientation.
  final int width;
  final int height;

  /// Clockwise rotation (0, 90, 180 or 270) that turns the frame upright
  /// as the user sees it.
  final int rotationDegrees;
}

/// Receives frames from the camera.
typedef ScanFrameCallback = void Function(ScanFrame frame);

/// Lets through at most [maxPerSecond] frames a second and drops the rest.
class FrameThrottle {
  FrameThrottle({this.maxPerSecond = 2, Duration Function()? clock})
      : assert(maxPerSecond > 0),
        _clock = clock ?? _stopwatchClock();

  final int maxPerSecond;
  final Duration Function() _clock;
  Duration? _last;

  Duration get _interval =>
      Duration(microseconds: Duration.microsecondsPerSecond ~/ maxPerSecond);

  /// Whether a frame arriving now should be let through.
  bool admit() {
    final now = _clock();
    final last = _last;
    if (last != null && now - last < _interval) return false;
    _last = now;
    return true;
  }

  /// Forgets the last frame, so the next one is let through.
  void reset() => _last = null;

  static Duration Function() _stopwatchClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }
}
