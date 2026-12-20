import 'dart:typed_data';

import '../../language.dart';
import 'scan_frame.dart';

// Quality filter for the guided scan. Pure Dart on a downscaled copy of the
// frame's luma (Y) plane, so it is cheap enough to run on every frame the
// session looks at. The thresholds are first guesses, to be calibrated on a
// phone in a real shelter.

/// The luma copy is at most this wide (or high). Blur shows at this size;
/// at 160 px a box filter hides most of it.
const qualityLumaSide = 320;

/// Mean luma (0–255) below which a frame is too dark to recognise anything.
/// 40 is a dim cellar lit only by a corridor lamp; the UI suggests the torch.
const tooDarkMeanLuma = 40.0;

/// Variance of the Laplacian (4-neighbour) of the [qualityLumaSide] luma,
/// below which a frame is blurry (motion or focus). Sharp indoor frames
/// usually score in the hundreds; a frame shaken while walking stays near
/// 10–30. A plain concrete wall also scores low, and there is nothing to
/// recognise on it anyway.
const minSharpness = 40.0;

/// Two frames whose 64-bit dHashes differ in at most this many bits show
/// the same view: the second one is not embedded again.
const duplicateMaxHamming = 6;

/// Why a frame was not embedded. The label coaches the user.
enum FrameRejection {
  tooDark(
    'För mörkt. Tänd ficklampan.',
    'Too dark. Turn on the torch.',
  ),
  blurry(
    'Suddig bild. Håll kameran stilla.',
    'Blurry picture. Hold the camera still.',
  ),
  duplicate(
    'Samma vy som nyss. Rikta kameran mot något nytt.',
    'Same view as before. Point the camera at something new.',
  );

  const FrameRejection(this.svLabel, this.enLabel);

  final String svLabel;
  final String enLabel;

  /// The coaching text, in the app's language.
  String get label => tr(svLabel, enLabel);
}

/// A grey-scale copy of a frame, row by row.
class LumaImage {
  LumaImage(this.width, this.height, this.pixels)
      : assert(pixels.length == width * height);

  final int width;
  final int height;
  final Uint8List pixels;

  int at(int x, int y) => pixels[y * width + x];
}

/// The frame's Y plane, box-averaged down to at most [maxSide] on its long
/// side (never up). In the sensor's orientation: the measures below do not
/// depend on rotation, and dHashes are compared between frames of one
/// stream.
LumaImage downscaleLuma(ScanFrame frame, {int maxSide = qualityLumaSide}) {
  final y = frame.yPlane;
  final long = frame.width > frame.height ? frame.width : frame.height;
  final scale = long <= maxSide ? 1.0 : maxSide / long;
  final w = (frame.width * scale).round().clamp(1, frame.width);
  final h = (frame.height * scale).round().clamp(1, frame.height);
  return LumaImage(
    w,
    h,
    _boxResize(y.bytes, y.bytesPerRow, y.bytesPerPixel, frame.width,
        frame.height, w, h),
  );
}

/// Box-averages a [sw]×[sh] grey plane down to [dw]×[dh].
Uint8List _boxResize(Uint8List src, int rowStride, int pixelStride, int sw,
    int sh, int dw, int dh) {
  final out = Uint8List(dw * dh);
  for (var oy = 0; oy < dh; oy++) {
    final y0 = oy * sh ~/ dh;
    var y1 = (oy + 1) * sh ~/ dh;
    if (y1 <= y0) y1 = y0 + 1;
    for (var ox = 0; ox < dw; ox++) {
      final x0 = ox * sw ~/ dw;
      var x1 = (ox + 1) * sw ~/ dw;
      if (x1 <= x0) x1 = x0 + 1;
      var sum = 0;
      for (var yy = y0; yy < y1; yy++) {
        final row = yy * rowStride;
        for (var xx = x0; xx < x1; xx++) {
          sum += src[row + xx * pixelStride];
        }
      }
      out[oy * dw + ox] = sum ~/ ((y1 - y0) * (x1 - x0));
    }
  }
  return out;
}

/// Mean brightness, 0–255.
double meanLuma(LumaImage image) {
  var sum = 0;
  for (final p in image.pixels) {
    sum += p;
  }
  return image.pixels.isEmpty ? 0 : sum / image.pixels.length;
}

/// Variance of the 4-neighbour Laplacian over the inner pixels: high for
/// sharp edges, low for blur and flat areas.
double laplacianVariance(LumaImage image) {
  final w = image.width, h = image.height, p = image.pixels;
  if (w < 3 || h < 3) return 0;
  var sum = 0.0, sumSq = 0.0;
  var n = 0;
  for (var y = 1; y < h - 1; y++) {
    final row = y * w;
    for (var x = 1; x < w - 1; x++) {
      final i = row + x;
      final l = 4 * p[i] - p[i - 1] - p[i + 1] - p[i - w] - p[i + w];
      sum += l;
      sumSq += l * l;
      n++;
    }
  }
  final mean = sum / n;
  return sumSq / n - mean * mean;
}

/// 64-bit difference hash: the image box-averaged to 9×8, one bit per pair
/// of horizontal neighbours (set when the left one is darker).
int differenceHash(LumaImage image) {
  final small =
      _boxResize(image.pixels, image.width, 1, image.width, image.height, 9, 8);
  var hash = 0;
  for (var y = 0; y < 8; y++) {
    for (var x = 0; x < 8; x++) {
      hash <<= 1;
      if (small[y * 9 + x] < small[y * 9 + x + 1]) hash |= 1;
    }
  }
  return hash;
}

/// Number of bits that differ between two hashes.
int hammingDistance(int a, int b) {
  var v = a ^ b, n = 0;
  while (v != 0) {
    v &= v - 1;
    n++;
  }
  return n;
}

/// The measures of one frame, and why it is rejected (null: embed it).
class FrameQuality {
  const FrameQuality({
    required this.meanLuma,
    required this.sharpness,
    required this.hash,
    this.rejection,
  });

  final double meanLuma;
  final double sharpness;
  final int hash;
  final FrameRejection? rejection;

  bool get accepted => rejection == null;
}

/// Measures [frame] and decides whether it is worth embedding. Checked in
/// this order: too dark, blurry, the same view as [lastEmbeddedHash].
FrameQuality assessFrame(ScanFrame frame, {int? lastEmbeddedHash}) =>
    assessLuma(downscaleLuma(frame), lastEmbeddedHash: lastEmbeddedHash);

/// As [assessFrame], for a luma copy that is already made.
FrameQuality assessLuma(LumaImage luma, {int? lastEmbeddedHash}) {
  final mean = meanLuma(luma);
  final sharpness = laplacianVariance(luma);
  final hash = differenceHash(luma);
  FrameRejection? rejection;
  if (mean < tooDarkMeanLuma) {
    rejection = FrameRejection.tooDark;
  } else if (sharpness < minSharpness) {
    rejection = FrameRejection.blurry;
  } else if (lastEmbeddedHash != null &&
      hammingDistance(hash, lastEmbeddedHash) <= duplicateMaxHamming) {
    rejection = FrameRejection.duplicate;
  }
  return FrameQuality(
    meanLuma: mean,
    sharpness: sharpness,
    hash: hash,
    rejection: rejection,
  );
}
