import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/ask/ask_page.dart';

import '../fake_model_installer.dart';
import '../guide/guide_test_app.dart';

/// An [Analyzer] that returns what the test gives it.
class FakeAnalyzer implements Analyzer {
  FakeAnalyzer(this.onAsk, {this.available = const EngineAvailability.available()});

  Future<AgentAnswer> Function(AskRequest request) onAsk;
  EngineAvailability available;
  final requests = <AskRequest>[];

  @override
  Future<EngineAvailability> availability() async => available;

  @override
  Future<AgentAnswer> ask(AskRequest request) {
    requests.add(request);
    return onAsk(request);
  }
}

const version = '2026.1';

Passage passage({
  String id = 'SR15:7:41',
  String number = '7:41',
  String text = 'Grundutrustningen ska finnas på plats.',
}) => Passage(
  chunkId: '$id#1',
  sectionId: id,
  sectionTitle: 'Grundutrustning',
  sectionNumber: number,
  sourceId: 'SR15',
  sourceTitle: 'Skyddsrum SR 15 – Handbok',
  page: '105',
  pageIndex: 110,
  text: text,
  libraryVersion: version,
);

AgentAnswer answered({SourceConflict? conflict}) => AgentAnswer(
  status: AnswerStatus.answered,
  quotes: [AnswerQuote('Grundutrustningen ska finnas på plats.', passage())],
  explanationLabel: AnswerTexts.plainLanguageLabel,
  paragraphs: [
    AnswerParagraph('Ni behöver grundutrustning.', [passage()]),
  ],
  conflict: conflict,
  libraryVersion: version,
);

/// A Kamerakoll answer with one "Vad fotot visar" row per status.
AgentAnswer photoCheckAnswer() => AgentAnswer(
  status: AnswerStatus.answered,
  photoChecks: [
    PhotoCheck(
      point: 'Dörröppningarna ska vara fria',
      observation: 'Dörröppningen är tom, inga föremål står i vägen.',
      status: PhotoCheckStatus.looksSo,
      citations: [passage()],
    ),
    PhotoCheck(
      point: 'Nödutgången ska gå att öppna',
      observation: 'En hylla står framför luckan.',
      status: PhotoCheckStatus.looksNot,
      citations: [passage()],
    ),
    PhotoCheck(
      point: 'Ventilerna ska vara rena',
      observation: 'Ventilerna syns inte på fotot.',
      status: PhotoCheckStatus.notVisible,
      citations: [passage()],
    ),
  ],
  quotes: [AnswerQuote('Grundutrustningen ska finnas på plats.', passage())],
  libraryVersion: version,
);

AgentAnswer plain(AnswerStatus s, {List<String> notices = const []}) =>
    AgentAnswer(status: s, notices: notices, libraryVersion: version);

/// The Fråga tab with [analyzer] and the real library.
Future<void> pumpAsk(
  WidgetTester tester,
  Analyzer? analyzer, {
  double textScale = 1.0,
  Size size = const Size(1080, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ShelterApp(
      database: openGuideDatabase(),
      installer: FakeModelInstaller(),
      guide: loadRealGuide(),
      analyzer: analyzer,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: const Scaffold(body: AskPage()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> ask(WidgetTester tester, [String q = 'Vad ska finnas?']) async {
  await tester.enterText(find.byType(TextField), q);
  await tester.tap(find.byTooltip('Skicka'));
  await tester.pumpAndSettle();
}
