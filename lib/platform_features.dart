import 'package:flutter/foundation.dart';

/// What this platform can do. The app is built for Android first; the
/// Windows desktop version leaves out what its plugins can't do there.
///
/// Uses [defaultTargetPlatform], so tests can try another platform with
/// `debugDefaultTargetPlatformOverride`.
abstract final class PlatformFeatures {
  static bool get _mobile =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  /// AI on the device: Gemma and the Kamerakoll image model. Off on the
  /// desktop for now: their download uses background_downloader, which has
  /// no desktop version.
  static bool get localAi => _mobile;

  /// Scanning QR codes with the camera (mobile_scanner has no Windows or
  /// Linux version).
  static bool get qrScanner =>
      _mobile || defaultTargetPlatform == TargetPlatform.macOS;

  /// Taking a photo with the camera. On the desktop, image_picker can only
  /// pick an image file.
  static bool get cameraCapture => _mobile;

  /// The PDF reader's free pinch zoom (pdfx `PdfViewPinch`). pdfx refuses
  /// it on Windows; there the reader shows one page at a time
  /// (`PdfView`), still with zoom.
  static bool get pinchPdfViewer =>
      defaultTargetPlatform != TargetPlatform.windows;
}
