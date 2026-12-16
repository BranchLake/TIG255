
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/detail_steps.dart';
import 'package:shelter/agent/year_guess.dart';
import 'package:shelter/ai/switching_analyzer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/shell/main_shell.dart';

import '../agent/fakes.dart';
import '../ui/test_app.dart';
import 'switching_analyzer_test.dart' show FakeProbe;

class _Probe extends FakeProbe {
  _Probe(super.online);
}

AgentAnalyzer agent() => AgentAnalyzer(
  engine: ScriptedEngine(),
  retriever: FakeRetriever(defaultHits),
  sections: FakeSections({}),
  libraryVersion: testVersion,
);

void main() {
  test('current, detail steps and year guess follow the mode', () async {
    final probe = _Probe(true);
    final s = SwitchingAnalyzer(
      online: agent(),
      onDevice: agent(),
      probe: probe,
    );
    expect(s.current, isNull);
    expect(DetailStepGenerator.fromAnalyzer(s), isNull);
    await s.refresh();
    expect(s.mode.value, AiMode.online);
    expect(s.current, same(s.online));
    expect(DetailStepGenerator.fromAnalyzer(s)!.engine,
        (s.online as AgentAnalyzer).engine);
    expect(YearGuesser.fromAnalyzer(s)!.mode.name, 'online');

    s.preference.value = AiModePreference.onDeviceOnly;
    await s.refresh();
    expect(s.current, same(s.onDevice));
    expect(DetailStepGenerator.fromAnalyzer(s)!.engine,
        (s.onDevice as AgentAnalyzer).engine);
    expect(YearGuesser.fromAnalyzer(s)!.mode.name, 'offline');
  });

  testWidgets('chip follows the mode and Mer sets the preference', (
    tester,
  ) async {
    final s = SwitchingAnalyzer(
      online: agent(),
      onDevice: agent(),
      probe: _Probe(true),
    );
    await s.refresh();
    final db = openTestDatabase(profile: completedProfile);
    await tester.pumpWidget(ShelterApp(
      database: db,
      installer: null,
      analyzer: s,
    ));
    await tester.pumpAndSettle();
    expect(find.text('Online-AI'), findsWidgets);

    await tester.tap(find.text('Mer'));
    await tester.pumpAndSettle();
    expect(find.text('Auto'), findsOneWidget);
    await tester.tap(find.text('AI-läge'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AI på telefonen').last);
    await tester.pumpAndSettle();
    expect(s.preference.value, AiModePreference.onDeviceOnly);
    await s.refresh();
    await tester.pumpAndSettle();
    expect(find.text('AI på telefonen'), findsWidgets);
    expect(find.byType(MainShell), findsOneWidget);
  });
}
