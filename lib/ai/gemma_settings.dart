import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../language.dart';

/// How much text Gemma may hold at once, in tokens.
enum GemmaMemory {
  normal(4096),
  large(8192);

  const GemmaMemory(this.tokens);
  final int tokens;

  static GemmaMemory fromTokens(int? t) =>
      values.firstWhere((m) => m.tokens == t, orElse: () => normal);
}

/// Reads and writes the chosen size. Tests use a fake.
abstract interface class GemmaMemoryStore {
  Future<int?> read();
  Future<void> write(int tokens);
}

/// Total RAM of the phone in bytes, or null if it can't be read.
typedef RamReader = Future<int?> Function();

/// The "AI-minne (offline)" setting (Mer): Gemma's context size, kept on
/// the phone. "Stort" needs a phone with enough RAM.
class GemmaSettings {
  GemmaSettings({GemmaMemoryStore? store, RamReader? readRam})
    : _store = store ?? _FileStore(),
      _readRam = readRam ?? readTotalRam;

  static GemmaSettings instance = GemmaSettings();

  /// The "Stort" option is only offered at this much RAM. A phone sold as
  /// 8 GB reports a little less in MemTotal, hence the lower limit.
  static const minRamForLargeBytes = 7000000000;

  final GemmaMemoryStore _store;
  final RamReader _readRam;

  /// The chosen size. 4 096 until [load] has read the saved choice.
  final memory = ValueNotifier<GemmaMemory>(GemmaMemory.normal);

  /// Context tokens to give the prompt budget and the model.
  int get contextTokens => memory.value.tokens;

  bool? _largeAllowed;
  Future<void>? _loading;

  /// Reads the saved choice (once). A saved "Stort" is ignored when the
  /// phone can't take it.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final saved = GemmaMemory.fromTokens(await _store.read());
    if (saved == GemmaMemory.large && !await largeAllowed()) return;
    memory.value = saved;
  }

  /// Whether the phone has the RAM for [GemmaMemory.large].
  Future<bool> largeAllowed() async =>
      _largeAllowed ??= ((await _readRam()) ?? 0) >= minRamForLargeBytes;

  /// Saves [value]. Refuses "Stort" when the phone can't take it.
  Future<void> select(GemmaMemory value) async {
    if (value == GemmaMemory.large && !await largeAllowed()) return;
    memory.value = value;
    await _store.write(value.tokens);
  }

  static String label(GemmaMemory m) => switch (m) {
    GemmaMemory.normal => tr('Normalt (4 096)', 'Normal (4,096)'),
    GemmaMemory.large => tr('Stort (8 192)', 'Large (8,192)'),
  };

  static String get largeDisabledReason => tr(
    'Kräver en telefon med minst 8 GB RAM.',
    'Needs a phone with at least 8 GB of RAM.',
  );

  /// MemTotal from /proc/meminfo (Android, Linux).
  static Future<int?> readTotalRam() async {
    try {
      final text = await File('/proc/meminfo').readAsString();
      final m = RegExp(r'MemTotal:\s+(\d+)\s*kB').firstMatch(text);
      return m == null ? null : int.parse(m.group(1)!) * 1024;
    } catch (_) {
      return null;
    }
  }
}

class _FileStore implements GemmaMemoryStore {
  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/gemma_memory.txt');

  @override
  Future<int?> read() async {
    try {
      return int.tryParse((await (await _file()).readAsString()).trim());
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(int tokens) async {
    try {
      await (await _file()).writeAsString('$tokens');
    } catch (_) {
      // Not saved: the choice still holds until the app closes.
    }
  }
}
