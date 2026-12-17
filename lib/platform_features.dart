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

  /// AI on the device: Gemma and the Kamerakoll image model. Also on
  /// Windows, for testing: LiteRT-LM runs there on the CPU (x64 only; the
  /// models' `backendsHere` is empty on Windows ARM64), and
  /// background_downloader downloads in Dart. Off on macOS and Linux, which
  /// are not built.
  static bool get localAi =>
      _mobile || defaultTargetPlatform == TargetPlatform.windows;

  /// Whether a model download runs as an Android foreground service with a
  /// notification. Only Android stops long background downloads.
  static bool get foregroundDownloads =>
      defaultTargetPlatform == TargetPlatform.android;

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
