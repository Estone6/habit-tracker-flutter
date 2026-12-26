import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/motion.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'habit_detail.dart';

/// Tap the ring to log, tap the card to open it, swipe left to remove.
class HabitCard extends StatefulWidget {
  const HabitCard({
    super.key,
    required this.habit,
    required this.day,
    required this.onBump,
  });
  final Habit habit;
  final DateTime day;
  final VoidCallback onBump;
  @override
  State<HabitCard> createState() => _HabitCardState();
}

class _HabitCardState extends State<HabitCard> with TickerProviderStateMixin {
  // All three can be hit again half way: they carry on from where they are.
  late final _level = AnimationController.unbounded(vsync: this);
  late final _hop = AnimationController.unbounded(vsync: this);
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: 1,
  );
  late final _moving = Listenable.merge([_level, _hop, _burst]);
  static final _bouncy = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 420,
    ratio: .45,
  );
  double? _to;
  DateTime? _day;
  bool _gone = false; // swiped away

  void _sync() {
    final h = widget.habit, same = _day == widget.day;
    final v = math.min(
      1.0,
      StoreScope.of(context).count(h, widget.day) / h.goal,
    );
    final from = _to;
    _day = widget.day;
    if (v == from) return;
    _to = v;
    if (calm(context)) {
      _level.value = v;
      return;
    }
    springTo(_level, v, M.spring(480));
    // Only for something you just logged, not for looking at another day.
    if (from == null || !same || v < from) return;
    springTo(_hop, 0, _bouncy, velocity: math.min(34, _hop.velocity + 34));
    if (v == 1) _burst.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(HabitCard old) {
    super.didUpdateWidget(old);
    _gone = false; // brought back with Undo
    _sync();
  }

  @override
  void dispose() {
    _level.dispose();
    _hop.dispose();
    _burst.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final m = ScaffoldMessenger.of(context), s = StoreScope.of(context);
    final result = await openMorph<String>(
      context,
      HabitDetail(widget.habit, widget.day),
    );
    if (result == 'remove') removeWithUndo(m, s, widget.habit);
  }

  @override
  Widget build(BuildContext context) {
    if (_gone) return const SizedBox();
    final s = StoreScope.of(context), h = widget.habit;
    final color = C.habits[h.color];
    final n = s.count(h, widget.day), done = n >= h.goal, streak = s.streak(h);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Dismissible(
        key: ValueKey('dismiss-${h.id}'),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 26),
          decoration: BoxDecoration(
            color: const Color(0xFFFDE8E6),
            borderRadius: BorderRadius.circular(24),
          ),
          child: const Icon(Icons.delete_outline, color: C.red),
        ),
        onDismissed: (_) {
          setState(() => _gone = true);
          removeWithUndo(ScaffoldMessenger.of(context), s, h);
        },
        child: Press(
          scale: .98,
          onTap: _open,
          child: AnimatedBuilder(
            animation: _moving,
            builder: (context, _) {
              final level = _level.value, hop = _hop.value;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: softShadow,
                    ),
                    child: CustomPaint(
                      painter: _Liquid(level, _level.velocity, color),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                        child: Row(
                          children: [
                            Transform.translate(
                              offset: Offset(0, -9 * hop),
                              child: Transform.rotate(
                                angle: -.2 * hop,
                                child: Transform.scale(
                                  scale: 1 + .16 * hop,
                                  child: Hero(
                                    tag: 'emoji-${h.id}',
                                    child: EmojiDisc(h.emoji, color),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    h.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.strong.copyWith(fontSize: 17),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      if (h.goal > 1)
                                        '$n of ${h.goal} ${h.unit}',
                                      if (streak > 0)
                                        h.goal > 1
                                            ? '🔥 $streak'
                                            : '$streak-day streak',
                                      if (h.goal == 1 && streak == 0)
                                        done ? 'Done' : 'Not done yet',
                                    ].join('  ·  '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.small,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Press(
                              key: ValueKey('bump-${h.id}'),
                              label: done
                                  ? '${h.name} done. Clear it'
                                  : 'Log ${h.name}, $n of ${h.goal}',
                              scale: .92,
                              onTap: widget.onBump,
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Transform.scale(
                                  scale: 1 + .1 * hop,
                                  child: CustomPaint(
                                    size: const Size(46, 46),
                                    painter: CheckPainter(level, color, h.goal),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_burst.value < 1)
                    Positioned(
                      right: 37,
                      top: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _Burst(_burst.value, color),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

void removeWithUndo(ScaffoldMessengerState m, Store s, Habit h) {
  final undo = s.remove(h);
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('${h.name} removed'),
        duration: const Duration(seconds: 5),
        persist: false,
        action: SnackBarAction(label: 'Undo', onPressed: undo),
      ),
    );
}

/// Fills the card. The edge sloshes as fast as the level is moving, so it
/// starts and settles on its own.
class _Liquid extends CustomPainter {
  _Liquid(this.level, this.speed, this.color);
  final double level, speed;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (level <= .001) return;
    final amp = 11 * speed.abs() / (speed.abs() + .8);
    for (final (lag, alpha) in const [(0.0, .10), (1.4, .09)]) {
      final x = size.width * level + 14 * ramp(level, .8, 1);
      final p = Path()..moveTo(0, 0);
      for (var y = 0.0; y <= size.height; y += 3) {
        p.lineTo(x + math.sin(y / size.height * 6 + level * 26 + lag) * amp, y);
      }
      canvas.drawPath(
        p
          ..lineTo(0, size.height)
          ..close(),
        Paint()..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_Liquid o) =>
      o.level != level || o.speed != speed || o.color != color;
}

class _Burst extends CustomPainter {
  _Burst(this.t, this.color);
  final double t;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    const n = 18;
    final c = size.center(Offset.zero), r = math.Random(n);
    final e = M.out.transform(t);
    for (var i = 0; i < n; i++) {
      final a = i / n * math.pi * 2 + r.nextDouble() * .5;
      final far = 26 + (18 + r.nextDouble() * 26) * e;
      final p = c + Offset(math.cos(a), math.sin(a)) * far;
      canvas.drawCircle(
        p,
        (2 + r.nextDouble() * 2.6) * (1 - ramp(t, .3, 1)),
        Paint()..color = i % 3 == 2 ? const Color(0xFFFFC23D) : color,
      );
    }
  }

  @override
  bool shouldRepaint(_Burst o) => o.t != t;
}

/// A segmented ring that closes into a solid tick.
class CheckPainter extends CustomPainter {
  CheckPainter(this.v, this.color, this.goal);
  final double v;
  final Color color;
  final int goal;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2 - 3;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    final parts = goal <= 12 ? goal : 1, span = math.pi * 2 / parts;
    final gap = parts > 1 ? .26 : 0.0;
    final rect = Rect.fromCircle(center: c, radius: r);
    for (var i = 0; i < parts; i++) {
      final from = -math.pi / 2 + i * span + gap / 2, len = span - gap;
      canvas.drawArc(
        rect,
        from,
        len,
        false,
        p..color = const Color(0xFFC9C9CF),
      );
      final f = (v * parts - i).clamp(0.0, 1.0);
      if (f > 0) canvas.drawArc(rect, from, len * f, false, p..color = color);
    }
    final full = ramp(v, .9, 1);
    if (full > 0)
      canvas.drawCircle(c, (r + 1.5) * full, Paint()..color = color);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - 7.5, c.dy + .5)
        ..lineTo(c.dx - 2, c.dy + 6)
        ..lineTo(c.dx + 8, c.dy - 5.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = full > .5 ? onColor(color) : const Color(0xFF8A8A91),
    );
  }

  @override
  bool shouldRepaint(CheckPainter o) =>
      o.v != v || o.color != color || o.goal != goal;
}
