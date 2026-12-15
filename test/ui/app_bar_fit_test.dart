// App bar titles and the AI chip must not be cut off on a small phone
// (360 × 640 dp) at any common system text size.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';

import '../../screenshot_test/screenshot_helper.dart' show loadAppFonts;
import 'fake_model_installer.dart';
import 'test_app.dart';

bool _isCut(WidgetTester tester, Finder text) {
  final p = tester.renderObject<RenderParagraph>(
      find.descendant(of: text, matching: find.byType(RichText)).first);
  final needed = p.getMaxIntrinsicWidth(double.infinity);
  final singleLine = p.maxLines == 1 || !p.softWrap;
  return p.didExceedMaxLines || (singleLine && needed > p.size.width + 0.5);
}

Finder _inAppBar(String text) =>
    find.descendant(of: find.byType(AppBar), matching: find.text(text));

/// The title is drawn in full and at its own size: not cut, and not
/// shrunk by the app bar's last-resort scale-down.
void _expectTitleFull(WidgetTester tester, String title) {
  final text = _inAppBar(title);
  expect(_isCut(tester, text), isFalse, reason: '$title cut');
  final box = find.ancestor(of: text, matching: find.byType(FittedBox)).first;
  final natural = tester.renderObject<RenderBox>(text).size.width;
  expect(tester.getSize(box).width, greaterThanOrEqualTo(natural - 0.5),
      reason: '$title shrunk');
}

/// When the full chip is shown, its label is not cut. (With large text
/// or a long title the chip shows only its dot.)
void _expectChipLabelFits(WidgetTester tester, String label) {
  if (find.byType(Chip).evaluate().isEmpty) return;
  expect(_isCut(tester, _inAppBar(label)), isFalse, reason: label);
}

void main() {
  setUpAll(loadAppFonts);

  for (final scale in [1.0, 1.15, 1.3, 1.5, 2.0]) {
    testWidgets('titles and chip fit, 360 dp, x$scale', (tester) async {
      tester.view.physicalSize = const Size(360, 640) * 3;
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpShelterApp(tester, database: openTestDatabase());
      _expectTitleFull(tester, 'Gör appen redo');
      _expectChipLabelFits(tester, 'Ingen AI');
      await tester.pumpWidget(const SizedBox());

      // The widest chip label.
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
        _expectTitleFull(tester, title);
        _expectChipLabelFits(tester, 'AI på telefonen');
      }

      // The profile edit page, with a back button instead of the sign.
      await tester.tap(find.text('Skyddsrumsprofil'));
      await tester.pumpAndSettle();
      _expectTitleFull(tester, 'Skyddsrumsprofil');
      _expectChipLabelFits(tester, 'AI på telefonen');
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('Mer rows are readable, 360 dp, x$scale', (tester) async {
      tester.view.physicalSize = const Size(360, 640) * 3;
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpShelterApp(tester,
          database: openTestDatabase(
              profile: completedProfile.copyWith(
                  name: 'Brf Solgläntan, Långa vägen 12, källarplan')),
          installer: FakeModelInstaller(isSupportedHere: false));
      await tester.tap(find.descendant(
          of: find.byType(NavigationBar), matching: find.text('Mer')));
      await tester.pumpAndSettle();

      for (final text in [
        'Skyddsrumsprofil',
        'Överlämning med QR',
        'Visa / skanna',
        'Kommer senare',
        'Modellstatus',
        'Stöds inte på den här enheten',
      ]) {
        // At large text the list is taller than the screen.
        await tester.scrollUntilVisible(find.text(text), 100,
            scrollable: find.byType(Scrollable).first);
        expect(_isCut(tester, find.text(text)), isFalse, reason: text);
      }
      if (scale > 1.3) {
        // The value moves under the title, with no trailing slot.
        for (final tile in tester.widgetList<ListTile>(find.byType(ListTile))) {
          expect(tile.trailing, isNull);
        }
        final name = find.text('Brf Solgläntan, Långa vägen 12, källarplan');
        await tester.scrollUntilVisible(name, -100,
            scrollable: find.byType(Scrollable).first);
        expect(_isCut(tester, name), isFalse);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
