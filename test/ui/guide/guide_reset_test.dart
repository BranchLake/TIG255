import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/handover/handover.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/guide/guide_page.dart';
import 'package:shelter/ui/state/app_scope.dart';
import 'package:shelter/ui/state/guide_controller.dart';
import 'package:shelter/ui/state/model_status.dart';
import 'package:shelter/ui/state/profile_controller.dart';

import '../fake_model_installer.dart';

import 'guide_screens_test.dart' show checkbox, countIn, openPhase;
import 'guide_test_app.dart';

const _phases = [
  'sr15.fas.rensa',
  'sr15.fas.dorrar',
  'sr15.fas.ventilation',
  'sr15.fas.ovrigt',
  'sr15.fas.vatten',
];

Finder get _resetButton => find.byKey(const ValueKey('guide-reset'));

Future<void> _tapReset(WidgetTester tester) async {
  await tester.scrollUntilVisible(_resetButton, 150,
      scrollable: find.byType(Scrollable).first);
  await tester.tap(_resetButton);
  await tester.pumpAndSettle();
}

void main() {
  group('ProgressStore.clear', () {
    test('removes every tick and nothing else', () {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      db.progress.markDone('sr15.luftsluss');
      db.media.add(filePath: '/x.jpg', kind: MediaKind.photo);
      db.documents.add(filePath: '/d.pdf', title: 'Ritning');

      db.progress.clear();

      expect(db.progress.all(), isEmpty);
      expect(db.profile.read().name, guideProfile.name);
      expect(db.media.list(), hasLength(1));
      expect(db.documents.list(), hasLength(1));
    });
  });

  group('GuideController.resetAll', () {
    test('clears state, notifies and persists', () {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      db.progress.markDone('sr15.luftsluss');
      final guide = GuideController(db.progress);
      addTearDown(guide.dispose);
      var notified = 0;
      guide.addListener(() => notified++);

      expect(guide.resetAll(), isTrue);

      expect(guide.isDone('sr15.tomning'), isFalse);
      expect(guide.isDone('sr15.luftsluss'), isFalse);
      expect(notified, 1);
      expect(db.progress.all(), isEmpty);
      // A new controller (an app restart) reads no ticks.
      final again = GuideController(db.progress);
      addTearDown(again.dispose);
      expect(again.isDone('sr15.tomning'), isFalse);
    });

    test('a failed save changes nothing and does not notify', () {
      final store = _ThrowingStore();
      final guide = GuideController(store);
      addTearDown(guide.dispose);
      var notified = 0;
      guide.addListener(() => notified++);

      expect(guide.resetAll(), isFalse);

      expect(guide.isDone('sr15.tomning'), isTrue);
      expect(notified, 0);
    });
  });

  group('Återställ guiden', () {
    late GuideContent guide;
    setUp(() => guide = loadRealGuide());

    testWidgets('is disabled when no step is done', (tester) async {
      await pumpGuideApp(tester, database: openGuideDatabase(), guide: guide);
      await tester.scrollUntilVisible(_resetButton, 150,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Återställ guiden'), findsOneWidget);
      final button = tester.widget<ButtonStyleButton>(find.descendant(
          of: _resetButton, matching: find.byWidgetPredicate(
              (w) => w is ButtonStyleButton), matchRoot: true).first);
      expect(button.onPressed, isNull);
      await tester.tap(_resetButton);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('button and dialog have labels and 48 dp tap targets', (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      final handle = tester.ensureSemantics();
      await pumpGuideApp(tester, database: db, guide: guide);
      await tester.scrollUntilVisible(_resetButton, 150,
          scrollable: find.byType(Scrollable).first);
      expect(tester.getSize(_resetButton).height, greaterThanOrEqualTo(48));
      expect(tester.getSemantics(_resetButton),
          matchesSemantics(
            label: 'Återställ guiden',
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            isFocusable: true,
            hasTapAction: true,
            hasFocusAction: true,
          ));
      await tester.tap(_resetButton);
      await tester.pumpAndSettle();
      for (final label in ['Avbryt', 'Återställ']) {
        final button = find.ancestor(
            of: find.text(label), matching: find.byType(TextButton));
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        expect(find.bySemanticsLabel(label), findsOneWidget);
      }
      expect(find.bySemanticsLabel('Återställa guiden?'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('Avbryt, a tap outside and back change nothing',
        (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      db.progress.markDone('sr15.fredsinredning');
      await pumpGuideApp(tester, database: db, guide: guide);

      await _tapReset(tester);
      expect(find.text('Återställa guiden?'), findsOneWidget);
      expect(
          find.text('2 steg är markerade som klara. '
              '${GuidePage.resetDialogBody}'),
          findsOneWidget);
      await tester.tap(find.text('Avbryt'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      await _tapReset(tester);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      await _tapReset(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      expect(find.text('Guiden är återställd.'), findsNothing);
      expect(await countIn(tester, 'sr15.fas.rensa'), '2 av 3');
      expect(db.progress.all(), hasLength(2));
    });

    testWidgets('Återställ clears every tick, shows the SnackBar and keeps '
        'the profile, media and documents', (tester) async {
      final db = openGuideDatabase();
      db.progress.markDone('sr15.tomning');
      db.progress.markDone('sr15.fredsinredning');
      db.progress.markDone('sr15.luftsluss');
      final photo = db.media.add(
          filePath: '/foto.jpg', kind: MediaKind.photo, stepId: 'sr15.tomning');
      final doc = db.documents.add(filePath: '/r.pdf', title: 'Ritning');
      final profileBefore = db.profile.read();
      await pumpGuideApp(tester, database: db, guide: guide);

      await _tapReset(tester);
      expect(find.text('3 steg är markerade som klara. '
          '${GuidePage.resetDialogBody}'), findsOneWidget);
      await tester.tap(find.text('Återställ'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Guiden är återställd.'), findsOneWidget);
      for (final phase in _phases) {
        expect(await countIn(tester, phase), startsWith('0 av '));
      }
      expect(db.progress.all(), isEmpty);
      // Nothing to reset any more.
      final button = tester.widget<ButtonStyleButton>(find.descendant(
          of: _resetButton, matching: find.byWidgetPredicate(
              (w) => w is ButtonStyleButton), matchRoot: true).first);
      expect(button.onPressed, isNull);

      // The phase page shows no checkmarks either.
      await openPhase(tester, 'sr15.fas.rensa');
      final box = tester.widget<Checkbox>(find.descendant(
          of: checkbox('sr15.tomning'),
          matching: find.byType(Checkbox),
          matchRoot: true));
      expect(box.value, isFalse);

      final profileAfter = db.profile.read();
      expect(profileAfter.name, profileBefore.name);
      expect(profileAfter.places, profileBefore.places);
      expect(profileAfter.constructionYear, profileBefore.constructionYear);
      expect(profileAfter.setupCompleted, profileBefore.setupCompleted);
      expect(db.media.list().single.id, photo.id);
      expect(db.media.list().single.stepId, 'sr15.tomning');
      expect(db.documents.list().single.id, doc.id);

      // The QR handover now carries no done steps.
      final service = HandoverService(
        database: db,
        stepList: guide.steps,
        libraryVersion: guide.library.libraryVersion,
      );
      expect(service.currentPayload().steps, isEmpty);
    });

    testWidgets('a failed save shows an error and keeps the ticks',
        (tester) async {
      final db = openGuideDatabase();
      final controller = GuideController(_ThrowingStore(), content: guide);
      final profile = ProfileController(db);
      final model = ModelStatusController(FakeModelInstaller());
      addTearDown(controller.dispose);
      addTearDown(profile.dispose);
      addTearDown(model.dispose);
      tester.view.physicalSize = const Size(1080, 6000);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('sv', 'SE'),
        supportedLocales: const [Locale('sv', 'SE')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: AppScope(
          profile: profile,
          model: model,
          guide: controller,
          libraryVersion: null,
          child: const Scaffold(body: GuidePage()),
        ),
      ));
      await tester.pumpAndSettle();

      await _tapReset(tester);
      await tester.tap(find.text('Återställ'));
      await tester.pumpAndSettle();

      expect(find.text('Guiden kunde inte återställas. Försök igen.'),
          findsOneWidget);
      expect(find.text('Guiden är återställd.'), findsNothing);
      expect(await countIn(tester, 'sr15.fas.rensa'), '1 av 3');
      expect(controller.isDone('sr15.tomning'), isTrue);
    });
  });
}

/// Ticks read at start-up, and a clear-all that always fails.
class _ThrowingStore implements ProgressStore {
  @override
  Map<String, DateTime> asMap() =>
      {'sr15.tomning': DateTime.utc(2026, 12, 1)};

  @override
  void clear() => throw StateError('disk full');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
