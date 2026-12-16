import 'package:material_ui/material_ui.dart';

import '../state/app_scope.dart';
import '../theme.dart';
import 'ai_status_chip.dart';

/// The top bar: the civil defence sign, the screen title in the display
/// face and the AI-status chip, on the page's own background so the
/// screen reads as one calm surface.
///
/// On a pushed screen ([showSymbol] false) the sign gives way to the
/// back button.
class ShelterAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ShelterAppBar({
    super.key,
    required this.title,
    this.showSymbol = true,
    this.backgroundColor,
    this.onSymbolTap,
    this.accentLine = false,
  });

  final String title;
  final bool showSymbol;

  /// E.g. a phase's light at the top of its pages. Defaults to the page.
  final Color? backgroundColor;

  /// Makes the sign a button that leads to Hem.
  final VoidCallback? onSymbolTap;

  /// The orange line under the bar, as on Hem in Figma.
  final bool accentLine;

  static const homeTooltip = 'Till Hem';

  @override
  Size get preferredSize =>
      const Size.fromHeight(_toolbarHeight);

  static const _toolbarHeight = 64.0;

  // AppBar defaults on a pushed screen: back button width and spacing.
  static const _backButtonWidth = kToolbarHeight;
  static const _defaultTitleSpacing = NavigationToolbar.kMiddleSpacing;
  static const _symbolWidth = 48.0;
  static const _symbolTitleSpacing = 8.0;
  static const _endPadding = 16.0;

  /// True when the title, at its drawn size, fits next to the full chip.
  /// Otherwise the chip shrinks to its dot (e.g. large system text or a
  /// long title on a small phone).
  bool _fitsWithFullChip(BuildContext context, TextStyle style) {
    final scaler = MediaQuery.textScalerOf(context);
    double width(String text, TextStyle? style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    final titleWidth = width(title, style);
    final chipWidth = width(AiStatusChip.label(AiStatusChip.currentMode(AppScope.of(context))),
            Theme.of(context).textTheme.labelMedium) +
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

  Widget _symbol() {
    const symbol = Padding(
      padding: EdgeInsets.only(left: 16),
      child: Center(child: ShelterSymbol(size: 30)),
    );
    if (onSymbolTap == null) return symbol;
    return Tooltip(
      message: homeTooltip,
      child: Semantics(
        button: true,
        child: InkWell(
          key: const ValueKey('go-home'),
          onTap: onSymbolTap,
          child: symbol,
        ),
      ),
    );
  }

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle = theme.textTheme.headlineSmall!.copyWith(
      // Pushed screens carry long titles (a phase, a document), so their
      // title is smaller; the tabs' own titles are big.
      fontSize: showSymbol ? 22 : 19,
      fontWeight: showSymbol ? FontWeight.w800 : FontWeight.w700,
      color: theme.appBarTheme.foregroundColor,
    );
    final compactChip = !_fitsWithFullChip(context, titleStyle);
    return AppBar(
      toolbarHeight: _toolbarHeight,
      backgroundColor: backgroundColor,
      shape: accentLine
          ? const Border(bottom: BorderSide(color: shelterOrange, width: 3))
          : null,
      leading: showSymbol
          ? _symbol()
          : null,
      leadingWidth: showSymbol ? _symbolWidth : null,
      titleSpacing: showSymbol ? _symbolTitleSpacing : null,
      // The title follows the system text size in full. As a last resort,
      // when it no longer fits the bar, it shrinks rather than being cut off.
      title: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(title),
      ),
      titleTextStyle: titleStyle,
      actions: [
        AiStatusChip(compact: compactChip),
        const SizedBox(width: _endPadding),
      ],
    );
  }
}

/// "Skyddsrumssymbol": a blue equilateral triangle on an orange square
/// with soft corners. The triangle never touches the edge.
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
    final frame = RRect.fromRectAndRadius(
        Offset.zero & size, Radius.circular(size.width * 0.22));
    canvas.drawRRect(frame, Paint()..color = shelterOrange);
    final side = size.width * 0.62;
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
