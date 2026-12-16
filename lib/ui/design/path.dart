import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'progress.dart';

/// "Stigen", the app's signature: the guide drawn as a winding path of
/// round phase medallions, from the first phase down to the shelter door.
/// The road turns green as far as the phases are done.
///
/// Nothing is ever locked: every medallion can be pressed.

/// Where a phase stands, for its medallion.
enum MedallionState {
  /// Every step ticked: green, with a check.
  done,

  /// The first phase with steps left: orange, "start here".
  current,

  /// Any other phase: a neutral key with its progress ring.
  open,
}

/// A phase as a big round key: a chunky disc with a lip, inside a ring
/// that fills with the phase's progress.
class PhaseMedallion extends StatelessWidget {
  const PhaseMedallion({
    super.key,
    required this.number,
    required this.state,
    required this.value,
    this.size = 84,
    this.pressed = false,
  });

  final int number;
  final MedallionState state;

  /// The phase's progress, 0–1, for the ring.
  final double value;
  final double size;
  final bool pressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = ShelterPalette.of(context);
    final (face, lip, fg, outline) = switch (state) {
      MedallionState.done => (
        palette.done,
        palette.doneLip,
        palette.onDone,
        null,
      ),
      MedallionState.current => (
        palette.action,
        palette.actionLip,
        palette.onAction,
        null,
      ),
      MedallionState.open => (
        scheme.surfaceContainerLow,
        palette.cardLip,
        scheme.onSurface,
        palette.cardEdge,
      ),
    };
    final disc = size * 0.76;
    final lipH = pressed ? 1.5 : size * 0.065;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final face0 = SizedBox.square(
      dimension: disc,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: face,
          shape: BoxShape.circle,
          border: outline == null ? null : Border.all(color: outline, width: 2),
        ),
        child: Center(
          child: state == MedallionState.done
              ? Icon(Icons.check_rounded, size: disc * 0.56, color: fg)
              : MediaQuery.withNoTextScaling(
                  child: Text(
                    '$number',
                    style: numeralStyle(context, size: disc * 0.46, color: fg),
                  ),
                ),
        ),
      ),
    );
    final body = SizedBox(
      width: disc,
      height: disc + size * 0.065,
      child: Stack(
        children: [
          // The lip: the same disc, darker, peeking out underneath.
          Positioned(
            left: 0,
            top: size * 0.065,
            child: SizedBox.square(
              dimension: disc,
              child: DecoratedBox(
                decoration: BoxDecoration(color: lip, shape: BoxShape.circle),
              ),
            ),
          ),
          AnimatedPositioned(
            duration: reduce ? Duration.zero : const Duration(milliseconds: 80),
            left: 0,
            top: size * 0.065 - lipH,
            child: face0,
          ),
        ],
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (state != MedallionState.done)
            ProgressRing(value: value, size: size, stroke: size * 0.075),
          Padding(
            padding: EdgeInsets.only(top: size * 0.02),
            child: body,
          ),
        ],
      ),
    );
  }
}

/// The road between two medallions: a thick rounded S-curve from [fromX]
/// at the top to [toX] at the bottom. Solid green when [walked], otherwise
/// dotted like a path not yet taken.
class PathConnector extends StatelessWidget {
  const PathConnector({
    super.key,
    required this.fromX,
    required this.toX,
    required this.walked,
    this.height = 34,
  });

  final double fromX;
  final double toX;
  final bool walked;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: _RoadPainter(
          fromX: fromX,
          toX: toX,
          color: walked ? palette.done : palette.cardEdge,
          dotted: !walked,
        ),
      ),
    );
  }
}

class _RoadPainter extends CustomPainter {
  const _RoadPainter({
    required this.fromX,
    required this.toX,
    required this.color,
    required this.dotted,
  });

  final double fromX;
  final double toX;
  final Color color;
  final bool dotted;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final path = Path()
      ..moveTo(fromX, -6)
      ..cubicTo(fromX, h * 0.55, toX, h * 0.45, toX, h + 6);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 10;
    if (!dotted) {
      canvas.drawPath(path, paint);
      return;
    }
    // Dots along the curve.
    final dot = Paint()..color = color;
    for (final m in path.computeMetrics()) {
      for (var d = 4.0; d < m.length; d += 16) {
        final p = m.getTangentForOffset(d)!.position;
        canvas.drawCircle(p, 5, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.fromX != fromX ||
      old.toX != toX ||
      old.color != color ||
      old.dotted != dotted;
}

/// The goal at the end of the path: the shelter's door in the wall, with
/// the civil defence emblem on it. Its window glows warmer the more of the
/// guide is done.
class ShelterDoor extends StatelessWidget {
  const ShelterDoor({super.key, required this.progress, this.size = 96});

  /// 0–1.
  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = ShelterPalette.of(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: progress.clamp(0, 1).toDouble()),
        duration: progressDuration(context),
        builder: (context, v, _) => CustomPaint(
          size: Size(size, size * 1.1),
          painter: _DoorPainter(
            progress: v,
            wall: scheme.surfaceContainerHigh,
            door: palette.night,
            frame: palette.cardEdge,
            done: v >= 1,
            doneColor: palette.done,
          ),
        ),
      ),
    );
  }
}

class _DoorPainter extends CustomPainter {
  const _DoorPainter({
    required this.progress,
    required this.wall,
    required this.door,
    required this.frame,
    required this.done,
    required this.doneColor,
  });

  final double progress;
  final Color wall;
  final Color door;
  final Color frame;
  final bool done;
  final Color doneColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // The glow behind the door: the light inside, growing with progress.
    final glow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              actionOrange.withValues(alpha: 0.10 + 0.35 * progress),
              actionOrange.withValues(alpha: 0),
            ],
          ).createShader(
            Rect.fromCircle(center: Offset(w / 2, h * 0.5), radius: w * 0.75),
          );
    canvas.drawCircle(Offset(w / 2, h * 0.5), w * 0.75, glow);
    // The wall arch.
    final arch = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.1, h * 0.06, w * 0.8, h * 0.94),
      topLeft: Radius.circular(w * 0.4),
      topRight: Radius.circular(w * 0.4),
      bottomLeft: const Radius.circular(6),
      bottomRight: const Radius.circular(6),
    );
    canvas.drawRRect(arch, Paint()..color = wall);
    // The heavy door, rounded at the corners like a real shelter door.
    final doorRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.24, h * 0.24, w * 0.52, h * 0.76),
      Radius.circular(w * 0.08),
    );
    canvas.drawRRect(doorRect, Paint()..color = door);
    canvas.drawRRect(
      doorRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = frame,
    );
    // The emblem: a blue triangle on an orange square.
    final s = w * 0.22;
    final emblem = Rect.fromCenter(
      center: Offset(w / 2, h * 0.47),
      width: s,
      height: s,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(emblem, Radius.circular(s * 0.12)),
      Paint()..color = shelterOrange,
    );
    final side = s * 0.66;
    final th = side * math.sqrt(3) / 2;
    final tri = Path()
      ..moveTo(emblem.center.dx - side / 2, emblem.center.dy + th / 2)
      ..lineTo(emblem.center.dx + side / 2, emblem.center.dy + th / 2)
      ..lineTo(emblem.center.dx, emblem.center.dy - th / 2)
      ..close();
    canvas.drawPath(tri, Paint()..color = shelterBlue);
    // The lever handle.
    final handle = Paint()
      ..color = done ? doneColor : actionOrange
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.62, h * 0.70),
      Offset(w * 0.68, h * 0.70),
      handle,
    );
    canvas.drawCircle(Offset(w * 0.62, h * 0.70), 4, handle);
  }

  @override
  bool shouldRepaint(_DoorPainter old) =>
      old.progress != progress ||
      old.wall != wall ||
      old.door != door ||
      old.done != done;
}
