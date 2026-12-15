import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/equipment/equipment_pickers.dart';
import 'package:shelter/library/library.dart';
import 'package:shelter/ui/camera/camera_check_page.dart';
import 'package:shelter/ui/camera/camera_scope.dart';
import 'package:shelter/ui/theme/shelter_theme.dart';
import 'package:shelter/vision/figure_index.dart';

import '../../vision/vision_fakes.dart';
import '../guide/detail_steps_test.dart' show detailPhaseId, detailStepId;
import '../guide/guide_test_app.dart';

class FakePickers implements EquipmentPickers {
  FakePickers(this.photo);
  final Uint8List? photo;
  @override
  Future<Uint8List?> pickPhoto(PhotoSource source) async => photo;
  @override
  Future<PickedFile?> pickDocument() async => null;
}

/// A 1x1 PNG.
final onePixelPng = Uint8List.fromList(const [
  137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73, 68, 65, 84, 120, 156, 99, 104, 104, 104, 248, 15, 0, 5, 132, 2, 128, 140, 205, 102, 38, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130,
]);

/// The camera page over the real library with a stand-in embedder.
Widget cameraApp({
  required LibraryRepository? library,
  required FigureIndex? index,
  Uint8List? photo,
}) =>
    MaterialApp(
      theme: ShelterTheme.light,
      darkTheme: ShelterTheme.dark,
      home: CameraScope(
        index: index,
        pickers: FakePickers(photo),
        library: library,
        child: const CameraCheckPage(stepId: 's'),
      ),
    );

/// The real library, but only its first few figures, to keep tests fast.
class _FewFigures extends LibraryFigureSource {
  _FewFigures(super.repository);
  @override
  Future<List<FigureRecord>> figures() async => (await super.figures()).take(6).toList();
}

FigureIndex realIndex(LibraryRepository lib, Directory dir, {bool available = true}) =>
    FigureIndex(
      source: _FewFigures(lib),
      embedder: HashEmbedder(available: available),
      cacheFile: File('${dir.path}/v.json'),
    );

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('cam'));
  tearDown(() => dir.deleteSync(recursive: true));

  testWidgets('shows the top 3 with Liknar, level words, chips; never ticks',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final guide = loadRealGuide();
    await tester.pumpWidget(cameraApp(
        library: guide.library,
        index: realIndex(guide.library, dir),
        photo: onePixelPng));
    await tester.pumpAndSettle();
    expect(find.text(CameraCheckPage.disclaimer), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('camera-gallery')));
      for (var i = 0; i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
        if (find.textContaining('Liknar').evaluate().isNotEmpty ||
            find.byKey(const ValueKey('camera-failed')).evaluate().isNotEmpty) {
          break;
        }
      }
    });
    await tester.pump();
    expect(find.byKey(const ValueKey('camera-failed')), findsNothing);
    expect(find.textContaining('Liknar'), findsWidgets);
    expect(find.byWidgetPredicate((w) => w is Card && (w.key as ValueKey?)?.value.toString().startsWith('match-') == true),
        findsNWidgets(3));
    expect(find.textContaining(RegExp('(Stark|Viss|Svag) likhet')), findsNWidgets(3));
    expect(find.textContaining('Källa:'), findsNWidgets(3));
    expect(find.byType(Checkbox), findsNothing);
  });

  testWidgets('without an embedder: Stöds inte på den här enheten',
      (tester) async {
    await tester.pumpWidget(cameraApp(library: null, index: null));
    await tester.pumpAndSettle();
    expect(find.text('Stöds inte på den här enheten'), findsOneWidget);
    expect(find.byKey(const ValueKey('camera-take')), findsNothing);
  });

  testWidgets('embedder not installed: unsupported', (tester) async {
    final guide = loadRealGuide();
    await tester.pumpWidget(cameraApp(
        library: guide.library, index: realIndex(guide.library, dir, available: false)));
    await tester.pumpAndSettle();
    expect(find.text('Stöds inte på den här enheten'), findsOneWidget);
  });

  testWidgets('the step page opens Kamerakoll and nothing gets ticked',
      (tester) async {
    final guide = loadRealGuide();
    final db = openGuideDatabase();
    await pumpGuideApp(tester, database: db, guide: guide);
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.byKey(const ValueKey('phase-$detailPhaseId')));
    await tap(find
        .descendant(
            of: find.byKey(const ValueKey('step-$detailStepId')),
            matching: find.byType(Text))
        .first);
    await tap(find.byKey(const ValueKey('open-camera-check')));
    expect(find.text('Kamerakoll'), findsWidgets);
    expect(find.text('Stöds inte på den här enheten'), findsOneWidget);
    await goBack(tester);
    expect(tester.widget<CheckboxListTile>(find.byKey(const ValueKey('mark-done'))).value,
        isFalse);
  });
}
