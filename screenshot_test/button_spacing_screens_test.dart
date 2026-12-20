import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/diagnostics/diag_log.dart';
import 'package:shelter/equipment/equipment_controller.dart';
import 'package:shelter/equipment/equipment_pickers.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/ask/chat_history.dart';
import 'package:shelter/ui/ask/chat_history_page.dart';
import 'package:shelter/ui/handover/scan_qr_page.dart';
import 'package:shelter/ui/more/diag_log_page.dart';
import 'package:shelter/ui/setup/year_guess_page.dart';
import 'package:shelter/ui/theme.dart';

import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import '../test/ui/handover/handover_test_support.dart';
import 'screenshot_helper.dart';

class _Pickers implements EquipmentPickers {
  @override
  Future<Uint8List?> pickPhoto(PhotoSource source) async => null;
  @override
  Future<PickedFile?> pickDocument() async => null;
}

/// The button check-over: screens where buttons sat too close, with the
/// shared `buttonSpacing` (lib/ui/theme.dart) between them.
/// Output: build/screenshots/knappar_*.png
void main() {
  setUpAll(loadAppFonts);

  /// A narrow phone with large text, where buttons wrap and stack.
  Future<void> narrow(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
  }

  /// Dokument → "Mina dokument och bilder" with one photo, so the three
  /// photo buttons (Ta foto, Välj från galleriet, Skanna) are shown.
  Future<void> ownFolder(WidgetTester tester) async {
    final database = openGuideDatabase();
    final dir = Directory.systemTemp.createTempSync('button_shot');
    addTearDown(() => dir.deleteSync(recursive: true));
    database.media.add(
        filePath: '${dir.path}/hand.jpg',
        kind: MediaKind.photo,
        label: 'Dörr mot trapphuset');
    final guide = loadRealGuide();
    final equipment = EquipmentController(
      media: database.media,
      documents: database.documents,
      pickers: _Pickers(),
      directory: dir,
      steps: [
        for (final s in guide.steps.steps)
          StepOption(s.id, s.title, enTitle: s.titleEn),
      ],
    );
    addTearDown(equipment.dispose);
    await pumpPhone(
        tester,
        ShelterApp(
          database: database,
          installer: FakeModelInstaller(),
          guide: guide,
          libraryVersion: guide.library.libraryVersion,
          equipment: equipment,
        ));
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Dokument')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('folder-own')));
    await tester.pumpAndSettle();
  }

  /// The gap in dp between the bottom of [upper] and the top of [lower].
  double gap(WidgetTester tester, Finder upper, Finder lower) =>
      tester.getTopLeft(lower).dy - tester.getBottomLeft(upper).dy;

  testWidgets('Mina dokument: Ta foto, Välj från galleriet, Skanna',
      (tester) async {
    await ownFolder(tester);
    final camera = find.byKey(const ValueKey('add-camera'));
    final gallery = find.byKey(const ValueKey('add-gallery'));
    final scan = find.byKey(const ValueKey('add-scan'));
    expect(gap(tester, camera, gallery), buttonSpacing);
    expect(gap(tester, gallery, scan), buttonSpacing);
    expect(tester.getSize(camera).height, greaterThanOrEqualTo(48));
    await saveScreenshot(tester, 'knappar_mina_dokument');
  });

  testWidgets('Mina dokument: 360 dp, textskala 1,5', (tester) async {
    await ownFolder(tester);
    await narrow(tester);
    expect(
        gap(tester, find.byKey(const ValueKey('add-camera')),
            find.byKey(const ValueKey('add-gallery'))),
        buttonSpacing);
    await saveScreenshot(tester, 'knappar_mina_dokument_360_1_5');
    expect(tester.takeException(), isNull);
  });

  Widget diagLogApp() {
    final database = ShelterDatabase.openInMemory();
    addTearDown(database.close);
    final log = DiagLog(mirror: false, clock: () => DateTime(2026, 12, 16))
      ..info('app', '=== Appen startar ===');
    return ShelterApp(
      database: database,
      installer: FakeModelInstaller(),
      home: DiagLogPage(log: log),
    );
  }

  testWidgets('Felsökningslogg: Dela, Kopiera, Rensa', (tester) async {
    await pumpPhone(tester, diagLogApp());
    await saveScreenshot(tester, 'knappar_felsokningslogg');
  });

  testWidgets('Felsökningslogg: 360 dp, textskala 1,5', (tester) async {
    await pumpPhone(tester, diagLogApp());
    await narrow(tester);
    await saveScreenshot(tester, 'knappar_felsokningslogg_360_1_5');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Skanna QR-kod: Ersätt min status och Avbryt', (tester) async {
    final scanner = FakeScanner();
    await pumpPhone(
      tester,
      MaterialApp(
        theme: buildShelterTheme(),
        home: ScanQrPage(
          service: serviceFor(phoneA(n: 1)),
          scannerBuilder: scanner.build,
        ),
      ),
    );
    scanner.scan(serviceFor(phoneA(n: 5)).buildCode());
    await tester.pumpAndSettle();
    expect(
        gap(tester, find.widgetWithText(FilledButton, 'Ersätt min status'),
            find.widgetWithText(OutlinedButton, 'Avbryt')),
        buttonSpacing);
    await saveScreenshot(tester, 'knappar_qr_forhandsvisning');
  });

  testWidgets('Gissa byggåret utan AI: Använd och Hoppa över',
      (tester) async {
    await pumpPhone(
        tester,
        ShelterApp(
          database: openGuideDatabase(),
          installer: FakeModelInstaller(),
          guide: loadRealGuide(),
          home: const YearGuessPage(),
        ));
    await saveScreenshot(tester, 'knappar_gissa_byggar_utan_ai');
  });

  testWidgets('Historik: Ta bort alla, dialog på 360 dp med textskala 1,5',
      (tester) async {
    final db = openGuideDatabase();
    final chats = ChatHistory(db.chats);
    db.chats.create(title: 'Vad ska finnas i skyddsrummet?');
    await pumpPhone(
        tester,
        ShelterApp(
          database: db,
          installer: FakeModelInstaller(),
          guide: loadRealGuide(),
          home: ChatHistoryPage(history: chats),
        ));
    await narrow(tester);
    await tester.tap(find.byKey(const ValueKey('chat-history-delete-all')));
    await tester.pumpAndSettle();
    expect(
        gap(tester, find.widgetWithText(TextButton, 'Avbryt'),
            find.widgetWithText(FilledButton, 'Radera')),
        buttonSpacing);
    await saveScreenshot(tester, 'knappar_historik_dialog_360_1_5');
    expect(tester.takeException(), isNull);
  });
}
