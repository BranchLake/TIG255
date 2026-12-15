import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/more/more_page.dart';
import 'package:shelter/ui/state/theme_settings.dart';

import '../test_app.dart';

class _MemStore implements ThemeModeStore {
  _MemStore([this.saved]);
  String? saved;
  @override
  Future<String?> read() async => saved;
  @override
  Future<void> write(String mode) async => saved = mode;
}

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(MorePage))).brightness;

Future<void> _openMer(WidgetTester tester, _MemStore store) async {
  ThemeSettings.instance = ThemeSettings(store: store);
  addTearDown(() => ThemeSettings.instance = ThemeSettings());
  await ThemeSettings.instance.load();
  await pumpShelterApp(
    tester,
    database: openTestDatabase(profile: completedProfile),
  );
  await tester.tap(find.text('Mer'));
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String option) async {
  await tester.ensureVisible(find.text('Utseende'));
  await tester.tap(find.text('Utseende'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('follows the phone by default', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await _openMer(tester, _MemStore());
    expect(find.text('Följ telefonen'), findsOneWidget);
    expect(_brightness(tester), Brightness.dark);
  });

  testWidgets('Mörkt switches the app to dark and is saved', (tester) async {
    final store = _MemStore();
    await _openMer(tester, store);
    expect(_brightness(tester), Brightness.light);

    await _choose(tester, 'Mörkt');
    expect(store.saved, 'dark');
    expect(_brightness(tester), Brightness.dark);
    expect(find.text('Mörkt'), findsOneWidget);

    await _choose(tester, 'Ljust');
    expect(store.saved, 'light');
    expect(_brightness(tester), Brightness.light);
  });

  testWidgets('Ljust stays light on a dark phone', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await _openMer(tester, _MemStore('light'));
    expect(find.text('Ljust'), findsOneWidget);
    expect(_brightness(tester), Brightness.light);
  });

  test('the saved choice is restored; junk follows the phone', () async {
    final dark = ThemeSettings(store: _MemStore('dark'));
    await dark.load();
    expect(dark.mode.value, ThemeMode.dark);
    final junk = ThemeSettings(store: _MemStore('lila'));
    await junk.load();
    expect(junk.mode.value, ThemeMode.system);
  });
}
