import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/gemma_service.dart';
import 'package:shelter/platform_features.dart';
import 'package:pdfx/pdfx.dart';
import 'package:shelter/ui/documents/pdf_reader_page.dart';
import 'package:shelter/ui/handover/qr_scanner.dart';

import 'ui/test_app.dart';

void main() {
  void pretend(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  test('Android has everything', () {
    pretend(TargetPlatform.android);
    expect(PlatformFeatures.localAi, isTrue);
    expect(PlatformFeatures.foregroundDownloads, isTrue);
    expect(PlatformFeatures.qrScanner, isTrue);
    expect(PlatformFeatures.cameraCapture, isTrue);
    expect(PlatformFeatures.pinchPdfViewer, isTrue);
  });

  test('Windows: local AI without foreground downloads, no QR scanning, '
      'no camera, paged PDFs', () {
    pretend(TargetPlatform.windows);
    expect(PlatformFeatures.localAi, isTrue);
    expect(PlatformFeatures.foregroundDownloads, isFalse);
    expect(PlatformFeatures.qrScanner, isFalse);
    expect(PlatformFeatures.cameraCapture, isFalse);
    expect(PlatformFeatures.pinchPdfViewer, isFalse);
  });

  testWidgets('Windows: the PDF reader uses the paged viewer', (
    tester,
  ) async {
    pretend(TargetPlatform.windows);
    // A document that never opens: the real pdfx opener checks the host
    // (dart:io), not the overridden platform, and throws an uncaught
    // PlatformNotSupportedException on Linux, where CI runs.
    final opened = <String>[];
    await pumpShelterApp(
      tester,
      database: openTestDatabase(),
      home: PdfReaderPage(
        assetPath: 'missing.pdf',
        title: 'SR 15',
        openDocument: (path) {
          opened.add(path);
          return Completer<PdfDocument>().future;
        },
      ),
    );
    expect(opened, ['missing.pdf']);
    expect(find.byType(PdfView), findsOneWidget);
    expect(find.byType(PdfViewPinch), findsNothing);
  });

  test('Linux and macOS: no local AI, so Gemma is not supported', () {
    for (final p in [TargetPlatform.linux, TargetPlatform.macOS]) {
      pretend(p);
      expect(PlatformFeatures.localAi, isFalse, reason: p.name);
      expect(GemmaService.instance.isSupportedHere, isFalse, reason: p.name);
    }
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
