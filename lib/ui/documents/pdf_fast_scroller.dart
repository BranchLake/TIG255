import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import 'pdf_page_navigator.dart';
import 'pdf_pager.dart';

/// A fast-scroll handle on the right edge of the reader, like the one in
/// Android file lists: a tab on a thin track, placed by where the view is in
/// the document. Drag it and the document follows at once, page by page, so
/// the whole PDF is one thumb-length; a bubble shows "Sida 42 av 180".
///
/// Lies over the viewer in a [Stack]. Only the handle takes touches, so
/// pinch zoom and scrolling work everywhere else. Always shown (it does not
/// fade), once the document has at least [minPages] pages.
class PdfFastScroller extends StatefulWidget {
  const PdfFastScroller({super.key, required this.pager});

  final PdfPager pager;

  /// Fewer pages than this, and there is no handle.
  static const minPages = 4;

  /// The touch area of the handle. The tab drawn inside is smaller.
  static const hitWidth = 48.0;
  static const hitHeight = 64.0;

  /// Space above and below the track.
  static const trackMargin = 8.0;

  /// The semantics label of the handle.
  static String get semanticsLabel =>
      tr('Snabbläddring', 'Fast scroll');

  @override
  State<PdfFastScroller> createState() => _PdfFastScrollerState();
}

class _PdfFastScrollerState extends State<PdfFastScroller> {
  /// Where the handle is while it is dragged (0–1); null when idle.
  double? _dragFraction;
  double _dragStartFraction = 0;
  double _dragStartY = 0;
  int? _dragPage;

  PdfPager get _pager => widget.pager;

  void _start(DragStartDetails details) {
    HapticFeedback.selectionClick();
    setState(() {
      _dragStartFraction = _pager.progress;
      _dragStartY = details.globalPosition.dy;
      _dragFraction = _dragStartFraction;
      _dragPage = _pager.page;
    });
  }

  void _update(DragUpdateDetails details, double travel, int count) {
    if (travel <= 0) return;
    final fraction = (_dragStartFraction +
            (details.globalPosition.dy - _dragStartY) / travel)
        .clamp(0.0, 1.0);
    final page = pageAtFraction(fraction, count);
    setState(() {
      _dragFraction = fraction;
      if (page != _dragPage) {
        _dragPage = page;
        _pager.jumpToPage(page);
      }
    });
  }

  void _end() => setState(() {
        _dragFraction = null;
        _dragPage = null;
      });

  void _step(int delta, int count) {
    final page = (_pager.page + delta).clamp(1, count);
    if (page != _pager.page) _pager.jumpToPage(page);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _pager.changes,
      builder: (context, _) {
        final count = _pager.pageCount;
        if (count == null || count < PdfFastScroller.minPages) {
          return const SizedBox.shrink();
        }
        return LayoutBuilder(
          builder: (context, constraints) =>
              _scroller(context, constraints.maxHeight, count),
        );
      },
    );
  }

  Widget _scroller(BuildContext context, double height, int count) {
    final scheme = Theme.of(context).colorScheme;
    final dragging = _dragFraction != null;
    final travel = height -
        PdfFastScroller.hitHeight -
        2 * PdfFastScroller.trackMargin;
    final fraction = _dragFraction ?? _pager.progress;
    final top = PdfFastScroller.trackMargin +
        (travel > 0 ? fraction.clamp(0.0, 1.0) * travel : 0);
    final page = _dragPage ?? _pager.page;
    final label = pageIndicatorLabel(page, count);

    const bubbleHeight = 40.0;
    final bubbleTop = (top + PdfFastScroller.hitHeight / 2 - bubbleHeight / 2)
        .clamp(0.0, height > bubbleHeight ? height - bubbleHeight : 0.0);

    return Stack(
      children: [
        // The track: drawn only, so it never takes a touch from the page.
        Positioned(
          right: 4,
          top: PdfFastScroller.trackMargin,
          bottom: PdfFastScroller.trackMargin,
          child: IgnorePointer(
            child: Container(
              width: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
        // Keyed, so the bubble coming and going never rebuilds the handle
        // (that would cancel the drag).
        Positioned(
          key: const ValueKey('fast-scroll-handle-slot'),
          right: 0,
          top: top,
          width: PdfFastScroller.hitWidth,
          height: PdfFastScroller.hitHeight,
          child: Semantics(
            slider: true,
            label: PdfFastScroller.semanticsLabel,
            value: label,
            hint: tr('Dra uppåt eller nedåt för att bläddra snabbt',
                'Drag up or down to scroll quickly'),
            increasedValue: pageIndicatorLabel((page + 1).clamp(1, count), count),
            decreasedValue: pageIndicatorLabel((page - 1).clamp(1, count), count),
            onIncrease: () => _step(1, count),
            onDecrease: () => _step(-1, count),
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey('fast-scroll-handle'),
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: _start,
              onVerticalDragUpdate: (d) => _update(d, travel, count),
              onVerticalDragEnd: (_) => _end(),
              onVerticalDragCancel: _end,
              child: Align(
                alignment: Alignment.centerRight,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: dragging ? 36 : 28,
                  height: dragging ? 60 : 52,
                  decoration: BoxDecoration(
                    color: dragging ? scheme.primary : scheme.primaryContainer,
                    borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(16)),
                    border: Border.all(
                      color: dragging ? scheme.primary : scheme.outline,
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: scheme.shadow.withValues(alpha: 0.25),
                        blurRadius: dragging ? 8 : 3,
                        offset: const Offset(-1, 1),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.unfold_more,
                    size: 20,
                    color: dragging
                        ? scheme.onPrimary
                        : scheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (dragging)
          Positioned(
            right: PdfFastScroller.hitWidth,
            top: bubbleTop,
            child: IgnorePointer(
              child: Material(
                key: const ValueKey('fast-scroll-bubble'),
                color: scheme.inverseSurface,
                elevation: 4,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: bubbleHeight,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: scheme.onInverseSurface,
                        ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
