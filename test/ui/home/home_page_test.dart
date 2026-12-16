import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/camera/camera_check_page.dart';
import 'package:shelter/ui/guide/guide_page.dart';
import 'package:shelter/ui/guide/phase_page.dart';
import 'package:shelter/ui/handover/show_qr_page.dart';
import 'package:shelter/ui/home/home_page.dart';
import 'package:shelter/ui/state/guide_controller.dart';

import '../fake_model_installer.dart';
import '../guide/guide_test_app.dart';

/// The app as it opens: on Hem, on a tall phone so the whole list is built.
Future<void> _pumpHome(
  WidgetTester tester, {
  required ShelterDatabase database,
  GuideContent? guide,
}) async {
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ShelterApp(
      database: database,
      installer: FakeModelInstaller(),
      guide: guide,
      libraryVersion: guide?.library.libraryVersion,
    ),
  );
  await tester.pumpAndSettle();
}

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _title(String text) =>
    find.descendant(of: find.byType(AppBar), matching: find.text(text));

ShelterDatabase _withDone(GuideContent guide, int count) {
  final db = openGuideDatabase();
  for (final s in guide.steps.steps.take(count)) {
    db.progress.markDone(s.id);
  }
  return db;
}

void main() {
  testWidgets('Figma 2.0: the elements in order, with real progress', (
    tester,
  ) async {
    final guide = loadRealGuide();
    await _pumpHome(tester, database: _withDone(guide, 4), guide: guide);
    expect(_title('Hem'), findsOneWidget);

    final texts = [
      'Källaren, Storgatan 4 · Byggår 1972',
      '4 av 18 steg klara',
      'Fortsätt där du var',
      'Fas 2: Dörrar, luftsluss och reservutgång',
      'Nästa steg: ${guide.steps.steps[4].title}',
      'Fortsätt med fas 2',
      'Genvägar',
      'Kamerakoll',
      'Jämför ditt foto med biblioteket',
      HomePage.worksWithoutAi,
    ];
    final y = [for (final t in texts) tester.getTopLeft(find.text(t)).dy];
    expect(y, [...y]..sort());
    expect(find.text('1 av 5'), findsOneWidget);
    expect(find.text('Överlämning'), findsOneWidget);
    expect(find.text('Visa eller skanna\nQR-kod'), findsOneWidget);
    expect(_key('now-playing'), findsNothing);
  });

  testWidgets('nothing ticked: start with phase 1; the button opens it', (
    tester,
  ) async {
    final guide = loadRealGuide();
    await _pumpHome(tester, database: _withDone(guide, 0), guide: guide);
    expect(find.text('Börja här'), findsOneWidget);
    expect(find.text('Börja med fas 1'), findsOneWidget);

    await tester.tap(_key('home-continue'));
    await tester.pumpAndSettle();
    expect(find.byType(PhasePage), findsOneWidget);
    await tester.tap(_key('check-${guide.steps.steps.first.id}'));
    await tester.pumpAndSettle();
    await goBack(tester);
    expect(find.text('1 av 18 steg klara'), findsOneWidget);
    expect(find.text('Fortsätt med fas 1'), findsOneWidget);
  });

  testWidgets('all ticked: the neutral card and no button', (tester) async {
    final guide = loadRealGuide();
    await _pumpHome(tester, database: _withDone(guide, 18), guide: guide);
    expect(find.text('18 av 18 steg klara'), findsOneWidget);
    expect(find.text(GuidePage.allDoneNote), findsOneWidget);
    expect(_key('home-continue'), findsNothing);
  });

  testWidgets('shortcuts open Kamerakoll and the QR choice', (tester) async {
    await _pumpHome(
      tester,
      database: openGuideDatabase(),
      guide: loadRealGuide(),
    );
    await tester.tap(_key('home-camera'));
    await tester.pumpAndSettle();
    expect(find.byType(CameraCheckPage), findsOneWidget);
    await goBack(tester);

    await tester.tap(_key('home-handover'));
    await tester.pumpAndSettle();
    expect(find.text('Skanna QR-kod'), findsOneWidget);
    await tester.tap(find.text('Visa QR-kod'));
    await tester.pumpAndSettle();
    expect(find.byType(ShowQrPage), findsOneWidget);
  });

  testWidgets('the sign and Android back lead to Hem', (tester) async {
    await _pumpHome(
      tester,
      database: openGuideDatabase(),
      guide: loadRealGuide(),
    );
    expect(_key('go-home'), findsNothing);
    await openGuideTab(tester);
    expect(_title('Guide'), findsOneWidget);
    await tester.tap(find.byTooltip('Till Hem'));
    await tester.pumpAndSettle();
    expect(_title('Hem'), findsOneWidget);

    await openGuideTab(tester);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(_title('Hem'), findsOneWidget);
  });

  testWidgets('no library: error state, Kamerakoll stays', (tester) async {
    await _pumpHome(tester, database: openGuideDatabase());
    expect(find.text(GuidePage.libraryErrorTitle), findsOneWidget);
    expect(_key('home-camera'), findsOneWidget);
    expect(_key('home-handover'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
