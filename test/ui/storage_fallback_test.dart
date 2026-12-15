import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/storage_error_app.dart';
import 'package:shelter/ui/widgets/storage_warning_banner.dart';

import 'fake_model_installer.dart';
import 'test_app.dart';

void main() {
  testWidgets('the database file opens: no warning', (tester) async {
    final app = await createApp(
      openDefault: () async => openTestDatabase(),
      installer: FakeModelInstaller(),
    );
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(find.text('Gör appen redo'), findsOneWidget);
    expect(find.text(StorageWarningBanner.text), findsNothing);
  });

  testWidgets(
      'the database file fails: runs in memory and warns on the setup '
      'steps and under Mer', (tester) async {
    late ShelterDatabase memory;
    final app = await createApp(
      openDefault: () async => throw Exception('disk'),
      openInMemory: () => memory = openTestDatabase(),
      installer: FakeModelInstaller(),
    );
    expect((app as ShelterApp).storageAvailable, isFalse);
    expect(app.database, same(memory));

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    // Step 1 and step 2.
    expect(find.text(StorageWarningBanner.text), findsOneWidget);
    await tester.tap(find.text('Hoppa över'));
    await tester.pumpAndSettle();
    expect(find.text('Steg 2 av 3'), findsOneWidget);
    expect(find.text(StorageWarningBanner.text), findsOneWidget);

    // Setup still finishes, and Mer warns too.
    await tester.tap(find.text('Fortsätt'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Mer')));
    await tester.pumpAndSettle();
    expect(find.text('Skyddsrumsprofil'), findsOneWidget);
    expect(find.text(StorageWarningBanner.text), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no database at all: a Swedish error screen, no crash',
      (tester) async {
    final app = await createApp(
      openDefault: () async => throw Exception('disk'),
      openInMemory: () => throw Exception('sqlite'),
      installer: FakeModelInstaller(),
    );
    expect(app, isA<StorageErrorApp>());

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(find.text('Appen kunde inte starta'), findsOneWidget);
    expect(find.textContaining('kan inte spara eller läsa data'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
