import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';

typedef Mood = ({String label, Color color});

/// From worst to best, so it reads as a scale everywhere.
const List<Mood> moods = [
  (label: 'Rough', color: Color(0xFFFF9A85)),
  (label: 'Low', color: Color(0xFFA9BBFF)),
  (label: 'Okay', color: Color(0xFFFFD666)),
  (label: 'Good', color: Color(0xFF8BE0BB)),
  (label: 'Great', color: Color(0xFFDFFF4A)),
];

Color moodColor(double v) {
  final i = v.floor().clamp(0, moods.length - 2);
  return Color.lerp(moods[i].color, moods[i + 1].color, v - i)!;
}

/// A face drawn in code. [mood] can be anything between two moods.
class Face extends StatelessWidget {
  const Face(this.mood, this.size, {super.key});
  final double mood, size;
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _FacePainter(mood.clamp(0, moods.length - 1.0)),
  );
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    canvas.drawCircle(const Offset(50, 50), 50, Paint()..color = moodColor(v));
    final pen = Paint()
      ..color = C.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round;
    // Eyes: worried and small at one end, happy arches at the other.
    final glad = ramp(v, 3, 4), sad = 1 - ramp(v, 0, 1.6);
    for (final side in [-1.0, 1.0]) {
      final x = 50 + side * 17, y = 41 + 2 * sad;
      final eye = Path()
        ..moveTo(x - 6 * glad, y + 3 * glad + side * -2.5 * sad)
        ..quadraticBezierTo(
          x,
          y - 9 * glad,
          x + 6 * glad + .01,
          y + 3 * glad + side * 2.5 * sad,
        );
      canvas.drawPath(eye, pen..strokeWidth = 9.5 - 3 * glad);
    }
    // Mouth: one curve from a frown to a grin.
    final bend = (v / 4 * 2 - 1) * 15 + 1, wide = 15 + 4 * glad;
    final mouth = Path()
      ..moveTo(50 - wide, 66 - bend * .45)
      ..quadraticBezierTo(50, 66 + bend * 1.25, 50 + wide, 66 - bend * .45);
    canvas.drawPath(mouth, pen..strokeWidth = 6.5);
  }

  @override
  bool shouldRepaint(_FacePainter o) => o.v != v;
}

/// Slide along the scale and the face changes with your finger.
class MoodPicker extends StatefulWidget {
  const MoodPicker({super.key, required this.initial, required this.onChanged});
  final int initial;
  final ValueChanged<int> onChanged;
  @override
  State<MoodPicker> createState() => _MoodPickerState();
}

class _MoodPickerState extends State<MoodPicker>
    with SingleTickerProviderStateMixin {
  static const _top = 4.0; // the last mood
  late final _at = AnimationController.unbounded(
    vsync: this,
    value: widget.initial.toDouble(),
  );
  late int _pick = widget.initial;

  @override
  void initState() {
    super.initState();
    _at.addListener(() {
      final now = _at.value.round().clamp(0, _top.toInt());
      if (now == _pick) return;
      HapticFeedback.selectionClick();
      setState(() => _pick = now);
      widget.onChanged(now);
    });
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  void _settle(double to, [double speed = 0]) {
    final x = to.round().clamp(0, _top.toInt()).toDouble();
    calm(context)
        ? _at.value = x
        : springTo(
            _at,
            x,
            speed == 0 ? M.spring(300) : M.flick,
            velocity: speed,
          );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    slider: true,
    label: 'Mood',
    value: moods[_pick].label,
    increasedValue: moods[math.min(_pick + 1, 4)].label,
    decreasedValue: moods[math.max(_pick - 1, 0)].label,
    onIncrease: () => _settle(_pick + 1),
    onDecrease: () => _settle(_pick - 1),
    excludeSemantics: true,
    child: Column(
      children: [
        const SizedBox(height: 12),
        AnimatedBuilder(
          animation: _at,
          builder: (_, __) => Transform.rotate(
            angle: calm(context) ? 0 : (_at.value - _pick) * .12,
            child: Face(_at.value, 132),
          ),
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: M.quick,
          transitionBuilder: swap,
          child: Text(
            moods[_pick].label,
            key: ValueKey(_pick),
            style: T.heading,
          ),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (_, box) {
            const knob = 48.0, pad = 5.0;
            final step = (box.maxWidth - knob - pad * 2) / _top;
            double at(Offset p) => (p.dx - pad - knob / 2) / step;
            return GestureDetector(
              key: const ValueKey('moodSlider'),
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _settle(at(d.localPosition)),
              onHorizontalDragUpdate: (d) {
                final v = _at.value, out = v < 0 || v > _top;
                // Resists past the ends.
                _at.value = v + d.primaryDelta! / step * (out ? .25 : 1);
              },
              onHorizontalDragEnd: (d) {
                final speed = d.primaryVelocity! / step;
                _settle(_at.value + speed * .12, speed);
              },
              child: AnimatedBuilder(
                animation: _at,
                builder: (_, __) => Container(
                  height: knob + pad * 2,
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      Colors.white,
                      moodColor(_at.value.clamp(0, _top)),
                      .45,
                    ),
                    borderRadius: BorderRadius.circular(40),
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (var i = 0; i <= _top; i++)
                        Positioned(
                          left: pad + knob / 2 + i * step - 3,
                          top: pad + knob / 2 - 3,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              color: Color(0x40000000),
                              shape: BoxShape.circle,
                            ),
                            child: SizedBox.square(dimension: 6),
                          ),
                        ),
                      Positioned(
                        left: pad + _at.value * step,
                        top: pad,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: softShadow,
                          ),
                          child: SizedBox.square(dimension: knob),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
      ],
    ),
  );
}
