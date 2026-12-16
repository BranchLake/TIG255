import 'package:material_ui/material_ui.dart';

import '../state/app_scope.dart';
import '../theme.dart';
import 'ai_status_chip.dart';

/// "Toppfält" from Figma: the civil defence sign, the screen title, the
/// AI-status chip and an orange line underneath.
///
/// On a pushed screen ([showSymbol] false) the sign gives way to the
/// back button.
class ShelterAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ShelterAppBar({super.key, required this.title, this.showSymbol = true});

  final String title;
  final bool showSymbol;

  static const _lineHeight = 4.0;

  /// The largest text scale the title is drawn at.
  static const maxTitleScale = 1.3;

  @override
  Size get preferredSize =>
      const Size.fromHeight(kToolbarHeight + _lineHeight);

  // AppBar defaults on a pushed screen: back button width and spacing.
  static const _backButtonWidth = kToolbarHeight;
  static const _defaultTitleSpacing = NavigationToolbar.kMiddleSpacing;
  static const _symbolWidth = 48.0;
  static const _symbolTitleSpacing = 8.0;
  static const _endPadding = 16.0;

  /// The compact chip is a 48 dp tap target. It takes the end padding and
  /// 2 dp of the gap on each side of the title (4 dp in all), so the title
  /// keeps the room it had next to the 28 dp circle.
  static const _compactSpacingLoss =
      (AiStatusChip.tapTarget - AiStatusChip.compactWidth - _endPadding) / 2;

  /// True when the title, at its drawn size, fits next to the full chip.
  /// Otherwise the chip shrinks to its dot (e.g. large system text or a
  /// long title on a small phone).
  bool _fitsWithFullChip(BuildContext context, TextStyle style) {
    final scaler = MediaQuery.textScalerOf(context);
    double width(String text, TextStyle? style, double maxScale) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler.clamp(maxScaleFactor: maxScale),
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    final titleWidth = width(title, style, maxTitleScale);
    final chipWidth = width(AiStatusChip.label(AiStatusChip.currentMode(AppScope.of(context))),
            Theme.of(context).textTheme.labelMedium, AiStatusChip.maxLabelScale) +
        AiStatusChip.chromeWidth;
    final leading = showSymbol
        ? _symbolWidth + 2 * _symbolTitleSpacing
        : _backButtonWidth + 2 * _defaultTitleSpacing;
    final available = MediaQuery.sizeOf(context).width -
        leading -
        chipWidth -
        _endPadding;
    return titleWidth <= available;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AiStatusChip.listenableFor(AppScope.of(context)),
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final titleStyle = Theme.of(context)
        .textTheme
        .titleLarge!
        .copyWith(fontWeight: FontWeight.bold);
    final compactChip = !_fitsWithFullChip(context, titleStyle);
    return AppBar(
      leading: showSymbol
          ? const Padding(
              padding: EdgeInsets.only(left: 16),
              child: Center(child: ShelterSymbol(size: 24)),
            )
          : null,
      leadingWidth: showSymbol ? _symbolWidth : null,
      titleSpacing:
          (showSymbol ? _symbolTitleSpacing : _defaultTitleSpacing) -
          (compactChip ? _compactSpacingLoss : 0),
      // The title grows with the system text size up to a limit. As a last
      // resort it shrinks rather than being cut off.
      title: MediaQuery.withClampedTextScaling(
        maxScaleFactor: maxTitleScale,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(title),
        ),
      ),
      titleTextStyle: titleStyle,
      actions: [
        AiStatusChip(compact: compactChip),
        if (!compactChip) const SizedBox(width: _endPadding),
      ],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(_lineHeight),
        child: ColoredBox(
          color: shelterOrange,
          child: SizedBox(height: _lineHeight, width: double.infinity),
        ),
      ),
    );
  }
}

/// "Skyddsrumssymbol": a blue equilateral triangle on an orange square.
/// The triangle never touches the edge.
class ShelterSymbol extends StatelessWidget {
  const ShelterSymbol({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: const _ShelterSymbolPainter(),
      ),
    );
  }
}

class _ShelterSymbolPainter extends CustomPainter {
  const _ShelterSymbolPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = shelterOrange);
    final side = size.width * 0.7;
    final height = side * 0.8660254; // sqrt(3) / 2
    final left = (size.width - side) / 2;
    final top = (size.height - height) / 2;
    final path = Path()
      ..moveTo(left, top + height)
      ..lineTo(left + side, top + height)
      ..lineTo(left + side / 2, top)
      ..close();
    canvas.drawPath(path, Paint()..color = shelterBlue);
  }

  @override
  bool shouldRepaint(_ShelterSymbolPainter oldDelegate) => false;
}
