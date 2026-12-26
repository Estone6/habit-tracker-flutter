import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/motion.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import 'days.dart';

/// Each day on the path is a quarter of an hour, from half past four to noon.
const _first = 4 * 60 + 30;
int sunToMinutes(double f) => _first + (f * (days - 1)).round() * 15;
double minutesToSun(int m) => ((m - _first) / 15 / (days - 1)).clamp(0, 1);

/// Drag the sun to choose when the day starts. Draws only the time; the path
/// and the sun belong to [DaysPainter], which reads the same [sun] and [held].
class SunDial extends StatefulWidget {
  const SunDial({
    super.key,
    required this.centre,
    required this.radius,
    required this.sun,
    required this.held,
  });
  final Offset centre;
  final double radius;
  final ValueNotifier<double> sun, held;
  @override
  State<SunDial> createState() => _SunDialState();
}

class _SunDialState extends State<SunDial> with TickerProviderStateMixin {
  late final _at = AnimationController.unbounded(
    vsync: this,
    value: widget.sun.value,
  );
  late final _held = AnimationController(vsync: this, duration: M.quick);
  late int _last = sunToMinutes(_at.value);
  double _grip = 0;
  bool _far = false;

  @override
  void initState() {
    super.initState();
    _at.addListener(() {
      widget.sun.value = _at.value.clamp(0, 1);
      final now = sunToMinutes(widget.sun.value);
      if (now == _last) return;
      HapticFeedback.selectionClick();
      setState(() => _last = now);
    });
    _held.addListener(() => widget.held.value = _held.value);
  }

  @override
  void dispose() {
    _at.dispose();
    _held.dispose();
    super.dispose();
  }

  double _along(Offset p) {
    final d = p - widget.centre;
    // Below the horizon it stays at the nearer end.
    if (d.dy > 0) return d.dx < 0 ? 0 : 1;
    return 1 - math.atan2(-d.dy, d.dx) / math.pi;
  }

  void _grab(DragStartDetails d) {
    // Keeps hold of the sun where you touched it.
    _at.stop();
    _grip = _at.value - _along(d.localPosition);
    _far = _grip.abs() > .12;
    _held.forward();
  }

  void _drag(DragUpdateDetails d) {
    // Touched somewhere else on the path: it catches up as you move.
    if (_far) _grip *= .85;
    _at.value = (_along(d.localPosition) + _grip).clamp(0, 1);
  }

  void _drop() {
    _held.reverse();
    // A plain tap on the path sends the sun there.
    final to = _far ? _at.value - _grip : _at.value;
    _settle((to * (days - 1)).round());
  }

  void _settle(int day) {
    final to = day.clamp(0, days - 1) / (days - 1);
    calm(context) ? _at.value = to : springTo(_at, to, M.spring(260));
  }

  @override
  Widget build(BuildContext context) {
    final day = (_at.value * (days - 1)).round();
    final (time, half) = clock(_last);
    return Semantics(
      container: true,
      slider: true,
      label: 'Your day starts at',
      value: '$time $half',
      increasedValue: clock(math.min(_last + 15, 720)).$1,
      decreasedValue: clock(math.max(_last - 15, _first)).$1,
      onIncrease: () => _settle(day + 1),
      onDecrease: () => _settle(day - 1),
      excludeSemantics: true,
      child: RawGestureDetector(
        key: const ValueKey('sun'),
        behavior: HitTestBehavior.opaque,
        gestures: {
          _Grab: GestureRecognizerFactoryWithHandlers<_Grab>(
            _Grab.new,
            (g) => g
              ..onStart = _grab
              ..onUpdate = _drag
              ..onEnd = ((_) => _drop())
              ..onCancel = _drop,
          ),
        },
        child: Stack(
          children: [
            Positioned(
              left: widget.centre.dx - widget.radius,
              width: widget.radius * 2,
              top: widget.centre.dy - 92,
              child: Column(
                children: [
                  Text(
                    time,
                    textScaler: TextScaler.noScaling,
                    style: T.number.copyWith(
                      fontSize: 58,
                      height: 1.1,
                      letterSpacing: -2,
                    ),
                  ),
                  Text(half, textScaler: TextScaler.noScaling, style: T.strong),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Takes hold on touch, before a sheet can read it as a swipe to close.
class _Grab extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
