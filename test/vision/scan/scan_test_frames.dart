import 'dart:math';
import 'dart:typed_data';

import 'package:shelter/vision/scan/scan_frame.dart';

/// An NV21 frame (one plane, as CameraX gives it) with luma [luma] and the
/// same chroma everywhere.
ScanFrame nv21Frame(
  int width,
  int height,
  int Function(int x, int y) luma, {
  int u = 128,
  int v = 128,
  int rotation = 0,
}) {
  final bytes = Uint8List(width * height + 2 * ((width + 1) >> 1) * ((height + 1) >> 1));
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      bytes[y * width + x] = luma(x, y).clamp(0, 255);
    }
  }
  for (var i = width * height; i + 1 < bytes.length; i += 2) {
    bytes[i] = v;
    bytes[i + 1] = u;
  }
  return ScanFrame(
    width: width,
    height: height,
    format: FramePixelFormat.nv21,
    planes: [FramePlane(bytes: bytes, bytesPerRow: width)],
    rotation: rotation,
  );
}

/// Random 16-px blocks of luma between [low] and [high]: a sharp view.
/// Another [seed] is another view.
ScanFrame sharpFrame(int seed, {int low = 40, int high = 230, int w = 640, int h = 480}) {
  final r = Random(seed);
  final cols = (w + 15) ~/ 16, rows = (h + 15) ~/ 16;
  final blocks = List.generate(rows * cols, (_) => low + r.nextInt(high - low + 1));
  return nv21Frame(w, h, (x, y) => blocks[(y ~/ 16) * cols + x ~/ 16]);
}

/// A sharp pattern, but dim.
ScanFrame darkFrame(int seed) => sharpFrame(seed, low: 5, high: 45);

/// A smooth left-to-right gradient: bright enough, no edges.
ScanFrame blurryFrame({int w = 640, int h = 480}) =>
    nv21Frame(w, h, (x, y) => 70 + (x * 120) ~/ w);
