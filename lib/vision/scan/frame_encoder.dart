import 'dart:isolate';
import 'dart:typed_data';

import 'scan_frame.dart';

/// Longest side of an encoded frame. The embedder scales every picture to
/// its own small input (140 vision tokens), so a larger frame only costs
/// time and memory.
const scanFrameMaxSide = 640;

/// A camera frame as an upright 24-bit BMP, which the on-device embedder
/// decodes natively. It holds pixels only: no EXIF, GPS or time data.
class EncodedFrame {
  const EncodedFrame({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}

/// Encodes [frame] off the UI isolate. See [encodeFrame].
Future<EncodedFrame> encodeFrameInIsolate(
  ScanFrame frame, {
  int maxSide = scanFrameMaxSide,
}) =>
    Isolate.run(() => encodeFrame(frame, maxSide: maxSide));

/// Converts an NV21 or YUV420 [frame] to RGB, box-averaged down to at most
/// [maxSide] on its long side (never up), turned upright by the frame's
/// rotation, as a BMP. Pure Dart, so it can run in an isolate.
EncodedFrame encodeFrame(ScanFrame frame, {int maxSide = scanFrameMaxSide}) {
  final sw = frame.width, sh = frame.height;
  final long = sw > sh ? sw : sh;
  final scale = long <= maxSide ? 1.0 : maxSide / long;
  final dw = (sw * scale).round().clamp(1, sw);
  final dh = (sh * scale).round().clamp(1, sh);
  final rgb = _toRgb(frame, dw, dh);
  final rotation = ((frame.rotation % 360) + 360) % 360;
  final quarter = rotation == 90 || rotation == 270;
  final ow = quarter ? dh : dw;
  final oh = quarter ? dw : dh;
  return EncodedFrame(
    bytes: _bmp(ow, oh, rgb, (x, y) {
      // Output pixel (x, y), top-down, back to the downscaled sensor pixel.
      final (sx, sy) = switch (rotation) {
        90 => (y, dh - 1 - x),
        180 => (dw - 1 - x, dh - 1 - y),
        270 => (dw - 1 - y, x),
        _ => (x, y),
      };
      return (sy * dw + sx) * 3;
    }),
    width: ow,
    height: oh,
  );
}

/// RGB triplets of the frame box-averaged to [dw]×[dh], sensor orientation.
Uint8List _toRgb(ScanFrame frame, int dw, int dh) {
  final sw = frame.width, sh = frame.height;
  final y = frame.yPlane;
  final chroma = _Chroma.of(frame);
  final out = Uint8List(dw * dh * 3);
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
        final row = yy * y.bytesPerRow;
        for (var xx = x0; xx < x1; xx++) {
          sum += y.bytes[row + xx * y.bytesPerPixel];
        }
      }
      final luma = sum / ((y1 - y0) * (x1 - x0));
      // Chroma is half resolution: take the sample under the block's centre.
      final (u, v) = chroma.at((x0 + x1 - 1) >> 2, (y0 + y1 - 1) >> 2);
      // Full-range BT.601 (JFIF), as Android cameras deliver it.
      final cb = u - 128, cr = v - 128;
      final i = (oy * dw + ox) * 3;
      out[i] = _clamp(luma + 1.402 * cr);
      out[i + 1] = _clamp(luma - 0.344136 * cb - 0.714136 * cr);
      out[i + 2] = _clamp(luma + 1.772 * cb);
    }
  }
  return out;
}

int _clamp(double v) => v <= 0 ? 0 : (v >= 255 ? 255 : v.round());

/// Reads U and V at half-resolution coordinates, whatever the layout.
class _Chroma {
  _Chroma({
    required this.u,
    required this.uOffset,
    required this.uRow,
    required this.uPixel,
    required this.v,
    required this.vOffset,
    required this.vRow,
    required this.vPixel,
    required this.width,
    required this.height,
  });

  factory _Chroma.of(ScanFrame f) {
    final cw = (f.width + 1) >> 1, ch = (f.height + 1) >> 1;
    switch (f.format) {
      case FramePixelFormat.nv21:
        // V, U interleaved: after the Y rows, or in a second plane.
        final FramePlane vu;
        final int offset;
        if (f.planes.length > 1) {
          vu = f.planes[1];
          offset = 0;
        } else {
          vu = f.yPlane;
          offset = f.yPlane.bytesPerRow * f.height;
        }
        return _Chroma(
          u: vu.bytes,
          uOffset: offset + 1,
          uRow: vu.bytesPerRow,
          uPixel: 2,
          v: vu.bytes,
          vOffset: offset,
          vRow: vu.bytesPerRow,
          vPixel: 2,
          width: cw,
          height: ch,
        );
      case FramePixelFormat.yuv420:
        final u = f.planes[1], v = f.planes[2];
        return _Chroma(
          u: u.bytes,
          uOffset: 0,
          uRow: u.bytesPerRow,
          uPixel: u.bytesPerPixel,
          v: v.bytes,
          vOffset: 0,
          vRow: v.bytesPerRow,
          vPixel: v.bytesPerPixel,
          width: cw,
          height: ch,
        );
    }
  }

  final Uint8List u, v;
  final int uOffset, uRow, uPixel, vOffset, vRow, vPixel, width, height;

  (int, int) at(int cx, int cy) {
    final x = cx < width ? cx : width - 1;
    final y = cy < height ? cy : height - 1;
    final ui = uOffset + y * uRow + x * uPixel;
    final vi = vOffset + y * vRow + x * vPixel;
    // A cut-short last row (some drivers drop the padding): neutral grey.
    return (ui < u.length ? u[ui] : 128, vi < v.length ? v[vi] : 128);
  }
}

/// A 24-bit bottom-up BMP (BITMAPINFOHEADER). [source] gives the index in
/// [rgb] of output pixel (x, y)'s triplet.
Uint8List _bmp(
  int w,
  int h,
  Uint8List rgb,
  int Function(int x, int y) source,
) {
  final rowBytes = (w * 3 + 3) & ~3;
  final imageSize = rowBytes * h;
  const headerSize = 14 + 40;
  final bytes = Uint8List(headerSize + imageSize);
  ByteData.sublistView(bytes)
    ..setUint8(0, 0x42) // 'B'
    ..setUint8(1, 0x4D) // 'M'
    ..setUint32(2, bytes.length, Endian.little)
    ..setUint32(10, headerSize, Endian.little)
    ..setUint32(14, 40, Endian.little) // BITMAPINFOHEADER
    ..setInt32(18, w, Endian.little)
    ..setInt32(22, h, Endian.little) // positive: rows bottom-up
    ..setUint16(26, 1, Endian.little) // colour planes
    ..setUint16(28, 24, Endian.little) // bits per pixel
    ..setUint32(30, 0, Endian.little) // BI_RGB: no compression
    ..setUint32(34, imageSize, Endian.little)
    ..setInt32(38, 2835, Endian.little) // 72 dpi
    ..setInt32(42, 2835, Endian.little);
  for (var y = 0; y < h; y++) {
    var o = headerSize + (h - 1 - y) * rowBytes;
    for (var x = 0; x < w; x++) {
      final i = source(x, y);
      bytes[o++] = rgb[i + 2]; // B
      bytes[o++] = rgb[i + 1]; // G
      bytes[o++] = rgb[i]; // R
    }
  }
  return bytes;
}
