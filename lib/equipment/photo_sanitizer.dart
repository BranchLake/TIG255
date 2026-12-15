import 'dart:typed_data';
import 'dart:ui' as ui;

/// Longest side kept for stored photos.
const maxPhotoSide = 2048;

/// Decodes [bytes] and re-encodes them from raw pixels as PNG. Everything
/// that is not pixels (EXIF, GPS, camera and time data, thumbnails) is
/// dropped. The long side is limited to [maxSide].
Future<Uint8List> stripPhotoMetadata(
  Uint8List bytes, {
  int maxSide = maxPhotoSide,
}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (width, height) {
      final longSide = width > height ? width : height;
      if (longSide <= maxSide) return ui.TargetImageSize(width: width, height: height);
      final scale = maxSide / longSide;
      return ui.TargetImageSize(
        width: (width * scale).round().clamp(1, maxSide),
        height: (height * scale).round().clamp(1, maxSide),
      );
    },
  );
  try {
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    if (data == null) throw const FormatException('Kunde inte läsa bilden');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } finally {
    codec.dispose();
  }
}
