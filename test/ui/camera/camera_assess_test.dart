import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ui/camera/camera_check_page.dart';
import 'package:shelter/ui/camera/camera_scope.dart';
import 'package:shelter/ui/state/app_scope.dart';
import 'package:shelter/ui/state/guide_controller.dart';
import 'package:shelter/ui/state/model_status.dart';
import 'package:shelter/ui/state/profile_controller.dart';
import 'package:shelter/vision/figure_index.dart';
import 'package:shelter/vision/own_photo_index.dart';

import '../../vision/own_photo_index_test.dart' show FakeOwnSource;
import '../ask/ask_test_support.dart' show photoCheckAnswer;
import '../../vision/vision_fakes.dart';
import '../fake_model_installer.dart';
import '../guide/guide_test_app.dart';
import 'camera_check_test.dart' show FakePickers, onePixelPng;

class RecordingAnalyzer implements Analyzer {
  RecordingAnalyzer({this.answer});

  /// What [ask] returns; a plain paragraph when null.
  final AgentAnswer? answer;
  final requests = <AskRequest>[];
  @override
  Future<EngineAvailability> availability() async =>
      const EngineAvailability.available();
  @override
  Future<AgentAnswer> ask(AskRequest r) async {
    requests.add(r);
    return answer ??
        AgentAnswer(
          status: AnswerStatus.answered,
          paragraphs: const [AnswerParagraph('Ventilen liknar bilden.', [])],
          libraryVersion: '1',
        );
  }
}

/// A real photo (PNG) is like axis 1; the other images are single bytes.
class PngEmbedder extends FakeEmbedder {
  @override
  Future<List<double>> embedImage(Uint8List b) =>
      b.length > 8 ? Future.value([0, 1, 0, 0]) : super.embedImage(b);
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('assesswd'));
  tearDown(() => dir.deleteSync(recursive: true));

  testWidgets('two groups, assess sends photo + figures, nothing is ticked',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final db = openGuideDatabase();
    final guide = GuideController(db.progress, content: loadRealGuide());
    final analyzer = RecordingAnalyzer(answer: photoCheckAnswer());
    final embedder = PngEmbedder();
    final own = OwnPhotoIndex(
        source: FakeOwnSource(),
        embedder: embedder,
        cacheFile: File('${dir.path}/own.json'));
    final index = FigureIndex(
        source: FakeSource(),
        embedder: embedder,
        cacheFile: File('${dir.path}/f.json'));
    final stepId = guide.content!.steps.steps.first.id;
    final step = guide.content!.steps.steps.first;
    await tester.pumpWidget(AppScope(
      profile: ProfileController(db),
      model: ModelStatusController(FakeModelInstaller(installed: true))..refresh(),
      guide: guide,
      libraryVersion: '1',
      analyzer: analyzer,
      child: MaterialApp(
        home: CameraScope(
          index: index,
          ownPhotos: own,
          pickers: FakePickers(onePixelPng),
          child: CameraCheckPage(stepId: stepId),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('camera-gallery')));
      for (var i = 0; i < 50; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(find.text('Bibliotekets bilder'), findsOneWidget);
    expect(find.text('Dina bilder'), findsOneWidget);
    expect(find.byKey(const ValueKey('own-a')), findsOneWidget);
    expect(find.textContaining('Steg: Ventil'), findsOneWidget);
    expect(find.byKey(const ValueKey('match-F1')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('camera-assess')));
    await tester.tap(find.byKey(const ValueKey('camera-assess')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(analyzer.requests, hasLength(1));
    final r = analyzer.requests.single;
    expect(r.photos.single.bytes, isNotEmpty);
    expect(r.photos.single.extractedText, contains('Figur 2'));
    // The step's own sources are fetched, with its Swedish title.
    expect(r.question, contains(step.title));
    for (final id in step.sourceIds.take(3)) {
      expect(r.question, contains(id));
    }
    expect(find.text(aiLabel), findsWidgets);
    // "Vad fotot visar": one row per point, each with its status.
    expect(find.text('Vad fotot visar'), findsOneWidget);
    expect(find.byKey(const ValueKey('photo-check-0')), findsOneWidget);
    expect(find.text('Ser ut så'), findsOneWidget);
    expect(find.text('Ser inte ut så'), findsOneWidget);
    expect(find.text('Syns inte på fotot'), findsOneWidget);
    expect(find.text('En hylla står framför luckan.'), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);
    expect(guide.isDone(stepId), isFalse);
  });

  testWidgets('Bedöm med AI is disabled with a reason when no AI is available',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final db = openGuideDatabase();
    final guide = GuideController(db.progress, content: loadRealGuide());
    final analyzer = RecordingAnalyzer();
    final embedder = PngEmbedder();
    final own = OwnPhotoIndex(
        source: FakeOwnSource(),
        embedder: embedder,
        cacheFile: File('${dir.path}/own.json'));
    final index = FigureIndex(
        source: FakeSource(),
        embedder: embedder,
        cacheFile: File('${dir.path}/f.json'));
    final stepId = guide.content!.steps.steps.first.id;
    await tester.pumpWidget(AppScope(
      profile: ProfileController(db),
      model: ModelStatusController(FakeModelInstaller()),
      guide: guide,
      libraryVersion: '1',
      analyzer: analyzer,
      child: MaterialApp(
        home: CameraScope(
          index: index,
          ownPhotos: own,
          pickers: FakePickers(onePixelPng),
          child: CameraCheckPage(stepId: stepId),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('camera-gallery')));
      for (var i = 0; i < 50; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('camera-assess')));
    final button = tester.widget<FilledButton>(find.byKey(const ValueKey('camera-assess')));
    expect(button.onPressed, isNull);
    expect(find.text(CameraCheckPage.noAiReason), findsOneWidget);
    expect(analyzer.requests, isEmpty);
  });
}

const aiLabel = 'AI-genererat svar';
