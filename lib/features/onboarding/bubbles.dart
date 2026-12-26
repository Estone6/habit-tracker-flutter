import 'dart:math' as math;
import 'dart:ui';

/// One habit, as a ball that falls, stacks and can be thrown.
class Bubble {
  Bubble(this.id);
  final String id;
  Offset at = Offset.zero, before = Offset.zero;
  double r = 40, grow = 40;
  bool held = false, dropped = false;

  /// Has fallen past the top, which then keeps it in.
  bool inside = false;

  void place(Offset p) => at = before = p;
  void push(Offset by) => before -= by;
}

/// A small physics box: gravity, walls, and balls that push each other.
class Bubbles {
  Bubbles(Iterable<String> ids) : all = [for (final id in ids) Bubble(id)];
  final List<Bubble> all;
  Rect box = Rect.zero;
  double _left = 0;

  /// The size at which they fill about half the box.
  double get size => math
      .sqrt(box.width * box.height * .56 / (all.length * math.pi))
      .clamp(34, 62);

  Bubble operator [](String id) => all.firstWhere((b) => b.id == id);

  /// Lines them up above the box, ready to fall in.
  void refill() {
    for (final (i, b) in all.indexed) {
      final side = i.isEven ? .27 : .73;
      b
        ..dropped = false
        ..held = false
        ..inside = false
        ..r = b.grow = size
        ..place(
          Offset(
            box.left + box.width * side + (i % 3 - 1) * 9,
            box.top - 90 - i * size * 1.15,
          ),
        );
    }
  }

  void tick(double dt) {
    // Equal small steps, so stacks hold still at any frame rate.
    const step = 1 / 120;
    for (_left += dt; _left >= step; _left -= step) {
      _step(step);
    }
  }

  void _step(double dt) {
    for (final b in all) {
      b.r += (b.grow - b.r) * .14;
      if (b.held) continue;
      var v = (b.at - b.before) * .992;
      // Never faster than a good throw, however hard it was shoved.
      if (v.distance > 11) v = v / v.distance * 11;
      if (v.distance < .015) v = Offset.zero;
      b.before = b.at;
      b.at += v + Offset(0, 2300 * dt * dt);
    }
    for (var pass = 0; pass < 6; pass++) {
      for (var i = 0; i < all.length; i++) {
        final a = all[i];
        if (a.dropped) continue;
        for (final b in all.skip(i + 1)) {
          if (b.dropped) continue;
          final gap = b.at - a.at, near = a.r + b.r + 3;
          final far = gap.distance;
          if (far >= near || far == 0) continue;
          final push = gap / far * (near - far);
          if (!a.held) a.at -= push * (b.held ? 1 : .5);
          if (!b.held) b.at += push * (a.held ? 1 : .5);
        }
        _keepIn(a);
      }
    }
  }

  void _keepIn(Bubble b) {
    if (b.held) return;
    final v = b.at - b.before;
    final x = b.at.dx.clamp(box.left + b.r, box.right - b.r);
    if (x != b.at.dx) {
      b.at = Offset(x, b.at.dy);
      b.before = Offset(x + v.dx * .35, b.before.dy);
    }
    b.inside |= b.at.dy > box.top + b.r;
    if (b.inside && b.at.dy < box.top + b.r) {
      b.at = Offset(b.at.dx, box.top + b.r);
      b.before = Offset(b.before.dx, b.at.dy + v.dy * .3);
    }
    if (b.at.dy > box.bottom - b.r) {
      b.at = Offset(b.at.dx, box.bottom - b.r);
      // A small bounce, and the floor slows it down.
      b.before = Offset(b.at.dx - v.dx * .9, b.at.dy + v.dy * .28);
    }
  }
}
