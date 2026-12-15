import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/setup/profile_form.dart';

import 'ui/fake_model_installer.dart';
import 'ui/test_app.dart';

void main() {
  testWidgets('first launch: Gör appen redo, then the Guide tab',
      (tester) async {
    final db = openTestDatabase();
    await pumpShelterApp(tester, database: db);

    // Step 1.
    expect(find.text('Gör appen redo'), findsOneWidget);
    expect(find.text('Steg 1 av 3'), findsOneWidget);
    expect(find.text('Ingen AI'), findsOneWidget);
    await tester.tap(find.text('Hoppa över'));
    await tester.pumpAndSettle();

    // Step 2.
    expect(find.text('Steg 2 av 3'), findsOneWidget);
    await tester.enterText(
        find.byKey(ProfileForm.nameFieldKey), 'Källaren, Storgatan 4');
    await tester.enterText(find.byKey(ProfileForm.placesFieldKey), '60');
    await tester.enterText(find.byKey(ProfileForm.yearFieldKey), '1972');
    await tester.tap(find.text('Fortsätt'));
    await tester.pumpAndSettle();

    // Main shell on the Guide tab.
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Källaren, Storgatan 4 · Byggår 1972'), findsOneWidget);

    final saved = db.profile.read();
    expect(saved.name, 'Källaren, Storgatan 4');
    expect(saved.places, 60);
    expect(saved.constructionYear, 1972);
    expect(saved.setupCompleted, isTrue);
    expect(saved.editionId, isNull);
  });

  testWidgets('relaunch after setup goes straight to the main shell',
      (tester) async {
    final db = openTestDatabase(profile: completedProfile);
    await pumpShelterApp(tester, database: db);

    expect(find.text('Gör appen redo'), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Källaren, Storgatan 4 · Byggår 1972'), findsOneWidget);
  });

  testWidgets('the app opens on an unsupported device without crashing',
      (tester) async {
    final db = openTestDatabase();
    await pumpShelterApp(tester,
        database: db, installer: FakeModelInstaller(isSupportedHere: false));

    expect(find.text('Stöds inte på den här enheten'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
