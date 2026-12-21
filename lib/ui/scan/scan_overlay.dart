import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import '../format.dart';
import '../theme.dart';
import 'scan_view_state.dart';

/// The see-through panels over the live camera: coverage at the top, and
/// coaching, the top 3 guesses and start/stop at the bottom.
///
/// The panels sit on a dark scrim with white text, so they stay readable
/// over any camera image, bright or dark.
const scanScrim = Color(0xC7000000); // black at 78 %

/// "Likhet 78 %" (English: "Similarity 78%").
String similarityText(int percent) {
  final p = formatPercent(percent.clamp(0, 100));
  return tr('Likhet $p', 'Similarity $p');
}

/// The coverage line: "Hittat 3 av 22", then the items found so far as
/// ticked chips on one line that scrolls sideways. The items not seen yet
/// are left out, so the panel stays one line over the camera with the
/// whole catalog; the coaching hint names what to show next.
class ScanCoveragePanel extends StatelessWidget {
  const ScanCoveragePanel({super.key, required this.coverage});

  final List<ScanCoverageItem> coverage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final found = [
      for (final c in coverage)
        if (c.found) c
    ];
    final missing = coverage.length - found.length;
    return Container(
      key: const ValueKey('scan-coverage'),
      color: scanScrim,
      padding: const EdgeInsets.fromLTRB(12, 6, 0, 6),
      child: Semantics(
        // The left-out items, for screen readers.
        hint: missing == 0
            ? null
            : tr('Inte sedda än: ', 'Not seen yet: ') +
                [
                  for (final c in coverage)
                    if (!c.found) c.itemName
                ].join(', '),
        child: Row(
          children: [
            Text(
              tr('Hittat ${found.length} av ${coverage.length}',
                  'Found ${found.length} of ${coverage.length}'),
              key: const ValueKey('scan-coverage-count'),
              style: theme.textTheme.labelLarge?.copyWith(color: Colors.white),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 28,
                child: ListView(
                  key: const ValueKey('scan-coverage-found'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(right: 12),
                  children: [
                    for (final item in found)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: _CoverageChip(item: item),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoverageChip extends StatelessWidget {
  const _CoverageChip({required this.item});

  final ScanCoverageItem item;

  @override
  Widget build(BuildContext context) {
    final found = item.found;
    return Container(
      key: ValueKey('scan-cover-${item.itemName}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: found ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: found ? Colors.white : Colors.white70),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            found ? Icons.check : Icons.radio_button_unchecked,
            size: 16,
            color: found ? shelterBlue : Colors.white70,
            semanticLabel: found ? tr('Hittad', 'Found') : tr('Inte sedd än', 'Not seen yet'),
          ),
          const SizedBox(width: 4),
          Text(
            item.itemName,
            style: TextStyle(
              color: found ? shelterBlue : Colors.white,
              fontWeight: found ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}

/// The bottom panel: coaching, the top 3 guesses with a "checking"
/// indicator, and the start or stop button.
class ScanGuessPanel extends StatelessWidget {
  const ScanGuessPanel({
    super.key,
    required this.state,
    required this.onStart,
    required this.onStop,
  });

  final ScanViewState state;
  final VoidCallback onStart;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scanning = state.phase == ScanPhase.scanning;
    final coaching = state.coaching ??
        (scanning
            ? null
            : tr('Filma långsamt runt i rummet och visa en sak i taget.',
                'Film slowly around the room and show one thing at a time.'));
    final guesses = state.top3.take(3).toList();
    final white = theme.textTheme.bodyMedium?.copyWith(color: Colors.white);
    return Container(
      key: const ValueKey('scan-overlay'),
      decoration: const BoxDecoration(
        color: scanScrim,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (coaching != null) ...[
                Row(
                  key: const ValueKey('scan-coaching'),
                  children: [
                    const Icon(Icons.tips_and_updates_outlined,
                        color: shelterOrange, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(coaching,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(color: Colors.white)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                height: 20,
                child: Row(children: [
                  Expanded(
                    child: Text(tr('Liknar mest', 'Closest matches'),
                        style: theme.textTheme.labelLarge
                            ?.copyWith(color: Colors.white70)),
                  ),
                  if (state.checking)
                    Row(
                      key: const ValueKey('scan-checking'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white70),
                        ),
                        const SizedBox(width: 6),
                        Text(tr('Jämför …', 'Comparing …'),
                            style: theme.textTheme.labelMedium
                                ?.copyWith(color: Colors.white70)),
                      ],
                    ),
                ]),
              ),
              const SizedBox(height: 6),
              if (guesses.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                      tr('Inga träffar än.', 'No matches yet.'),
                      key: const ValueKey('scan-no-guesses'),
                      style: white),
                )
              else
                for (var i = 0; i < guesses.length; i++)
                  _GuessRow(guess: guesses[i], index: i),
              const SizedBox(height: 12),
              if (scanning)
                FilledButton.icon(
                  key: const ValueKey('scan-stop'),
                  onPressed: onStop,
                  icon: const Icon(Icons.stop),
                  label: Text(tr('Stoppa skanningen', 'Stop scanning')),
                )
              else
                FilledButton.icon(
                  key: const ValueKey('scan-start'),
                  onPressed: onStart,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(tr('Starta skanningen', 'Start scanning')),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuessRow extends StatelessWidget {
  const _GuessRow({required this.guess, required this.index});

  final ScanGuess guess;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final thumb = guess.figureThumb;
    return Padding(
      key: ValueKey('scan-guess-$index'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              width: 44,
              height: 44,
              // Library figures are mostly line drawings on white.
              color: thumb == null ? Colors.white12 : Colors.white,
              child: thumb == null
                  ? const Icon(Icons.image_outlined, color: Colors.white54)
                  : Image.memory(thumb,
                      key: ValueKey('scan-guess-thumb-$index'),
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.black45)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(guess.itemName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(color: Colors.white)),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: guess.percent.clamp(0, 100) / 100,
                    minHeight: 4,
                    color: index == 0 ? shelterOrange : Colors.white70,
                    backgroundColor: Colors.white24,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(similarityText(guess.percent),
              key: ValueKey('scan-guess-percent-$index'),
              style: theme.textTheme.bodyMedium?.copyWith(
                  color: Colors.white, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
