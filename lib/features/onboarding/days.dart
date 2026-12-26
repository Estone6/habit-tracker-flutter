import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';

/// The 31 days of a month, drawn once and moved through every step: a calendar,
/// then the arc your habits share, then the sun's path through the morning.
const days = 31;

Offset onArc(Offset c, double r, double f) =>
    c + Offset(-math.cos(f * math.pi), -math.sin(f * math.pi)) * r;

/// Where the days sit on each step.
class DayLayout {
  const DayLayout({
    this.month = Offset.zero,
    this.cell = 0,
    this.arc = Offset.zero,
    this.arcR = 0,
    required this.sky,
    required this.skyR,
  });
  final Offset month, arc, sky; // centres
  final double cell, arcR, skyR;

  /// How far day [i] is from step [step] to the next. They leave as one wave.
  static double part(int i, double page, int step) {
    final lag = i / days * .35;
    return Curves.easeInOutCubic.transform(ramp(page - step, lag, lag + .65));
  }

  Offset at(int i, double page) {
    final a = part(i, page, 0), b = part(i, page, 1);
    final day = month + Offset(i % 7 - 3, i ~/ 7 - 2) * cell;
    final p = Offset.lerp(day, onArc(arc, arcR, (i + .5) / days), a)!;
    return Offset.lerp(p, onArc(sky, skyR, i / (days - 1)), b)!;
  }
}

class DaysPainter extends CustomPainter {
  DaysPainter({
    required this.layout,
    required this.page,
    required this.sun,
    this.intro = 1,
    this.from = Offset.zero,
    this.tones,
    this.held = 0,
  });
  final DayLayout layout;

  /// 0 the month, 1 the habits, 2 the morning, and anything in between.
  final double page;

  /// Where the sun is, 0 to 1 along its path.
  final double sun;

  /// The opening: one dot from [from] becomes a month, then it fills up.
  final double intro;
  final Offset from;

  /// Each day's colour on the second step.
  final List<Color>? tones;
  final double held;

  static const empty = Color(0xFFE3E3E7);

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    final middle = layout.month;
    for (var i = 0; i < days; i++) {
      final a = DayLayout.part(i, page, 0), b = DayLayout.part(i, page, 1);
      var p = layout.at(i, page), r = layout.cell * .36, c = C.habits[i ~/ 7];
      if (a < 1) {
        // Out from the middle, nearest first.
        final far = (p - middle).distance / (layout.cell * 4);
        final out = M.out.transform(
          ramp(intro, .16 + far * .1, .42 + far * .1),
        );
        final up = Curves.easeInOutCubic.transform(ramp(intro, 0, .2));
        final on = ramp(intro, .46 + i * .015, .54 + i * .015);
        p = Offset.lerp(Offset.lerp(from, middle, up)!, p, out)!;
        r *= (.8 + .2 * out) * (1 + .22 * math.sin(on * math.pi));
        final bare = Color.lerp(C.orange, empty, ramp(out, .6, 1))!;
        c = Color.lerp(bare, c, on)!;
      }
      if (a > 0) {
        r += (4.6 - r) * a;
        c = Color.lerp(c, tones?[i] ?? empty, a)!;
      }
      if (b > 0) {
        // Swells as the sun passes.
        final d = (i / (days - 1) - sun) * (days - 1);
        r += (3.4 + 2.4 * math.exp(-d * d / 5) - r) * b;
        c = Color.lerp(c, d <= 0 ? C.orange : const Color(0xFFC9CCD6), b)!;
      }
      canvas.drawCircle(p, r, fill..color = c);
    }
    final up = ramp(page, 1.35, 1.95);
    if (up == 0) return;
    final rise = M.out.transform(up);
    // Comes up over the horizon to its place.
    final p = onArc(layout.sky, layout.skyR, sun * rise);
    final r = (21 + 3 * held) * (.6 + .4 * rise);
    canvas.drawCircle(
      p,
      r * 2.6,
      Paint()
        ..shader = RadialGradient(
          colors: [
            C.orange.withValues(alpha: .32 * up),
            C.orange.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: p, radius: r * 2.6)),
    );
    canvas.drawCircle(
      p,
      r + 3,
      fill..color = Colors.white.withValues(alpha: up),
    );
    canvas.drawCircle(p, r, fill..color = C.orange.withValues(alpha: up));
  }

  @override
  bool shouldRepaint(DaysPainter o) => true;
}
