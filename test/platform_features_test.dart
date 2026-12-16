import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/gemma_service.dart';
import 'package:shelter/platform_features.dart';
import 'package:shelter/ui/handover/qr_scanner.dart';

void main() {
  void pretend(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  test('Android has everything', () {
    pretend(TargetPlatform.android);
    expect(PlatformFeatures.localAi, isTrue);
    expect(PlatformFeatures.qrScanner, isTrue);
    expect(PlatformFeatures.cameraCapture, isTrue);
  });

  test('Windows: no local AI, no QR scanning, no camera', () {
    pretend(TargetPlatform.windows);
    expect(PlatformFeatures.localAi, isFalse);
    expect(PlatformFeatures.qrScanner, isFalse);
    expect(PlatformFeatures.cameraCapture, isFalse);
  });

  test('Windows: Gemma reports that it is not supported', () {
    pretend(TargetPlatform.windows);
    expect(GemmaService.instance.isSupportedHere, isFalse);
  });

  testWidgets('Windows: the QR scanner reports unavailable at once', (
    tester,
  ) async {
    pretend(TargetPlatform.windows);
    QrScanProblem? problem;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => cameraScannerBuilder(
            context,
            (_) => fail('no code on Windows'),
            (p) => problem = p,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(problem, QrScanProblem.unavailable);
  });
}
