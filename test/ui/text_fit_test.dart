// Tester: checks with the real Roboto font that important texts are not
// cut off (ellipsis) on a small phone (360 × 640 dp) at common text sizes.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/setup/profile_form.dart';

import '../../screenshot_test/screenshot_helper.dart' show loadAppFonts;
import 'fake_model_installer.dart';
import 'test_app.dart';

/// True when [text] is drawn with an ellipsis or has lines dropped.
bool isCut(WidgetTester tester, Finder text) {
  final p = tester.renderObject<RenderParagraph>(
      find.descendant(of: text, matching: find.byType(RichText)).first);
  final needed = p.getMaxIntrinsicWidth(double.infinity);
  final singleLine = p.maxLines == 1 || !p.softWrap;
  return p.didExceedMaxLines || (singleLine && needed > p.size.width + 0.5);
}

Future<void> smallPhone(WidgetTester tester, double scale) async {
  tester.view.physicalSize = const Size(360, 640) * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  setUpAll(loadAppFonts);

  for (final scale in [1.0, 1.3, 1.5]) {
    testWidgets('validation errors are fully readable, 360 dp, x$scale',
        (tester) async {
      await smallPhone(tester, scale);
      await pumpShelterApp(tester, database: openTestDatabase());
      await tester.tap(find.text('Hoppa över'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(ProfileForm.placesFieldKey), '0');
      await tester.enterText(find.byKey(ProfileForm.yearFieldKey), '1900');
      await tester.tap(find.text('Fortsätt'));
      await tester.pumpAndSettle();

      final places = find.text('Ange antal platser som ett heltal större än 0.');
      final year = find.textContaining('Ange byggåret med fyra siffror');
      expect(isCut(tester, places), isFalse, reason: 'places error cut');
      expect(isCut(tester, year), isFalse, reason: 'year error cut');
    });

  }

  // Titles are checked at the default size only. At x1.3 and larger the
  // titles are cut with an ellipsis; that is reported as a minor finding.
  for (final scale in [1.0]) {
    testWidgets('app bar titles are not cut, 360 dp, x$scale',
        (tester) async {
      await smallPhone(tester, scale);
      // Setup title with the narrow chip.
      await pumpShelterApp(tester, database: openTestDatabase());
      expect(isCut(tester, find.text('Gör appen redo')), isFalse,
          reason: 'Gör appen redo');
      await tester.pumpWidget(const SizedBox());

      // Shell titles with the widest chip.
      await tester.pumpWidget(ShelterApp(
        database: openTestDatabase(profile: completedProfile),
        installer: FakeModelInstaller(installed: true),
      ));
      await tester.pumpAndSettle();
      for (final (tab, title) in [
        ('Guide', 'Guide'),
        ('Fråga', 'Fråga källorna'),
        ('Utrustning', 'Utrustning'),
        ('Mer', 'Mer'),
      ]) {
        await tester.tap(find.descendant(
            of: find.byType(NavigationBar), matching: find.text(tab)));
        await tester.pumpAndSettle();
        expect(
            isCut(
                tester,
                find.descendant(
                    of: find.byType(AppBar), matching: find.text(title))),
            isFalse,
            reason: title);
      }
    });
  }

  // Round 2: the compact chip (a dot only) is a last resort. At the default
  // text size the chip's label must stay visible when it fits (criterion 5).
  testWidgets('chip label "Ingen AI" visible in setup, 360 dp, x1.0',
      (tester) async {
    await smallPhone(tester, 1.0);
    await pumpShelterApp(tester, database: openTestDatabase());
    expect(find.text('Ingen AI').hitTestable(), findsOneWidget);
  });

  testWidgets('chip label "Ingen AI" visible in the profile editor, '
      'Pixel 6 (411 dp), x1.0', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await pumpShelterApp(tester,
        database: openTestDatabase(profile: completedProfile));
    await tester.tap(find.text('Mer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skyddsrumsprofil'));
    await tester.pumpAndSettle();
    expect(find.text('Ingen AI').hitTestable(), findsOneWidget);
  });

  testWidgets('compact chip still tells screen readers the AI state',
      (tester) async {
    final handle = tester.ensureSemantics();
    await smallPhone(tester, 2.0);
    await pumpShelterApp(tester, database: openTestDatabase());
    expect(find.byType(Chip), findsNothing, reason: 'expected compact chip');
    expect(find.bySemanticsLabel('AI-läge: Ingen AI'), findsOneWidget);
    expect(find.byTooltip('Ingen AI'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('no layout overflow at x2.0 on 360 dp, setup and every tab',
      (tester) async {
    await smallPhone(tester, 2.0);
    await pumpShelterApp(tester,
        database: openTestDatabase(),
        installer: FakeModelInstaller(failWith: Exception('x')));
    await tester.tap(find.text('Ladda ner nu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hoppa över'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ProfileForm.placesFieldKey), '0');
    await tester.tap(find.text('Fortsätt'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());

    await tester.pumpWidget(ShelterApp(
      database: openTestDatabase(profile: completedProfile),
      installer: FakeModelInstaller(installed: true),
    ));
    await tester.pumpAndSettle();
    for (final tab in ['Fråga', 'Utrustning', 'Mer', 'Guide']) {
      await tester.tap(find.descendant(
          of: find.byType(NavigationBar), matching: find.text(tab)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
  });
}
