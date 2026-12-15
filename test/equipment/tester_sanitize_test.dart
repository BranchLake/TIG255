import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shelter/equipment/photo_sanitizer.dart';

bool _has(Uint8List b, List<int> n) {
  for (var i = 0; i + n.length <= b.length; i++) {
    var ok = true;
    for (var j = 0; j < n.length && ok; j++) {
      ok = b[i + j] == n[j];
    }
    if (ok) return true;
  }
  return false;
}

void main() {
  testWidgets('real EXIF orientation 6 + GPS + XMP', (tester) async {
    final image = img.Image(width: 8, height: 4);
    image.exif.imageIfd.orientation = 6;
    image.exif.gpsIfd.gpsLatitude = 59.3293;
    image.exif.gpsIfd.gpsLatitudeRef = 'N';
    final jpeg = img.encodeJpg(image);
    final xmp = 'http://ns.adobe.com/xap/1.0/\u0000<x:xmpmeta>SECRET</x:xmpmeta>'
        .codeUnits;
    final len = xmp.length + 2;
    final withXmp = Uint8List.fromList([
      ...jpeg.sublist(0, 2), 0xFF, 0xE1, len >> 8, len & 0xFF, ...xmp,
      ...jpeg.sublist(2),
    ]);
    expect(_has(withXmp, 'Exif'.codeUnits), isTrue);
    final out = await tester.runAsync(() => stripPhotoMetadata(withXmp));
    expect(_has(out!, 'Exif'.codeUnits), isFalse);
    expect(_has(out, 'eXIf'.codeUnits), isFalse);
    expect(_has(out, 'xmp'.codeUnits), isFalse);
    expect(_has(out, 'SECRET'.codeUnits), isFalse);
    expect(_has(out, [0xFF, 0xE1]), isFalse);
    final codec = await tester.runAsync(() => ui.instantiateImageCodec(out));
    final f = await tester.runAsync(() => codec!.getNextFrame());
    // Orientation 6 on 8x4 should come out upright: 4 wide, 8 tall.
    expect([f!.image.width, f.image.height], [4, 8]);
  });
}
