import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/diagnostics/diag_log.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('diag_log_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  DiagLog open({int maxFileBytes = 1024 * 1024}) => DiagLog(
    directory: () async => dir,
    maxFileBytes: maxFileBytes,
    clock: () => DateTime(2026, 12, 16, 14, 3, 22, 123),
    mirror: false,
  );

  test('lines are timestamped with level and tag', () async {
    final log = open();
    await log.init();
    log.info('ai', 'Gemma startar');
    log.warn('ai', 'långsam');
    log.error('ai', 'Gemma misslyckades',
        error: StateError('GPU'), stack: StackTrace.fromString('#0 main'));
    final lines = log.readLines();
    expect(lines, contains('2026-12-16T14:03:22.123'));
    expect(lines, contains(' I/ai: Gemma startar'));
    expect(lines, contains(' W/ai: långsam'));
    expect(lines, contains(' E/ai: Gemma misslyckades | StateError: Bad state: GPU'));
    expect(lines, contains('\n    #0 main'));
    expect(RegExp(r'T14:03:22\.123[+-]\d\d:\d\d ').hasMatch(lines), isTrue);
  });

  test('lines survive a restart (a new instance on the same files)', () async {
    final first = open();
    await first.init();
    first.error('app', 'innan kraschen');
    final second = open();
    await second.init();
    second.info('app', 'efter omstart');
    final text = second.readLines();
    expect(text.indexOf('innan kraschen'), lessThan(text.indexOf('efter omstart')));
  });

  test('lines logged before init are kept and written to the file', () async {
    final log = open();
    log.info('app', 'tidigt');
    await log.init();
    expect(File(log.path!).readAsStringSync(), contains('tidigt'));
  });

  test('two rotating files cap the size; the oldest lines go', () async {
    final log = open(maxFileBytes: 2000);
    await log.init();
    for (var i = 0; i < 500; i++) {
      log.info('t', 'rad $i ${'x' * 40}');
    }
    final current = File('${dir.path}/${DiagLog.fileName}');
    final old = File('${dir.path}/${DiagLog.oldFileName}');
    expect(current.lengthSync(), lessThanOrEqualTo(2000));
    expect(old.lengthSync(), lessThanOrEqualTo(2000));
    final text = log.readLines();
    expect(text, isNot(contains('rad 0 ')));
    expect(text.trimRight(), endsWith('rad 499 ${'x' * 40}'));
    // Newest last, in order.
    expect(text.indexOf('rad 480 '), lessThan(text.indexOf('rad 499 ')));
  });

  test('in-memory log (no directory) is capped too', () async {
    final log = DiagLog(
      directory: () async => throw const FileSystemException('nej'),
      maxFileBytes: 1000,
      mirror: false,
    );
    await log.init();
    for (var i = 0; i < 300; i++) {
      log.info('t', 'rad $i');
    }
    final text = log.readLines();
    expect(text.length, lessThanOrEqualTo(2000));
    expect(text, contains('rad 299'));
    expect(text, isNot(contains('rad 0\n')));
  });

  test('messages are sanitized', () async {
    final log = open();
    await log.init();
    log.error('gemini', 'HTTP 403 ?key=AIzaSyA1b2C3d4E5f6G7h8I9j0KlMnOp');
    expect(log.readLines(), isNot(contains('AIzaSy')));
  });

  test('export starts with the summary, then the lines', () async {
    final log = open();
    await log.init();
    log.setSummary('Appversion', () => '1.0.0 (bygge 1)');
    log.setSummary('AI-minne', () async => 'Normalt (4 096)');
    log.setSummary('Utelämnad', () => null);
    log.setSummary('Trasig', () => throw StateError('x'));
    log.info('app', 'start');
    final text = await log.export();
    expect(text, startsWith('Shelter – felsökningslogg\nExporterad: 2026-12-16T14:03:22.123'));
    expect(text, contains('Appversion: 1.0.0 (bygge 1)\nAI-minne: Normalt (4 096)\n'));
    expect(text, isNot(contains('Utelämnad')));
    expect(text, contains('Trasig: okänt (StateError)'));
    expect(text.indexOf('----'), lessThan(text.indexOf('I/app: start')));
  });

  test('clear removes every line', () async {
    final log = open(maxFileBytes: 500);
    await log.init();
    for (var i = 0; i < 50; i++) {
      log.info('t', 'rad $i');
    }
    await log.clear();
    final text = log.readLines();
    expect(text, isNot(contains('rad ')));
    expect(text, contains('Loggen rensades'));
    expect(File('${dir.path}/${DiagLog.oldFileName}').existsSync(), isFalse);
  });

  test('export file name has the date', () {
    expect(
      DiagLog.exportFileName(DateTime(2026, 12, 6)),
      'shelter-logg-2026-12-06.txt',
    );
  });
}
