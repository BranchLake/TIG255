import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';

import 'fake_model_installer.dart';

/// An in-memory database that closes on tear-down.
ShelterDatabase openTestDatabase({ShelterProfile? profile}) {
  final db = ShelterDatabase.openInMemory();
  addTearDown(db.close);
  if (profile != null) db.profile.save(profile);
  return db;
}

/// A profile that has finished "Gör appen redo".
const completedProfile = ShelterProfile(
  name: 'Källaren, Storgatan 4',
  places: 60,
  constructionYear: 1972,
  setupCompleted: true,
);

/// Pumps the whole app with a fake installer and settles.
Future<void> pumpShelterApp(
  WidgetTester tester, {
  required ShelterDatabase database,
  FakeModelInstaller? installer,
  String? libraryVersion,
  Widget? home,
}) async {
  await tester.pumpWidget(ShelterApp(
    database: database,
    installer: installer ?? FakeModelInstaller(),
    libraryVersion: libraryVersion,
    home: home,
  ));
  await tester.pumpAndSettle();
}
