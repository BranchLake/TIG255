import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/idea_mode_settings.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/ask/ask_page.dart';
import 'package:shelter/ui/ask/chat_history.dart';
import 'package:shelter/ui/motion/haptics.dart';
import 'package:shelter/ui/motion/typing_dots.dart';

import '../../ai/idea_mode_settings_test.dart' show MemoryStore;
import '../fake_model_installer.dart';
import '../guide/guide_test_app.dart';
import 'ask_test_support.dart';

/// A small phone, so a few turns fill more than the screen.
const _small = Size(360 * 2.625, 640 * 2.625);

/// An answer several screens long.
AgentAnswer longAnswer() => AgentAnswer(
  status: AnswerStatus.answered,
  paragraphs: [
    for (var i = 0; i < 8; i++)
      AnswerParagraph(
        'Stycke $i: Skyddsrummet ska ha grundutrustning, vattenkärl, '
        'toalettkärl och belysning som fungerar utan ström.',
        [passage()],
      ),
  ],
  libraryVersion: version,
);

ScrollPosition _position(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const ValueKey('ask-turns')),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// The opacity of the nearest fade around [finder].
double _opacityAround(WidgetTester tester, Finder finder) => tester
    .widget<FadeTransition>(
      find.ancestor(of: finder, matching: find.byType(FadeTransition)).first,
    )
    .opacity
    .value;

/// The opacity of the nearest fade around [text] in the chat: for a
/// question, its turn's entrance. (The bar above may show the same text.)
double _turnOpacity(WidgetTester tester, String text) => _opacityAround(
  tester,
  find.descendant(
    of: find.byKey(const ValueKey('ask-turns')),
    matching: find.text(text),
  ),
);

IconButton _sendButton(WidgetTester tester) =>
    tester.widget<IconButton>(find.byKey(const ValueKey('ask-send')));

Future<void> _type(WidgetTester tester, String q) async {
  await tester.enterText(find.byType(TextField), q);
  await tester.tap(find.byTooltip('Skicka'));
}

void main() {
  setUp(() {
    IdeaModeSettings.instance = IdeaModeSettings(store: MemoryStore());
  });

  group('smooth scroll', () {
    testWidgets('a new question and its answer glide into view and end at '
        'the bottom', (tester) async {
      final answers = <Completer<AgentAnswer>>[];
      final fake = FakeAnalyzer((_) {
        final c = Completer<AgentAnswer>();
        answers.add(c);
        return c.future;
      });
      await pumpAsk(tester, fake, size: _small);

      await _type(tester, 'Första?');
      await tester.pump();
      answers.last.complete(longAnswer());
      await tester.pumpAndSettle();
      final first = _position(tester);
      expect(first.maxScrollExtent, greaterThan(0));
      expect(first.pixels, first.maxScrollExtent);

      // The second question: the list animates down, not jumps.
      await _type(tester, 'Andra?');
      await tester.pump(); // lays the new turn out, starts the scroll
      final start = _position(tester).pixels;
      await tester.pump(); // the scroll's first tick
      await tester.pump(const Duration(milliseconds: 100));
      final p = _position(tester);
      expect(p.pixels, greaterThan(start));
      expect(p.pixels, lessThan(p.maxScrollExtent));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_position(tester).pixels, _position(tester).maxScrollExtent);

      // The answer arrives: it glides in too.
      answers.last.complete(longAnswer());
      await tester.pump();
      await tester.pump(); // lays the answer out, starts the scroll
      final before = _position(tester).pixels;
      await tester.pump(); // the scroll's first tick
      await tester.pump(const Duration(milliseconds: 100));
      final mid = _position(tester);
      expect(mid.pixels, greaterThan(before));
      expect(mid.pixels, lessThan(mid.maxScrollExtent));
      await tester.pumpAndSettle();
      final end = _position(tester);
      expect(end.pixels, end.maxScrollExtent);
    });

    testWidgets('no auto-scroll when the user has scrolled up to read', (
      tester,
    ) async {
      final answers = <Completer<AgentAnswer>>[];
      final fake = FakeAnalyzer((_) {
        final c = Completer<AgentAnswer>();
        answers.add(c);
        return c.future;
      });
      await pumpAsk(tester, fake, size: _small);
      await _type(tester, 'Första?');
      await tester.pump();
      answers.last.complete(longAnswer());
      await tester.pumpAndSettle();

      await _type(tester, 'Andra?');
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(_position(tester).pixels, _position(tester).maxScrollExtent);

      // The user scrolls up to read the first answer while waiting.
      await tester.drag(
        find.byKey(const ValueKey('ask-turns')),
        const Offset(0, 400),
      );
      await tester.pump(const Duration(seconds: 1));
      final reading = _position(tester).pixels;
      final waitingMax = _position(tester).maxScrollExtent;
      expect(reading, lessThan(waitingMax - 300));

      answers.last.complete(longAnswer());
      await tester.pumpAndSettle();
      // The user stays where they were.
      expect(_position(tester).pixels, reading);
      // The answer is there when they scroll down themselves.
      await tester.fling(
        find.byKey(const ValueKey('ask-turns')),
        const Offset(0, -4000),
        4000,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ask-loading')), findsNothing);
      expect(find.textContaining('Stycke 7'), findsWidgets);
    });
  });

  group('turn reveal', () {
    testWidgets('a new turn fades in once; rebuilds and later turns do not '
        'replay it', (tester) async {
      await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
      await _type(tester, 'Första?');
      await tester.pump();
      expect(_turnOpacity(tester, 'Första?'), lessThan(0.1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_turnOpacity(tester, 'Första?'), inExclusiveRange(0.1, 1.0));
      await tester.pumpAndSettle();
      expect(_turnOpacity(tester, 'Första?'), 1.0);

      // A rebuild of the page (a banner opens) leaves it alone.
      await tester.tap(find.text('Grundlig'));
      await tester.pump();
      expect(_turnOpacity(tester, 'Första?'), 1.0);
      await tester.pumpAndSettle();

      // A second turn slides in; the first stays put.
      await _type(tester, 'Andra?');
      await tester.pump();
      expect(_turnOpacity(tester, 'Första?'), 1.0);
      expect(_turnOpacity(tester, 'Andra?'), lessThan(0.1));
      await tester.pumpAndSettle();
      expect(_turnOpacity(tester, 'Andra?'), 1.0);
    });

    testWidgets('the answer cross-fades in over the thinking row', (
      tester,
    ) async {
      final c = Completer<AgentAnswer>();
      await pumpAsk(tester, FakeAnalyzer((_) => c.future));
      await _type(tester, 'Fråga?');
      await tester.pump(const Duration(seconds: 1));
      c.complete(answered());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // Both are on screen for a moment: the old fading out, the new in.
      expect(find.byKey(const ValueKey('ask-loading')), findsOneWidget);
      expect(find.text('Ni behöver grundutrustning.'), findsOneWidget);
      final fade = _turnOpacity(tester, 'Ni behöver grundutrustning.');
      expect(fade, inExclusiveRange(0.0, 1.0));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ask-loading')), findsNothing);
      expect(_turnOpacity(tester, 'Ni behöver grundutrustning.'), 1.0);
    });

    testWidgets('an error reveals the same way', (tester) async {
      final c = Completer<AgentAnswer>();
      await pumpAsk(tester, FakeAnalyzer((_) => c.future));
      await _type(tester, 'Fråga?');
      await tester.pump(const Duration(seconds: 1));
      c.completeError(const AiException(AiErrorKind.noConnection));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        _turnOpacity(tester, 'Ingen internetanslutning.'),
        inExclusiveRange(0.0, 1.0),
      );
      await tester.pumpAndSettle();
      expect(_turnOpacity(tester, 'Ingen internetanslutning.'), 1.0);
    });

    testWidgets('opening a saved conversation shows it at once', (
      tester,
    ) async {
      final db = ShelterDatabase.openInMemory();
      addTearDown(db.close);
      for (final q in ['Sparad ett?', 'Sparad två?']) {
        final chat = db.chats.create(title: ChatStore.titleFrom(q));
        db.chats.addTurn(
          chat.id,
          question: q,
          answerJson: jsonEncode(answered().toJson()),
          answerPreview: ChatStore.previewFrom(answered().text),
          thinkingLevel: 'snabb',
          engine: 'online',
        );
      }
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ShelterApp(
          database: db,
          installer: FakeModelInstaller(),
          guide: loadRealGuide(),
          analyzer: FakeAnalyzer((_) async => answered()),
          home: ChatHistoryScope(
            store: db.chats,
            child: const Scaffold(body: AskPage()),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Sparad två?'), findsWidgets);
      expect(_turnOpacity(tester, 'Ni behöver grundutrustning.'), 1.0);
      final question = find.descendant(
        of: find.byKey(const ValueKey('ask-turns')),
        matching: find.text('Sparad två?'),
      );
      expect(_opacityAround(tester, question), 1.0);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpAndSettle();
    });
  });

  group('thinking', () {
    testWidgets('typing dots while thinking, gone after the answer, no '
        'ticker left', (tester) async {
      final c = Completer<AgentAnswer>();
      await pumpAsk(tester, FakeAnalyzer((_) => c.future));
      expect(find.byType(TypingDots), findsNothing);
      await _type(tester, 'Fråga?');
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(TypingDots), findsOneWidget);
      // The text for screen readers is still next to the dots.
      expect(find.text(AskPage.loading), findsOneWidget);
      expect(tester.hasRunningAnimations, isTrue);

      c.complete(answered());
      await tester.pumpAndSettle();
      expect(find.byType(TypingDots), findsNothing);
      expect(find.text(AskPage.loading), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('the thinking text is in the semantics tree', (tester) async {
      final handle = tester.ensureSemantics();
      final c = Completer<AgentAnswer>();
      await pumpAsk(tester, FakeAnalyzer((_) => c.future));
      await _type(tester, 'Fråga?');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1)); // the turn has faded in
      // The dots are decorative; the text is what a screen reader says.
      expect(
        find.bySemanticsLabel(RegExp(RegExp.escape(AskPage.loading))),
        findsOneWidget,
      );
      c.complete(answered());
      await tester.pumpAndSettle();
      handle.dispose();
    });
  });

  group('send button', () {
    late List<HapticKind> haptics;
    setUp(() {
      haptics = [];
      Haptics.debugOnHaptic = haptics.add;
    });
    tearDown(() => Haptics.debugOnHaptic = null);

    testWidgets('a light haptic on send; busy and disabled until the '
        'answer, so no double sends', (tester) async {
      final c = Completer<AgentAnswer>();
      final fake = FakeAnalyzer((_) => c.future);
      await pumpAsk(tester, fake);
      expect(_sendButton(tester).onPressed, isNotNull);
      expect(find.byKey(const ValueKey('ask-send-icon')), findsOneWidget);

      await _type(tester, 'Fråga?');
      await tester.pump();
      expect(haptics, [HapticKind.light]);
      expect(_sendButton(tester).onPressed, isNull);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('ask-send-busy')), findsOneWidget);
      expect(find.byKey(const ValueKey('ask-send-icon')), findsNothing);

      // A second tap while busy sends nothing.
      await _type(tester, 'Igen?');
      await tester.pump(const Duration(milliseconds: 300));
      expect(fake.requests, hasLength(1));
      expect(haptics, [HapticKind.light]);

      c.complete(answered());
      await tester.pumpAndSettle();
      expect(_sendButton(tester).onPressed, isNotNull);
      expect(find.byKey(const ValueKey('ask-send-icon')), findsOneWidget);
      expect(find.byKey(const ValueKey('ask-send-busy')), findsNothing);
    });

    testWidgets('no haptic for an empty question', (tester) async {
      final fake = FakeAnalyzer((_) async => answered());
      await pumpAsk(tester, fake);
      await tester.tap(find.byTooltip('Skicka'));
      await tester.pumpAndSettle();
      expect(haptics, isEmpty);
      expect(fake.requests, isEmpty);
    });

    testWidgets('its colour fades between enabled and disabled', (
      tester,
    ) async {
      final c = Completer<AgentAnswer>();
      await pumpAsk(tester, FakeAnalyzer((_) => c.future));
      Color? bg() =>
          _sendButton(tester).style!.backgroundColor!.resolve(<WidgetState>{});
      final scheme = Theme.of(
        tester.element(find.byKey(const ValueKey('ask-send'))),
      ).colorScheme;
      expect(bg(), scheme.primary);
      await _type(tester, 'Fråga?');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final mid = bg()!;
      expect(mid, isNot(scheme.primary));
      expect(mid, isNot(scheme.onSurface.withValues(alpha: 0.12)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(bg(), scheme.onSurface.withValues(alpha: 0.12));
      c.complete(answered());
      await tester.pumpAndSettle();
      expect(bg(), scheme.primary);
    });
  });

  group('banners', () {
    final banner = find.byKey(const ValueKey('level-banner'));
    Finder sizeOf(Finder f) =>
        find.ancestor(of: f, matching: find.byType(AnimatedSize)).first;

    testWidgets('the level banner grows and fades in, and out again', (
      tester,
    ) async {
      await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
      final closed = sizeOf(find.byKey(const ValueKey('reveal-hidden')).first);
      expect(tester.getSize(closed).height, 0);

      await tester.tap(find.text('Grundlig'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(banner, findsOneWidget);
      final growing = tester.getSize(sizeOf(banner)).height;
      await tester.pumpAndSettle();
      final full = tester.getSize(sizeOf(banner)).height;
      expect(growing, inExclusiveRange(0.0, full));
      expect(tester.getSize(banner).height, full);

      await tester.tap(find.byKey(const ValueKey('level-banner-close')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // Still fading out, already shrinking.
      expect(banner, findsOneWidget);
      expect(tester.getSize(sizeOf(banner)).height, inExclusiveRange(0, full));
      await tester.pumpAndSettle();
      expect(banner, findsNothing);
    });

    testWidgets('the Idéläge banner reveals the same way', (tester) async {
      await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
      final idea = find.byKey(const ValueKey('idea-mode-on'));
      await tester.tap(find.byKey(const ValueKey('idea-mode')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(idea, findsOneWidget);
      final growing = tester.getSize(sizeOf(idea)).height;
      await tester.pumpAndSettle();
      expect(growing, lessThan(tester.getSize(sizeOf(idea)).height));
    });
  });

  group('reduced motion', () {
    testWidgets('everything is instant: banner, scroll, dots, answer', (
      tester,
    ) async {
      final answers = <Completer<AgentAnswer>>[];
      final fake = FakeAnalyzer((_) {
        final c = Completer<AgentAnswer>();
        answers.add(c);
        return c.future;
      });
      await pumpAsk(tester, fake, size: _small, reduceMotion: true);

      await tester.tap(find.text('Grundlig'));
      await tester.pump();
      expect(find.byKey(const ValueKey('level-banner')), findsOneWidget);
      expect(find.byType(AnimatedSize), findsNothing);
      await tester.tap(find.byKey(const ValueKey('level-banner-close')));
      await tester.pump();
      expect(find.byKey(const ValueKey('level-banner')), findsNothing);
      await tester.pumpAndSettle();

      await _type(tester, 'Första?');
      await tester.pump();
      // No fade on the new turn; static dots; a still busy icon.
      expect(_turnOpacity(tester, 'Första?'), 1.0);
      expect(find.byType(TypingDots), findsOneWidget);
      expect(find.byIcon(Icons.hourglass_top), findsOneWidget);
      // Let the tap's ink fade; then nothing moves while thinking.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.hasRunningAnimations, isFalse);

      answers.last.complete(longAnswer());
      await tester.pump();
      await tester.pump();
      expect(find.byType(TypingDots), findsNothing);
      expect(find.byKey(const ValueKey('ask-loading')), findsNothing);
      // The answer is fully there, and the button is back, at once.
      expect(_opacityAround(tester, find.textContaining('Stycke 7')), 1.0);
      expect(find.byKey(const ValueKey('ask-send-icon')), findsOneWidget);
      // Jumped straight to the bottom.
      final p = _position(tester);
      expect(p.maxScrollExtent, greaterThan(0));
      expect(p.pixels, p.maxScrollExtent);
      // (Flutter's own colour change of the "Ny konversation" button,
      // enabled now, still runs; it is not part of the chat motion.)
    });
  });
}
