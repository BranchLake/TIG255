import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/camera/camera_check_page.dart';
import 'package:shelter/ui/camera/camera_scope.dart';
import 'package:shelter/vision/figure_index.dart';

import '../../vision/vision_fakes.dart';
import 'camera_check_test.dart' show FakePickers;
import 'install_prompt_test.dart' show InstallableFake;

/// Waits for [gate] before every image.
class GatedEmbedder extends FakeEmbedder {
  final gate = Completer<void>();

  @override
  Future<List<double>> embedImage(Uint8List b) async {
    await gate.future;
    return super.embedImage(b);
  }
}

/// Lets real file I/O and the fake build run to the end.
Future<void> settle(WidgetTester tester) async {
  for (var k = 0; k < 10; k++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
  }
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('prepare'));
  tearDown(() => dir.deleteSync(recursive: true));

  FigureIndex index(FakeEmbedder e) => FigureIndex(
        source: FakeSource(),
        embedder: e,
        cacheFile: File('${dir.path}/v.json'),
      );

  Widget app(FigureIndex i) => MaterialApp(
        home: CameraScope(
          index: i,
          pickers: FakePickers(null),
          child: const CameraCheckPage(),
        ),
      );

  testWidgets('installed model: the figures are prepared before the buttons',
      (tester) async {
    final e = GatedEmbedder();
    await tester.runAsync(() async {
      await tester.pumpWidget(app(index(e)));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(find.text('Förbereder bibliotekets bilder … 0 %'), findsOneWidget);
    expect(find.byKey(const ValueKey('camera-take')), findsNothing);

    e.gate.complete();
    await settle(tester);
    expect(find.byKey(const ValueKey('camera-prepare-progress')), findsNothing);
    expect(find.byKey(const ValueKey('camera-take')), findsOneWidget);
    expect(e.imageCalls, 3);
  });

  testWidgets('already prepared: the buttons at once', (tester) async {
    final i = index(FakeEmbedder());
    await tester.runAsync(i.prepare);
    final e = FakeEmbedder();
    await tester.runAsync(() async {
      await tester.pumpWidget(app(index(e)));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('camera-take')), findsOneWidget);
    expect(e.imageCalls, 0);
  });

  testWidgets('after the download the figures are prepared', (tester) async {
    final e = InstallableFake();
    await tester.runAsync(() async {
      await tester.pumpWidget(app(index(e)));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    await tester.tap(find.text('Ladda ner'));
    e.done.complete();
    await settle(tester);
    expect(e.imageCalls, 3);
    expect(find.byKey(const ValueKey('camera-take')), findsOneWidget);
  });

  testWidgets('a failed preparation says so and can be retried',
      (tester) async {
    final e = FailingEmbedder(failAt: 1);
    await tester.runAsync(() async {
      await tester.pumpWidget(app(index(e)));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(find.byKey(const ValueKey('camera-prepare-failed')), findsOneWidget);
    expect(find.byKey(const ValueKey('camera-take')), findsNothing);

    e.failAt = null;
    await tester.tap(find.byKey(const ValueKey('camera-prepare-retry')));
    await settle(tester);
    expect(find.byKey(const ValueKey('camera-take')), findsOneWidget);
  });
}
