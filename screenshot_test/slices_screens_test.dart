import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/gemma_settings.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/guide/source_passage_page.dart';

import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

class _Store implements GemmaMemoryStore {
  @override
  Future<int?> read() async => null;
  @override
  Future<void> write(int tokens) async {}
}

/// Mer: AI-minne row and dialog; a web source (MCFU) passage page.
void main() {
  setUpAll(loadAppFonts);

  Future<void> openDialog(WidgetTester tester, int ram, String name) async {
    GemmaSettings.instance =
        GemmaSettings(store: _Store(), readRam: () async => ram);
    await GemmaSettings.instance.load();
    await pumpPhone(
      tester,
      ShelterApp(database: openGuideDatabase(), installer: FakeModelInstaller()),
    );
    await tester.tap(find.text('Mer').last);
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '${name}_mer');
    await tester.tap(find.text('AI-minne (offline)'));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '${name}_dialog');
  }

  testWidgets('AI-minne, 8 GB', (t) => openDialog(t, 8000000000, 'minne_8gb'));
  testWidgets('AI-minne, 4 GB', (t) => openDialog(t, 4000000000, 'minne_4gb'));

  testWidgets('Källsida: MCFU webbsida', (tester) async {
    final guide = loadRealGuide();
    await pumpPhone(
      tester,
      ShelterApp(
        database: openGuideDatabase(),
        installer: FakeModelInstaller(),
        guide: guide,
        libraryVersion: guide.library.libraryVersion,
      ),
    );
    final ctx = tester.element(find.text('Mer').last);
    Navigator.of(ctx).push(MaterialPageRoute<void>(
      builder: (_) => SourcePassagePage(
          library: guide.library, sectionId: 'MCFU:fast-luftsluss'),
    ));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'mcfu_passage');
    for (final s in ['Webbsida, inga sidnummer']) {
      expect(find.textContaining(s), findsWidgets);
    }
  });
}
