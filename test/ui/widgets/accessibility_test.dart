import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/ask/ask_page.dart';
import 'package:shelter/ui/design/rings.dart';
import 'package:shelter/ui/widgets/source_chip.dart';

Widget _wrap(Widget child, {double scale = 1, bool noAnim = false}) =>
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          textScaler: TextScaler.linear(scale),
          disableAnimations: noAnim,
        ),
        child: Scaffold(body: Center(child: SizedBox(width: 300, child: child))),
      ),
    );

void main() {
  testWidgets('source chip shows its full label at text scale 2,0',
      (tester) async {
    const label = 'Källa: SR 15 · 7:41 Rensa och tillträde';
    await tester.pumpWidget(
        _wrap(SourceChip(label: label, onPressed: () {}), scale: 2));
    expect(tester.takeException(), isNull);
    expect(find.text(label), findsOneWidget);
    expect(tester.getSize(find.byType(SourceChip)).width, lessThanOrEqualTo(300));
  });

  testWidgets('phase ring flies only without reduced motion', (tester) async {
    const ring = SizedBox(width: 10, height: 10);
    await tester.pumpWidget(
        _wrap(const PhaseRingHero(phaseId: 'a', child: ring)));
    expect(find.byType(Hero), findsOneWidget);
    await tester.pumpWidget(_wrap(
        const PhaseRingHero(phaseId: 'a', child: ring),
        noAnim: true));
    expect(find.byType(Hero), findsNothing);
  });

  testWidgets('photo remove button is at least 48 dp', (tester) async {
    await tester.pumpWidget(_wrap(
        PhotoThumb(bytes: Uint8List(0), onRemove: () {})));
    final size = tester.getSize(find
        .ancestor(
            of: find.byIcon(Icons.close), matching: find.byType(InkResponse))
        .first);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });
}
