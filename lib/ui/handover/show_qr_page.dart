import 'package:material_ui/material_ui.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import '../../handover/handover.dart';
import '../../language.dart';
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
      appBar: AppBar(title: Text(tr('Visa QR-kod', 'Show QR code'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            tr(
                'Låt den andra telefonen skanna koden. Då får den samma status '
                    'som den här telefonen.',
                'Let the other phone scan the code. It then gets the same '
                    'status as this phone.'),
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          if (code == null)
            Text(
              tr('Det gick inte att skapa koden. Försök igen.',
                  'The code could not be made. Try again.'),
              style: TextStyle(color: theme.colorScheme.error),
            )
          else
            Semantics(
              label: tr('QR-kod för överlämning', 'QR code for handover'),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      key: const Key('handover-qr'),
                      color: Colors.white,
                      padding: const EdgeInsets.all(12),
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
          const SizedBox(height: 16),
          Text(
            tr('Biblioteksversion: ', 'Library version: ') +
                widget.service.libraryVersion,
            style: theme.textTheme.bodyMedium,
          ),
          Text(
            tr('Skapad: ', 'Created: ') + formatHandoverTime(_createdAt),
            style: theme.textTheme.bodyMedium,
          ),
          Text(
            tr('Klara steg: $_doneCount', 'Steps done: $_doneCount'),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Text(
            tr(
                'Bara de steg du har bockat av i guiden följer med. '
                    'Anteckningar, foton och egna steg lämnas inte över.',
                'Only the steps you have ticked off in the guide come along. '
                    'Notes, photos and own steps are not handed over.'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tr('Höj ljusstyrkan på skärmen om koden är svår att skanna.',
                'Turn up the screen brightness if the code is hard to scan.'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
