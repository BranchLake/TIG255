import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/guide/step_list.dart';
import 'package:shelter/handover/handover.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/handover/qr_scanner.dart';

import '../../handover/handover_fixtures.dart';

final fixedNow = DateTime.utc(2026, 12, 14, 12);
final t0 = DateTime.utc(2026, 12, 13, 9);

StepList get steps => loadSr15();

HandoverService serviceFor(ShelterDatabase db, {String? library}) =>
    HandoverService(
      database: db,
      stepList: steps,
      libraryVersion: library ?? bundledLibraryVersion(),
      clock: () => fixedNow,
    );

ShelterDatabase memoryDb() {
  final db = ShelterDatabase.openInMemory(clock: () => fixedNow);
  addTearDown(db.close);
  return db;
}

/// Phone A with [n] steps done.
ShelterDatabase phoneA({int n = 3}) {
  final db = memoryDb();
  db.profile.save(const ShelterProfile(constructionYear: 1995, editionId: 'SR15'));
  for (var i = 0; i < n; i++) {
    db.progress.markDone(steps.steps[i].id, at: t0.add(Duration(hours: i)));
  }
  return db;
}

/// A fake camera: tests call [scan] or [fail] as if the camera did.
class FakeScanner {
  ValueChanged<String>? _onCode;
  ValueChanged<QrScanProblem>? _onProblem;

  Widget build(
    BuildContext context,
    ValueChanged<String> onCode,
    ValueChanged<QrScanProblem> onProblem,
  ) {
    _onCode = onCode;
    _onProblem = onProblem;
    return const ColoredBox(color: Colors.black, child: SizedBox.expand());
  }

  void scan(String text) => _onCode!(text);
  void fail(QrScanProblem p) => _onProblem!(p);
}
