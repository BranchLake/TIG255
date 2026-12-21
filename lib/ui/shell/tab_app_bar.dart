import 'package:material_ui/material_ui.dart';

import '../motion/fade_through.dart';
import '../motion/motion.dart';
import '../motion/reduced_motion.dart';
import '../widgets/shelter_app_bar.dart';

/// The shell's [ShelterAppBar], whose title cross-fades when the tab
/// changes.
///
/// For the length of the fade, the bar of the old tab lies on top of the
/// new one and fades out. Both bars are opaque and alike except for the
/// title, so only the title appears to change. The old bar takes no taps
/// and is hidden from screen readers.
///
/// A new [title] on the same tab (e.g. after a language change) is
/// shown at once. With reduced motion every change is instant.
class TabAppBar extends StatefulWidget implements PreferredSizeWidget {
  const TabAppBar({super.key, required this.tabIndex, required this.title});

  /// The selected tab. The title fades only when this changes.
  final int tabIndex;
  final String title;

  @override
  Size get preferredSize => ShelterAppBar(title: title).preferredSize;

  @override
  State<TabAppBar> createState() => _TabAppBarState();
}

class _TabAppBarState extends State<TabAppBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: FadeThroughIndexedStack.defaultDuration,
  )..addStatusListener((status) {
      if (status.isCompleted) setState(() => _previousTitle = null);
    });
  late final Animation<double> _outgoing = ReverseAnimation(
      CurvedAnimation(parent: _controller, curve: Motion.enter));

  /// The title of the tab being left, while it fades out.
  String? _previousTitle;

  @override
  void didUpdateWidget(TabAppBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tabIndex == oldWidget.tabIndex ||
        widget.title == oldWidget.title) {
      return;
    }
    if (reduceMotion(context)) {
      _controller.value = 1;
      _previousTitle = null;
      return;
    }
    _previousTitle = oldWidget.title;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final previous = _previousTitle;
    return Stack(
      children: [
        ShelterAppBar(title: widget.title),
        if (previous != null)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: FadeTransition(
                  opacity: _outgoing,
                  child: ShelterAppBar(title: previous),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
