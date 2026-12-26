import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';

/// Dot: the dot from the logo, awake. Holds how it moves and feels right now.
class Dot {
  Offset at = Offset.zero, speed = Offset.zero;
  double r = 14, rSpeed = 0;

  /// Squash. Above zero is wide and flat, below is tall and thin.
  double squash = 0, squashSpeed = 0;
  Offset look = Offset.zero;

  /// 0 is content, 1 is delighted.
  double joy = .3;

  /// How far the eyes have opened, 0 to 1. Blinking closes them.
  double awake = 0, blink = 0;

  /// Eyes gently closed, for breathing.
  double rest = 0;
  bool held = false;
  double _cheer = 0, _untilBlink = 1.6;

  void poke([double how = 1]) {
    squashSpeed += 7 * how;
    cheer(.9);
  }

  void cheer(double seconds) => _cheer = math.max(_cheer, seconds);

  void hop(double height) => speed += Offset(0, -height);

  /// Moves everything on by [dt] towards [home] and [size]. Springs all the
  /// way, so it can be grabbed, thrown or sent elsewhere at any moment.
  void tick(
    double dt, {
    required Offset home,
    required double size,
    required Offset gaze,
    bool resting = false,
  }) {
    if (!held) {
      speed += ((home - at) * 130 - speed * 13) * dt;
      at += speed * dt;
    }
    rSpeed += ((size - r) * 120 - rSpeed * 15) * dt;
    r += rSpeed * dt;
    squashSpeed += (-squash * 420 - squashSpeed * 11) * dt;
    squash = (squash + squashSpeed * dt).clamp(-.35, .35);
    double ease(double from, double to, double rate) =>
        from + (to - from) * (1 - math.exp(-dt * rate));
    look = Offset(ease(look.dx, gaze.dx, 9), ease(look.dy, gaze.dy, 9));
    _cheer = math.max(0, _cheer - dt);
    joy = ease(joy, _cheer > 0 ? 1 : .3, 12);
    rest = ease(rest, resting ? 1 : 0, 7);
    _untilBlink -= dt;
    blink = math.sin(ramp(-_untilBlink, 0, .16) * math.pi);
    if (_untilBlink < -.16) _untilBlink = 2.2 + (at.dx + r * 7) % 2.4;
  }
}

class DotPainter extends CustomPainter {
  DotPainter(this.dot, {super.repaint});
  final Dot dot;

  static const _light = Color(0xFFFF9A5F), _deep = Color(0xFFFF6A2B);

  @override
  void paint(Canvas canvas, Size size) {
    final d = dot, r = d.r;
    canvas.drawOval(
      Rect.fromCenter(
        center: d.at + Offset(0, r * 1.22),
        width: r * 1.3 * (1 + d.squash),
        height: r * .2,
      ),
      Paint()
        ..color = const Color(0x1F8A3A12)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .09 + .1),
    );
    canvas
      ..save()
      ..translate(d.at.dx, d.at.dy);
    // Stretches the way it is flying.
    final pull = math.min(d.speed.distance / 5200, .24),
        way = d.speed.direction;
    canvas
      ..rotate(way)
      ..scale(1 + pull, 1 / (1 + pull))
      ..rotate(-way)
      ..scale(1 + d.squash, 1 - d.squash);
    final box = Rect.fromCircle(center: Offset.zero, radius: r);
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.35, -.45),
          radius: 1.15,
          // The logo's flat orange until it wakes up.
          colors: [
            Color.lerp(C.orange, _light, d.awake)!,
            Color.lerp(C.orange, _deep, d.awake)!,
          ],
        ).createShader(box),
    );
    if (d.awake > 0) _face(canvas, r);
    canvas.restore();
  }

  void _face(Canvas canvas, double r) {
    final d = dot, open = d.awake;
    canvas
      ..scale(r)
      ..translate(d.look.dx * .17, d.look.dy * .15 - .02);
    final ink = Paint()..color = C.ink.withValues(alpha: ramp(open, 0, .4));
    final line = Paint()
      ..color = ink.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = .062
      ..strokeCap = StrokeCap.round;
    final happy = ramp(d.joy, .72, .95), shut = math.max(happy, d.rest);
    for (final side in [-1.0, 1.0]) {
      final x = side * .3;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(side * .52, .2), width: .2, height: .13),
        Paint()..color = Color.fromRGBO(255, 214, 190, .55 * open),
      );
      if (shut > .5) {
        // Smiling eyes curve up, resting eyes curve down.
        final bend = happy > d.rest ? -.13 : .1;
        canvas.drawPath(
          Path()
            ..moveTo(x - .1, -.06)
            ..quadraticBezierTo(x, -.06 + bend * 1.5, x + .1, -.06),
          line,
        );
        continue;
      }
      final tall = .3 * open * (1 - d.blink) * (1 - shut) + .035;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, -.08), width: .19, height: tall),
        ink,
      );
      if (tall > .15) {
        canvas.drawCircle(
          Offset(x + .035, -.14),
          .034,
          Paint()..color = Colors.white.withValues(alpha: open),
        );
      }
    }
    // One mouth: a small smile that opens into a laugh.
    final wide = .13 + .07 * d.joy, laugh = ramp(d.joy, .45, 1) * (1 - d.rest);
    final mouth = Path()
      ..moveTo(-wide, .18)
      ..quadraticBezierTo(0, .22 + .12 * open + .22 * laugh, wide, .18);
    if (laugh > .05) {
      canvas.drawPath(
        Path.from(mouth)..quadraticBezierTo(0, .18 + .05 * laugh, -wide, .18),
        ink,
      );
    }
    canvas.drawPath(mouth, line);
  }

  @override
  bool shouldRepaint(DotPainter o) => true;
}
