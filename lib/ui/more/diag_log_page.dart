import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../diagnostics/diag_log.dart';

/// Opens the Android share sheet with [text] as a .txt file.
typedef LogSharer = Future<void> Function(String text, String fileName);

Future<void> _shareAsFile(String text, String fileName) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsString(text, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'text/plain')],
      subject: 'Shelter felsökningslogg',
    ),
  );
}

/// "Felsökningslogg" under Mer: the diagnostic log, newest last, with
/// actions to copy, share and clear it.
class DiagLogPage extends StatefulWidget {
  const DiagLogPage({super.key, this.log, LogSharer? share})
    : share = share ?? _shareAsFile;

  /// The log to show. Defaults to [DiagLog.instance].
  final DiagLog? log;

  /// Shares the exported text. Defaults to the Android share sheet.
  final LogSharer share;

  static const intro =
      'Loggen visar vad appen har gjort, till exempel när AI-modellen '
      'startar och vilka fel som har uppstått, och fakta om telefonen. '
      'Den innehåller inga frågor, svar, bilder eller nycklar. Loggen '
      'stannar på telefonen tills du själv delar den.';

  @override
  State<DiagLogPage> createState() => _DiagLogPageState();
}

class _DiagLogPageState extends State<DiagLogPage> {
  /// The theme makes buttons full width; here they share rows, so the
  /// log gets the room.
  static const _buttonSize = Size(0, 48);

  DiagLog get _log => widget.log ?? DiagLog.instance;

  List<String>? _lines;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final text = await _log.export();
    if (!mounted) return;
    setState(() => _lines = text.trimRight().split('\n'));
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _copy() async {
    final text = await _log.export();
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) _snack('Loggen är kopierad');
  }

  Future<void> _shareLog() async {
    try {
      final text = await _log.export();
      await widget.share(text, DiagLog.exportFileName(DateTime.now()));
    } catch (e) {
      _log.warn('logg', 'Kunde inte dela loggen: ${e.runtimeType}');
      if (mounted) _snack('Kunde inte dela loggen. Prova Kopiera logg.');
    }
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rensa loggen?'),
        content: const Text('Allt i felsökningsloggen tas bort.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Avbryt'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Rensa'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _log.clear();
    await _load();
    if (mounted) _snack('Loggen är rensad');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = _lines;
    return Scaffold(
      appBar: AppBar(title: const Text('Felsökningslogg')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Text(DiagLogPage.intro, style: theme.textTheme.bodyMedium),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: _buttonSize),
                  onPressed: _shareLog,
                  icon: const Icon(Icons.share),
                  label: const Text('Dela logg'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: _buttonSize),
                  onPressed: _copy,
                  icon: const Icon(Icons.copy),
                  label: const Text('Kopiera logg'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: _buttonSize),
                  onPressed: _clear,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Rensa logg'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
          Expanded(
            child: lines == null
                ? const Center(child: CircularProgressIndicator())
                : ColoredBox(
                    color: theme.colorScheme.surfaceContainerLow,
                    // Reversed, so it opens at the newest line (at the bottom).
                    child: ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(12),
                      itemCount: lines.length,
                      itemBuilder: (context, i) => Text(
                        lines[lines.length - 1 - i],
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          fontFamilyFallback: const ['Roboto'],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
