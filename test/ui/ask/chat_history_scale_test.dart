import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/ask/ask_page.dart';
import 'package:shelter/ui/ask/chat_history.dart';
import 'package:shelter/ui/ask/chat_history_page.dart';

import '../fake_model_installer.dart';
import '../guide/guide_test_app.dart';
import 'ask_test_support.dart';

void main() {
  testWidgets('Historik at 360 dp and text scale 1,5: no overflow, 48 dp rows',
      (tester) async {
    final db = ShelterDatabase.openInMemory();
    addTearDown(db.close);
    tester.view.physicalSize = const Size(360 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 640),
          textScaler: TextScaler.linear(1.5),
        ),
        child: ShelterApp(
          database: db,
          installer: FakeModelInstaller(),
          guide: loadRealGuide(),
          analyzer: FakeAnalyzer((_) async => answered()),
          home: ChatHistoryScope(
            store: db.chats,
            child: const Scaffold(body: AskPage()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final q in [
      'En väldigt lång fråga om hur mycket vatten och mat som behövs per person och dygn i ett skyddsrum under 48 timmar',
      'Kort',
    ]) {
      await tester.enterText(find.byType(TextField).last, q);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AskPage.newConversation));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byTooltip(AskPage.historyTooltip));
    await tester.pumpAndSettle();
    expect(find.text(ChatHistoryPage.title), findsWidgets);
    expect(tester.takeException(), isNull);
    for (final t in tester.widgetList<ListTile>(find.byType(ListTile))) {
      expect(tester.getSize(find.byWidget(t)).height, greaterThanOrEqualTo(48));
    }
  });
}
