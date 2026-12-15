// Tester's acceptance tests for the UI slice of Issue #1.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/model_installer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/setup/profile_form.dart';

import 'fake_model_installer.dart';
import 'test_app.dart';

/// An installer the test drives by hand: progress and the end of the
/// download happen only when the test says so.
class ControlledInstaller implements ModelInstaller {
  ControlledInstaller({this.isSupportedHere = true});

  @override
  final bool isSupportedHere;

  @override
  double get downloadSizeGb => 2.58;

  void Function(int percent)? _onProgress;
  final _done = Completer<void>();
  bool installed = false;

  @override
  Future<bool> isDownloaded() async => installed;

  @override
  Future<void> install({void Function(int percent)? onProgress}) {
    _onProgress = onProgress;
    return _done.future;
  }

  void progress(int percent) => _onProgress?.call(percent);

  void finish() {
    installed = true;
    _done.complete();
  }

  void fail(Object error) => _done.completeError(error);
}

/// Sends the Android back button to the app.
Future<void> androidBack(WidgetTester tester) async {
  final message =
      const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute'));
  await tester.binding.defaultBinaryMessenger
      .handlePlatformMessage('flutter/navigation', message, (_) {});
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

/// English words that must never appear on screen.
final _english = RegExp(
  r'\b(Back|Close|Cancel|Search|Error|Exception|StateError|ArgumentError|'
  r'Failed|Loading|Download|Skip|Continue|Save|Settings|Profile|Guide me|'
  r'Unsupported|Not supported|Retry|Open navigation menu|Dismiss|null|'
  r'Instance of)\b',
);

/// Every text, tooltip and semantics label on screen must be Swedish.
void expectNoEnglish(WidgetTester tester) {
  final texts = <String>[
    for (final w in tester.widgetList<Text>(find.byType(Text)))
      w.data ?? w.textSpan?.toPlainText() ?? '',
    for (final w in tester.widgetList<Tooltip>(find.byType(Tooltip)))
      w.message ?? '',
    for (final w in tester.widgetList<Semantics>(find.byType(Semantics)))
      w.properties.label ?? '',
  ];
  for (final t in texts) {
    expect(_english.hasMatch(t), isFalse, reason: 'English text: "$t"');
  }
}

String _chipLabel(WidgetTester tester) {
  final chip = tester.widget<Chip>(find.byType(Chip));
  return (chip.label as Text).data!;
}

void main() {
  group('Navigation and persistence', () {
    testWidgets('full first launch saves the profile, keeps editionId, '
        'and a relaunch goes straight to the shell', (tester) async {
      final db = openTestDatabase(
          profile: const ShelterProfile(editionId: 'SR15'));
      await pumpShelterApp(tester, database: db);

      expect(find.text('Gör appen redo'), findsOneWidget);
      expectNoEnglish(tester);
      await tapText(tester, 'Hoppa över');
      await tester.enterText(
          find.byKey(ProfileForm.nameFieldKey), '  Skyddet, Ågatan 1  ');
      await tester.enterText(find.byKey(ProfileForm.placesFieldKey), '120');
      await tester.enterText(find.byKey(ProfileForm.yearFieldKey), '1938');
      await tapText(tester, 'Fortsätt');

      final saved = db.profile.read();
      expect(saved.name, 'Skyddet, Ågatan 1');
      expect(saved.places, 120);
      expect(saved.constructionYear, 1938);
      expect(saved.setupCompleted, isTrue);
      expect(saved.editionId, 'SR15', reason: 'editionId must be untouched');

      // Relaunch with the same database.
      await tester.pumpWidget(const SizedBox());
      await pumpShelterApp(tester, database: db);
      expect(find.text('Gör appen redo'), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Skyddet, Ågatan 1 · Byggår 1938'), findsOneWidget);
    });

    testWidgets('app bar titles and tab labels', (tester) async {
      await pumpShelterApp(tester,
          database: openTestDatabase(profile: completedProfile));
      const tabs = {
        'Guide': 'Guide',
        'Fråga': 'Fråga källorna',
        'Utrustning': 'Utrustning',
        'Mer': 'Mer',
      };
      for (final MapEntry(key: tab, value: title) in tabs.entries) {
        await tester.tap(find.descendant(
            of: find.byType(NavigationBar), matching: find.text(tab)));
        await tester.pumpAndSettle();
        expect(
            find.descendant(
                of: find.byType(AppBar), matching: find.text(title)),
            findsOneWidget,
            reason: 'title for $tab');
        expect(find.byType(Chip), findsOneWidget, reason: 'chip on $tab');
        expectNoEnglish(tester);
      }
    });
  });

  group('Android back in setup', () {
    testWidgets('step 3 → step 2 → step 1, keeping the draft',
        (tester) async {
      final db = openTestDatabase();
      await pumpShelterApp(tester, database: db);
      await tapText(tester, 'Hoppa över');
      await tester.enterText(find.byKey(ProfileForm.nameFieldKey), 'Bergrum');
      await tester.enterText(find.byKey(ProfileForm.placesFieldKey), '40');
      await tapText(tester, 'Vet inte byggåret');
      expect(find.text('Steg 3 av 3'), findsOneWidget);

      await androidBack(tester);
      expect(find.text('Steg 2 av 3'), findsOneWidget);
      expect(find.text('Bergrum'), findsOneWidget);
      expect(find.text('40'), findsOneWidget);

      await androidBack(tester);
      expect(find.text('Steg 1 av 3'), findsOneWidget);
      expect(db.profile.read().setupCompleted, isFalse);
    });

    testWidgets('back on step 1 leaves the app (SystemNavigator.pop)',
        (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));

      await pumpShelterApp(tester, database: openTestDatabase());
      await androidBack(tester);
      expect(calls, contains('SystemNavigator.pop'));
    });
  });

  group('Step 2 edge cases', () {
    testWidgets('year bounds and places in Swedish', (tester) async {
      final db = openTestDatabase();
      await pumpShelterApp(tester, database: db);
      await tapText(tester, 'Hoppa över');
      final nextYear = DateTime.now().year + 1;

      await tester.enterText(find.byKey(ProfileForm.yearFieldKey), '1937');
      await tapText(tester, 'Fortsätt');
      expect(find.textContaining('mellan 1938 och'), findsOneWidget);

      await tester.enterText(
          find.byKey(ProfileForm.yearFieldKey), '$nextYear');
      await tapText(tester, 'Fortsätt');
      expect(find.textContaining('mellan 1938 och'), findsOneWidget);

      await tester.enterText(find.byKey(ProfileForm.yearFieldKey), '197');
      await tapText(tester, 'Fortsätt');
      expect(find.textContaining('fyra siffror'), findsOneWidget);

      // The digit filter drops letters and signs.
      await tester.enterText(find.byKey(ProfileForm.placesFieldKey), '-5x');
      expect(find.text('5'), findsOneWidget);

      // A number too large for an int is rejected in Swedish.
      await tester.enterText(
          find.byKey(ProfileForm.placesFieldKey), '99999999999999999999');
      await tester.enterText(find.byKey(ProfileForm.yearFieldKey), '');
      await tapText(tester, 'Fortsätt');
      expect(find.text('Ange antal platser som ett heltal större än 0.'),
          findsOneWidget);
      expect(db.profile.read().setupCompleted, isFalse);
      expectNoEnglish(tester);
    });

    testWidgets('"Vet inte" ignores a half-typed year and saves none',
        (tester) async {
      final db = openTestDatabase();
      await pumpShelterApp(tester, database: db);
      await tapText(tester, 'Hoppa över');
      await tester.enterText(find.byKey(ProfileForm.yearFieldKey), '19');
      await tapText(tester, 'Vet inte byggåret');
      expect(find.text('Steg 3 av 3'), findsOneWidget);
      expect(find.textContaining('Hög'), findsNothing);
      expect(find.textContaining('Medel'), findsNothing);
      expect(find.textContaining('Låg'), findsNothing);
      expect(find.byType(Radio<Object>), findsNothing);
      await tapText(tester, 'Fortsätt utan byggår');
      final saved = db.profile.read();
      expect(saved.setupCompleted, isTrue);
      expect(saved.constructionYear, isNull);
      expect(find.text('Byggår okänt'), findsOneWidget);
    });
  });

  group('Model download lifecycle', () {
    testWidgets('download continues after leaving step 1 and finishing '
        'setup; chip and Mer update', (tester) async {
      final installer = ControlledInstaller();
      final db = openTestDatabase();
      await tester.pumpWidget(ShelterApp(database: db, installer: installer));
      await tester.pumpAndSettle();

      await tapText(tester, 'Ladda ner nu');
      installer.progress(7);
      await tester.pump();
      expect(find.text('Nedladdning 7 %'), findsOneWidget);
      expect(_chipLabel(tester), 'Ingen AI');

      await tapText(tester, 'Hoppa över');
      await tapText(tester, 'Fortsätt');
      expect(find.byType(NavigationBar), findsOneWidget);
      await tapText(tester, 'Mer');
      expect(find.text('Laddas ner'), findsOneWidget);

      installer.progress(150); // clamps, must not throw
      installer.finish();
      await tester.pumpAndSettle();
      expect(_chipLabel(tester), 'AI på telefonen');
      expect(find.text('Installerad'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no error when the app goes away mid-download',
        (tester) async {
      final installer = ControlledInstaller();
      await tester.pumpWidget(
          ShelterApp(database: openTestDatabase(), installer: installer));
      await tester.pumpAndSettle();
      await tapText(tester, 'Ladda ner nu');

      await tester.pumpWidget(const SizedBox());
      installer.progress(50);
      installer.finish();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('failed download never shows the raw exception',
        (tester) async {
      final installer = ControlledInstaller();
      await tester.pumpWidget(
          ShelterApp(database: openTestDatabase(), installer: installer));
      await tester.pumpAndSettle();
      await tapText(tester, 'Ladda ner nu');
      installer.fail(StateError('SocketException: Failed host lookup'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Ingen internetanslutning'), findsOneWidget);
      expect(find.textContaining('Socket'), findsNothing);
      expect(find.textContaining('Bad state'), findsNothing);
      expect(_chipLabel(tester), 'Ingen AI');
      expectNoEnglish(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('isDownloaded throwing is treated as not downloaded',
        (tester) async {
      await pumpShelterApp(tester,
          database: openTestDatabase(),
          installer: _ThrowingCheckInstaller());
      expect(find.text('AI-modellen är inte nedladdad ännu'), findsOneWidget);
      expect(find.text('Ladda ner nu'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('AI-status chip', () {
    for (final (name, installer, expected) in [
      ('supported + installed', FakeModelInstaller(installed: true),
          'AI på telefonen'),
      ('supported, not installed', FakeModelInstaller(), 'Ingen AI'),
      ('unsupported, file present',
          FakeModelInstaller(isSupportedHere: false, installed: true),
          'Ingen AI'),
    ]) {
      testWidgets('$name → $expected, in setup and every tab',
          (tester) async {
        // Setup.
        await pumpShelterApp(tester,
            database: openTestDatabase(), installer: installer);
        expect(_chipLabel(tester), expected);
        await tester.pumpWidget(const SizedBox());

        // Shell.
        await pumpShelterApp(tester,
            database: openTestDatabase(profile: completedProfile),
            installer: installer);
        for (final tab in ['Guide', 'Fråga', 'Utrustning', 'Mer']) {
          await tester.tap(find.descendant(
              of: find.byType(NavigationBar), matching: find.text(tab)));
          await tester.pumpAndSettle();
          expect(_chipLabel(tester), expected, reason: tab);
        }
      });
    }

    testWidgets('semantics label is Swedish', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpShelterApp(tester, database: openTestDatabase());
      expect(find.bySemanticsLabel('AI-läge: Ingen AI'), findsOneWidget);
      handle.dispose();
    });
  });

  group('Mer', () {
    testWidgets('injected library version and disabled QR row',
        (tester) async {
      await pumpShelterApp(tester,
          database: openTestDatabase(profile: completedProfile),
          libraryVersion: 'v1.0');
      await tapText(tester, 'Mer');
      expect(find.text('v1.0'), findsOneWidget);
      final qr = tester.widget<ListTile>(find.ancestor(
          of: find.text('Överlämning med QR'),
          matching: find.byType(ListTile)));
      expect(qr.enabled, isFalse);
      await tester.tap(find.text('Överlämning med QR'));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('clearing fields in the profile editor clears them',
        (tester) async {
      final db = openTestDatabase(
          profile: completedProfile.copyWith(editionId: 'SR15'));
      await pumpShelterApp(tester, database: db);
      await tapText(tester, 'Mer');
      await tapText(tester, 'Skyddsrumsprofil');
      expectNoEnglish(tester);
      // The back button's tooltip must be Swedish.
      expect(find.byTooltip('Tillbaka'), findsOneWidget);

      await tester.enterText(find.byKey(ProfileForm.nameFieldKey), '');
      await tester.enterText(find.byKey(ProfileForm.placesFieldKey), '');
      await tester.enterText(find.byKey(ProfileForm.yearFieldKey), '');
      await tapText(tester, 'Spara');

      expect(find.text('Profilen är sparad'), findsOneWidget);
      expect(find.text('Inte angiven'), findsOneWidget);
      final saved = db.profile.read();
      expect(saved.name, isNull);
      expect(saved.places, isNull);
      expect(saved.constructionYear, isNull);
      expect(saved.setupCompleted, isTrue);
      expect(saved.editionId, 'SR15');

      await tapText(tester, 'Guide');
      expect(find.text('Byggår okänt'), findsOneWidget);
    });

    testWidgets('invalid values are not saved from Mer', (tester) async {
      final db = openTestDatabase(profile: completedProfile);
      await pumpShelterApp(tester, database: db);
      await tapText(tester, 'Mer');
      await tapText(tester, 'Skyddsrumsprofil');
      await tester.enterText(find.byKey(ProfileForm.placesFieldKey), '0');
      await tapText(tester, 'Spara');
      expect(find.text('Ange antal platser som ett heltal större än 0.'),
          findsOneWidget);
      expect(db.profile.read().places, 60);
      expect(find.text('Vet inte byggåret'), findsNothing);
    });

    testWidgets('Android back from the editor discards and returns to Mer',
        (tester) async {
      final db = openTestDatabase(profile: completedProfile);
      await pumpShelterApp(tester, database: db);
      await tapText(tester, 'Mer');
      await tapText(tester, 'Skyddsrumsprofil');
      await tester.enterText(find.byKey(ProfileForm.nameFieldKey), 'Annat');
      await androidBack(tester);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(db.profile.read().name, 'Källaren, Storgatan 4');
    });
  });

  group('Long text, large fonts, small screens, keyboard', () {
    final longName = 'Brf Solgläntan, skyddsrummet i källaren under '
        'trapphus C, Långa vägen 123B'; // 76 characters

    Future<void> withScreen(WidgetTester tester,
        {Size size = const Size(360, 640),
        double textScale = 1,
        double keyboard = 0}) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      if (keyboard > 0) {
        tester.view.viewInsets =
            FakeViewPadding(bottom: keyboard * 3);
      }
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }

    testWidgets('long name in Guide and Mer, small screen', (tester) async {
      await withScreen(tester);
      await pumpShelterApp(tester,
          database: openTestDatabase(
              profile: completedProfile.copyWith(name: longName)));
      expect(find.text('$longName · Byggår 1972'), findsOneWidget);
      await tapText(tester, 'Mer');
      final value = tester.widget<Text>(find.text(longName));
      expect(value.maxLines, 2);
      expect(value.overflow, TextOverflow.ellipsis);
      expect(tester.takeException(), isNull);
    });

    // Scale 2.0 runs with the real font in text_fit_test.dart: the square
    // test font is much wider than Roboto and reports false overflows.
    for (final scale in [1.5]) {
      testWidgets('setup steps at text scale $scale on 360×640',
          (tester) async {
        await withScreen(tester, textScale: scale);
        await pumpShelterApp(tester,
            database: openTestDatabase(),
            installer: FakeModelInstaller(failWith: Exception('x')));
        await tapText(tester, 'Ladda ner nu');
        expect(tester.takeException(), isNull);
        await tapText(tester, 'Hoppa över');
        await tester.enterText(find.byKey(ProfileForm.placesFieldKey), '0');
        await tapText(tester, 'Fortsätt');
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
            find.text('Vet inte byggåret'), 100,
            scrollable: find.byType(Scrollable).first);
        await tapText(tester, 'Vet inte byggåret');
        expect(tester.takeException(), isNull);
      });

      testWidgets('all tabs and the editor at text scale $scale on 360×640',
          (tester) async {
        await withScreen(tester, textScale: scale);
        await pumpShelterApp(tester,
            database: openTestDatabase(
                profile: completedProfile.copyWith(name: longName)),
            installer: FakeModelInstaller(installed: true));
        for (final tab in ['Fråga', 'Utrustning', 'Mer', 'Guide']) {
          await tester.tap(find.descendant(
              of: find.byType(NavigationBar), matching: find.text(tab)));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: tab);
        }
        await tapText(tester, 'Mer');
        await tapText(tester, 'Skyddsrumsprofil');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('keyboard open over step 2 at text scale 1.5',
        (tester) async {
      await withScreen(tester, textScale: 1.5, keyboard: 280);
      await pumpShelterApp(tester, database: openTestDatabase());
      await tapText(tester, 'Hoppa över');
      expect(tester.takeException(), isNull);
      // The submit button stays reachable above the keyboard.
      expect(find.text('Fortsätt').hitTestable(), findsOneWidget);
    });
  });
}

class _ThrowingCheckInstaller extends FakeModelInstaller {
  @override
  Future<bool> isDownloaded() async => throw StateError('plugin missing');
}
