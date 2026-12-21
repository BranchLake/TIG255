import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/language.dart';
import 'package:shelter/ui/scan/scan_page.dart';
import 'package:shelter/ui/scan/scan_view_state.dart';
import 'package:shelter/ui/theme.dart';

import '../camera/camera_check_test.dart' show onePixelPng;
import 'fake_scan_controller.dart';

class _MemoryLanguageStore implements LanguageStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String language) async {}
}

/// The scan page with a black box instead of the live camera.
Widget scanApp(FakeScanController controller) => MaterialApp(
      theme: buildShelterTheme(),
      home: ScanPage(
        controller: controller,
        preview: (_) => const ColoredBox(
            key: ValueKey('fake-preview'), color: Colors.black),
      ),
    );

Future<FakeScanController> pumpScan(
    WidgetTester tester, ScanViewState state) async {
  final c = FakeScanController(state);
  await tester.pumpWidget(scanApp(c));
  await tester.pump();
  return c;
}

/// Every text on screen, lower case.
String screenText(WidgetTester tester) => [
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        t.data ?? t.textSpan?.toPlainText() ?? '',
      for (final b in tester.widgetList<IconButton>(find.byType(IconButton)))
        b.tooltip ?? '',
    ].join('\n').toLowerCase();

void main() {
  group('phases', () {
    testWidgets('needsPermission asks for the camera', (tester) async {
      final c = await pumpScan(tester, const ScanViewState());
      expect(find.text('Skanna skyddsrummet'), findsOneWidget);
      expect(find.text(ScanPage.disclaimer), findsOneWidget);
      expect(find.byKey(const ValueKey('scan-permission-prompt')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('fake-preview')), findsNothing);
      await tester.tap(find.text('Tillåt kameran'));
      expect(c.calls, ['requestPermission']);
    });

    testWidgets('permissionDenied explains and retries', (tester) async {
      final c = await pumpScan(
          tester, const ScanViewState(phase: ScanPhase.permissionDenied));
      expect(find.textContaining('Appen får inte använda kameran'),
          findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('scan-permission-retry')));
      expect(c.calls, ['requestPermission']);
    });

    testWidgets('unsupported explains, offers no retry and leads back',
        (tester) async {
      final c = FakeScanController(const ScanViewState(
          phase: ScanPhase.unsupported,
          message: 'Skanningen stöds inte på den här enheten.'));
      await tester.pumpWidget(MaterialApp(
        theme: buildShelterTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ScanPage(
                    controller: c,
                    preview: (_) => const ColoredBox(color: Colors.black)))),
            child: const Text('öppna'),
          ),
        ),
      ));
      await tester.tap(find.text('öppna'));
      await tester.pumpAndSettle();
      expect(find.text('Skanningen stöds inte på den här enheten.'),
          findsOneWidget);
      expect(find.textContaining('Guiden fungerar som vanligt'), findsOneWidget);
      expect(find.text('Försök igen'), findsNothing);
      expect(find.text('Tillåt kameran'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('scan-unsupported-back')));
      await tester.pumpAndSettle();
      expect(find.byType(ScanPage), findsNothing);
      expect(c.calls, isEmpty);
      expect(c.disposed, isTrue);
    });

    testWidgets('needsModel shows the size and downloads', (tester) async {
      final c = await pumpScan(
          tester,
          const ScanViewState(
              phase: ScanPhase.needsModel, downloadBytes: 388000000));
      expect(find.textContaining('Den är 388 MB och laddas ner en gång'),
          findsOneWidget);
      await tester.tap(find.text('Ladda ner'));
      expect(c.calls, ['installModel']);
    });

    testWidgets('needsModel after a failed download says why and retries',
        (tester) async {
      final c = await pumpScan(
          tester,
          const ScanViewState(
              phase: ScanPhase.needsModel,
              message: 'Nedladdningen avbröts. Försök igen.'));
      expect(find.text('Nedladdningen avbröts. Försök igen.'), findsOneWidget);
      expect(find.text('Ladda ner'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('scan-install')));
      expect(c.calls, ['installModel']);
    });

    testWidgets('installing shows progress', (tester) async {
      await pumpScan(tester,
          const ScanViewState(phase: ScanPhase.installing, progress: 45));
      expect(find.text('Laddar ner modellen … 45\u00A0%'), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator));
      expect(bar.value, 0.45);
    });

    testWidgets('preparing shows progress', (tester) async {
      await pumpScan(tester,
          const ScanViewState(phase: ScanPhase.preparing, progress: 12));
      expect(find.text('Förbereder bibliotekets bilder … 12\u00A0%'), findsOneWidget);
    });

    testWidgets('ready shows the preview, a hint and Starta', (tester) async {
      final c =
          await pumpScan(tester, const ScanViewState(phase: ScanPhase.ready));
      expect(find.byKey(const ValueKey('fake-preview')), findsOneWidget);
      expect(find.byKey(const ValueKey('scan-coaching')), findsOneWidget);
      expect(find.byKey(const ValueKey('scan-no-guesses')), findsOneWidget);
      expect(find.byKey(const ValueKey('scan-stop')), findsNothing);
      await tester.tap(find.text('Starta skanningen'));
      expect(c.calls, ['start']);
    });

    testWidgets('error shows the message and retries', (tester) async {
      final c = await pumpScan(
          tester,
          const ScanViewState(
              phase: ScanPhase.error, message: 'Kameran kunde inte öppnas.'));
      expect(find.text('Kameran kunde inte öppnas.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('scan-error-retry')));
      expect(c.calls, ['requestPermission']);
    });

    testWidgets('error without a message has a fallback', (tester) async {
      await pumpScan(tester, const ScanViewState(phase: ScanPhase.error));
      expect(find.text('Skanningen misslyckades. Försök igen.'), findsOneWidget);
    });
  });

  group('scanning overlay', () {
    testWidgets('shows the top 3 with names and similarity', (tester) async {
      await pumpScan(
          tester,
          sampleScanning(top3: [
            ScanGuess(
                itemName: 'Skyddsdörr', percent: 78, figureThumb: onePixelPng),
            const ScanGuess(itemName: 'Ventilationsaggregat', percent: 64),
            const ScanGuess(itemName: 'Gastät dörr', percent: 51),
            const ScanGuess(itemName: 'Luftintag', percent: 40),
          ]));
      expect(find.byKey(const ValueKey('fake-preview')), findsOneWidget);
      expect(find.byKey(const ValueKey('scan-overlay')), findsOneWidget);
      expect(find.text('Likhet 78\u00A0%'), findsOneWidget);
      expect(find.text('Likhet 64\u00A0%'), findsOneWidget);
      expect(find.text('Likhet 51\u00A0%'), findsOneWidget);
      // Only three, even if the controller gives more.
      expect(find.text('Likhet 40\u00A0%'), findsNothing);
      expect(find.byKey(const ValueKey('scan-guess-3')), findsNothing);
      // The thumbnail where one is given, a placeholder elsewhere.
      expect(find.byKey(const ValueKey('scan-guess-thumb-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('scan-guess-thumb-1')), findsNothing);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('scan-guess-1')),
              matching: find.byIcon(Icons.image_outlined)),
          findsOneWidget);
    });

    testWidgets('the overlay sits over the preview, at the bottom',
        (tester) async {
      await pumpScan(tester, sampleScanning());
      final preview =
          tester.getRect(find.byKey(const ValueKey('fake-preview')));
      final overlay =
          tester.getRect(find.byKey(const ValueKey('scan-overlay')));
      expect(overlay.bottom, preview.bottom);
      expect(preview.contains(overlay.center), isTrue);
    });

    testWidgets('the checking indicator follows the state', (tester) async {
      final c = await pumpScan(tester, sampleScanning(checking: true));
      expect(find.byKey(const ValueKey('scan-checking')), findsOneWidget);
      expect(find.text('Jämför …'), findsOneWidget);
      c.value = sampleScanning(checking: false);
      await tester.pump();
      expect(find.byKey(const ValueKey('scan-checking')), findsNothing);
      // The guesses stay while nothing is being checked.
      expect(find.text('Likhet 78\u00A0%'), findsOneWidget);
    });

    testWidgets('coverage is one line: the count and the found items',
        (tester) async {
      await pumpScan(tester, sampleScanning());
      expect(find.text('Hittat 2 av 5'), findsOneWidget);
      Finder iconIn(String name, IconData icon) => find.descendant(
          of: find.byKey(ValueKey('scan-cover-$name')),
          matching: find.byIcon(icon));
      expect(iconIn('Skyddsdörr', Icons.check), findsOneWidget);
      expect(iconIn('Ventilationsaggregat', Icons.check), findsOneWidget);
      // Not seen yet: left out (the hint names what to show next).
      expect(find.byKey(const ValueKey('scan-cover-Filter')), findsNothing);
      expect(find.byKey(const ValueKey('scan-cover-Luftintag')), findsNothing);
      expect(
          tester.getSize(find.byKey(const ValueKey('scan-coverage'))).height,
          lessThan(48));
    });

    testWidgets('shows the coaching line', (tester) async {
      final c = await pumpScan(tester, sampleScanning());
      expect(find.text('Visa filtret och luftintaget'), findsOneWidget);
      c.value = c.value.copyWith(coaching: 'För mörkt, tänd ficklampan');
      await tester.pump();
      expect(find.text('För mörkt, tänd ficklampan'), findsOneWidget);
      c.value = c.value.copyWith(clearCoaching: true);
      await tester.pump();
      expect(find.byKey(const ValueKey('scan-coaching')), findsNothing);
    });

    testWidgets('the torch toggle calls the controller and shows the state',
        (tester) async {
      final c = await pumpScan(tester, sampleScanning());
      expect(find.byTooltip('Tänd ficklampan'), findsOneWidget);
      expect(find.byIcon(Icons.flashlight_off_outlined), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('scan-torch')));
      await tester.pump();
      expect(c.calls, ['toggleTorch']);
      expect(find.byTooltip('Släck ficklampan'), findsOneWidget);
      expect(find.byIcon(Icons.flashlight_on), findsOneWidget);
    });

    testWidgets('Stoppa calls stop', (tester) async {
      final c = await pumpScan(tester, sampleScanning());
      expect(find.byKey(const ValueKey('scan-start')), findsNothing);
      await tester.tap(find.text('Stoppa skanningen'));
      expect(c.calls, ['stop']);
    });
  });

  group('summary', () {
    ScanViewState stopped() => sampleScanning().copyWith(
        phase: ScanPhase.stopped,
        checking: false,
        summary: 'Bilderna sparas i Dokument');

    testWidgets('lists found and not seen, and the saving text',
        (tester) async {
      final c = await pumpScan(tester, stopped());
      expect(find.text('Skanningen är klar'), findsOneWidget);
      expect(find.text('Hittat 2 av 5'), findsOneWidget);
      expect(find.byKey(const ValueKey('scan-summary-found-Skyddsdörr')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('scan-summary-missing-Filter')),
          findsOneWidget);
      expect(find.text('Bilderna sparas i Dokument'), findsOneWidget);
      expect(find.byKey(const ValueKey('fake-preview')), findsNothing);
      await tester.scrollUntilVisible(find.text('Skanna igen'), 100);
      await tester.tap(find.text('Skanna igen'));
      expect(c.calls, ['start']);
    });

    testWidgets('nothing found', (tester) async {
      await pumpScan(
          tester,
          const ScanViewState(phase: ScanPhase.stopped, coverage: [
            ScanCoverageItem(itemName: 'Filter', found: false),
          ]));
      expect(find.text('Inget hittades.'), findsOneWidget);
      expect(find.byKey(const ValueKey('scan-summary')), findsNothing);
    });
  });

  testWidgets('the page disposes the controller', (tester) async {
    final c = await pumpScan(tester, const ScanViewState());
    await tester.pumpWidget(const SizedBox());
    expect(c.disposed, isTrue);
  });

  group('guardrails', () {
    final states = <ScanViewState>[
      for (final p in ScanPhase.values)
        sampleScanning().copyWith(
            phase: p, summary: 'Bilderna sparas i Dokument', progress: 10),
    ];
    for (final s in states) {
      testWidgets('${s.phase.name}: no approval words, no step ticks',
          (tester) async {
        tester.view.physicalSize = const Size(1080, 6000);
        tester.view.devicePixelRatio = 2.625;
        addTearDown(tester.view.reset);
        await pumpScan(tester, s);
        final text = screenText(tester);
        for (final word in ['godkän', 'approv', 'safe', 'säker']) {
          expect(text, isNot(contains(word)), reason: word);
        }
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(CheckboxListTile), findsNothing);
      });
    }
  });

  group('English', () {
    setUp(() => LanguageSettings.instance =
        LanguageSettings(store: _MemoryLanguageStore())
          ..language.value = AppLanguage.en);
    tearDown(() => LanguageSettings.instance = LanguageSettings());

    testWidgets('similarity without a space before %', (tester) async {
      await pumpScan(tester, sampleScanning());
      expect(find.text('Scan the shelter'), findsOneWidget);
      expect(find.text('Similarity 78%'), findsOneWidget);
      expect(find.text('Found 2 of 5'), findsOneWidget);
      expect(find.text('Comparing …'), findsOneWidget);
      expect(find.text('Stop scanning'), findsOneWidget);
      expect(find.byTooltip('Turn on the torch'), findsOneWidget);
    });

    testWidgets('progress and summary in English', (tester) async {
      final c = await pumpScan(tester,
          const ScanViewState(phase: ScanPhase.installing, progress: 45));
      expect(find.text('Downloading the model … 45%'), findsOneWidget);
      c.value = sampleScanning().copyWith(phase: ScanPhase.stopped);
      await tester.pump();
      expect(find.text('The scan is finished'), findsOneWidget);
      expect(find.text('Scan again', skipOffstage: false), findsOneWidget);
    });
  });
}
