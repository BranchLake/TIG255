import 'package:material_ui/material_ui.dart';

import '../../ai/ai_mode_settings.dart';
import '../../language.dart';
import '../motion/haptics.dart';
import '../state/app_scope.dart';
import '../state/model_status.dart';
import 'ai_mode_picker.dart';

/// "AI-lägesmärke" from Figma: which engine answers (README §5).
/// One shared widget for every top bar; it follows the shared model state.
/// Tapping it opens the [AiModePicker].
class AiStatusChip extends StatelessWidget {
  const AiStatusChip({super.key, this.compact = false});

  /// Shows only the dot; the label stays in the tooltip and for screen
  /// readers. The top bar uses this when the title wouldn't fit.
  final bool compact;

  /// The largest text scale the label is drawn at.
  static const maxLabelScale = 1.15;

  /// The longest label, for measuring the full chip.
  static String get widestLabel => label(AiMode.onDevice);

  /// Width of the full chip around its label: border, padding, dot and
  /// the gap between dot and label.
  static const chromeWidth = 50.0;

  /// Width of the compact chip's circle. The compact chip itself is a
  /// [tapTarget] square; the top bar gives it the room.
  static const compactWidth = 28.0;

  /// Tap target around the chip (Material minimum).
  static const tapTarget = 48.0;

  /// What screen readers say a double tap does.
  static String get tapHint => tr('byta AI-läge', 'change AI mode');

  static String label(AiMode mode) => switch (mode) {
        AiMode.none => tr('Ingen AI', 'No AI'),
        AiMode.onDevice => tr('AI på telefonen', 'AI on the phone'),
        AiMode.online => tr('Online-AI', 'Online AI'),
      };

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: listenableFor(scope),
      builder: (context, _) => _chip(context, currentMode(scope)),
    );
  }

  /// The mode to show: the switching analyzer's, else the model's
  /// (unless the user has turned AI off).
  static AiMode currentMode(AppScope scope) {
    final switching = scope.switching;
    if (switching != null) return switching.mode.value;
    return AiModePicker.settingsOf(scope).preference.value ==
            AiModePreference.none
        ? AiMode.none
        : scope.model.aiMode;
  }

  /// What the chip depends on.
  static Listenable listenableFor(AppScope scope) => Listenable.merge([
        scope.model,
        ?scope.switching?.mode,
        AiModePicker.settingsOf(scope).preference,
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

    void open() => AiModePicker.show(context);

    // A tap anywhere in the touch target: a light tick, then the picker.
    void tap() {
      Haptics.selection();
      open();
    }

    final Widget chip = compact
        ? Tooltip(
            message: text,
            child: SizedBox.square(
              dimension: tapTarget,
              child: _TapStrip(
                shape: const CircleBorder(),
                onTap: tap,
                chip: Container(
                  width: compactWidth,
                  height: compactWidth,
                  decoration: ShapeDecoration(
                    shape: CircleBorder(
                      side: BorderSide(color: scheme.outline),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: dotBox,
                ),
              ),
            ),
          )
        : MediaQuery.withClampedTextScaling(
            maxScaleFactor: maxLabelScale,
            // The whole 48 dp high strip around the chip takes the tap;
            // the ripple stays inside the chip.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: tapTarget),
              child: _TapStrip(
                shape: const StadiumBorder(),
                widthFactor: 1,
                onTap: tap,
                chip: Chip(
                  avatar: dotBox,
                  label: Text(text),
                  labelStyle: Theme.of(context).textTheme.labelMedium,
                  shape: const StadiumBorder(),
                  side: BorderSide(color: scheme.outline),
                  // See-through, so the ripple shows.
                  backgroundColor: Colors.transparent,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          );
    return Semantics(
      label: tr('AI-läge: $text', 'AI mode: $text'),
      button: true,
      onTapHint: tapHint,
      onTap: open,
      excludeSemantics: true,
      child: chip,
    );
  }
}

/// The chip's touch target: one [InkWell] fills it, so a tap anywhere in
/// it gives a ripple and opens the picker once. The ripple and the press
/// highlight are clipped to [shape] around [chip], not to the whole
/// target.
class _TapStrip extends StatefulWidget {
  const _TapStrip({
    required this.shape,
    required this.onTap,
    required this.chip,
    this.widthFactor,
  });

  final ShapeBorder shape;
  final VoidCallback onTap;
  final Widget chip;

  /// Passed to the [Center] around [chip].
  final double? widthFactor;

  @override
  State<_TapStrip> createState() => _TapStripState();
}

class _TapStripState extends State<_TapStrip> {
  final _chipKey = GlobalKey();

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: _ChipInkWell(
          chipKey: _chipKey,
          customBorder: widget.shape,
          onTap: widget.onTap,
          child: Center(
            widthFactor: widget.widthFactor,
            child: KeyedSubtree(key: _chipKey, child: widget.chip),
          ),
        ),
      );
}

/// An [InkWell] whose ink is drawn over the chip only, as
/// [NavigationBar] does for its indicator.
class _ChipInkWell extends InkWell {
  const _ChipInkWell({
    required this.chipKey,
    super.customBorder,
    super.onTap,
    super.child,
  });

  final GlobalKey chipKey;

  @override
  RectCallback? getRectCallback(RenderBox referenceBox) => () {
        final chipBox = chipKey.currentContext?.findRenderObject();
        if (chipBox is! RenderBox || !chipBox.hasSize) {
          return Offset.zero & referenceBox.size;
        }
        final topLeft =
            referenceBox.globalToLocal(chipBox.localToGlobal(Offset.zero));
        return topLeft & chipBox.size;
      };
}
