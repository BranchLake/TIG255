import 'dart:ui' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ai/model_installer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';

import '../test/ui/fake_model_installer.dart';
import 'screenshot_helper.dart';

class _FileInstaller extends FakeModelInstaller implements ModelFileInstaller {
  _FileInstaller({super.isSupportedHere, super.failWith, super.hang, super.installed});
  @override
  int get expectedSizeBytes => 2583085056;
  @override
  Future<void> installFromFile(String path) async {}
}

void main() {
  setUpAll(loadAppFonts);

  Future<void> shoot(WidgetTester tester, String name, FakeModelInstaller i,
      {String? tap, bool mer = false, bool narrow = false}) async {
    final database = ShelterDatabase.openInMemory();
    addTearDown(database.close);
    if (mer) {
      database.profile.save(const ShelterProfile(
          name: 'Källaren', places: 60, constructionYear: 1972, setupCompleted: true));
    }
    await pumpPhone(tester, ShelterApp(database: database, installer: i));
    if (narrow) {
      tester.view.physicalSize = const Size(360 * 2.625, 640 * 2.625);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpAndSettle();
    }
    if (mer) {
      await tester.pumpAndSettle();
      final c = tester.getCenter(find.text('Mer').last);
      await tester.tapAt(c);
      await tester.pumpAndSettle();
    }
    if (tap != null) {
      await tester.ensureVisible(find.textContaining(tap));
      await tester.pump();
      await tester.tap(find.textContaining(tap));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
    await saveScreenshot(tester, name);
  }

  testWidgets('model step idle', (t) => shoot(t, 'model_idle', _FileInstaller()));
  testWidgets('model step downloading',
      (t) => shoot(t, 'model_downloading', _FileInstaller(hang: true), tap: 'Ladda ner nu'));
  testWidgets('model step wrong file',
      (t) => shoot(t, 'model_error_net', _FileInstaller(failWith: const WrongModelFileException()), tap: 'Ladda ner nu'));
  testWidgets('model step unsupported',
      (t) => shoot(t, 'model_unsupported', _FileInstaller(isSupportedHere: false)));
  testWidgets('model step 360 x1.3 failed',
      (t) => shoot(t, 'model_narrow_failed', _FileInstaller(failWith: const WrongModelFileException()), tap: 'Ladda ner nu', narrow: true));
  testWidgets('model step 360 x1.3 idle',
      (t) => shoot(t, 'model_narrow_idle', _FileInstaller(), narrow: true));

  testWidgets('mer not installed', (t) => shoot(t, 'mer_not_installed', _FileInstaller(), mer: true));
  testWidgets('mer downloading',
      (t) => shoot(t, 'mer_downloading', _FileInstaller(hang: true), mer: true, tap: 'Ladda ner AI-modellen'));
  testWidgets('mer failed',
      (t) => shoot(t, 'mer_failed', _FileInstaller(failWith: Exception('connection reset')), mer: true, tap: 'Ladda ner AI-modellen'));
  testWidgets('mer installed', (t) => shoot(t, 'mer_installed', _FileInstaller(installed: true), mer: true));
  testWidgets('mer unsupported', (t) => shoot(t, 'mer_unsupported', _FileInstaller(isSupportedHere: false), mer: true));
  testWidgets('mer 360 x1.3 not installed',
      (t) => shoot(t, 'mer_narrow', _FileInstaller(), mer: true, narrow: true));
  testWidgets('mer 360 x1.3 failed',
      (t) => shoot(t, 'mer_narrow_failed', _FileInstaller(failWith: Exception('connection reset')), mer: true, tap: 'Ladda ner AI-modellen', narrow: true));
}
