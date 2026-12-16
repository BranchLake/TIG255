import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'log_sanitizer.dart';

/// One line of the summary at the top of [DiagLog.export].
typedef SummaryValue = FutureOr<String?> Function();

/// The app-wide diagnostic log ("Felsökningslogg" under Mer).
///
/// Technical events only: never questions, answers, photo contents,
/// document text, profile data or keys. Every message also goes through
/// [LogSanitizer]. The log stays on the phone until the user shares it.
///
/// Lines are written to disk at once (synchronously), so the last lines
/// before a crash survive it. Two files rotate: when the current one is
/// full it replaces the old one, so the log never takes more than about
/// 2 × [maxFileBytes].
class DiagLog {
  DiagLog({
    Future<Directory> Function()? directory,
    this.maxFileBytes = 1024 * 1024,
    DateTime Function()? clock,
    this.mirror = true,
  }) : _directory = directory ?? _defaultDirectory,
       _clock = clock ?? DateTime.now;

  /// The log the whole app writes to. Replaceable in tests.
  static DiagLog instance = DiagLog();

  static const fileName = 'shelter-diag.log';
  static const oldFileName = 'shelter-diag.1.log';

  final int maxFileBytes;

  /// Also print each line (logcat on Android).
  final bool mirror;

  final Future<Directory> Function() _directory;
  final DateTime Function() _clock;

  Directory? _dir;
  Future<void>? _init;
  int _currentBytes = 0;

  /// Lines kept in memory while there is no file (before [init], or when
  /// the directory can't be used). Capped like the files.
  final _memory = ListQueue<String>();
  int _memoryBytes = 0;

  final _summary = <String, SummaryValue>{};

  static Future<Directory> _defaultDirectory() async =>
      Directory('${(await getApplicationSupportDirectory()).path}/diagnostics');

  /// Finds the log directory and writes what was logged before. Safe to
  /// call more than once. Never throws: without a directory the log lives
  /// in memory.
  Future<void> init() => _init ??= _open();

  Future<void> _open() async {
    try {
      final dir = await _directory();
      dir.createSync(recursive: true);
      final file = File('${dir.path}/$fileName');
      _currentBytes = file.existsSync() ? file.lengthSync() : 0;
      _dir = dir;
      final pending = _memory.toList();
      _memory.clear();
      _memoryBytes = 0;
      for (final line in pending) {
        _write(line);
      }
    } catch (e) {
      _dir = null;
      if (mirror) debugPrint('[Shelter] Felsökningsloggen sparas inte: $e');
    }
  }

  /// Where the log is, or null while it is only in memory.
  String? get path => _dir == null ? null : '${_dir!.path}/$fileName';

  void info(String tag, String message) => _add('I', tag, message);

  void warn(String tag, String message) => _add('W', tag, message);

  void error(
    String tag,
    String message, {
    Object? error,
    StackTrace? stack,
  }) {
    final parts = [
      message,
      if (error != null) '${error.runtimeType}: $error',
    ];
    _add('E', tag, parts.join(' | '), stack: stack);
  }

  /// Adds a line to the summary at the top of [export], or replaces the
  /// one with the same [label]. [value] is read at export time; a null
  /// value leaves the line out.
  void setSummary(String label, SummaryValue value) => _summary[label] = value;

  void removeSummary(String label) => _summary.remove(label);

  void _add(String level, String tag, String message, {StackTrace? stack}) {
    try {
      final text = LogSanitizer.clean(message).replaceAll('\n', ' ⏎ ');
      final buffer = StringBuffer(
        '${formatTime(_clock())} $level/${LogSanitizer.clean(tag, maxLength: 40)}: $text',
      );
      if (stack != null) {
        for (final l in LogSanitizer.stack(stack).split('\n')) {
          buffer.write('\n    $l');
        }
      }
      final line = buffer.toString();
      if (mirror) debugPrint('[Shelter] $line');
      _write(line);
    } catch (_) {
      // Logging must never break the app.
    }
  }

  void _write(String line) {
    final bytes = utf8.encode('$line\n').length;
    final dir = _dir;
    if (dir == null) {
      _memory.addLast(line);
      _memoryBytes += bytes;
      while (_memoryBytes > 2 * maxFileBytes && _memory.length > 1) {
        _memoryBytes -= utf8.encode('${_memory.removeFirst()}\n').length;
      }
      return;
    }
    try {
      final file = File('${dir.path}/$fileName');
      if (_currentBytes > 0 && _currentBytes + bytes > maxFileBytes) {
        final old = File('${dir.path}/$oldFileName');
        if (old.existsSync()) old.deleteSync();
        if (file.existsSync()) file.renameSync(old.path);
        _currentBytes = 0;
      }
      file.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
      _currentBytes += bytes;
    } catch (e) {
      if (mirror) debugPrint('[Shelter] Kunde inte skriva loggen: $e');
    }
  }

  /// The log lines, oldest first, without the summary.
  String readLines() {
    final dir = _dir;
    if (dir == null) {
      return _memory.isEmpty ? '' : '${_memory.join('\n')}\n';
    }
    final out = StringBuffer();
    for (final name in [oldFileName, fileName]) {
      try {
        final f = File('${dir.path}/$name');
        if (f.existsSync()) out.write(f.readAsStringSync());
      } catch (e) {
        out.writeln('(kunde inte läsa $name: ${e.runtimeType})');
      }
    }
    return out.toString();
  }

  /// The summary lines ("Etikett: värde").
  Future<String> summary() async {
    final out = StringBuffer();
    for (final MapEntry(key: label, value: read) in _summary.entries) {
      String? value;
      try {
        value = await Future.sync(read).timeout(const Duration(seconds: 3));
      } catch (e) {
        value = 'okänt (${e.runtimeType})';
      }
      if (value == null) continue;
      out.writeln('$label: ${LogSanitizer.clean(value, maxLength: 300)}');
    }
    return out.toString();
  }

  /// The whole log as text to share: a summary, then the lines, newest
  /// last.
  Future<String> export() async {
    final head = await summary();
    return 'Shelter – felsökningslogg\n'
        'Exporterad: ${formatTime(_clock())}\n'
        '$head'
        '----\n'
        '${readLines()}';
  }

  /// Removes every line. The summary providers stay.
  Future<void> clear() async {
    _memory.clear();
    _memoryBytes = 0;
    final dir = _dir;
    if (dir != null) {
      for (final name in [fileName, oldFileName]) {
        try {
          final f = File('${dir.path}/$name');
          if (f.existsSync()) f.deleteSync();
        } catch (_) {}
      }
    }
    _currentBytes = 0;
    info('logg', 'Loggen rensades');
  }

  /// File name for a shared log, e.g. `shelter-logg-2026-12-16.txt`.
  static String exportFileName(DateTime now) =>
      'shelter-logg-${now.year.toString().padLeft(4, '0')}-'
      '${_two(now.month)}-${_two(now.day)}.txt';

  /// ISO 8601 in the phone's local time, with its offset:
  /// `2026-12-16T14:03:22.123+01:00`.
  static String formatTime(DateTime t) {
    final local = t.toLocal();
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final minutes = offset.inMinutes.abs();
    final base = local.toIso8601String();
    // Local times have no "Z"; cut sub-millisecond digits.
    final dot = base.indexOf('.');
    final trimmed = dot == -1 ? base : base.substring(0, dot + 4);
    return '$trimmed$sign${_two(minutes ~/ 60)}:${_two(minutes % 60)}';
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
}
