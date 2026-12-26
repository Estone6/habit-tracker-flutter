import 'package:flutter/material.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../home/mood.dart';

/// The week's moods. The better the day, the higher its face.
class MoodWeek extends StatelessWidget {
  const MoodWeek({super.key, required this.days});
  final List<(String label, int? mood)> days;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.0, end: 1.0),
    duration: M.of(context, const Duration(milliseconds: 600)),
    builder: (_, t, __) => Row(
      children: [
        for (final (i, (label, m)) in days.indexed)
          Expanded(
            child: Semantics(
              label: '$label: ${m == null ? 'not logged' : moods[m].label}',
              excludeSemantics: true,
              child: _day(
                label,
                m,
                M.out.transform(ramp(t, i * .06, .6 + i * .06)),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _day(String label, int? m, double k) => Column(
    children: [
      Container(
        width: 36,
        height: 124,
        alignment: Alignment.bottomCenter,
        decoration: BoxDecoration(
          color: C.fill,
          borderRadius: BorderRadius.circular(18),
        ),
        child: m == null
            ? null
            : Container(
                width: 36,
                height: 36 + 22.0 * m * k,
                alignment: Alignment.topCenter,
                decoration: BoxDecoration(
                  color: Color.lerp(Colors.white, moods[m].color, .5),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Face(m.toDouble(), 36),
              ),
      ),
      const SizedBox(height: 10),
      Text(
        label,
        textScaler: TextScaler.noScaling,
        style: T.small.copyWith(fontSize: 12),
      ),
    ],
  );
}
