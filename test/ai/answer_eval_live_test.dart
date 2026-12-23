// Opt-in live answer-quality eval. It spends free daily quota, so it needs
// both a key and EVAL_LIVE=true:
//
//   flutter test test/ai/answer_eval_live_test.dart \
//     --dart-define-from-file=config/secrets.json \
//     --dart-define=EVAL_LIVE=true --dart-define=EVAL_RUN=baseline \
//     --dart-define=EVAL_ENGINE=groq --dart-define=EVAL_LIMIT=3
//
// Run the same command again to resume: finished questions are skipped.
//
//   EVAL_ENGINE    groq (default) or gemini
//   EVAL_MODEL     another model id of that engine. Never falls back to
//                  another model, so results stay comparable.
//   EVAL_PROFILES  online,onDevice (default both, back to back). onDevice
//                  is the phone's limits with a STAND-IN model, not Gemma.
//   EVAL_LEVEL     snabb (default) or grundlig
//   EVAL_IDS       question ids, comma-separated, run in that order
//   EVAL_LIMIT     at most this many questions with new calls
//   EVAL_RUN       folder under build/answer_eval/ (default "baseline")
//   EVAL_TPM       estimated prompt tokens per minute (Groq: 7500)
//   EVAL_TIMEOUT   seconds per call (default 60 as in the app); longer wastes
//                  fewer requests when the service is slow
//   EVAL_GAP       least seconds between calls (Gemini: 7)
//
// Score saved results again, without key or calls:
//   flutter test test/ai/answer_eval_live_test.dart \
//     --dart-define=EVAL_REPORT=true --dart-define=EVAL_RUN=baseline
//   EVAL_REFINALIZE=true sends the saved drafts through today's citation
//   check and guardrails first (report-refinalized.md).
//
// Results hold questions, answers and error kinds, never keys or requests.
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/gemini/gemini_config.dart';
import 'package:shelter/ai/gemini/gemini_engine.dart';
import 'package:shelter/ai/groq/groq_config.dart';
import 'package:shelter/ai/groq/groq_engine.dart';
import 'package:shelter/library/library.dart';

import '../agent/answer_eval/eval_case.dart';
import '../agent/answer_eval/eval_report.dart';
import '../agent/answer_eval/eval_run.dart';
import '../agent/answer_eval/eval_score.dart';

const _live = bool.fromEnvironment('EVAL_LIVE');
const _report = bool.fromEnvironment('EVAL_REPORT');
const _refinalize = bool.fromEnvironment('EVAL_REFINALIZE');
const _engine = String.fromEnvironment('EVAL_ENGINE', defaultValue: 'groq');
const _model = String.fromEnvironment('EVAL_MODEL');
const _profiles = String.fromEnvironment(
  'EVAL_PROFILES',
  defaultValue: 'online,onDevice',
);
const _level = String.fromEnvironment('EVAL_LEVEL', defaultValue: 'snabb');
const _ids = String.fromEnvironment('EVAL_IDS');
const _limit = int.fromEnvironment('EVAL_LIMIT', defaultValue: 1000);
const _run = String.fromEnvironment('EVAL_RUN', defaultValue: 'baseline');
const _tpm = int.fromEnvironment('EVAL_TPM');
const _gap = int.fromEnvironment('EVAL_GAP');
const _timeout = int.fromEnvironment('EVAL_TIMEOUT', defaultValue: 60);

final _dir = Directory('build/answer_eval/$_run');

/// Errors after which more calls are pointless.
const _stopKinds = {
  AiErrorKind.quotaExhausted,
  AiErrorKind.accessDenied,
  AiErrorKind.notConfigured,
  AiErrorKind.modelUnavailable,
  AiErrorKind.noConnection,
};

/// Waits so calls stay under the per-minute limits.
class _Pacer {
  _Pacer(this.tokensPerMinute, this.gap);

  final int tokensPerMinute;
  final Duration gap;
  final _sent = <(DateTime, int)>[];

  Future<void> call(int tokens) async {
    while (true) {
      final now = DateTime.now();
      _sent.removeWhere((s) => now.difference(s.$1).inSeconds >= 61);
      final used = _sent.fold(0, (n, s) => n + s.$2);
      final full = _sent.isNotEmpty && used + tokens > tokensPerMinute;
      final soon = _sent.isNotEmpty && now.difference(_sent.last.$1) < gap;
      if (!full && !soon) break;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    _sent.add((DateTime.now(), tokens));
  }
}

List<EvalCase> _selected() {
  final all = loadEvalCases();
  if (_ids.isEmpty) {
    return [...all.where((c) => c.core), ...all.where((c) => !c.core)];
  }
  return [
    for (final id in _ids.split(',')) all.firstWhere((c) => c.id == id.trim()),
  ];
}

void _write(String name, Object? json) => File('${_dir.path}/$name')
  ..parent.createSync(recursive: true)
  ..writeAsStringSync(const JsonEncoder.withIndent('  ').convert(json));

void _writeReport() {
  final cases = loadEvalCases();
  final scored = <Scored>[];
  final failed = <NotMeasured>[];
  final files = _dir.existsSync()
      ? (_dir.listSync().whereType<File>().toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      : const <File>[];
  for (final f in files.where((f) => f.path.endsWith('.json'))) {
    final json = jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
    if (f.path.endsWith('.error.json')) {
      failed.add((
        caseId: json['caseId']! as String,
        profile: json['profile']! as String,
        error: json['error']! as String,
      ));
      continue;
    }
    var r = EvalRecord.fromJson(json);
    final c = cases.where((c) => c.id == r.caseId).firstOrNull;
    if (c == null) continue;
    if (_refinalize) r = r.withAnswer(r.refinalize(c));
    scored.add((c: c, r: r, s: scoreRecord(c, r)));
  }
  final out = File(
    '${_dir.path}/${_refinalize ? 'report-refinalized' : 'report'}.md',
  );
  out.parent.createSync(recursive: true);
  out.writeAsStringSync(
    evalReport(scored, totalCases: cases.length, notMeasured: failed),
  );
  print('${scored.length} resultat, rapport: ${out.path}');
}

void main() {
  final groq = _engine == 'groq';
  final hasKey = (groq ? GroqConfig.apiKey : GeminiConfig.apiKey).isNotEmpty;

  test(
    'answer-quality eval, live',
    () async {
      final model = _model.isNotEmpty
          ? _model
          : groq
          ? GroqConfig.model
          : GeminiConfig.model;
      final ChatEngine engine = switch (_engine) {
        'groq' => GroqEngine(
          model: model,
          snabbTimeout: const Duration(seconds: _timeout),
        ),
        'gemini' => GeminiEngine(
          model: model,
          fallbackModel: null,
          snabbTimeout: const Duration(seconds: _timeout),
        ),
        _ => throw ArgumentError('EVAL_ENGINE: $_engine'),
      };
      final pacer = _Pacer(
        _tpm > 0 ? _tpm : (groq ? 7500 : 1 << 30),
        Duration(seconds: _gap > 0 ? _gap : (groq ? 1 : 7)),
      );
      final library = LibraryRepository.openFile(evalLibraryPath);
      addTearDown(library.close);
      final level = ThinkingLevel.values.byName(_level);
      final profiles = [
        for (final p in _profiles.split(','))
          EvalProfile.values.byName(p.trim()),
      ];

      var asked = 0;
      var failures = 0;
      questions:
      for (final c in _selected()) {
        var isNew = false;
        for (final profile in profiles) {
          final name =
              '${c.id}.${model.replaceAll('/', '_')}.${level.name}'
              '.${profile.name}';
          if (File('${_dir.path}/$name.json').existsSync()) continue;
          if (!isNew) {
            if (asked >= _limit) break questions;
            asked++;
            isNew = true;
          }
          final error = File('${_dir.path}/$name.error.json');
          try {
            final r = await runEvalCase(
              c,
              engine: engine,
              engineName: '$_engine/$model',
              library: library,
              profile: profile,
              level: level,
              pace: pacer.call,
            );
            _write('$name.json', r.toJson());
            if (error.existsSync()) error.deleteSync();
            failures = 0;
            final s = scoreRecord(c, r);
            print(
              '${c.id}, ${profile.name}: ${r.answer.status.name}, '
              '${s.shown}/${s.facts.length} fakta, ${r.modelTurns} anrop, '
              '${r.milliseconds} ms',
            );
          } on AiException catch (e) {
            // Kind and code only: a cause could hold request details.
            final text = '${e.kind.name}${e.code == null ? '' : ' ${e.code}'}';
            _write('$name.error.json', {
              'caseId': c.id,
              'profile': profile.name,
              'error': text,
            });
            print('${c.id}, ${profile.name}: INTE MÄTT, $text');
            if (_stopKinds.contains(e.kind) || ++failures >= 2) {
              print('Stoppar: $text');
              break questions;
            }
            // Half a pair is no use: go on to the next question.
            continue questions;
          }
        }
      }
      _writeReport();
    },
    skip: !_live
        ? 'Kräver --dart-define=EVAL_LIVE=true (använder dagskvoten)'
        : !hasKey
        ? 'Ingen nyckel för $_engine '
              '(--dart-define-from-file=config/secrets.json)'
        : false,
    timeout: const Timeout(Duration(hours: 2)),
  );

  test(
    'answer-quality report from saved results',
    _writeReport,
    skip: _report ? false : 'Kräver --dart-define=EVAL_REPORT=true',
  );
}
