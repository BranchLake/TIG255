import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/diagnostics/diag_log.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/more/diag_log_page.dart';

import '../test/ui/fake_model_installer.dart';
import 'screenshot_helper.dart';

void main() {
  setUpAll(loadAppFonts);

  // Mer → Felsökningslogg (not in Figma).
  testWidgets('Mer, Felsökningslogg', (tester) async {
    final database = ShelterDatabase.openInMemory();
    addTearDown(database.close);
    final log = DiagLog(
      mirror: false,
      clock: () => DateTime(2026, 12, 16, 14, 3, 22, 123),
    )
      ..setSummary('Appversion', () => '1.0.0 (bygge 1)')
      ..setSummary('Enhet', () => 'samsung SM-S921B (e1s, s5e9945, s5e9945)')
      ..setSummary('Android', () => '15 (API 35)')
      ..setSummary('RAM (MemTotal)', () => '7,2 GB')
      ..setSummary('AI-minne', () => 'Normalt (4 096)')
      ..setSummary('AI-läge', () => 'val auto, nu onDevice')
      ..info('app', '=== Appen startar ===')
      ..info('modell', 'Gemma-modellen: installed')
      ..info('ai', 'AI-läge: onDevice (val: auto)')
      ..error('gemma', 'Kunde inte starta modellen',
          error: StateError('GPU backend failed'),
          stack: StackTrace.fromString('#0 EdgeAiGemmaRuntime.open\n#1 main'));
    await pumpPhone(
      tester,
      ShelterApp(
        database: database,
        installer: FakeModelInstaller(),
        home: DiagLogPage(log: log),
      ),
    );
    await saveScreenshot(tester, '5_1_mer_felsokningslogg');
  });
}
