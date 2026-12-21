import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/motion/reveal.dart';

Widget _host(Widget child, {bool reduce = false}) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
      child: Scaffold(body: Column(children: [child, const Text('under')])),
    ),
  ),
);

const _box = SizedBox(key: ValueKey('box'), height: 100, width: 200);
final _content = find.byKey(const ValueKey('box'));

/// Where the text under the section starts: the section's height.
double _height(WidgetTester tester) => tester.getTopLeft(find.text('under')).dy;

double _opacity(WidgetTester tester, Finder f) => tester
    .widget<FadeTransition>(
      find.ancestor(of: f, matching: find.byType(FadeTransition)).first,
    )
    .opacity
    .value;

void main() {
  group('Reveal', () {
    testWidgets('shown on the first build: no animation', (tester) async {
      await tester.pumpWidget(_host(const Reveal(visible: true, child: _box)));
      expect(_height(tester), 100);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('hidden on the first build: no space, no child', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const Reveal(visible: false, child: _box)));
      expect(_height(tester), 0);
      expect(_content, findsNothing);
    });

    testWidgets('grows and fades in, then shrinks and fades out', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const Reveal(visible: false, child: _box)));
      await tester.pumpWidget(_host(const Reveal(visible: true, child: _box)));
      await tester.pump(RevealMotion.duration ~/ 2);
      expect(_height(tester), inExclusiveRange(0, 100));
      expect(_opacity(tester, _content), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(_height(tester), 100);
      expect(_opacity(tester, _content), 1);

      await tester.pumpWidget(_host(const Reveal(visible: false, child: _box)));
      await tester.pump(RevealMotion.duration ~/ 2);
      expect(_content, findsOneWidget);
      expect(_height(tester), inExclusiveRange(0, 100));
      expect(_opacity(tester, _content), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(_height(tester), 0);
      expect(_content, findsNothing);
    });

    testWidgets('a leaving child takes no taps', (tester) async {
      var taps = 0;
      Widget button(bool visible) => Reveal(
        visible: visible,
        child: TextButton(onPressed: () => taps++, child: const Text('Tryck')),
      );
      await tester.pumpWidget(_host(button(true)));
      await tester.pumpWidget(_host(button(false)));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.tap(find.text('Tryck'), warnIfMissed: false);
      expect(taps, 0);
      await tester.pumpAndSettle();
    });

    testWidgets('a change of size while shown also animates', (tester) async {
      await tester.pumpWidget(_host(const Reveal(visible: true, child: _box)));
      await tester.pumpWidget(
        _host(
          const Reveal(
            visible: true,
            child: SizedBox(key: ValueKey('box'), height: 200, width: 200),
          ),
        ),
      );
      await tester.pump(RevealMotion.duration ~/ 2);
      expect(_height(tester), inExclusiveRange(100, 200));
      await tester.pumpAndSettle();
      expect(_height(tester), 200);
    });

    testWidgets('reduced motion: instant both ways', (tester) async {
      await tester.pumpWidget(
        _host(const Reveal(visible: false, child: _box), reduce: true),
      );
      await tester.pumpWidget(
        _host(const Reveal(visible: true, child: _box), reduce: true),
      );
      expect(_height(tester), 100);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(
        _host(const Reveal(visible: false, child: _box), reduce: true),
      );
      expect(_height(tester), 0);
      expect(_content, findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('RevealSwitcher', () {
    Widget text(String t) => RevealSwitcher(child: Text(t, key: ValueKey(t)));

    testWidgets('the first child shows at once', (tester) async {
      await tester.pumpWidget(_host(text('ett')));
      expect(tester.hasRunningAnimations, isFalse);
      expect(_opacity(tester, find.text('ett')), 1);
    });

    testWidgets('a new key cross-fades, the new child sliding up', (
      tester,
    ) async {
      await tester.pumpWidget(_host(text('ett')));
      final rest = tester.getTopLeft(find.text('ett')).dy;
      await tester.pumpWidget(_host(text('två')));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('ett'), findsOneWidget);
      expect(find.text('två'), findsOneWidget);
      expect(_opacity(tester, find.text('två')), inExclusiveRange(0, 1));
      final dy = tester.getTopLeft(find.text('två')).dy - rest;
      expect(dy, inExclusiveRange(0, RevealMotion.offset));
      await tester.pumpAndSettle();
      expect(find.text('ett'), findsNothing);
      expect(tester.getTopLeft(find.text('två')).dy, rest);
    });

    testWidgets('the same key does not animate', (tester) async {
      await tester.pumpWidget(_host(text('ett')));
      await tester.pumpWidget(_host(text('ett')));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('reduced motion: swaps at once', (tester) async {
      await tester.pumpWidget(_host(text('ett'), reduce: true));
      await tester.pumpWidget(_host(text('två'), reduce: true));
      expect(find.text('ett'), findsNothing);
      expect(find.text('två'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('EntranceReveal', () {
    testWidgets('fades and slides in once', (tester) async {
      await tester.pumpWidget(_host(const EntranceReveal(child: _box)));
      expect(_opacity(tester, _content), 0);
      await tester.pump();
      await tester.pump(RevealMotion.duration ~/ 2);
      expect(_opacity(tester, _content), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(_opacity(tester, _content), 1);

      // A rebuild does not replay it.
      await tester.pumpWidget(_host(const EntranceReveal(child: _box)));
      expect(tester.hasRunningAnimations, isFalse);
      expect(_opacity(tester, _content), 1);
    });

    testWidgets('animate false shows it at once', (tester) async {
      await tester.pumpWidget(
        _host(const EntranceReveal(animate: false, child: _box)),
      );
      expect(_opacity(tester, _content), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('reduced motion shows it at once', (tester) async {
      await tester.pumpWidget(
        _host(const EntranceReveal(child: _box), reduce: true),
      );
      expect(_opacity(tester, _content), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
