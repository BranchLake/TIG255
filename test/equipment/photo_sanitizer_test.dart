import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shelter/equipment/photo_sanitizer.dart';

bool _contains(Uint8List bytes, List<int> needle) {
  for (var i = 0; i + needle.length <= bytes.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length; j++) {
      if (bytes[i + j] != needle[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return true;
  }
  return false;
}

/// A JPEG with an APP1 "Exif" segment holding fake GPS text, after SOI.
Uint8List _jpegWithExif({int width = 8, int height = 8}) {
  final jpeg = img.encodeJpg(img.Image(width: width, height: height));
  final payload = [
    ...'Exif'.codeUnits, 0, 0,
    ...'GPS 59.3293N 18.0686E'.codeUnits,
  ];
  final len = payload.length + 2;
  return Uint8List.fromList([
    ...jpeg.sublist(0, 2),
    0xFF, 0xE1, len >> 8, len & 0xFF,
    ...payload,
    ...jpeg.sublist(2),
  ]);
}

void main() {
  const exif = [0x45, 0x78, 0x69, 0x66]; // "Exif"

  testWidgets('re-encoding removes the Exif segment', (tester) async {
    final input = _jpegWithExif();
    expect(_contains(input, exif), isTrue);
    final out = await tester.runAsync(() => stripPhotoMetadata(input));
    expect(_contains(out!, exif), isFalse);
    expect(_contains(out, 'eXIf'.codeUnits), isFalse);
    expect(_contains(out, 'GPS'.codeUnits), isFalse);
    // PNG signature.
    expect(out.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  });

  testWidgets('long side is limited', (tester) async {
    final input = _jpegWithExif(width: 300, height: 100);
    final out = await tester
        .runAsync(() => stripPhotoMetadata(input, maxSide: 150));
    final codec = await tester.runAsync(() => ui.instantiateImageCodec(out!));
    final frame = await tester.runAsync(() => codec!.getNextFrame());
    expect(frame!.image.width, 150);
    expect(frame.image.height, 50);
  });
}
