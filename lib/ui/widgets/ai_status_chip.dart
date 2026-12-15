import 'package:material_ui/material_ui.dart';

import '../state/app_scope.dart';
import '../state/model_status.dart';

/// "AI-lägesmärke" from Figma: which engine answers (README §5).
/// One shared widget for every top bar; it follows the shared model state.
class AiStatusChip extends StatelessWidget {
  const AiStatusChip({super.key, this.compact = false});

  /// Shows only the dot; the label stays in the tooltip and for screen
  /// readers. The top bar uses this when the title wouldn't fit.
  final bool compact;

  /// The largest text scale the label is drawn at.
  static const maxLabelScale = 1.15;

  /// The longest label, for measuring the full chip.
  static const widestLabel = 'AI på telefonen';

  /// Width of the full chip around its label: border, padding, dot and
  /// the gap between dot and label.
  static const chromeWidth = 50.0;

  /// Width of the compact chip.
  static const compactWidth = 28.0;

  /// The label's style. The top bar measures with it, so the chip's own
  /// style and padding are fixed here rather than taken from chipTheme.
  static TextStyle? labelStyle(BuildContext context) =>
      Theme.of(context).textTheme.labelSmall;

  static String label(AiMode mode) => switch (mode) {
        AiMode.none => 'Ingen AI',
        AiMode.onDevice => 'AI på telefonen',
        AiMode.online => 'Online-AI',
      };

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: listenableFor(scope),
      builder: (context, _) => _chip(context, currentMode(scope)),
    );
  }

  /// The mode to show: the switching analyzer's, else the model's.
  static AiMode currentMode(AppScope scope) =>
      scope.switching?.mode.value ?? scope.model.aiMode;

  /// What the chip depends on.
  static Listenable listenableFor(AppScope scope) => Listenable.merge([
        scope.model,
        ?scope.switching?.mode,
      ]);

  Widget _chip(BuildContext context, AiMode mode) {
    final scheme = Theme.of(context).colorScheme;
    final dot = switch (mode) {
      AiMode.none => BoxDecoration(
          color: scheme.outline,
          shape: BoxShape.circle,
        ),
      AiMode.onDevice => BoxDecoration(
          border: Border.all(color: scheme.primary, width: 1.5),
          shape: BoxShape.circle,
        ),
      AiMode.online => BoxDecoration(
          color: scheme.primary,
          shape: BoxShape.circle,
        ),
    };
    final text = label(mode);
    final dotBox = Container(width: 8, height: 8, decoration: dot);

    final Widget chip = compact
        ? Tooltip(
            message: text,
            child: Container(
              width: compactWidth,
              height: compactWidth,
              decoration: ShapeDecoration(
                shape: CircleBorder(side: BorderSide(color: scheme.outline)),
              ),
              alignment: Alignment.center,
              child: dotBox,
            ),
          )
        : MediaQuery.withClampedTextScaling(
            maxScaleFactor: maxLabelScale,
            child: Chip(
              avatar: dotBox,
              label: Text(text),
              labelStyle:
                  labelStyle(context)?.copyWith(color: scheme.onSurface),
              padding: const EdgeInsets.all(8),
              backgroundColor: scheme.surface,
              shape: const StadiumBorder(),
              side: BorderSide(color: scheme.outline),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          );
    return Semantics(
      label: 'AI-läge: $text',
      excludeSemantics: true,
      child: chip,
    );
  }
}
