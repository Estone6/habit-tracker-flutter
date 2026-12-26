import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

typedef Slice = ({String id, String emoji, Color color, double done});

/// The day at a glance. Every habit owns a slice of the arc in its own colour.
/// [collapse] 0 is the full arc, 1 flattens it into a slim bar.
class DayArc extends StatefulWidget {
  const DayArc({
    super.key,
    required this.slices,
    required this.caption,
    required this.collapse,
    required this.tint,
    required this.day,
  });
  final List<Slice> slices;
  final String caption;
  final double collapse;
  final Color tint;
  final DateTime day;

  static const tall = 236.0, slim = 78.0;
  @override
  State<DayArc> createState() => _DayArcState();
}

class _DayArcState extends State<DayArc> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier(0.0);
  final _shown = <String, double>{}, _pulse = <String, double>{};
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  double _event = 0; // when something last changed
  bool _still = false;

  void _tick(Duration e) {
    final dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = e;
    var settled = true;
    for (final s in widget.slices) {
      final now = _shown[s.id] ?? 0;
      final near = (s.done - now).abs() < .002;
      _shown[s.id] = near
          ? s.done
          : now + (s.done - now) * (1 - math.exp(-dt * 9));
      settled &= near;
    }
    _time.value += dt;
    // Nothing left to show, so stop drawing until the next change.
    if (settled && _time.value - _event > 3) _ticker.stop();
  }

  void _wake() {
    _event = _time.value;
    if (_still || _ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  /// How lively the ticks and icons are: a swell after a change, then calm.
  double _life(double t) {
    final age = t - _event;
    return _still ? 0 : ramp(age, 0, .25) * math.exp(-age * 1.8);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = calm(context);
    _still ? _ticker.stop() : _wake();
  }

  @override
  void didUpdateWidget(DayArc old) {
    super.didUpdateWidget(old);
    final before = {for (final s in old.slices) s.id: s.done};
    final sameDay = old.day == widget.day;
    var changed = before.length != widget.slices.length;
    for (final s in widget.slices) {
      changed |= s.done != before[s.id];
      // Rings are for something you just logged, not for looking around.
      if (sameDay && s.done > (before[s.id] ?? 1)) _pulse[s.id] = _time.value;
    }
    if (changed) _wake();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final w = box.maxWidth, k = Curves.easeInOut.transform(widget.collapse);
      double mix(double a, double b) => a + (b - a) * k;
      final r = math.min(126.0, w / 2 - 46), c = Offset(w / 2, 186);
      return AnimatedContainer(
        duration: M.base,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: softShadow,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(Colors.white, widget.tint, .2)!, Colors.white],
          ),
        ),
        child: AnimatedBuilder(
          animation: _time,
          builder: (_, __) {
            final t = _still ? 99.0 : _time.value, n = widget.slices.length;
            double shown(Slice s) => _still ? s.done : _shown[s.id] ?? 0;
            final total = n == 0
                ? 0.0
                : widget.slices.fold(0.0, (a, s) => a + shown(s)) / n;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _ArcPainter(
                      [for (final s in widget.slices) (s.color, shown(s))],
                      [
                        for (final s in widget.slices)
                          t - (_pulse[s.id] ?? -99),
                      ],
                      t,
                      _life(t),
                      k,
                      c,
                      r,
                    ),
                  ),
                ),
                if (k < .6)
                  for (final (i, s) in widget.slices.indexed)
                    if (n <= 9) _face(i, s, n, t, c, r + 25, 1 - k / .6),
                Positioned(
                  left: mix(w / 2, 20),
                  top: mix(142, 39),
                  child: FractionalTranslation(
                    translation: Offset(mix(-.5, 0), -.5),
                    child: Text(
                      '${(total * 100).round()}%',
                      textScaler: TextScaler.noScaling,
                      style: T.number.copyWith(
                        fontSize: mix(54, 28),
                        letterSpacing: -1.5,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: mix(w / 2, 112),
                  top: mix(192, 25),
                  child: FractionalTranslation(
                    translation: Offset(mix(-.5, 0), -.5),
                    // Fades while the number passes it.
                    child: Opacity(
                      opacity: ((k - .5).abs() * 4 - 1).clamp(0.0, 1.0),
                      child: Text(
                        widget.caption,
                        textScaler: MediaQuery.textScalerOf(
                          context,
                        ).clamp(maxScaleFactor: 1.2),
                        style: T.small.copyWith(color: C.ink),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    },
  );

  Widget _face(int i, Slice s, int n, double t, Offset c, double r, double o) {
    final a = math.pi + (i + .5) / n * math.pi;
    final age = t - (_pulse[s.id] ?? -99), full = s.done >= 1;
    final pop = math.exp(-age * 4) * math.sin(age * 13) * .7;
    final come = M.out.transform(ramp(t, .1 + i * .04, .5 + i * .04));
    final bob = full ? math.sin(t * 4.4 + i * 1.7) * 2.6 * _life(t) : 0.0;
    return Positioned(
      left: c.dx + math.cos(a) * r - 20,
      top: c.dy + math.sin(a) * r - 20 + bob,
      width: 40,
      height: 40,
      child: Opacity(
        opacity: o * come * (full ? 1 : .42),
        child: Transform.scale(
          scale: (.8 + .2 * come) * ((full ? 1.1 : .86) + pop),
          child: Center(child: Emoji(s.emoji, 25)),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(
    this.slices,
    this.ages,
    this.t,
    this.life,
    this.k,
    this.c,
    this.r,
  );
  final List<(Color, double)> slices;
  final List<double> ages;
  final double t, life, k, r;
  final Offset c;

  @override
  void paint(Canvas canvas, Size size) {
    const ticks = 50;
    final n = slices.length, x0 = 114.0, x1 = size.width - 22;
    for (var i = 0; i < ticks; i++) {
      final f = (i + .5) / ticks, a = math.pi + f * math.pi;
      var color = const Color(0xFFD5D5DA), extra = 0.0;
      if (n > 0) {
        final s = math.min(n - 1, (f * n).floor()), local = f * n - s;
        final lit = slices[s].$2 > .01 && local <= slices[s].$2 + .02;
        if (lit) {
          color = slices[s].$1;
          extra = 1.4 + 2.4 * life * math.sin(t * 5 - f * 16);
        }
        // Rings travel out from a habit you just logged.
        for (final (j, age) in ages.indexed) {
          if (age > 2) continue;
          final d = (f - (j + .5) / n).abs() - age * .75;
          extra += 13 * math.exp(-d * d / .0025) * math.exp(-age * 2.2);
        }
      }
      final grow = M.out.transform(ramp(t, f * .25, .4 + f * .25));
      final dir = Offset(math.cos(a), math.sin(a));
      final arc = c + dir * r, line = Offset(x0 + (x1 - x0) * f, 52);
      final p = Offset.lerp(arc, line, k)!;
      final u = Offset.lerp(dir, const Offset(0, -1), k)!;
      final half = (6 - 1.5 * k) * grow;
      canvas.drawLine(
        p - u * half,
        p + u * (half + extra * (1 - k * .6) * grow),
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = (4.2 - 1.2 * k) * math.min(1, grow)
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_ArcPainter o) => true;
}
