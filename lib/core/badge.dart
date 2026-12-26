import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'logo.dart';
import 'motion.dart';
import 'theme.dart';

/// You, in the app: your initial inside a ring that fills with progress.
/// Shows the logo until there is a name.
class NameBadge extends StatelessWidget {
  const NameBadge({super.key, required this.name, required this.progress});
  final String name;
  final double progress;

  static String initial(String name) {
    final n = name.trim();
    return n.isEmpty ? '' : n.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final letter = initial(name), done = progress >= 1;
    return ExcludeSemantics(
      child: TweenAnimationBuilder(
        tween: Tween(begin: 0.0, end: progress.clamp(0.0, 1.0)),
        duration: M.of(context, const Duration(milliseconds: 600)),
        curve: M.out,
        builder: (_, v, child) => CustomPaint(painter: _Ring(v), child: child),
        child: SizedBox(
          width: 140,
          height: 140,
          child: Center(
            child: AnimatedScale(
              scale: done ? 1.06 : 1,
              duration: M.of(context, M.slow),
              curve: Curves.easeOutBack,
              child: AnimatedContainer(
                duration: M.base,
                width: 96,
                height: 96,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: done ? C.lime : Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: softShadow,
                ),
                child: AnimatedSwitcher(
                  duration: M.quick,
                  transitionBuilder: swap,
                  child: letter.isEmpty
                      ? const Logo(key: ValueKey(''), size: 58)
                      : Text(
                          letter,
                          key: ValueKey(letter),
                          textScaler: TextScaler.noScaling,
                          style: T.title.copyWith(fontSize: 44, height: 1.1),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    const dots = 31;
    final c = size.center(Offset.zero), r = size.width / 2 - 7;
    for (var i = 0; i < dots; i++) {
      final a = -math.pi / 2 + i / dots * math.pi * 2;
      // Each dot swells a little as it is reached.
      final on = ramp(v * dots, i.toDouble(), i + 1.0);
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * r,
        3.4 + 1.2 * on,
        Paint()
          ..color = Color.lerp(
            const Color(0xFFDCDCE1),
            C.habits[(i / dots * 5).floor()],
            on,
          )!,
      );
    }
  }

  @override
  bool shouldRepaint(_Ring o) => o.v != v;
}
