import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'motion.dart';
import 'theme.dart';

/// The logo: an "h" whose arch is the day's progress arc, over one habit.
/// The same shape as `logo/mark.svg`, on a 100 by 100 grid.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 40, this.t = 1});
  final double size;

  /// How much of it is drawn, 0 to 1.
  final double t;

  /// Where the dot sits, as a share of [size] from the top.
  static const dotY = .755;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _LogoPainter(t));
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.t);
  final double t;

  static final _stem = Path()
    ..moveTo(27, 20)
    ..lineTo(27, 78);
  static final _arch = Path()
    ..moveTo(27, 57)
    ..arcToPoint(const Offset(73, 57), radius: _r)
    ..lineTo(73, 78);
  static const _dot = Offset(50, 75.5);
  static const _r = Radius.circular(23);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = C.ink;
    void draw(Path p, double k) {
      if (k <= 0) return;
      final m = p.computeMetrics().first;
      canvas.drawPath(m.extractPath(0, math.max(.01, m.length * k)), pen);
    }

    // Written by hand: down the stem, over the arch, then the dot.
    draw(_stem, M.out.transform(ramp(t, 0, .4)));
    draw(_arch, Curves.easeInOutCubic.transform(ramp(t, .2, .75)));
    final k = ramp(t, .62, 1);
    if (k <= 0) return;
    canvas.drawCircle(
      _dot.translate(0, -12 * (1 - M.out.transform(k))),
      9.5 * (.6 + .4 * Curves.easeOutBack.transform(k)),
      Paint()..color = C.orange.withValues(alpha: ramp(k, 0, .3)),
    );
  }

  @override
  bool shouldRepaint(_LogoPainter o) => o.t != t;
}
