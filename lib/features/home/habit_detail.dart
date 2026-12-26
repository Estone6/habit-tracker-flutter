import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/motion.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'habit_editor.dart';
import 'today.dart' show weekdays;

/// Grows out of the habit's card. Pops with 'remove' to delete the habit.
class HabitDetail extends StatelessWidget {
  const HabitDetail(this.habit, this.day, {super.key});
  final Habit habit;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    // Falls back to the last version while a removed habit fades away.
    final h = s.habits.firstWhere((x) => x.id == habit.id, orElse: () => habit);
    final color = C.habits[h.color], n = s.count(h, day), done = n >= h.goal;
    // Five weeks, Monday first, ending with this week.
    final first = addDays(s.today, 1 - s.today.weekday - 28);
    return Scaffold(
      backgroundColor: Colors.white,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [Color.lerp(Colors.white, color, .24)!, Colors.white],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _round(
                          context,
                          'close',
                          Icons.close,
                          'Close',
                          C.ink,
                          () => Navigator.pop(context),
                        ),
                        _round(
                          context,
                          'remove',
                          Icons.delete_outline,
                          'Remove habit',
                          C.red,
                          () {
                            HapticFeedback.mediumImpact();
                            Navigator.pop(context, 'remove');
                          },
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                      child: Column(
                        children: [
                          SizedBox(
                            width: 172,
                            height: 172,
                            child: TweenAnimationBuilder(
                              tween: Tween(
                                begin: 0.0,
                                end: math.min(1.0, n / h.goal),
                              ),
                              duration: M.of(context, M.slow),
                              curve: M.out,
                              builder: (_, v, child) => CustomPaint(
                                painter: _Halo(v, color),
                                child: child,
                              ),
                              child: Center(
                                child: Hero(
                                  tag: 'emoji-${h.id}',
                                  child: EmojiDisc(h.emoji, color, size: 112),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            h.name,
                            textAlign: TextAlign.center,
                            style: T.title,
                          ),
                          const SizedBox(height: 20),
                          // The page growing is the entrance. What's on it
                          // is already there.
                          Row(
                            children: [
                              _stat(s.streak(h), '', 'day streak'),
                              _stat(
                                (s.rate(h, 30) * 100).round(),
                                '%',
                                'last 30 days',
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              for (final d in weekdays)
                                Expanded(
                                  child: Text(
                                    d,
                                    textAlign: TextAlign.center,
                                    textScaler: TextScaler.noScaling,
                                    style: T.small.copyWith(fontSize: 12),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          for (var w = 0; w < 5; w++)
                            Row(
                              children: [
                                for (var i = 0; i < 7; i++)
                                  Expanded(
                                    child: _cell(
                                      s,
                                      h,
                                      addDays(first, w * 7 + i),
                                      color,
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 6, 24, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: PillButton(
                            done
                                ? 'Done. Clear it'
                                : h.goal > 1
                                ? 'Log one, $n of ${h.goal}'
                                : 'Mark as done',
                            key: const ValueKey('log'),
                            onTap: () {
                              HapticFeedback.mediumImpact();
                              s.bump(h, day);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        _round(
                          context,
                          'edit',
                          Icons.edit_outlined,
                          'Edit habit',
                          C.ink,
                          () => showSheet<void>(context, HabitEditor(habit: h)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _round(
    BuildContext context,
    String key,
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) => Press(
    key: ValueKey(key),
    label: label,
    scale: .94,
    onTap: onTap,
    child: Container(
      width: 52,
      height: 52,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: softShadow,
      ),
      child: Icon(icon, color: color),
    ),
  );

  Widget _stat(int n, String suffix, String label) => Expanded(
    child: Column(
      children: [
        CountUp(n, suffix: suffix, style: T.number.copyWith(fontSize: 38)),
        Text(label, style: T.small),
      ],
    ),
  );

  Widget _cell(Store s, Habit h, DateTime d, Color color) {
    final due = s.isDue(h, d) && !d.isAfter(s.today);
    final f = due ? (s.count(h, d) / h.goal).clamp(0.0, 1.0) : 0.0;
    final bg = due ? Color.lerp(C.fill, color, f)! : Colors.white;
    return Padding(
      padding: const EdgeInsets.all(3),
      child: AnimatedContainer(
        duration: M.base,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: due ? bg : null,
          borderRadius: BorderRadius.circular(12),
          border: d == s.today ? Border.all(color: C.ink, width: 2) : null,
        ),
        child: Text(
          '${d.day}',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: 14,
            fontWeight: due ? FontWeight.w600 : FontWeight.w400,
            color: due ? onColor(bg) : C.grey,
          ),
        ),
      ),
    );
  }
}

/// Ticks around the icon that light up with progress.
class _Halo extends CustomPainter {
  _Halo(this.v, this.color);
  final double v;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const n = 48;
    for (var i = 0; i < n; i++) {
      final f = i / n, a = -math.pi / 2 + f * math.pi * 2;
      final d = Offset(math.cos(a), math.sin(a)), on = v > 0 && f < v;
      final edge = v > 0 && v < 1 ? math.exp(-math.pow((f - v) / .04, 2)) : 0;
      canvas.drawLine(
        c + d * 68,
        c + d * (77 + 7.0 * edge),
        Paint()
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = on ? color : const Color(0xFFD5D5DA),
      );
    }
  }

  @override
  bool shouldRepaint(_Halo o) => o.v != v || o.color != color;
}
