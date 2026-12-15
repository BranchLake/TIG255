import 'package:material_ui/material_ui.dart';

import '../../handover/handover.dart';
import '../../storage/storage.dart';
import '../theme/shelter_theme.dart';
import '../widgets/shelter_app_bar.dart';
import 'handover_scope.dart';
import 'qr_scanner.dart';

/// "Skanna QR-kod": scans a code from another phone, shows what it would
/// change, and replaces this phone's status only after the user confirms.
class ScanQrPage extends StatefulWidget {
  const ScanQrPage({
    super.key,
    required this.service,
    this.scannerBuilder = cameraScannerBuilder,
    this.onApplied,
  });

  final HandoverService service;
  final QrScannerBuilder scannerBuilder;

  /// Called with the saved profile after a confirmed import.
  final void Function(ShelterProfile profile)? onApplied;

  @override
  State<ScanQrPage> createState() => _ScanQrPageState();
}

enum _Phase { scanning, preview, error, permissionDenied, applied }

class _ScanQrPageState extends State<ScanQrPage> {
  _Phase _phase = _Phase.scanning;
  HandoverPreview? _preview;
  String _error = '';
  int _attempt = 0;

  void _onCode(String text) {
    if (_phase != _Phase.scanning) return;
    try {
      final preview = widget.service.preview(text);
      setState(() {
        _preview = preview;
        _phase = _Phase.preview;
      });
    } on HandoverException catch (e) {
      setState(() {
        _error = e.message;
        _phase = _Phase.error;
      });
    } catch (_) {
      setState(() {
        _error = 'Koden kunde inte läsas.';
        _phase = _Phase.error;
      });
    }
  }

  void _onProblem(QrScanProblem problem) {
    if (_phase != _Phase.scanning) return;
    setState(() {
      if (problem == QrScanProblem.permissionDenied) {
        _phase = _Phase.permissionDenied;
      } else {
        _error = 'Kameran kunde inte startas.';
        _phase = _Phase.error;
      }
    });
  }

  void _retry() => setState(() {
    _preview = null;
    _attempt++;
    _phase = _Phase.scanning;
  });

  void _confirm() {
    final preview = _preview;
    if (preview == null) return;
    try {
      final profile = widget.service.apply(preview);
      widget.onApplied?.call(profile);
      setState(() => _phase = _Phase.applied);
    } catch (_) {
      setState(() {
        _error = 'Det gick inte att spara. Din gamla status är kvar.';
        _phase = _Phase.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Skanna QR-kod'),
        bottom: const SignalBand(),
      ),
      body: switch (_phase) {
        _Phase.scanning => _scanning(context),
        _Phase.preview => _PreviewView(
          preview: _preview!,
          libraryVersion: widget.service.libraryVersion,
          onConfirm: _confirm,
          onCancel: () => Navigator.of(context).maybePop(),
        ),
        _Phase.error => _Message(
          icon: Icons.error_outline,
          title: 'Koden kunde inte användas',
          text: _error,
          action: FilledButton(
            onPressed: _retry,
            child: const Text('Skanna igen'),
          ),
        ),
        _Phase.permissionDenied => _Message(
          icon: Icons.no_photography_outlined,
          title: 'Kameran är avstängd',
          text:
              'Appen får inte använda kameran, så den kan inte skanna koden. '
              'Tillåt kameran för Skyddsrum 48h i telefonens inställningar och '
              'försök igen.',
          action: FilledButton(
            onPressed: _retry,
            child: const Text('Försök igen'),
          ),
        ),
        _Phase.applied => _Message(
          icon: Icons.check_circle_outline,
          title: 'Status ersatt',
          text: 'Den här telefonen har nu samma status som den andra.',
          action: FilledButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Klar'),
          ),
        ),
      },
    );
  }

  Widget _scanning(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: KeyedSubtree(
            key: ValueKey(_attempt),
            child: widget.scannerBuilder(context, _onCode, _onProblem),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(Space.l),
          child: Text(
            'Rikta kameran mot QR-koden på den andra telefonen.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    required this.action,
  });

  final IconData icon;
  final String title;
  final String text;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (icon) {
      Icons.error_outline => theme.colorScheme.error,
      Icons.check_circle_outline => ShelterColors.of(context).success,
      _ => theme.colorScheme.onSurfaceVariant,
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(
          Space.xl, Space.xxl, Space.xl, Space.xl),
      children: [
        Icon(icon, size: 56, color: color),
        const SizedBox(height: Space.l),
        Text(title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: Space.s),
        Text(text, style: theme.textTheme.bodyLarge),
        const SizedBox(height: Space.xl),
        Align(alignment: Alignment.centerLeft, child: action),
      ],
    );
  }
}

class _PreviewView extends StatelessWidget {
  const _PreviewView({
    required this.preview,
    required this.libraryVersion,
    required this.onConfirm,
    required this.onCancel,
  });

  final HandoverPreview preview;
  final String libraryVersion;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = preview.entries;
    final latest = entries.isEmpty
        ? null
        : entries.map((e) => e.doneAt).reduce((a, b) => a.isAfter(b) ? a : b);
    final warnings = <String>[
      if (preview.libraryVersionDiffers)
        'Den andra telefonen har biblioteksversion ${preview.libraryVersion}. '
            'Den här har $libraryVersion. Stegen kan skilja sig åt.',
      if (preview.editionDiffers)
        'Koden gäller utgåvan ${preview.editionId}, men den här telefonens '
            'steglista följer en annan utgåva. Stegen kan skilja sig åt.',
      if (preview.unknownStepCount > 0)
        '${preview.unknownStepCount} steg i koden finns inte i den här '
            'telefonens steglista och hoppas över.',
      if (preview.overwritesProgress)
        'Din nuvarande status ersätts. Steg som du har bockat av men som '
            'inte finns i koden blir inte klara.',
    ];
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(Space.l),
            children: [
              Text('Koden innehåller', style: theme.textTheme.titleLarge),
              const SizedBox(height: Space.m),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: Space.l, vertical: Space.s),
                  child: Column(
                    children: [
                      _Fact('Klara steg', '${preview.doneCount}'),
                      _Fact(
                        'Senast klart',
                        latest == null ? '–' : formatHandoverTime(latest),
                      ),
                      _Fact('Biblioteksversion', preview.libraryVersion),
                      _Fact('Utgåva', preview.editionId ?? '–'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.l),
              for (final w in warnings)
                Card(
                  margin: const EdgeInsets.only(bottom: Space.s),
                  color: theme.colorScheme.errorContainer,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Radii.control)),
                  child: Padding(
                    padding: const EdgeInsets.all(Space.m),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: theme.colorScheme.onErrorContainer,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            w,
                            style: TextStyle(
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                Space.l, Space.s, Space.l, Space.l),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  onPressed: onConfirm,
                  child: const Text('Ersätt min status'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: onCancel,
                  child: const Text('Avbryt'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s - 2),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
          ),
          const SizedBox(width: Space.m),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}
