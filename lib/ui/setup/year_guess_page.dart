import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../agent/year_guess.dart';
import '../../ai/analyzer.dart';
import '../../equipment/equipment_pickers.dart';
import '../../equipment/photo_sanitizer.dart';
import '../ask/answer_view.dart';
import '../guide/source_passage_page.dart';
import '../state/app_scope.dart';
import '../widgets/info_banner.dart';
import '../widgets/shelter_app_bar.dart';
import '../widgets/source_chip.dart';
import 'profile_validation.dart';
import '../theme.dart';

/// Opens the construction-year flow and returns the chosen year, or null
/// if the user left without choosing.
Future<int?> pickYearWithGuess(BuildContext context) =>
    Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => const YearGuessPage()),
    );

abstract final class YearGuessTexts {
  static const title = 'Gissa byggåret';
  static const intro =
      'Beskriv skyddsrummet eller lägg till bilder, till exempel av dörrar, '
      'ventilation eller märkningar. Appen föreslår några årsintervall och '
      'visar vad i källorna som pekar dit. Du väljer själv.';
  static const describeHint = 'T.ex. tjock stålgasdörr, handdriven fläkt';
  static const submit = 'Föreslå byggår';
  static const loading = 'Letar i källorna …';
  static const noGuesses =
      'Hittade inget i källorna som räcker för att föreslå ett byggår. '
      'Beskriv mer eller lägg till bilder, eller ange byggåret själv.';
  static const needInput = 'Beskriv skyddsrummet eller lägg till en bild.';
  static const spans = 'Kontrollera – skiljer sig mellan årgångar';
  static const noAi =
      'AI-gissning av byggåret är inte tillgänglig just nu. Du kan ange '
      'byggåret själv eller hoppa över det och ange det senare under Mer.';
  static const manualLabel = 'Byggår';
  static const manualUse = 'Använd byggåret';
  static const skip = 'Hoppa över';
  static const pick = 'Välj det här';
  static const readError = 'Kunde inte läsa bilden.';
}

/// The flow behind "Vet inte byggåret" (Issue #10): describe or attach
/// photos, see 2–3 ranges with evidence and sources, pick one. Pops with
/// the year to save. Without an AI engine it offers manual entry.
class YearGuessPage extends StatefulWidget {
  const YearGuessPage({super.key, this.guesser, this.pickers});

  /// Replaces the guesser built from [AppScope.analyzer]. For tests.
  final YearGuesser? guesser;
  final EquipmentPickers? pickers;

  static const describeKey = Key('year-guess-describe');
  static const manualKey = Key('year-guess-manual');

  @override
  State<YearGuessPage> createState() => _YearGuessPageState();
}

class _YearGuessPageState extends State<YearGuessPage> {
  final _text = TextEditingController();
  final _manual = TextEditingController();
  final _photos = <AskPhoto>[];
  EquipmentPickers? _pickers;

  YearGuesser? _guesser;
  String? _unavailable;
  bool _checked = false;
  bool _busy = false;
  String? _error;
  String? _manualError;
  YearGuessResult? _result;

  EquipmentPickers get pickers =>
      widget.pickers ?? (_pickers ??= PluginEquipmentPickers());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_checked) return;
    _checked = true;
    final guesser =
        widget.guesser ?? YearGuesser.fromAnalyzer(AppScope.of(context).analyzer);
    _guesser = guesser;
    if (guesser == null) {
      _unavailable = YearGuessTexts.noAi;
    } else {
      guesser.availability().then((a) {
        if (!mounted || a.isAvailable) return;
        setState(() => _unavailable = a.reason ?? YearGuessTexts.noAi);
      });
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _manual.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Ta foto'),
              onTap: () => Navigator.pop(context, PhotoSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Välj från galleriet'),
              onTap: () => Navigator.pop(context, PhotoSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final raw = await pickers.pickPhoto(source);
      if (raw == null || !mounted) return;
      // EXIF and GPS are removed before the photo goes anywhere (README §8).
      final clean = await stripPhotoMetadata(raw);
      if (!mounted) return;
      setState(() => _photos.add(AskPhoto(bytes: clean, mimeType: 'image/png')));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text(YearGuessTexts.readError)),
      );
    }
  }

  Future<void> _run() async {
    final description = _text.text.trim();
    if (description.isEmpty && _photos.isEmpty) {
      setState(() => _error = YearGuessTexts.needInput);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await _guesser!.guess(description, photos: _photos);
      if (!mounted) return;
      setState(() => _result = result);
    } on AiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Något gick fel. Försök igen.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openSource(Passage p) {
    final library = AppScope.of(context).guide.content?.library;
    if (library == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            SourcePassagePage(library: library, sectionId: p.sectionId),
      ),
    );
  }

  void _useManual() {
    final text = _manual.text;
    final error = validateConstructionYear(text);
    if (error != null || text.trim().isEmpty) {
      setState(() => _manualError = error ??
          'Ange byggåret med fyra siffror, '
              'mellan $firstConstructionYear och ${DateTime.now().year}.');
      return;
    }
    Navigator.of(context).pop(int.parse(text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final children = <Widget>[
      if (_unavailable != null) ...[
        InfoBanner(_unavailable!),
        const SizedBox(height: 16),
        ..._manualEntry(),
      ] else ...[
        Text(YearGuessTexts.intro, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 16),
        TextField(
          key: YearGuessPage.describeKey,
          controller: _text,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Beskrivning',
            hintText: YearGuessTexts.describeHint,
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 12),
        _PhotoRow(
          photos: _photos,
          onAdd: _busy ? null : _attach,
          onRemove: (i) => setState(() => _photos.removeAt(i)),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ],
        const SizedBox(height: 16),
        // Asks the AI, so it is violet like everything AI.
        FilledButton.icon(
          style: aiFilledButtonStyle(context),
          onPressed: _busy ? null : _run,
          icon: const Icon(Icons.auto_awesome_outlined),
          label: const Text(YearGuessTexts.submit),
        ),
        if (_busy) ...[
          const SizedBox(height: 24),
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 8),
          Center(child: Text(YearGuessTexts.loading)),
        ],
        if (_result != null) ..._resultViews(),
      ],
    ];
    return Scaffold(
      appBar: const ShelterAppBar(title: YearGuessTexts.title, showSymbol: false),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: children),
      ),
    );
  }

  List<Widget> _manualEntry() => [
    TextField(
      key: YearGuessPage.manualKey,
      controller: _manual,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      decoration: InputDecoration(
        labelText: YearGuessTexts.manualLabel,
        hintText: 'T.ex. 1972',
        errorText: _manualError,
      ),
      onSubmitted: (_) => _useManual(),
    ),
    const SizedBox(height: 12),
    FilledButton(
      onPressed: _useManual,
      child: const Text(YearGuessTexts.manualUse),
    ),
    const SizedBox(height: 8),
    TextButton(
      onPressed: () => Navigator.of(context).pop(),
      child: const Text(YearGuessTexts.skip),
    ),
  ];

  List<Widget> _resultViews() {
    final result = _result!;
    if (result.guesses.isEmpty) {
      return [
        const SizedBox(height: 16),
        const InfoBanner(YearGuessTexts.noGuesses),
      ];
    }
    return [
      const SizedBox(height: 24),
      Text(
        'Förslag',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 4),
      Text(
        'Bibliotek ${result.libraryVersion}. Förslagen är gissningar, '
        'inte ett besked.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      for (final g in result.guesses) ...[
        const SizedBox(height: 12),
        YearGuessCard(
          guess: g,
          onOpen: _openSource,
          onPick: () => Navigator.of(context).pop(g.suggestedYear),
        ),
      ],
    ];
  }
}

/// One suggested range.
class YearGuessCard extends StatelessWidget {
  const YearGuessCard({
    super.key,
    required this.guess,
    required this.onOpen,
    required this.onPick,
  });

  final YearRangeGuess guess;
  final PassageOpener onOpen;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sets = guess.ruleSets.map((s) => s.name).join(' · ');
    // An AI suggestion: violet frame, like every AI text in the app.
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.tertiary, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${guess.from}–${guess.to}',
                    style: theme.textTheme.headlineMedium,
                  ),
                ),
                Chip(
                  label: Text(guess.level.label),
                  labelStyle: theme.textTheme.labelLarge
                      ?.copyWith(color: scheme.onTertiaryContainer),
                  backgroundColor: scheme.tertiaryContainer,
                  side: BorderSide(color: scheme.tertiary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(guess.evidence, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final p in guess.citations)
                  SourceChip(
                    label: passageChipLabel(p),
                    onPressed: () => onOpen(p),
                  ),
              ],
            ),
            if (sets.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Regelverk: $sets',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (guess.spansRuleSets) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.warning_amber_outlined,
                      size: 20, color: scheme.onSurface),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      YearGuessTexts.spans,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: onPick,
                child: Text('${YearGuessTexts.pick} (${guess.suggestedYear})'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoRow extends StatelessWidget {
  const _PhotoRow({
    required this.photos,
    required this.onAdd,
    required this.onRemove,
  });

  final List<AskPhoto> photos;
  final VoidCallback? onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (i, p) in photos.indexed)
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(
                  p.bytes,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(
                    width: 64,
                    height: 64,
                    child: Icon(Icons.image_outlined),
                  ),
                ),
              ),
              Positioned(
                top: -8,
                right: -8,
                child: IconButton(
                  tooltip: 'Ta bort bilden',
                  iconSize: 16,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onRemove(i),
                  icon: const Icon(Icons.cancel),
                ),
              ),
            ],
          ),
        OutlinedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: const Text('Lägg till bild'),
        ),
      ],
    );
  }
}
