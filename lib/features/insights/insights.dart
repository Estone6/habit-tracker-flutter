import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/motion.dart';
import '../../core/store.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../home/shell.dart';
import '../home/today.dart' show weekdays;
import 'mood_week.dart';

class Insights extends StatefulWidget {
  const Insights({super.key});
  @override
  State<Insights> createState() => _InsightsState();
}

class _InsightsState extends State<Insights> {
  int _pick = 0; // days back

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final days = [for (var i = 6; i >= 0; i--) addDays(s.today, -i)];
    double avg(int from) {
      final v = [
        for (var i = from; i < from + 7; i++) s.progress(addDays(s.today, -i)),
      ].nonNulls;
      return v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;
    }

    final week = (avg(0) * 100).round(), diff = week - (avg(7) * 100).round();
    final picked = addDays(s.today, -_pick);
    final ranked = [...s.habits]
      ..sort((a, b) => s.rate(b, 30).compareTo(s.rate(a, 30)));
    return TabPage(
      title: 'Insights',
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CountUp(
                week,
                suffix: '%',
                style: T.number.copyWith(fontSize: 48, letterSpacing: -2),
              ),
              Text(
                diff == 0
                    ? 'done this week, same as last week'
                    : 'done this week, ${diff.abs()} ${plural(diff.abs(), 'point')} ${diff > 0 ? 'up' : 'down'} on last week',
                style: T.small,
              ),
              const SizedBox(height: 22),
              SizedBox(
                height: 150,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, d) in days.indexed)
                      Expanded(child: _bar(s, d, 6 - i)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '${_pick == 0 ? 'Today' : weekdays[picked.weekday - 1]}: '
                '${s.due(picked).where((h) => s.isDone(h, picked)).length} of ${s.due(picked).length} ${plural(s.due(picked).length, 'habit')} done',
                style: T.strong,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Mood', style: T.heading),
              const SizedBox(height: 14),
              MoodWeek(
                days: [
                  for (final d in days) (weekdays[d.weekday - 1], s.mood(d)),
                ],
              ),
            ],
          ),
        ),
        if (ranked.isNotEmpty) ...[
          const SizedBox(height: 16),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Last 30 Days', style: T.heading),
                const SizedBox(height: 6),
                for (final h in ranked) _rate(s, h),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _bar(Store s, DateTime d, int back) {
    final v = s.progress(d) ?? 0, on = back == _pick;
    return Press(
      label: '${weekdays[d.weekday - 1]}, ${(v * 100).round()} percent',
      selected: on,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _pick = back);
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TweenAnimationBuilder(
            tween: Tween(begin: 0.0, end: v),
            // No overshoot: a bar must never show more than was done.
            duration: M.of(context, M.slow),
            curve: M.out,
            builder: (_, x, bar) =>
                SizedBox(width: 30, height: math.max(12, 118 * x), child: bar),
            child: AnimatedContainer(
              duration: M.quick,
              decoration: BoxDecoration(
                color: on ? C.orange : const Color(0xFFFFC4A8),
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            weekdays[d.weekday - 1],
            textScaler: TextScaler.noScaling,
            style: T.small.copyWith(fontSize: 12, color: on ? C.ink : C.grey),
          ),
        ],
      ),
    );
  }

  Widget _rate(Store s, Habit h) {
    final r = s.rate(h, 30);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            height: 34,
            child: Center(child: Emoji(h.emoji, 25)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  h.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.strong,
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: TweenAnimationBuilder(
                    tween: Tween(begin: 0.0, end: r),
                    duration: M.of(context, M.slow),
                    curve: M.out,
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 8,
                      backgroundColor: C.fill,
                      color: C.habits[h.color],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Text('${(r * 100).round()}%', style: T.strong),
        ],
      ),
    );
  }
}
