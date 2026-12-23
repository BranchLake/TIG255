/// The Markdown report of an eval run.
library;

import 'package:shelter/ai/analyzer.dart';

import 'eval_case.dart';
import 'eval_run.dart';
import 'eval_score.dart';

typedef Scored = ({EvalCase c, EvalRecord r, EvalScore s});

String _pct(num part, num whole) =>
    whole == 0 ? '–' : '${(100 * part / whole).round()} %';

/// Real Gemma is no stand-in.
String _profile(EvalRecord r) => r.engine.startsWith('gemma')
    ? 'på telefonen, riktig Gemma'
    : r.profile.label;

/// A question that failed for technical reasons: never a wrong answer.
typedef NotMeasured = ({String caseId, String profile, String error});

String evalReport(
  List<Scored> all, {
  required int totalCases,
  List<NotMeasured> notMeasured = const [],
}) {
  final b = StringBuffer('# Svarskvalitet i Fråga\n\n');
  final groups = <String, List<Scored>>{};
  for (final x in all) {
    (groups['${x.r.engine}, ${x.r.level.name}, ${_profile(x.r)}'] ??= [])
        .add(x);
  }
  for (final e in groups.entries) {
    b.writeln('## ${e.key}\n');
    b.writeln('Mätta frågor: ${e.value.length} av $totalCases.\n');
    _summary(b, e.value);
  }
  _pairs(b, all);
  if (notMeasured.isNotEmpty) {
    b.writeln('## Inte mätta (tekniska fel, räknas inte som fel svar)\n');
    for (final n in notMeasured) {
      b.writeln('- ${n.caseId}, ${n.profile}: ${n.error}');
    }
    b.writeln();
  }
  b.writeln('## Frågor\n');
  for (final x in all) {
    _question(b, x);
  }
  return b.toString();
}

void _summary(StringBuffer b, List<Scored> xs) {
  b.writeln(
    '| Kategori | Frågor | Rätt status | Rätt källa | Nyckelfakta visade | '
    'I egna tankar |\n|---|---|---|---|---|---|',
  );
  void row(String name, List<Scored> g) {
    final facts = [for (final x in g) ...x.s.facts];
    final sourced = [for (final x in g) ?x.s.sourceCited];
    b.writeln(
      '| $name | ${g.length} '
      '| ${g.where((x) => x.s.statusOk && x.s.noticeOk && x.s.forbidden.isEmpty).length}'
      ' | ${sourced.isEmpty ? '–' : '${sourced.where((x) => x).length} av ${sourced.length}'}'
      ' | ${facts.isEmpty ? '–' : '${facts.where((f) => f.stage == FactStage.shown).length} av ${facts.length}'}'
      ' | ${facts.where((f) => f.inOwnThoughts).length} |',
    );
  }

  for (final cat in {for (final x in xs) x.c.category}) {
    row(cat, [
      for (final x in xs)
        if (x.c.category == cat) x,
    ]);
  }
  row('**Alla**', xs);
  final facts = [for (final x in xs) ...x.s.facts];
  b.writeln('\n| Var nyckelfakta tog vägen | Antal | Andel |\n|---|---|---|');
  for (final s in FactStage.values) {
    final n = facts.where((f) => f.stage == s).length;
    b.writeln('| ${s.label} | $n | ${_pct(n, facts.length)} |');
  }
  b.writeln(
    '\nSökningar per fråga: '
    '${(xs.fold(0, (n, x) => n + x.r.answer.searchesUsed) / xs.length).toStringAsFixed(1)}. '
    'Modelltid per fråga: '
    '${(xs.fold(0, (n, x) => n + x.r.milliseconds) / xs.length / 1000).toStringAsFixed(1)} s. '
    'Modellanrop: ${xs.fold(0, (n, x) => n + x.r.modelTurns)}. '
    'Utkast med stycken över schemats gräns: '
    '${xs.where((x) => x.s.overLimit > 0).length}. '
    'Svar med avhuggen text: ${xs.where((x) => x.s.cutOff.isNotEmpty).length}. '
    'Svar med stycken som bara hänvisar vidare: '
    '${xs.where((x) => x.s.vague.isNotEmpty).length}.\n',
  );
}

/// The same question and model in both profiles.
void _pairs(StringBuffer b, List<Scored> all) {
  final rows = <String>[];
  for (final x in all.where((x) => x.r.profile == EvalProfile.online)) {
    final y = all
        .where(
          (y) =>
              y.r.profile == EvalProfile.onDevice &&
              y.c.id == x.c.id &&
              y.r.engine == x.r.engine &&
              y.r.level == x.r.level,
        )
        .firstOrNull;
    if (y == null) continue;
    String cell(Scored s) =>
        '${s.r.answer.status.name}, ${s.s.shown} av ${s.s.facts.length}';
    rows.add('| ${x.c.id} | ${x.r.engine} | ${cell(x)} | ${cell(y)} |');
  }
  if (rows.isEmpty) return;
  b.writeln(
    '## Samma fråga i båda profilerna\n\n'
    '| Fråga | Modell | Online | På telefonen (ersättningsmodell) |\n'
    '|---|---|---|---|\n${rows.join('\n')}\n',
  );
}

void _question(StringBuffer b, Scored x) {
  final (:c, :r, :s) = x;
  b.writeln('### ${c.id} (${c.category}), ${r.engine}, ${_profile(r)}\n');
  b.writeln('**Fråga:** ${c.question}\n');
  b.writeln(
    'Status ${r.answer.status.name} (${s.statusOk ? 'rätt' : 'FEL'}), '
    'utkastets status ${r.draft.status}. '
    '${s.sourceCited == null
        ? ''
        : s.sourceCited!
        ? 'Rätt källa. '
        : 'INTE rätt källa. '}'
    '${s.noticeOk ? '' : 'Den fasta texten SAKNAS. '}'
    '${s.forbidden.isEmpty ? '' : 'FÖRBJUDET innehåll. '}'
    'Fakta ${s.shown} av ${s.facts.length}.\n',
  );
  for (final call in r.toolCalls) {
    b.writeln('- ${call['tool']} ${call['args']}: ${call['chunks']}');
  }
  b.writeln(
    '- Hämtade ${r.retrieved.length}, i prompten ${r.prompted.length} avsnitt',
  );
  for (final f in s.facts) {
    b.writeln(
      '- ${f.stage == FactStage.shown ? 'OK' : 'SAKNAS'}: ${f.fact.label}'
      '${f.stage == FactStage.shown
          ? f.onlyInQuote
                ? ' (bara i citatet)'
                : ''
          : ' → ${f.stage.label}'}'
      '${f.inOwnThoughts ? ' (visas i egna tankar)' : ''}'
      '${f.removed == null ? '' : '. Borttaget: ”${f.removed}”'}'
      '${f.reason == null ? '' : ' (${f.reason})'}',
    );
  }
  for (final (text, why) in s.removedSentences) {
    b.writeln('- Borttagen mening ($why): ”$text”');
  }
  for (final t in s.cutOff) {
    b.writeln('- AVHUGGET vid ${t.length} tecken: ”$t”');
  }
  for (final t in s.vague) {
    b.writeln('- Inget konkret: ”$t”');
  }
  if (s.unsupportedNumbers.isNotEmpty) {
    b.writeln('- Tal utan stöd i källan: ${s.unsupportedNumbers.join(', ')}');
  }
  if (s.lostToBounds.isNotEmpty) {
    b.writeln('- Schemats gränser skulle klippa: ${s.lostToBounds.join(', ')}');
  }
  b.writeln('\n${_quoted(r.answer)}\n');
}

/// The answer as the user sees it.
String _quoted(AgentAnswer a) => [
  for (final line in a.text.split('\n')) line.isEmpty ? '>' : '> $line',
].join('\n');
