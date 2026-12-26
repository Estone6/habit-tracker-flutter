import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import '../../core/motion.dart';
import '../../core/store.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'day_arc.dart';
import 'habit_card.dart';
import 'habit_editor.dart';
import 'mood.dart';
import 'shell.dart';

const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];

class Today extends StatefulWidget {
  const Today({super.key});
  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> with SingleTickerProviderStateMixin {
  static const _range = DayArc.tall - DayArc.slim;
  int _back = 0; // days before today
  final _scroll = ScrollController();
  Drag? _drag;
  bool _closing = false, _arrived = false;
  late final _snap = _Snap(range: _range, closing: () => _closing);
  late final _party = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );

  @override
  void initState() {
    super.initState();
    // Habits added later come in at once, without waiting for a wave.
    WidgetsBinding.instance.addPostFrameCallback((_) => _arrived = true);
  }

  @override
  void dispose() {
    _party.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _bump(Store s, Habit h, DateTime d) {
    final before = s.progress(d) ?? 0;
    s.bump(h, d);
    // One tap, one knock.
    if (before < 1 && s.progress(d) == 1) {
      HapticFeedback.heavyImpact();
      if (!calm(context) && !_party.isAnimating) _party.forward(from: 0);
    } else if (s.isDone(h, d)) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  bool _direction(UserScrollNotification n) {
    if (n.direction != ScrollDirection.idle) {
      _closing = n.direction == ScrollDirection.reverse;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context), day = addDays(s.today, -_back);
    final due = s.due(day), done = due.where((h) => s.isDone(h, day)).length;
    final mood = s.mood(day);
    final pad = MediaQuery.paddingOf(context), side = TabPage.side(context);
    final text = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final top = pad.top + 10, greet = text.scale(56);
    final fixed = top + greet + 10 + 72 + 12;
    // Short lists fit without scrolling. Longer ones can always scroll far
    // enough to close the progress card.
    final view =
        MediaQuery.sizeOf(context).height -
        fixed -
        DayArc.tall -
        40 -
        pad.bottom;
    final roomy = text.scale(36) + due.length * text.scale(90) <= view;
    return Stack(
      children: [
        NotificationListener<UserScrollNotification>(
          onNotification: _direction,
          child: SingleChildScrollView(
            controller: _scroll,
            physics: _snap,
            padding: EdgeInsets.fromLTRB(
              side,
              fixed + DayArc.tall + 20,
              side,
              pad.bottom + 20,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: roomy ? 0 : view + _range),
              // Changing day keeps the cards, so each one moves from the old
              // day's progress to the new one.
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Enter(
                    delay: 40,
                    child: Text(
                      _back == 0
                          ? 'Today'
                          : _back == 1
                          ? 'Yesterday'
                          : weekdays[day.weekday - 1],
                      style: T.heading,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Reflow(
                    children: [
                      if (due.isEmpty)
                        KeyedSubtree(
                          key: ValueKey('empty-${s.habits.isEmpty}'),
                          child: _empty(context, s.habits.isEmpty),
                        ),
                      for (final (i, h) in due.indexed)
                        Enter(
                          key: ValueKey('enter-${h.id}'),
                          delay: _arrived ? 0 : 60 + wave(i),
                          child: HabitCard(
                            key: ValueKey('habit-${h.id}'),
                            habit: h,
                            day: day,
                            onBump: () => _bump(s, h, day),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        // Everything here stays put. Only the list above scrolls.
        AnimatedBuilder(
          animation: _scroll,
          builder: (context, _) {
            final o = _scroll.hasClients ? _scroll.offset : 0.0;
            final k = (o / _range).clamp(0.0, 1.0);
            final card = DayArc.tall - _range * k;
            return SizedBox(
              height: fixed + card + 22,
              // Dragging the card moves the list too.
              child: GestureDetector(
                onVerticalDragStart: (d) =>
                    _drag = _scroll.position.drag(d, () => _drag = null),
                onVerticalDragUpdate: (d) => _drag?.update(d),
                onVerticalDragEnd: (d) => _drag?.end(d),
                onVerticalDragCancel: () => _drag?.cancel(),
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: fixed + card / 2,
                      child: const ColoredBox(color: C.page),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: fixed + card / 2,
                      bottom: 0,
                      child: const IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [.6, 1],
                              colors: [C.page, Color(0x00FAFAFA)],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: side,
                      right: side,
                      top: top,
                      height: greet,
                      child: _greeting(s, day, mood, text),
                    ),
                    Positioned(
                      left: side - 4,
                      right: side - 4,
                      top: top + greet + 10,
                      height: 72,
                      child: _week(s),
                    ),
                    Positioned(
                      left: side,
                      right: side,
                      top: fixed,
                      height: card,
                      child: Enter(
                        delay: 40,
                        child: DayArc(
                          day: day,
                          collapse: k,
                          tint: mood == null ? C.line : moods[mood].color,
                          slices: [
                            for (final h in due)
                              (
                                id: h.id,
                                emoji: h.emoji,
                                color: C.habits[h.color],
                                done: math.min(1, s.count(h, day) / h.goal),
                              ),
                          ],
                          caption: due.isEmpty
                              ? 'Nothing planned'
                              : done == due.length
                              ? 'All done. Nice work!'
                              : '$done of ${due.length} ${plural(due.length, 'habit')} done',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _party,
              builder: (_, __) => _party.isAnimating
                  ? CustomPaint(painter: _ConfettiPainter(_party.value))
                  : const SizedBox(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _greeting(Store s, DateTime day, int? mood, TextScaler text) {
    return Row(
      children: [
        Expanded(
          child: Enter(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${weekdays[day.weekday - 1]}, ${day.day} ${months[day.month - 1]}',
                  textScaler: text,
                  maxLines: 1,
                  style: T.small,
                ),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${s.greeting}, ${s.name.split(' ').first}',
                      textScaler: text,
                      style: T.title.copyWith(fontSize: 25),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Enter(
          scale: .9,
          from: Offset.zero,
          child: Press(
            scale: .94,
            key: const ValueKey('mood'),
            label: mood == null
                ? 'Log your mood'
                : 'Mood: ${moods[mood].label}. Change it',
            onTap: () => showSheet<void>(context, _MoodSheet(day)),
            child: Container(
              width: 54,
              height: 54,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: softShadow,
              ),
              child: AnimatedSwitcher(
                duration: M.base,
                switchInCurve: M.out,
                switchOutCurve: M.out.flipped,
                transitionBuilder: swap,
                child: mood == null
                    ? const Icon(Icons.add_reaction_outlined, color: C.grey)
                    : Center(
                        key: ValueKey(mood),
                        child: Face(mood.toDouble(), 36),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _week(Store s) => LayoutBuilder(
    builder: (_, box) {
      final cell = box.maxWidth / 7;
      return Stack(
        children: [
          // One marker that travels between days.
          AnimatedPositioned(
            duration: M.of(context, M.base),
            curve: M.out,
            left: (6 - _back) * cell + (cell - 46) / 2,
            top: 0,
            width: 46,
            height: 72,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: C.ink,
                borderRadius: BorderRadius.circular(23),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 6; i >= 0; i--) Expanded(child: _day(s, i)),
            ],
          ),
        ],
      );
    },
  );

  Widget _day(Store s, int i) {
    final d = addDays(s.today, -i), on = i == _back;
    final p = s.progress(d) ?? 0;
    return Press(
      key: ValueKey('day$i'),
      label:
          '${weekdays[d.weekday - 1]} ${d.day}, ${(p * 100).round()} percent done',
      selected: on,
      onTap: () {
        if (i == _back) return;
        HapticFeedback.selectionClick();
        setState(() => _back = i);
      },
      child: SizedBox(
        height: 72,
        child: Column(
          children: [
            const SizedBox(height: 9),
            AnimatedDefaultTextStyle(
              duration: M.quick,
              style: T.small.copyWith(
                fontSize: 12,
                fontFamily: 'Inter',
                height: 1.2,
                color: on ? Colors.white : C.grey,
              ),
              child: Text(
                weekdays[d.weekday - 1],
                textScaler: TextScaler.noScaling,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: 37,
              height: 37,
              child: TweenAnimationBuilder(
                tween: Tween(begin: 0.0, end: p),
                duration: M.of(context, M.slow),
                curve: M.out,
                builder: (_, v, __) => CustomPaint(
                  painter: _DayRing(v),
                  child: Center(
                    child: Text(
                      '${d.day}',
                      textScaler: TextScaler.noScaling,
                      style: T.strong.copyWith(fontSize: 14),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(BuildContext context, bool none) => Panel(
    child: Column(
      children: [
        const SizedBox(height: 44, child: Center(child: Emoji('🌱', 38))),
        const SizedBox(height: 10),
        Text(
          none ? 'Start with one small habit' : 'A day off',
          textAlign: TextAlign.center,
          style: T.strong,
        ),
        const SizedBox(height: 4),
        Text(
          none
              ? 'Something you can do in two minutes.'
              : 'No habits are planned for this day.',
          textAlign: TextAlign.center,
          style: T.small,
        ),
        if (none) ...[
          const SizedBox(height: 18),
          PillButton(
            'Add a habit',
            onTap: () => showSheet<void>(context, const HabitEditor()),
          ),
        ],
      ],
    ),
  );
}

/// Lets the list rest with the progress card open or slim, never in between.
/// Part of the scroll itself, so a flick keeps its speed all the way there.
class _Snap extends ScrollPhysics {
  const _Snap({
    required this.range,
    required this.closing,
    super.parent = const AlwaysScrollableScrollPhysics(),
  });
  final double range;
  final bool Function() closing; // which way the last drag went

  @override
  _Snap applyTo(ScrollPhysics? ancestor) =>
      _Snap(range: range, closing: closing, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics p, double velocity) {
    final free = super.createBallisticSimulation(p, velocity);
    if (p.outOfRange || p.maxScrollExtent < range) return free;
    final end = free?.x(10) ?? p.pixels;
    if (end <= .5 || end >= range - .5) return free;
    final close = velocity.abs() > 50 ? velocity > 0 : closing();
    return ScrollSpringSimulation(
      M.spring(240),
      p.pixels,
      close ? range : 0,
      velocity,
      tolerance: toleranceFor(p),
    );
  }
}

class _MoodSheet extends StatefulWidget {
  const _MoodSheet(this.day);
  final DateTime day;
  @override
  State<_MoodSheet> createState() => _MoodSheetState();
}

class _MoodSheetState extends State<_MoodSheet> {
  int? _pick;
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final now = _pick ??= s.mood(widget.day) ?? 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.day == s.today ? 'How’s Today\nGoing' : 'How Did\nIt Go',
          textAlign: TextAlign.center,
          style: T.title,
        ),
        const SizedBox(height: 8),
        MoodPicker(initial: now, onChanged: (m) => _pick = m),
        const SizedBox(height: 8),
        PillButton(
          'Save mood',
          key: const ValueKey('saveMood'),
          onTap: () {
            HapticFeedback.lightImpact();
            s.setMood(widget.day, _pick!);
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}

class _DayRing extends CustomPainter {
  _DayRing(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2 - 1.5;
    canvas.drawCircle(c, r + 1.5, Paint()..color = Colors.white);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, p..color = C.line);
    if (v > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        math.pi * 2 * v,
        false,
        p..color = C.orange,
      );
    }
  }

  @override
  bool shouldRepaint(_DayRing o) => o.v != v;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(2);
    for (var i = 0; i < 90; i++) {
      final a = -math.pi / 2 + (r.nextDouble() - .5) * 2.4;
      final v = 420 + r.nextDouble() * 760, spin = r.nextDouble() * 14;
      final p = Offset(
        size.width / 2 + math.cos(a) * v * t * 1.1,
        size.height * .42 + math.sin(a) * v * t + 1150 * t * t,
      );
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(spin * t);
      canvas.scale(1, math.cos(spin * t * 2));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: 7 + r.nextDouble() * 6,
            height: 13,
          ),
          const Radius.circular(3),
        ),
        Paint()
          ..color = [
            ...C.habits,
            C.lime,
          ][i % 7].withValues(alpha: (3 - t * 3).clamp(0, 1)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter o) => o.t != t;
}
