import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/guide/guide_page.dart';
import 'package:shelter/ui/guide/phase_page.dart';
import 'package:shelter/ui/state/app_scope.dart';
import 'package:shelter/ui/state/guide_controller.dart';

import '../fake_model_installer.dart';
import 'guide_screens_test.dart' show checkbox, countIn, openPhase, openStep;
import 'guide_test_app.dart';

Finder get _resetButton => find.byKey(const ValueKey('guide-reset'));

Future<void> _scrollToReset(WidgetTester tester) async {
  await tester.scrollUntilVisible(_resetButton, 150,
      scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

bool _enabled(WidgetTester tester) => tester
    .widget<ButtonStyleButton>(find
        .descendant(
            of: _resetButton,
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            matchRoot: true)
        .first)
    .onPressed !=
    null;

GuideController _controller(WidgetTester tester) =>
    AppScope.of(tester.element(find.byType(Navigator).first)).guide;

void main() {
  group('doneStepsLine', () {
    test('singular and plural Swedish', () {
      expect(GuidePage.doneStepsLine(1), '1 steg är markerat som klart.');
      expect(GuidePage.doneStepsLine(2), '2 steg är markerade som klara.');
      expect(GuidePage.doneStepsLine(18), '18 steg är markerade som klara.');
    });
  });

  group('Återställ guiden, edge cases', () {
    late GuideContent guide;
    setUp(() => guide = loadRealGuide());

    testWidgets('dialog uses the singular for one done step', (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      await pumpGuideApp(tester, database: db, guide: guide);
      await _scrollToReset(tester);
      await tester.tap(_resetButton);
      await tester.pumpAndSettle();
      expect(
          find.text('1 steg är markerat som klart. '
              'Alla bockar i guiden tas bort. '
              'Skyddsrumsprofilen, foton och dokument finns kvar.'),
          findsOneWidget);
    });

    testWidgets('steps not in the step list do not count and do not enable '
        'the button', (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('okänt.steg');
      await pumpGuideApp(tester, database: db, guide: guide);
      await _scrollToReset(tester);
      expect(_enabled(tester), isFalse);
    });

    testWidgets('no button when the library failed to load',
        (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      await pumpGuideApp(tester, database: db); // no guide: error state
      expect(find.text(GuidePage.libraryErrorTitle), findsOneWidget);
      expect(_resetButton, findsNothing);
      expect(find.text('Återställ guiden'), findsNothing);
    });

    testWidgets('the button follows ticks and unticks on the phase page',
        (tester) async {
      final db = openGuideDatabase();
      await pumpGuideApp(tester, database: db, guide: guide);
      await _scrollToReset(tester);
      expect(_enabled(tester), isFalse);

      await openPhase(tester, 'sr15.fas.rensa');
      await tester.tap(checkbox('sr15.tomning'));
      await tester.pumpAndSettle();
      await goBack(tester);
      await _scrollToReset(tester);
      expect(_enabled(tester), isTrue);

      await openPhase(tester, 'sr15.fas.rensa');
      await tester.tap(checkbox('sr15.tomning'));
      await tester.pumpAndSettle();
      await goBack(tester);
      await _scrollToReset(tester);
      expect(_enabled(tester), isFalse);
      expect(db.progress.all(), isEmpty);
    });

    testWidgets('dialog count follows a tick made after the first build',
        (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      await pumpGuideApp(tester, database: db, guide: guide);
      _controller(tester).setDone('sr15.luftsluss', true);
      await tester.pumpAndSettle();
      await _scrollToReset(tester);
      await tester.tap(_resetButton);
      await tester.pumpAndSettle();
      expect(find.textContaining('2 steg är markerade som klara.'),
          findsOneWidget);
    });

    testWidgets('a quick double tap on Återställ resets once and keeps the '
        'Guide tab', (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      db.progress.markDone('sr15.luftsluss');
      await pumpGuideApp(tester, database: db, guide: guide);
      await _scrollToReset(tester);
      await tester.tap(_resetButton);
      await tester.pumpAndSettle();

      final confirm = find.text('Återställ');
      final at = tester.getCenter(confirm);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tapAt(at);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Guiden är återställd.'), findsOneWidget);
      // Still on the guide, not popped past it.
      expect(find.byType(GuidePage), findsOneWidget);
      expect(await countIn(tester, 'sr15.fas.rensa'), '0 av 3');
      expect(db.progress.all(), isEmpty);
    });

    testWidgets('a quick double tap on Återställ guiden opens one dialog',
        (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      await pumpGuideApp(tester, database: db, guide: guide);
      await _scrollToReset(tester);
      final at = tester.getCenter(_resetButton);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.text('Avbryt'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(GuidePage), findsOneWidget);
      expect(db.progress.all(), hasLength(1));
    });

    testWidgets('a reset while the phase and step pages are in the stack '
        'clears them at once', (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.dorrar.ta-fram');
      db.progress.markDone('sr15.dorrar.losa-delar');
      await pumpGuideApp(tester, database: db, guide: guide);

      await openPhase(tester, 'sr15.fas.dorrar');
      expect(find.text(PhasePage.doneLabel(2, 5)), findsOneWidget);
      await openStep(tester, 'sr15.dorrar.losa-delar');
      bool stepTicked() => tester
          .widget<CheckboxListTile>(find.byKey(const ValueKey('mark-done')))
          .value!;
      expect(stepTicked(), isTrue);
      expect(find.textContaining('Gör först:'), findsNothing);

      expect(_controller(tester).resetAll(), isTrue);
      await tester.pumpAndSettle();

      expect(stepTicked(), isFalse);
      // The dependency is now undone, so the hint shows.
      expect(find.textContaining('Gör först:'), findsOneWidget);

      await goBack(tester);
      expect(find.text(PhasePage.doneLabel(0, 5)), findsOneWidget);
      final box = tester.widget<Checkbox>(find.descendant(
          of: checkbox('sr15.dorrar.ta-fram'),
          matching: find.byType(Checkbox),
          matchRoot: true));
      expect(box.value, isFalse);

      await goBack(tester);
      expect(await countIn(tester, 'sr15.fas.dorrar'), '0 av 5');
      await _scrollToReset(tester);
      expect(_enabled(tester), isFalse);
    });

    testWidgets('the reset survives a restart', (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      db.progress.markDone('sr15.luftsluss');
      await pumpGuideApp(tester, database: db, guide: guide);
      await _scrollToReset(tester);
      await tester.tap(_resetButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Återställ'));
      await tester.pumpAndSettle();

      // A fresh app on the same database.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(ShelterApp(
        database: db,
        installer: FakeModelInstaller(),
        guide: guide,
        libraryVersion: guide.library.libraryVersion,
      ));
      await tester.pumpAndSettle();
      for (final phase in ['sr15.fas.rensa', 'sr15.fas.dorrar']) {
        expect(await countIn(tester, phase), startsWith('0 av '));
      }
      await _scrollToReset(tester);
      expect(_enabled(tester), isFalse);
    });

    testWidgets('the dialog fits at text scale 2.0 on a 360 dp screen',
        (tester) async {
      final db = openGuideDatabase();
      for (final id in ['sr15.tomning', 'sr15.luftsluss', 'sr15.fredsinredning']) {
        db.progress.markDone(id);
      }
      tester.view.physicalSize = const Size(360 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(ShelterApp(
        database: db,
        installer: FakeModelInstaller(installed: true),
        guide: guide,
        libraryVersion: guide.library.libraryVersion,
      ));
      await tester.pumpAndSettle();
      await _scrollToReset(tester);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(_resetButton).height, greaterThanOrEqualTo(48));
      await tester.tap(_resetButton);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'no overflow');

      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      for (final label in ['Avbryt', 'Återställ', 'Återställa guiden?']) {
        final rect = tester.getRect(find.text(label));
        expect(rect.left, greaterThanOrEqualTo(0), reason: label);
        expect(rect.right, lessThanOrEqualTo(screen.width), reason: label);
        expect(rect.bottom, lessThanOrEqualTo(screen.height), reason: label);
      }
      for (final label in ['Avbryt', 'Återställ']) {
        final b = find.ancestor(
            of: find.text(label), matching: find.byType(TextButton));
        expect(tester.getSize(b).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(b).width, greaterThanOrEqualTo(48));
      }
      await tester.tap(find.text('Återställ'));
      await tester.pumpAndSettle();
      expect(db.progress.all(), isEmpty);
    });

    testWidgets('the dialog meets the tap target and label guidelines',
        (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      final handle = tester.ensureSemantics();
      await pumpGuideApp(tester, database: db, guide: guide);
      await _scrollToReset(tester);
      await tester.tap(_resetButton);
      await tester.pumpAndSettle();
      // With the modal open only the dialog is in the semantics tree.
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('the reset button has a button role, a label and 48 dp',
        (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      final handle = tester.ensureSemantics();
      await pumpGuideApp(tester, database: db, guide: guide);
      await _scrollToReset(tester);
      final node = tester.getSemantics(_resetButton);
      expect(node.label, 'Återställ guiden');
      expect(node.flagsCollection.isButton, isTrue);
      final size = tester.getSize(_resetButton);
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
      handle.dispose();
    });
  });
}
