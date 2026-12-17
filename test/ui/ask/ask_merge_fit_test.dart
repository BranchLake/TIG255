// Fråga after merging main's AI-läge chip into the branch with Idéläge and
// chat history: everything must fit together on a small phone.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/idea_mode_settings.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/ask/ask_page.dart';
import 'package:shelter/ui/widgets/ai_status_chip.dart';

import '../../../screenshot_test/screenshot_helper.dart' show loadAppFonts;
import '../../ai/idea_mode_settings_test.dart' show MemoryStore;
import '../fake_model_installer.dart';
import '../test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(
    () => IdeaModeSettings.instance = IdeaModeSettings(store: MemoryStore()),
  );

  testWidgets('Fråga at 360 dp and text scale 1,5: AI chip, Historik, '
      'Ny konversation and Idéläge all fit', (tester) async {
    tester.view.physicalSize = const Size(360, 640) * 3;
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ShelterApp(
        database: openTestDatabase(profile: completedProfile),
        installer: FakeModelInstaller(installed: true),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Fråga'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('idea-mode')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('idea-mode-on')), findsOneWidget);

    for (final finder in [
      find.byType(AiStatusChip),
      find.byTooltip(AskPage.historyTooltip),
      find.byKey(const ValueKey('ask-new-conversation')),
      find.byKey(const ValueKey('idea-mode')),
    ]) {
      expect(finder, findsOneWidget);
      final r = tester.getRect(finder);
      expect(r.left, greaterThanOrEqualTo(0), reason: '$finder');
      expect(r.right, lessThanOrEqualTo(360), reason: '$finder');
    }
    expect(tester.takeException(), isNull);
  });
}
