import 'package:material_ui/material_ui.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import '../../handover/handover.dart';
import '../theme/shelter_theme.dart';
import '../widgets/shelter_app_bar.dart';
import 'handover_scope.dart';

/// "Visa QR-kod": the code that hands this phone's status to another phone.
class ShowQrPage extends StatefulWidget {
  const ShowQrPage({super.key, required this.service, this.clock});

  final HandoverService service;

  /// The clock for the "Skapad" time. Defaults to the current time.
  final DateTime Function()? clock;

  @override
  State<ShowQrPage> createState() => _ShowQrPageState();
}

class _ShowQrPageState extends State<ShowQrPage> {
  String? _code;
  int _doneCount = 0;
  late final DateTime _createdAt = (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    try {
      _code = widget.service.buildCode();
      _doneCount = widget.service.currentPayload().steps.length;
    } catch (_) {
      _code = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final code = _code;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Visa QR-kod'),
        bottom: const SignalBand(),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Space.l, Space.l, Space.l, Space.xl),
        children: [
          Text(
            'Låt den andra telefonen skanna koden. Då får den samma status som '
            'den här telefonen.',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: Space.l),
          if (code == null)
            Text(
              'Det gick inte att skapa koden. Försök igen.',
              style: TextStyle(color: theme.colorScheme.error),
            )
          else
            Semantics(
              label: 'QR-kod för överlämning',
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: AspectRatio(
                    aspectRatio: 1,
                    // Pure black on white in both themes: that scans best.
                    child: Container(
                      key: const Key('handover-qr'),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(Radii.card),
                        border: Border.all(color: theme.colorScheme.outlineVariant),
                      ),
                      padding: const EdgeInsets.all(Space.m),
                      child: PrettyQrView.data(
                        data: code,
                        errorCorrectLevel: QrErrorCorrectLevel.M,
                        decoration: const PrettyQrDecoration(
                          shape: PrettyQrSquaresSymbol(color: Colors.black),
                          background: Colors.white,
                          quietZone: PrettyQrQuietZone.modules(2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: Space.l),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Biblioteksversion: ${widget.service.libraryVersion}',
                    style: theme.textTheme.bodyLarge,
                  ),
                  Text(
                    'Skapad: ${formatHandoverTime(_createdAt)}',
                    style: theme.textTheme.bodyLarge,
                  ),
                  Text(
                    'Klara steg: $_doneCount',
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.l),
          Text(
            'Bara de steg du har bockat av i guiden följer med. Anteckningar, '
            'foton och egna steg lämnas inte över.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Höj ljusstyrkan på skärmen om koden är svår att skanna.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
