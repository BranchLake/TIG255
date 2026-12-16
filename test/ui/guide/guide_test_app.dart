import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/guide/step_list.dart';
import 'package:shelter/library/library.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/state/guide_controller.dart';

import '../fake_model_installer.dart';

/// The real step list and the real bundled library, closed on tear-down.
GuideContent loadRealGuide() {
  final steps = StepList.fromJsonString(
      File(StepList.sr15AssetPath).readAsStringSync());
  final library = LibraryRepository.openFile(LibraryInstaller.databaseAsset);
  addTearDown(library.close);
  return GuideContent(steps: steps, library: library);
}

const guideProfile = ShelterProfile(
  name: 'Källaren, Storgatan 4',
  places: 60,
  constructionYear: 1972,
  setupCompleted: true,
);

/// An in-memory database with a finished profile, closed on tear-down.
ShelterDatabase openGuideDatabase() {
  final db = ShelterDatabase.openInMemory();
  addTearDown(db.close);
  db.profile.save(guideProfile);
  return db;
}

/// Goes back one screen. `tester.pageBack()` looks for the English
/// "Back" tooltip; the app is Swedish.
Future<void> goBack(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Tillbaka').last);
  await tester.pumpAndSettle();
}

/// Switches to the Guide tab; the app opens on Hem.
Future<void> openGuideTab(WidgetTester tester) async {
  await tester.tap(find.descendant(
      of: find.byType(NavigationBar), matching: find.text('Guide')));
  await tester.pumpAndSettle();
}

/// The app on the Guide tab, on a phone-wide but tall screen so whole
/// lists are built.
Future<void> pumpGuideApp(
  WidgetTester tester, {
  required ShelterDatabase database,
  GuideContent? guide,
  FakeModelInstaller? installer,
}) async {
  tester.view.physicalSize = const Size(1080, 6000);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ShelterApp(
    database: database,
    installer: installer ?? FakeModelInstaller(),
    guide: guide,
    libraryVersion: guide?.library.libraryVersion,
  ));
  await tester.pumpAndSettle();
  await openGuideTab(tester);
}
