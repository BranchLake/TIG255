import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/equipment/equipment_controller.dart';
import 'package:shelter/equipment/equipment_pickers.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/scan/scan_page.dart';

import '../fake_model_installer.dart';
import '../guide/guide_test_app.dart';

class _NoPickers implements EquipmentPickers {
  @override
  Future<Uint8List?> pickPhoto(PhotoSource s) async => null;
  @override
  Future<PickedFile?> pickDocument() async => null;
}

Finder get _scanPage => find.byType(ScanPage);

/// The scan page opened with the app's real controller. These tests have
/// no image model, so the page says "not supported" at once, without asking
/// for the camera, and "Tillbaka" leads back.
Future<void> _expectScanPageWorks(WidgetTester tester) async {
  expect(_scanPage, findsOneWidget);
  expect(find.descendant(of: find.byType(AppBar), matching: find.text('Skanna skyddsrummet')),
      findsOneWidget);
  expect(find.text(ScanPage.disclaimer), findsOneWidget);
  expect(find.text('Skanningen stöds inte på den här enheten.'),
      findsOneWidget);
  expect(find.text('Tillåt kameran'), findsNothing);
  expect(find.text('Försök igen'), findsNothing);
  await tester.tap(find.byKey(const ValueKey('scan-unsupported-back')));
  await tester.pumpAndSettle();
  expect(_scanPage, findsNothing);
}

void main() {
  testWidgets('the Guide card is at the top and opens the scan',
      (tester) async {
    await pumpGuideApp(tester,
        database: openGuideDatabase(), guide: loadRealGuide());
    final card = find.byKey(const ValueKey('guide-scan'));
    expect(card, findsOneWidget);
    expect(
        find.descendant(of: card, matching: find.text('Skanna skyddsrummet')),
        findsOneWidget);
    expect(
        find.descendant(
            of: card,
            matching: find.text('Filma rummet så hittar appen utrustningen')),
        findsOneWidget);
    // Under the profile line, above the first phase.
    final profileLine = tester.getTopLeft(find.textContaining('Byggår 1972'));
    final firstPhase =
        tester.getTopLeft(find.byKey(const ValueKey('phase-sr15.fas.rensa')));
    expect(tester.getTopLeft(card).dy, greaterThan(profileLine.dy));
    expect(tester.getTopLeft(card).dy, lessThan(firstPhase.dy));

    await tester.tap(card);
    await tester.pumpAndSettle();
    await _expectScanPageWorks(tester);
    expect(card, findsOneWidget);
  });

  testWidgets('"Skanna" in Mina dokument och bilder opens the scan',
      (tester) async {
    final db = openGuideDatabase();
    final dir = Directory.systemTemp.createTempSync('scan_entry');
    addTearDown(() => dir.deleteSync(recursive: true));
    final equipment = EquipmentController(
      media: db.media,
      documents: db.documents,
      pickers: _NoPickers(),
      directory: dir,
    );
    addTearDown(equipment.dispose);
    final guide = loadRealGuide();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ShelterApp(
      database: db,
      installer: FakeModelInstaller(),
      guide: guide,
      libraryVersion: guide.library.libraryVersion,
      equipment: equipment,
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Dokument')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('folder-own')));
    await tester.pumpAndSettle();

    final scan = find.byKey(const ValueKey('add-scan'));
    expect(scan, findsOneWidget);
    expect(find.descendant(of: scan, matching: find.text('Skanna')),
        findsOneWidget);
    // Next to adding a photo.
    expect(tester.getTopLeft(scan).dy,
        greaterThanOrEqualTo(
            tester.getTopLeft(find.byKey(const ValueKey('add-camera'))).dy));
    expect(tester.getTopLeft(scan).dy,
        lessThan(tester.getTopLeft(find.text('Egna dokument')).dy));

    await tester.tap(scan);
    await tester.pumpAndSettle();
    await _expectScanPageWorks(tester);
    expect(find.text('Mina referensfoton'), findsOneWidget);
  });
}
