import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/citation_verifier.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

/// The citation rule (README §3, Issue #6).
void main() {
  Future<AgentAnswer> ask(String json, {String question = 'Fråga'}) =>
      analyzerWith(
        ScriptedEngine(
          toolReplies: [
            searches(['x']),
          ],
          jsonReplies: [json],
        ),
      ).ask(AskRequest(question: question));

  group('claims', () {
    test('a claim citing an unretrieved passage loses the citation and '
        'becomes an own thought', () async {
      final answer = await ask(
        answerJson(
          paragraphs: [
            (
              'Vattenkärlen ska fyllas.',
              ['MCF0197:iordningstallande:vattenkarl#1'],
            ),
            ('Påhittat krav om sand.', ['SR15:6:15#1']),
          ],
        ),
      );
      expect(answer.paragraphs.map((p) => p.text), [
        'Vattenkärlen ska fyllas.',
      ]);
      expect(answer.ownThoughts, ['Påhittat krav om sand.']);
      expect(answer.droppedClaims, 1);
      expect(answer.sources.map((p) => p.chunkId), [
        'MCF0197:iordningstallande:vattenkarl#1',
      ]);
    });

    test('a claim citing an id that does not exist is not cited', () async {
      final answer = await ask(
        answerJson(
          paragraphs: [
            ('Påhittat.', ['SR99:1:1#1']),
            ('Bra.', ['SR15:7:41#1']),
          ],
        ),
      );
      expect(answer.paragraphs.single.text, 'Bra.');
      expect(answer.paragraphs.single.citations.single.chunkId, 'SR15:7:41#1');
      expect(answer.ownThoughts, ['Påhittat.']);
    });

    test('a claim without citations becomes an own thought, after '
        '"Hittade inget i källorna"', () async {
      final answer = await ask(answerJson(paragraphs: [('Utan källa.', [])]));
      expect(answer.status, AnswerStatus.nothingFound);
      expect(answer.paragraphs, isEmpty);
      expect(answer.ownThoughts, ['Utan källa.']);
      expect(answer.droppedClaims, 0);
      expect(
        answer.text,
        'Hittade inget i källorna\n\n${AnswerTexts.ownThoughtsLabel}'
        '\n\nUtan källa.',
      );
    });

    test('citations written with brackets or the title still resolve', () async {
      final answer = await ask(
        answerJson(
          paragraphs: [
            ('Ett.', ['[SR15:7:41#1]']),
            ('Två.', ['MCF0197:iordningstallande:vattenkarl#1 Avsnitt x, s. 10']),
            ('Tre.', ['"SR15:7:41"']),
          ],
        ),
      );
      expect(answer.paragraphs.map((p) => p.text), ['Ett.', 'Två.', 'Tre.']);
      expect(answer.ownThoughts, isEmpty);
    });

    test('a nothing_found label does not hide verified paragraphs '
        '(regression: every answer said "Hittade inget i källorna")',
        () async {
      final answer = await ask(
        answerJson(
          status: 'nothing_found',
          paragraphs: [
            ('Grundutrustning ska finnas.', ['SR15:7:41#1']),
          ],
        ),
      );
      expect(answer.status, AnswerStatus.answered);
      expect(answer.paragraphs.single.text, 'Grundutrustning ska finnas.');
    });

    test(
      'invented citations are removed: "Hittade inget i källorna", then '
      'the claims as own thoughts',
      () async {
        final answer = await ask(
          answerJson(
            paragraphs: [
              ('Påhittat ett.', ['SR15:1:1#1']),
              ('Påhittat två.', ['SK16:2:2']),
            ],
            quotes: [('SR15:1:1#1', 'Text som aldrig hämtades alls.')],
          ),
        );
        expect(answer.status, AnswerStatus.nothingFound);
        expect(answer.text, startsWith('Hittade inget i källorna\n\n'));
        expect(answer.ownThoughts, ['Påhittat ett.', 'Påhittat två.']);
        expect(answer.sources, isEmpty);
        expect(answer.droppedClaims, 3);
      },
    );

    test('a section id citation resolves to its retrieved chunks', () async {
      final answer = await ask(
        answerJson(
          paragraphs: [
            ('Grundutrustning.', ['SR15:7:41']),
          ],
        ),
      );
      expect(answer.paragraphs.single.citations.single.chunkId, 'SR15:7:41#1');
    });

    test('nothing_found from the model gives the fixed text', () async {
      final answer = await ask(answerJson(status: 'nothing_found'));
      expect(answer.status, AnswerStatus.nothingFound);
      expect(answer.text, 'Hittade inget i källorna');
    });
  });

  group('quotes', () {
    late CitationVerifier verifier;
    setUp(() {
      final ledger = RetrievalLedger();
      for (final h in defaultHits) {
        ledger.add(
          Passage(
            chunkId: h.chunkId,
            sectionId: h.sectionId,
            sectionTitle: h.sectionTitle,
            sourceId: h.sourceId,
            sourceTitle: 'Källa',
            page: '10',
            pageIndex: 10,
            text: h.text,
            libraryVersion: testVersion,
          ),
        );
      }
      verifier = CitationVerifier(ledger);
    });

    test('a verbatim substring is kept, across line breaks', () {
      final q = verifier.verifyQuote(
        const DraftQuote(
          'MCF0197:iordningstallande:tathet#1',
          '”viktigt att skyddsrummet blir tätt. Kontrollera att alla”',
        ),
      );
      expect(q, isNotNull);
      expect(
        q!.text,
        'viktigt att skyddsrummet blir tätt. Kontrollera att alla',
      );
      expect(q.passage.chunkId, 'MCF0197:iordningstallande:tathet#1');
    });

    test('a quote that is not a substring is dropped', () {
      expect(
        verifier.verifyQuote(
          const DraftQuote(
            'MCF0197:iordningstallande:tathet#1',
            'viktigt att skyddsrummet alltid är tätt',
          ),
        ),
        isNull,
      );
    });

    test('a quote with the wrong chunk id is matched to the right passage', () {
      final q = verifier.verifyQuote(
        const DraftQuote('SR15:7:41#1', 'Fyll upp vattenkärlen.'),
      );
      expect(q!.passage.chunkId, 'MCF0197:iordningstallande:vattenkarl#1');
    });

    test('a quote from an unretrieved text is dropped', () {
      expect(
        verifier.verifyQuote(
          const DraftQuote('SR15:6:15#1', 'Raslasten ska beräknas enligt'),
        ),
        isNull,
      );
    });

    test('too short quotes are dropped', () {
      expect(verifier.verifyQuote(const DraftQuote('', 'Fyll')), isNull);
    });

    test('in an answer, a bad quote is dropped and a good one kept', () async {
      final answer = await ask(
        answerJson(
          paragraphs: [
            ('Kärlen fylls.', ['MCF0197:iordningstallande:vattenkarl#1']),
          ],
          quotes: [
            (
              'MCF0197:iordningstallande:vattenkarl#1',
              'Fyll upp vattenkärlen.',
            ),
            (
              'MCF0197:iordningstallande:vattenkarl#1',
              'Fyll alltid vattenkärlen.',
            ),
          ],
        ),
      );
      expect(answer.quotes.map((q) => q.text), ['Fyll upp vattenkärlen.']);
      expect(answer.droppedClaims, 1);
    });
  });
}
