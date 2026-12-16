import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/model_installer.dart';

import '../fake_model_installer.dart';
import '../test_app.dart';

class _FileInstaller extends FakeModelInstaller implements ModelFileInstaller {
  _FileInstaller({super.failWith, super.hang, super.progressSteps});
  @override
  int get expectedSizeBytes => 10;
  @override
  Future<void> installFromFile(String path) async {}
}

Future<void> _openMer(WidgetTester tester, FakeModelInstaller installer) async {
  // The Mer list grew by one row, then got group headings in the
  // redesign; keep the model card on screen.
  tester.view.physicalSize = const Size(1080, 3900);
  addTearDown(tester.view.resetPhysicalSize);
  await pumpShelterApp(
    tester,
    database: openTestDatabase(profile: completedProfile),
    installer: installer,
  );
  await tester.tap(find.text('Mer'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('not installed: download and file buttons, download starts', (
    tester,
  ) async {
    final i = _FileInstaller();
    await _openMer(tester, i);
    expect(find.text('Ladda ner AI-modellen (2,6\u00A0GB)'), findsOneWidget);
    expect(find.text('Välj modellfil på telefonen'), findsOneWidget);
    await tester.tap(find.textContaining('Ladda ner AI-modellen'));
    await tester.pumpAndSettle();
    expect(i.installCalls, 1);
    expect(find.text('Modellen är installerad och klar'), findsOneWidget);
    expect(find.textContaining('Ladda ner AI-modellen'), findsNothing);
  });

  testWidgets('downloading shows progress with a space before %', (
    tester,
  ) async {
    await _openMer(tester, _FileInstaller(hang: true, progressSteps: [45]));
    await tester.tap(find.textContaining('Ladda ner AI-modellen'));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.textContaining('45\u00A0%'), findsOneWidget);
    expect(find.textContaining('Ladda ner AI-modellen ('), findsNothing);
  });

  testWidgets('failure shows the Swedish problem and Försök igen', (
    tester,
  ) async {
    await _openMer(
      tester,
      _FileInstaller(failWith: Exception('Failed host lookup')),
    );
    await tester.tap(find.textContaining('Ladda ner AI-modellen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ingen internetanslutning'), findsOneWidget);
    expect(find.text('Försök igen'), findsOneWidget);
  });

  testWidgets('unsupported device has no actions', (tester) async {
    await _openMer(tester, FakeModelInstaller(isSupportedHere: false));
    expect(find.text('Stöds inte på den här enheten'), findsWidgets);
    expect(find.textContaining('Ladda ner AI-modellen'), findsNothing);
    expect(find.text('Välj modellfil på telefonen'), findsNothing);
  });

  testWidgets('tappable rows have a chevron', (tester) async {
    await _openMer(tester, FakeModelInstaller());
    expect(find.byIcon(Icons.chevron_right), findsWidgets);
  });
}
