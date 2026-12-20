import 'package:material_ui/material_ui.dart';

import '../../handover/handover.dart';
import '../../language.dart';
import '../../platform_features.dart';
import '../../storage/storage.dart';
import '../theme.dart';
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
        _error = tr('Koden kunde inte läsas.', 'The code could not be read.');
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
        _error = PlatformFeatures.qrScanner
            ? tr('Kameran kunde inte startas.',
                'The camera could not be started.')
            : tr('Att skanna QR-koder stöds inte på den här enheten.',
                'Scanning QR codes is not supported on this device.');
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
        _error = tr('Det gick inte att spara. Din gamla status är kvar.',
            'It could not be saved. Your old status is kept.');
        _phase = _Phase.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Skanna QR-kod', 'Scan QR code'))),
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
          title: tr('Koden kunde inte användas', 'The code could not be used'),
          text: _error,
          action: FilledButton(
            onPressed: _retry,
            child: Text(tr('Skanna igen', 'Scan again')),
          ),
        ),
        _Phase.permissionDenied => _Message(
          icon: Icons.no_photography_outlined,
          title: tr('Kameran är avstängd', 'The camera is turned off'),
          text: tr(
              'Appen får inte använda kameran, så den kan inte skanna koden. '
                  'Tillåt kameran för Skyddsrum 48h i telefonens inställningar '
                  'och försök igen.',
              'The app may not use the camera, so it cannot scan the code. '
                  'Allow the camera for Skyddsrum 48h in the phone settings '
                  'and try again.'),
          action: FilledButton(
            onPressed: _retry,
            child: Text(tr('Försök igen', 'Try again')),
          ),
        ),
        _Phase.applied => _Message(
          icon: Icons.check_circle_outline,
          title: tr('Status ersatt', 'Status replaced'),
          text: tr('Den här telefonen har nu samma status som den andra.',
              'This phone now has the same status as the other one.'),
          action: FilledButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: Text(tr('Klar', 'Done')),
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
          padding: const EdgeInsets.all(16),
          child: Text(
            tr('Rikta kameran mot QR-koden på den andra telefonen.',
                'Point the camera at the QR code on the other phone.'),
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
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(icon, size: 48, color: theme.colorScheme.primary),
        const SizedBox(height: 16),
        Text(title, style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(text, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 24),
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
        tr(
            'Den andra telefonen har biblioteksversion ${preview.libraryVersion}. '
                'Den här har $libraryVersion. Stegen kan skilja sig åt.',
            'The other phone has library version ${preview.libraryVersion}. '
                'This one has $libraryVersion. The steps may differ.'),
      if (preview.editionDiffers)
        tr(
            'Koden gäller utgåvan ${preview.editionId}, men den här telefonens '
                'steglista följer en annan utgåva. Stegen kan skilja sig åt.',
            'The code is for edition ${preview.editionId}, but this phone\'s '
                'step list follows another edition. The steps may differ.'),
      if (preview.unknownStepCount > 0)
        tr(
            '${preview.unknownStepCount} steg i koden finns inte i den här '
                'telefonens steglista och hoppas över.',
            '${preview.unknownStepCount} steps in the code are not in this '
                'phone\'s step list and are skipped.'),
      if (preview.overwritesProgress)
        tr(
            'Din nuvarande status ersätts. Steg som du har bockat av men som '
                'inte finns i koden blir inte klara.',
            'Your current status is replaced. Steps you have ticked off but '
                'that are not in the code will not be done.'),
    ];
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(tr('Koden innehåller', 'The code contains'), style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              _Fact(tr('Klara steg', 'Steps done'), '${preview.doneCount}'),
              _Fact(
                tr('Senast klart', 'Last done'),
                latest == null ? '–' : formatHandoverTime(latest),
              ),
              _Fact(tr('Biblioteksversion', 'Library version'), preview.libraryVersion),
              _Fact(tr('Utgåva', 'Edition'), preview.editionId ?? '–'),
              const SizedBox(height: 16),
              for (final w in warnings)
                Card(
                  color: theme.colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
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
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  onPressed: onConfirm,
                  child: Text(tr('Ersätt min status', 'Replace my status')),
                ),
                const SizedBox(height: buttonSpacing),
                OutlinedButton(
                  onPressed: onCancel,
                  child: Text(tr('Avbryt', 'Cancel')),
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
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}
