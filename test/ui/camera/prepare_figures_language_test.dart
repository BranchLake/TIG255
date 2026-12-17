import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/language.dart';
import 'package:shelter/ui/camera/camera_check_page.dart';
import 'package:shelter/ui/camera/camera_scope.dart';
import 'package:shelter/vision/figure_index.dart';

import '../../vision/vision_fakes.dart';
import 'camera_check_test.dart' show FakePickers;
import 'prepare_figures_test.dart' show GatedEmbedder;

final _swedishLetters = RegExp('[åäöÅÄÖ]');

List<String> _shown(WidgetTester tester) => [
      for (final w in tester.widgetList<Text>(find.byType(Text)))
        w.data ?? w.textSpan?.toPlainText() ?? '',
    ];

void main() {
  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('prepare_lang');
    LanguageSettings.instance = LanguageSettings();
    LanguageSettings.instance.language.value = AppLanguage.en;
  });
  tearDown(() {
    LanguageSettings.instance = LanguageSettings();
    dir.deleteSync(recursive: true);
  });

  Widget app(FakeEmbedder e) => MaterialApp(
        home: CameraScope(
          index: FigureIndex(
            source: FakeSource(),
            embedder: e,
            cacheFile: File('${dir.path}/v.json'),
          ),
          pickers: FakePickers(null),
          child: const CameraCheckPage(),
        ),
      );

  testWidgets('English: preparing the library pictures', (tester) async {
    final e = GatedEmbedder();
    await tester.runAsync(() async {
      await tester.pumpWidget(app(e));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(find.text('Preparing the library pictures … 0 %'), findsOneWidget);
    expect(
        find.text('The app goes through the library pictures once. After '
            'that, the comparison is fast and works without a network.'),
        findsOneWidget);
    expect(_shown(tester).where(_swedishLetters.hasMatch), isEmpty);
    e.gate.complete();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  });

  testWidgets('English: a failed preparation', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(app(FailingEmbedder(failAt: 1)));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(
        find.text('The library pictures could not be prepared. Try again.'),
        findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(_shown(tester).where(_swedishLetters.hasMatch), isEmpty);
  });
}
