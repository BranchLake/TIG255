import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/camera/camera_check_page.dart';
import 'package:shelter/ui/camera/camera_scope.dart';
import 'package:shelter/vision/figure_index.dart';

import '../../vision/vision_fakes.dart';
import 'camera_check_test.dart' show FakePickers;

class InstallableFake extends FakeEmbedder implements InstallableEmbedder {
  InstallableFake({super.available = false, this.supported = true});
  bool supported;
  final done = Completer<void>();
  void Function(int)? progress;

  @override
  int get downloadBytes => 387710976;
  @override
  Future<bool> isSupported() async => supported;
  @override
  Future<void> install(void Function(int percent) onProgress) async {
    progress = onProgress;
    await done.future;
    available = true;
  }
}

Widget app(FakeEmbedder e) => MaterialApp(
      home: CameraScope(
        index: FigureIndex(
          source: FakeSource(),
          embedder: e,
          cacheFile: File('${Directory.systemTemp.path}/install_prompt.json'),
        ),
        pickers: FakePickers(null),
        child: const CameraCheckPage(),
      ),
    );

void main() {
  test('formatDownloadSize', () {
    expect(formatDownloadSize(387710976), '388 MB');
    expect(formatDownloadSize(5500000), '5,5 MB');
  });

  testWidgets('offers the download with the size, shows progress, continues',
      (tester) async {
    final e = InstallableFake();
    await tester.pumpWidget(app(e));
    await tester.pumpAndSettle();
    expect(find.textContaining('388 MB'), findsOneWidget);
    expect(find.text('Ladda ner'), findsOneWidget);
    expect(find.byKey(const ValueKey('camera-take')), findsNothing);

    await tester.tap(find.text('Ladda ner'));
    await tester.pump();
    e.progress!(40);
    await tester.pump();
    expect(find.textContaining('40 %'), findsOneWidget);

    e.done.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('camera-take')), findsOneWidget);
    expect(find.text('Ladda ner'), findsNothing);
  });

  testWidgets('unsupported device: no download', (tester) async {
    await tester.pumpWidget(app(InstallableFake(supported: false)));
    await tester.pumpAndSettle();
    expect(find.text(CameraCheckPage.unsupportedText), findsOneWidget);
    expect(find.text('Ladda ner'), findsNothing);
  });

  testWidgets('a failed download says so and allows a retry', (tester) async {
    final e = InstallableFake();
    await tester.pumpWidget(app(e));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ladda ner'));
    await tester.pump();
    e.done.completeError('nej');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('camera-install-failed')), findsOneWidget);
    expect(find.text('Försök igen'), findsOneWidget);
    expect(find.text('Ladda ner'), findsNothing);
  });
}
