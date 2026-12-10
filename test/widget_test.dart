import 'package:flutter_test/flutter_test.dart';

import 'package:basic_app/main.dart';

void main() {
  testWidgets('Opens the side menu and switches page', (tester) async {
    await tester.pumpWidget(const BasicApp());

    // Starts on the home screen.
    expect(find.text('Welcome'), findsOneWidget);

    // Open the menu with the ☰ button.
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(find.text('Section 1'), findsOneWidget);

    // Pick a section: the menu closes and the page changes.
    await tester.tap(find.text('Section 1'));
    await tester.pumpAndSettle();
    expect(find.text('Section 1\n(content coming soon)'), findsOneWidget);
    expect(find.text('Welcome'), findsNothing);
  });
}
