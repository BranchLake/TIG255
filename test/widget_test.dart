import 'package:flutter_test/flutter_test.dart';

import 'package:shelter/main.dart';

void main() {
  testWidgets('Opens the side menu and switches page', (tester) async {
    await tester.pumpWidget(const ShelterApp());

    // Starts on the home screen.
    expect(find.text('Välkommen'), findsOneWidget);

    // Open the menu with the ☰ button.
    await tester.tap(find.byTooltip('Öppna navigeringsmenyn'));
    await tester.pumpAndSettle();
    expect(find.text('Avsnitt 1'), findsOneWidget);

    // Pick a section: the menu closes and the page changes.
    await tester.tap(find.text('Avsnitt 1'));
    await tester.pumpAndSettle();
    expect(find.text('Avsnitt 1\n(innehåll kommer snart)'), findsOneWidget);
    expect(find.text('Välkommen'), findsNothing);
  });
}
