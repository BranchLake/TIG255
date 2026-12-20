import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shelter/vision/scan/frame_encoder.dart';
import 'package:shelter/vision/scan/scan_frame.dart';

import 'scan_test_frames.dart';

img.Image decode(EncodedFrame f) {
  final image = img.decodeBmp(f.bytes);
  expect(image, isNotNull);
  expect((image!.width, image.height), (f.width, f.height));
  return image;
}

void expectRgb(img.Pixel p, int r, int g, int b, {int tolerance = 2}) {
  expect(p.r.toInt(), closeTo(r, tolerance), reason: 'red');
  expect(p.g.toInt(), closeTo(g, tolerance), reason: 'green');
  expect(p.b.toInt(), closeTo(b, tolerance), reason: 'blue');
}

void main() {
  test('NV21 grey becomes grey, as a BMP the engine accepts', () {
    final f = encodeFrame(nv21Frame(64, 48, (x, y) => 100));
    expect(String.fromCharCodes(f.bytes.sublist(0, 2)), 'BM');
    // DIB header size 40 (BITMAPINFOHEADER), one of those flutter_edge_ai
    // detects as BMP.
    expect(ByteData.sublistView(f.bytes).getUint32(14, Endian.little), 40);
    expectRgb(decode(f).getPixel(10, 10), 100, 100, 100);
  });

  test('NV21 chroma: V then U (red stays red, blue stays blue)', () {
    // Full-range BT.601 red is about Y 76, U 85, V 255.
    final red = encodeFrame(nv21Frame(32, 32, (x, y) => 76, u: 85, v: 255));
    expectRgb(decode(red).getPixel(5, 5), 254, 0, 0, tolerance: 4);
    // Blue: Y 29, U 255, V 107.
    final blue = encodeFrame(nv21Frame(32, 32, (x, y) => 29, u: 255, v: 107));
    expectRgb(decode(blue).getPixel(5, 5), 0, 0, 254, tolerance: 4);
  });

  test('YUV420 with three planes and interleaved chroma', () {
    const w = 16, h = 8;
    final y = Uint8List(w * h)..fillRange(0, w * h, 76);
    // Pixel stride 2, as many phones give U and V (views of one buffer).
    final u = Uint8List(w * h ~/ 2)..fillRange(0, w * h ~/ 2, 85);
    final v = Uint8List(w * h ~/ 2)..fillRange(0, w * h ~/ 2, 255);
    final f = encodeFrame(ScanFrame(
      width: w,
      height: h,
      format: FramePixelFormat.yuv420,
      planes: [
        FramePlane(bytes: y, bytesPerRow: w),
        FramePlane(bytes: u, bytesPerRow: w, bytesPerPixel: 2),
        FramePlane(bytes: v, bytesPerRow: w, bytesPerPixel: 2),
      ],
    ));
    expectRgb(decode(f).getPixel(3, 3), 254, 0, 0, tolerance: 4);
  });

  test('downscales to 640 on the long side, never up', () {
    final big = encodeFrame(nv21Frame(1280, 720, (x, y) => 120));
    expect((big.width, big.height), (640, 360));
    final small = encodeFrame(nv21Frame(320, 240, (x, y) => 120));
    expect((small.width, small.height), (320, 240));
  });

  group('rotation turns the frame clockwise', () {
    // Bright in the sensor's top-left quarter only.
    ScanFrame marked(int rotation) => nv21Frame(
        40, 20, (x, y) => x < 20 && y < 10 ? 250 : 10,
        rotation: rotation);
    int lumaAt(img.Image i, int x, int y) => i.getPixel(x, y).r.toInt();

    test('0: top-left stays top-left', () {
      final i = decode(encodeFrame(marked(0)));
      expect((i.width, i.height), (40, 20));
      expect(lumaAt(i, 2, 2), greaterThan(200));
      expect(lumaAt(i, 37, 17), lessThan(30));
    });

    test('90: top-left goes to the top right', () {
      final i = decode(encodeFrame(marked(90)));
      expect((i.width, i.height), (20, 40));
      expect(lumaAt(i, 17, 2), greaterThan(200));
      expect(lumaAt(i, 2, 2), lessThan(30));
    });

    test('180: top-left goes to the bottom right', () {
      final i = decode(encodeFrame(marked(180)));
      expect(lumaAt(i, 37, 17), greaterThan(200));
      expect(lumaAt(i, 2, 2), lessThan(30));
    });

    test('270: top-left goes to the bottom left', () {
      final i = decode(encodeFrame(marked(270)));
      expect((i.width, i.height), (20, 40));
      expect(lumaAt(i, 2, 37), greaterThan(200));
      expect(lumaAt(i, 17, 2), lessThan(30));
    });
  });

  test('odd widths pad BMP rows to 4 bytes', () {
    final f = encodeFrame(nv21Frame(33, 7, (x, y) => x * 7));
    final i = decode(f);
    expectRgb(i.getPixel(32, 6), 224, 224, 224);
    expectRgb(i.getPixel(1, 0), 7, 7, 7);
  });

  test('encodeFrameInIsolate gives the same bytes', () async {
    final frame = sharpFrame(4);
    final direct = encodeFrame(frame);
    final viaIsolate = await encodeFrameInIsolate(frame);
    expect(viaIsolate.bytes, direct.bytes);
  });
}
