import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/language.dart';
import 'package:shelter/ui/motion/haptics.dart';

import 'guide_screens_test.dart' show checkbox, openPhase;
import 'guide_test_app.dart';

class _Mem implements LanguageStore {
  String? saved;
  @override
  Future<String?> read() async => saved;
  @override
  Future<void> write(String language) async => saved = language;
}

void main() {
  setUp(() => Haptics.debugOnHaptic = (_) {});
  tearDown(() => Haptics.debugOnHaptic = null);

  testWidgets('phase-complete SnackBar is English in English', (tester) async {
    LanguageSettings.instance = LanguageSettings(store: _Mem());
    addTearDown(() => LanguageSettings.instance = LanguageSettings());
    await LanguageSettings.instance.select(AppLanguage.en);
    final db = openGuideDatabase();
    db.progress.markDone('sr15.tomning');
    db.progress.markDone('sr15.fredsinredning');
    await pumpGuideApp(tester, database: db, guide: loadRealGuide());
    await openPhase(tester, 'sr15.fas.rensa');
    await tester.ensureVisible(checkbox('sr15.in-och-utrymningsvagar'));
    await tester.pumpAndSettle();
    await tester.tap(checkbox('sr15.in-och-utrymningsvagar'));
    await tester.pumpAndSettle();
    expect(find.text('Phase complete. All steps are ticked.'), findsOneWidget);
    expect(find.text('Fasen är klar. Alla steg är bockade.'), findsNothing);
  });
}
