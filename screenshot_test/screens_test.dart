import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/ai_mode_settings.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/gemma_settings.dart';
import 'package:shelter/ai/online_ai.dart';
import 'package:shelter/ai/switching_analyzer.dart';
import 'package:shelter/equipment/equipment_controller.dart';
import 'package:shelter/equipment/equipment_pickers.dart';
import 'package:shelter/equipment/scan_frame_saver.dart';
import 'package:shelter/language.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/scan/scan_session_controller.dart';
import 'package:shelter/ui/scan/scan_view_state.dart';
import 'package:shelter/ui/storage_error_app.dart';

import '../test/ai/switching_analyzer_test.dart' show FakeAnalyzer, FakeProbe;
import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart' show loadRealGuide;
import 'scan_screens_helper.dart';
import 'screenshot_helper.dart';

class _NoLanguageStore implements LanguageStore {
  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String language) async {}
}

class _NoStore implements OnlineAiStore {
  _NoStore([this.saved]);
  final String? saved;
  @override
  Future<String?> read() async => saved;
  @override
  Future<void> write(String choice) async {}
}

/// One PNG per screen in build/screenshots/. Look at them, and compare them
/// with the Figma wireframes. Add a block here for every new screen.
void main() {
  setUpAll(loadAppFonts);

  const profile = ShelterProfile(
    name: 'Källaren, Storgatan 4',
    places: 60,
    constructionYear: 1972,
    setupCompleted: true,
  );

  ShelterDatabase db({ShelterProfile? saved}) {
    final database = ShelterDatabase.openInMemory();
    addTearDown(database.close);
    if (saved != null) database.profile.save(saved);
    return database;
  }

  Widget app(
    ShelterDatabase database, {
    FakeModelInstaller? installer,
    String? libraryVersion,
    bool withLibrary = false,
  }) =>
      ShelterApp(
        database: database,
        installer: installer ?? FakeModelInstaller(),
        libraryVersion: libraryVersion,
        // The bundled step list and library: Mer then shows the library
        // version and the QR handover, as in the real app.
        guide: withLibrary ? loadRealGuide() : null,
      );

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  // Figma 1.1 Gör appen redo – AI-modell
  testWidgets('1.1 AI-modell', (tester) async {
    await pumpPhone(tester, app(db()));
    await saveScreenshot(tester, '1_1_ai_modell');
  });

  testWidgets('1.1 AI-modell, nedladdning pågår', (tester) async {
    await pumpPhone(
        tester, app(db(), installer: FakeModelInstaller(hang: true)));
    await tapText(tester, 'Ladda ner nu');
    await saveScreenshot(tester, '1_1_ai_modell_nedladdning');
  });

  testWidgets('1.1 AI-modell, nedladdad', (tester) async {
    await pumpPhone(tester, app(db()));
    await tapText(tester, 'Ladda ner nu');
    await saveScreenshot(tester, '1_1_ai_modell_klar');
  });

  testWidgets('1.1 AI-modell, misslyckades', (tester) async {
    await pumpPhone(
        tester,
        app(db(),
            installer: FakeModelInstaller(failWith: Exception('nätverk'))));
    await tapText(tester, 'Ladda ner nu');
    await saveScreenshot(tester, '1_1_ai_modell_fel');
  });

  testWidgets('1.1 AI-modell, stöds inte', (tester) async {
    await pumpPhone(tester,
        app(db(), installer: FakeModelInstaller(isSupportedHere: false)));
    await saveScreenshot(tester, '1_1_ai_modell_stods_inte');
  });

  // Figma 1.2 Gör appen redo – Skyddsrumsprofil
  testWidgets('1.2 Skyddsrumsprofil', (tester) async {
    await pumpPhone(tester, app(db()));
    await tapText(tester, 'Hoppa över');
    await saveScreenshot(tester, '1_2_skyddsrumsprofil');
  });

  testWidgets('1.2 Skyddsrumsprofil, fel i fälten', (tester) async {
    await pumpPhone(tester, app(db()));
    await tapText(tester, 'Hoppa över');
    await tester.enterText(find.byType(TextField).at(1), '0');
    await tester.enterText(find.byType(TextField).at(2), '1900');
    await tapText(tester, 'Fortsätt');
    await saveScreenshot(tester, '1_2_skyddsrumsprofil_fel');
  });

  // Figma 1.3 Byggår – AI-gissning
  testWidgets('1.3 Byggår', (tester) async {
    await pumpPhone(tester, app(db()));
    await tapText(tester, 'Hoppa över');
    await tapText(tester, 'Vet inte byggåret');
    await saveScreenshot(tester, '1_3_byggar');
  });

  // Figma 2.1 Guide – Faser
  testWidgets('2.1 Guide', (tester) async {
    await pumpPhone(tester,
        app(db(saved: profile),
            installer: FakeModelInstaller(installed: true),
            withLibrary: true));
    await saveScreenshot(tester, '2_1_guide');
  });

  // Figma 2.1 Guide – Faser, scrolled to "Återställ guiden"
  ShelterDatabase withTicks() {
    final database = db(saved: profile);
    for (final id in [
      'sr15.tomning',
      'sr15.fredsinredning',
      'sr15.luftsluss',
      'sr15.ventilation.aggregat',
    ]) {
      database.progress.markDone(id);
    }
    return database;
  }

  Future<void> scrollToReset(WidgetTester tester) async {
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('guide-reset')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
  }

  testWidgets('2.1 Guide, återställ-knappen', (tester) async {
    await pumpPhone(tester,
        app(withTicks(),
            installer: FakeModelInstaller(installed: true),
            withLibrary: true));
    await scrollToReset(tester);
    await saveScreenshot(tester, '2_1_guide_aterstall');
  });

  testWidgets('2.1 Guide, återställ-dialogen', (tester) async {
    await pumpPhone(tester,
        app(withTicks(),
            installer: FakeModelInstaller(installed: true),
            withLibrary: true));
    await scrollToReset(tester);
    await tapText(tester, 'Återställ guiden');
    await saveScreenshot(tester, '2_1_guide_aterstall_dialog');
  });

  // Figma 3.1 Fråga källorna
  testWidgets('3.1 Fråga källorna', (tester) async {
    await pumpPhone(tester, app(db(saved: profile)));
    await tapText(tester, 'Fråga');
    await saveScreenshot(tester, '3_1_fraga');
  });

  // Figma 4.1 Dokument
  testWidgets('4.1 Dokument', (tester) async {
    await pumpPhone(tester, app(db(saved: profile)));
    await tapText(tester, 'Dokument');
    await saveScreenshot(tester, '4_1_dokument');
  });

  // Figma 5.1 Mer
  testWidgets('5.1 Mer', (tester) async {
    await pumpPhone(
        tester,
        app(db(saved: profile),
            installer: FakeModelInstaller(installed: true), withLibrary: true));
    await tapText(tester, 'Mer');
    await saveScreenshot(tester, '5_1_mer');
  });

  // AI-läge: the picker from the AI status chip. No Gemini key and the
  // model isn't downloaded, so two choices are greyed out with a reason.
  testWidgets('AI-läge, väljare', (tester) async {
    final switching = SwitchingAnalyzer(
      online: FakeAnalyzer(available: false),
      onDevice: FakeAnalyzer(available: false),
      probe: FakeProbe(true),
      settings: AiModeSettings(store: MemoryAiModeStore()),
    );
    addTearDown(switching.dispose);
    await switching.start();
    await pumpPhone(
      tester,
      ShelterApp(
        database: db(saved: profile),
        installer: FakeModelInstaller(),
        guide: loadRealGuide(),
        analyzer: switching,
      ),
    );
    await tester.tap(find.bySemanticsLabel(RegExp('^AI-läge: ')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'ai_lage_valjare');
  });

  // AI-läge: everything works, so all four choices can be picked; then
  // Ingen AI is picked and Mer and Fråga show it.
  testWidgets('AI-läge, alla val, Ingen AI i Mer och Fråga', (tester) async {
    final switching = SwitchingAnalyzer(
      online: FakeAnalyzer(),
      onDevice: FakeAnalyzer(),
      probe: FakeProbe(true),
      settings: AiModeSettings(store: MemoryAiModeStore()),
    );
    addTearDown(switching.dispose);
    await switching.start();
    await pumpPhone(
      tester,
      ShelterApp(
        database: db(saved: profile),
        installer: FakeModelInstaller(installed: true),
        guide: loadRealGuide(),
        analyzer: switching,
      ),
    );
    await tester.tap(find.bySemanticsLabel(RegExp('^AI-läge: ')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'ai_lage_valjare_alla');
    await tester.tap(find.text('Ingen AI').last);
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'ai_lage_ingen_ai_guide');
    await tapText(tester, 'Mer');
    await saveScreenshot(tester, 'ai_lage_ingen_ai_mer');
    await tapText(tester, 'Fråga');
    await saveScreenshot(tester, 'ai_lage_ingen_ai_fraga');
  });

  // Ingen AI after a failed answer: neutral banner, retry disabled. Then the
  // same at 360 dp and text x2.0, where the top bar has the compact chip.
  testWidgets('AI-läge, Ingen AI efter fel, och kompakt chip', (tester) async {
    final switching = SwitchingAnalyzer(
      online: FakeAnalyzer(error: const AiException(AiErrorKind.timeout)),
      onDevice: FakeAnalyzer(error: const AiException(AiErrorKind.timeout)),
      probe: FakeProbe(true),
      settings: AiModeSettings(store: MemoryAiModeStore()),
    );
    addTearDown(switching.dispose);
    await switching.start();
    await pumpPhone(
      tester,
      ShelterApp(
        database: db(saved: profile),
        installer: FakeModelInstaller(installed: true),
        guide: loadRealGuide(),
        analyzer: switching,
      ),
    );
    await tapText(tester, 'Fråga');
    await tester.enterText(find.byType(TextField), 'Hur många platser?');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'ai_lage_fraga_fel_auto');
    await tester.tap(find.bySemanticsLabel(RegExp('^AI-läge: ')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ingen AI').last);
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'ai_lage_fraga_fel_ingen_ai');
    tester.view.physicalSize = const Size(360, 640) * phonePixelRatio;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'ai_lage_kompakt_chip_fraga');
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Guide')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'ai_lage_kompakt_chip_guide');
    await tester.tap(find.bySemanticsLabel(RegExp('^AI-läge: ')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'ai_lage_kompakt_chip_valjare');
  });

  testWidgets('5.1 Mer, stöds inte och tom profil', (tester) async {
    await pumpPhone(
        tester,
        app(db(saved: const ShelterProfile(setupCompleted: true)),
            installer: FakeModelInstaller(isSupportedHere: false),
            withLibrary: true));
    await tapText(tester, 'Mer');
    await saveScreenshot(tester, '5_1_mer_stods_inte');
  });

  // Mer → Online-tjänst (Gemini or Groq). Not in Figma. Both keys present.
  testWidgets('5.1 Mer, välj online-tjänst', (tester) async {
    OnlineAiSettings.instance =
        OnlineAiSettings(store: _NoStore(), hasGemini: true, hasGroq: true);
    addTearDown(() => OnlineAiSettings.instance = OnlineAiSettings());
    // With a key, the app would build the real analyzer, whose network
    // check needs the connectivity plugin. Fakes stand in for it.
    final switching = SwitchingAnalyzer(
      online: FakeAnalyzer(),
      onDevice: FakeAnalyzer(),
      probe: FakeProbe(true),
      settings: AiModeSettings(store: MemoryAiModeStore()),
    );
    addTearDown(switching.dispose);
    await switching.start();
    await pumpPhone(
      tester,
      ShelterApp(
        database: db(saved: profile),
        installer: FakeModelInstaller(installed: true),
        guide: loadRealGuide(),
        analyzer: switching,
      ),
    );
    await tapText(tester, 'Mer');
    await tester.tap(find.widgetWithText(ListTile, 'Online-tjänst'));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '5_1_mer_online_ai');
  });

  // Mer → Språk (Swedish or English). Not in Figma.
  testWidgets('5.1 Mer, välj språk', (tester) async {
    LanguageSettings.instance = LanguageSettings(store: _NoLanguageStore());
    addTearDown(() => LanguageSettings.instance = LanguageSettings());
    await pumpPhone(tester,
        app(db(saved: profile), installer: FakeModelInstaller(installed: true)));
    await tapText(tester, 'Mer');
    await tapText(tester, 'Språk');
    await saveScreenshot(tester, '5_1_mer_sprak');
  });

  // Mer in English, after choosing it under Språk.
  testWidgets('5.1 Mer, på engelska', (tester) async {
    LanguageSettings.instance = LanguageSettings(store: _NoLanguageStore());
    addTearDown(() => LanguageSettings.instance = LanguageSettings());
    await pumpPhone(tester,
        app(db(saved: profile), installer: FakeModelInstaller(installed: true)));
    await tapText(tester, 'Mer');
    await tapText(tester, 'Språk');
    await tapText(tester, 'English');
    await saveScreenshot(tester, '5_1_mer_english');
  });

  // Mer → Online-tjänst lost its key: Gemini was saved, but this build only
  // has a Groq key. Mer warns in red, and the AI-läge picker names Gemini.
  testWidgets('5.1 Mer, vald online-tjänst saknar nyckel', (tester) async {
    OnlineAiSettings.instance = OnlineAiSettings(
      store: _NoStore('gemini'),
      hasGemini: false,
      hasGroq: true,
    );
    addTearDown(() => OnlineAiSettings.instance = OnlineAiSettings());
    await OnlineAiSettings.instance.load();
    // The routing engine has nothing for Gemini: online is unavailable.
    final switching = SwitchingAnalyzer(
      online: FakeAnalyzer(available: false),
      onDevice: FakeAnalyzer(),
      probe: FakeProbe(true),
      settings: AiModeSettings(store: MemoryAiModeStore()),
    );
    addTearDown(switching.dispose);
    await switching.start();
    await pumpPhone(
      tester,
      ShelterApp(
        database: db(saved: profile),
        installer: FakeModelInstaller(installed: true),
        guide: loadRealGuide(),
        analyzer: switching,
      ),
    );
    await tapText(tester, 'Mer');
    await saveScreenshot(tester, '5_1_mer_online_tjanst_saknar_nyckel');
    await tester.tap(find.widgetWithText(ListTile, 'AI-läge'));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'ai_lage_valjare_online_tjanst_saknar_nyckel');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Online-tjänst'));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '5_1_mer_online_tjanst_saknar_nyckel_dialog');
  });

  // Mer → Skyddsrumsprofil (the 1.2 form in edit mode)
  testWidgets('5.1 Mer, redigera profil', (tester) async {
    await pumpPhone(tester, app(db(saved: profile)));
    await tapText(tester, 'Mer');
    await tapText(tester, 'Skyddsrumsprofil');
    await saveScreenshot(tester, '5_2_redigera_profil');
  });

  // ---- Tester: edge cases (long text, large font, small screen, keyboard)

  const longName = 'Brf Solgläntan, skyddsrummet i källaren under '
      'trapphus C, Långa vägen 123B';
  const longProfile = ShelterProfile(
    name: longName,
    places: 60,
    constructionYear: 1972,
    setupCompleted: true,
  );

  /// A small phone (360 × 640) with an optional text scale and keyboard.
  Future<void> small(WidgetTester tester,
      {double textScale = 1, double keyboard = 0}) async {
    tester.view.physicalSize = const Size(360, 640) * phonePixelRatio;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    if (keyboard > 0) {
      tester.view.viewInsets =
          FakeViewPadding(bottom: keyboard * phonePixelRatio);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('T Guide, långt namn', (tester) async {
    await pumpPhone(tester,
        app(db(saved: longProfile), installer: FakeModelInstaller(installed: true)));
    await saveScreenshot(tester, 't_guide_langt_namn');
  });

  testWidgets('T Mer, långt namn', (tester) async {
    await pumpPhone(tester, app(db(saved: longProfile)));
    await tapText(tester, 'Mer');
    await saveScreenshot(tester, 't_mer_langt_namn');
  });

  for (final scale in [1.5, 2.0]) {
    final s = scale.toString().replaceAll('.', '_');

    testWidgets('T 1.1 liten skärm, text $scale', (tester) async {
      await pumpPhone(tester,
          app(db(), installer: FakeModelInstaller(failWith: Exception('x'))));
      await small(tester, textScale: scale);
      await tapText(tester, 'Ladda ner nu');
      await saveScreenshot(tester, 't_1_1_liten_text_$s');
    });

    testWidgets('T 1.2 liten skärm, text $scale, fel', (tester) async {
      await pumpPhone(tester, app(db()));
      await small(tester, textScale: scale);
      await tapText(tester, 'Hoppa över');
      await tester.enterText(find.byType(TextField).at(1), '0');
      await tapText(tester, 'Fortsätt');
      await saveScreenshot(tester, 't_1_2_liten_text_$s');
    });

    testWidgets('T 1.3 liten skärm, text $scale', (tester) async {
      await pumpPhone(tester, app(db()));
      await small(tester, textScale: scale);
      await tapText(tester, 'Hoppa över');
      await tester.scrollUntilVisible(
          find.text('Vet inte byggåret'), 100,
          scrollable: find.byType(Scrollable).first);
      await tapText(tester, 'Vet inte byggåret');
      await saveScreenshot(tester, 't_1_3_liten_text_$s');
    });

    for (final (tab, file) in [
      ('Guide', 'guide'),
      ('Fråga', 'fraga'),
      ('Dokument', 'dokument'),
      ('Mer', 'mer'),
    ]) {
      testWidgets('T $tab liten skärm, text $scale', (tester) async {
        await pumpPhone(tester,
            app(db(saved: longProfile),
                installer: FakeModelInstaller(installed: true)));
        await small(tester, textScale: scale);
        await tester.tap(find.descendant(
            of: find.byType(NavigationBar), matching: find.text(tab)));
        await tester.pumpAndSettle();
        await saveScreenshot(tester, 't_${file}_liten_text_$s');
      });
    }
  }

  testWidgets('T 1.2 liten skärm, normal text, fel', (tester) async {
    await pumpPhone(tester, app(db()));
    await small(tester);
    await tapText(tester, 'Hoppa över');
    await tester.enterText(find.byType(TextField).at(1), '0');
    await tester.enterText(find.byType(TextField).at(2), '1900');
    await tapText(tester, 'Fortsätt');
    await saveScreenshot(tester, 't_1_2_liten_text_1_0_fel');
  });

  testWidgets('T lagring saknas, steg 1', (tester) async {
    await pumpPhone(tester,
        ShelterApp(database: db(), installer: FakeModelInstaller(),
            storageAvailable: false));
    await saveScreenshot(tester, 't_lagring_steg1');
  });

  testWidgets('T lagring saknas, Mer', (tester) async {
    await pumpPhone(tester,
        ShelterApp(database: db(saved: profile),
            installer: FakeModelInstaller(), storageAvailable: false));
    await tapText(tester, 'Mer');
    await saveScreenshot(tester, 't_lagring_mer');
  });

  testWidgets('T ingen databas alls', (tester) async {
    await pumpPhone(tester, const StorageErrorApp());
    await saveScreenshot(tester, 't_lagring_fel');
  });

  testWidgets('T 1.2 tangentbord öppet, liten skärm', (tester) async {
    await pumpPhone(tester, app(db()));
    await small(tester, textScale: 1.5, keyboard: 280);
    await tapText(tester, 'Hoppa över');
    await saveScreenshot(tester, 't_1_2_tangentbord');
  });

  // Mer → AI-minne (offline): the dialog on an 8 GB and a 4 GB phone, and
  // the row after choosing Stort. Real Mer (library, QR rows).
  Future<void> memoryApp(WidgetTester tester, int ram) async {
    final old = GemmaSettings.instance;
    addTearDown(() => GemmaSettings.instance = old);
    GemmaSettings.instance =
        GemmaSettings(store: _MemoryStore(), readRam: () async => ram);
    await GemmaSettings.instance.load();
    await pumpPhone(
        tester,
        app(db(saved: profile),
            installer: FakeModelInstaller(installed: true), withLibrary: true));
    await tapText(tester, 'Mer');
    await tapText(tester, 'AI-minne (offline)');
  }

  testWidgets('AI-minne, dialog 8 GB', (tester) async {
    await memoryApp(tester, 8000000000);
    await saveScreenshot(tester, 'ai_minne_01_dialog');
    await tapText(tester, 'Stort (8 192)');
    await saveScreenshot(tester, 'ai_minne_02_stort_valt');
  });

  testWidgets('AI-minne, dialog 4 GB', (tester) async {
    await memoryApp(tester, 4000000000);
    await saveScreenshot(tester, 'ai_minne_03_stort_avstangt');
  });

  // Skanna skyddsrummet (no Figma frame; based on Kamerakoll). The overlay
  // must read over any camera image: a dark and a bright stand-in. Every
  // fixture uses the real catalog names and the controller's own texts.
  testWidgets('Skanna, skannar med topp 3', (tester) async {
    await pumpPhone(tester, scanScreen(realScanning()));
    await decodeImages(tester);
    await saveScreenshot(tester, 'skanna_01_skannar');
  });

  testWidgets('Skanna, skannar över ljus bild', (tester) async {
    await pumpPhone(
        tester, scanScreen(realScanning(torchOn: true), bright: true));
    await decodeImages(tester);
    await saveScreenshot(tester, 'skanna_02_skannar_ljus_bild');
  });

  testWidgets('Skanna, behöver bildmodellen', (tester) async {
    await pumpPhone(
        tester,
        scanScreen(const ScanViewState(
            phase: ScanPhase.needsModel, downloadBytes: 388000000)));
    await saveScreenshot(tester, 'skanna_03_behover_modell');
  });

  testWidgets('Skanna, sammanfattning', (tester) async {
    await pumpPhone(
        tester,
        scanScreen(realScanning(checking: false).copyWith(
            phase: ScanPhase.stopped,
            // Three items found, up to two frames each.
            summary: ScanSessionController.saveSummary(
                const ScanSaveResult(saved: 5)))));
    await saveScreenshot(tester, 'skanna_04_sammanfattning');
  });

  // With more items found the chips scroll sideways: still one line.
  testWidgets('Skanna, hela katalogen med några hittade', (tester) async {
    await pumpPhone(
        tester,
        scanScreen(realScanning(found: const {
          'skyddsdorr',
          'tatningslister',
          'gastat-dorr',
          'luftsluss',
          'ventilationsaggregat',
          'filter',
        })));
    await decodeImages(tester);
    await saveScreenshot(tester, 'skanna_05_hela_katalogen');
  });

  testWidgets('Skanna, tillåt kameran', (tester) async {
    await pumpPhone(tester, scanScreen(const ScanViewState()));
    await saveScreenshot(tester, 'skanna_06_tillat_kameran');
  });

  testWidgets('Skanna, förbereder bibliotekets bilder', (tester) async {
    await pumpPhone(
        tester,
        scanScreen(
            const ScanViewState(phase: ScanPhase.preparing, progress: 40)));
    await saveScreenshot(tester, 'skanna_07_forbereder');
  });

  testWidgets('Skanna, redo att starta', (tester) async {
    await pumpPhone(
        tester,
        scanScreen(ScanViewState(
            phase: ScanPhase.ready, coverage: catalogCoverage(const {}))));
    await saveScreenshot(tester, 'skanna_08_redo');
  });

  testWidgets('Skanna, för mörkt med ficklampan tänd', (tester) async {
    await pumpPhone(
        tester,
        scanScreen(realScanning(torchOn: true, checking: false).copyWith(
            coaching: ScanSessionController.tooDarkWithTorchText)));
    await decodeImages(tester);
    await saveScreenshot(tester, 'skanna_09_for_morkt_ficklampa');
  });

  testWidgets('Skanna, stöds inte', (tester) async {
    await pumpPhone(
        tester,
        scanScreen(ScanViewState(
            phase: ScanPhase.unsupported,
            message: ScanSessionController.unsupportedText)));
    await saveScreenshot(tester, 'skanna_10_stods_inte');
  });

  // The scan's entry points (not in Figma; the owner's choice): a card at
  // the top of the Guide tab, and "Skanna" next to adding a photo.
  testWidgets('Skanna, kort överst i Guide', (tester) async {
    await pumpPhone(tester,
        app(db(saved: profile),
            installer: FakeModelInstaller(installed: true),
            withLibrary: true));
    await saveScreenshot(tester, 'skanna_00_guide_kort');
  });

  /// Dokument → "Mina dokument och bilder" with a hand-taken photo and a
  /// scan photo linked to its step. Returns the scan photo.
  Future<MediaRef> ownFolder(WidgetTester tester) async {
    final database = db(saved: profile);
    final dir = Directory.systemTemp.createTempSync('scan_shot');
    addTearDown(() => dir.deleteSync(recursive: true));
    // No picture files: real ones never finish loading in a widget test,
    // so the tiles show their placeholder, as in 4_1_dokument_med_innehall.
    database.media.add(
        filePath: '${dir.path}/hand.jpg',
        kind: MediaKind.photo,
        label: 'Dörr mot trapphuset');
    final scan = database.media.add(
        filePath: '${dir.path}/scan.jpg',
        kind: MediaKind.photo,
        label: 'Skanning: Ventilationsaggregat',
        // The saver links a scan photo to its item's first step.
        stepId: 'sr15.ventilation.aggregat',
        source: MediaRef.scanSource);
    final guide = loadRealGuide();
    final equipment = EquipmentController(
      media: database.media,
      documents: database.documents,
      pickers: _ShotPickers(),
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
          installer: FakeModelInstaller(installed: true),
          guide: guide,
          libraryVersion: guide.library.libraryVersion,
          equipment: equipment,
        ));
    await tapText(tester, 'Dokument');
    await tester.tap(find.byKey(const ValueKey('folder-own')));
    await tester.pumpAndSettle();
    return scan;
  }

  testWidgets('Skanna, knapp i Mina dokument och bilder', (tester) async {
    await ownFolder(tester);
    await saveScreenshot(tester, 'skanna_00_dokument_knapp');
  });

  // The item menu and "Koppla till steg" (no Figma frame; Material lists):
  // icons, a line before "Ta bort", and the current step marked.
  Future<void> openScanPhotoMenu(WidgetTester tester) async {
    final scan = await ownFolder(tester);
    await tester.tap(find.descendant(
        of: find.byKey(ValueKey('photo-${scan.id}')),
        matching: find.byIcon(Icons.more_vert)));
    await tester.pumpAndSettle();
  }

  testWidgets('Dokument, menyn för ett foto', (tester) async {
    await openScanPhotoMenu(tester);
    await saveScreenshot(tester, 'dokument_01_meny');
  });

  testWidgets('Dokument, koppla till steg', (tester) async {
    await openScanPhotoMenu(tester);
    await tapText(tester, 'Koppla till steg');
    await saveScreenshot(tester, 'dokument_02_koppla_till_steg');
    // Scroll to the linked step, so the picture shows it selected.
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('step-option-sr15.ventilation.aggregat')),
        200,
        scrollable: find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(Scrollable)));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'dokument_03_koppla_till_steg_vald');
  });

  testWidgets('Dokument, bekräftelse efter koppling', (tester) async {
    await openScanPhotoMenu(tester);
    await tapText(tester, 'Koppla till steg');
    await tapText(tester, 'Ingen koppling');
    await saveScreenshot(tester, 'dokument_04_kopplingen_togs_bort');
  });
}

class _MemoryStore implements GemmaMemoryStore {
  @override
  Future<int?> read() async => null;
  @override
  Future<void> write(int tokens) async {}
}

class _ShotPickers implements EquipmentPickers {
  @override
  Future<Uint8List?> pickPhoto(PhotoSource source) async => null;
  @override
  Future<PickedFile?> pickDocument() async => null;
}
