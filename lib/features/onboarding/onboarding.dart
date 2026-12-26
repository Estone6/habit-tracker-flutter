import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../../core/motion.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'bubbles.dart';
import 'dot.dart';

/// Meet Dot, pick your habits, and do the first one before you leave.
class Onboarding extends StatefulWidget {
  const Onboarding({super.key, required this.onDone});

  /// Called with the picked habits, and [firstBreath] if it was done.
  final void Function(List<String> picks) onDone;
  @override
  State<Onboarding> createState() => _OnboardingState();
}

enum _Breath { ready, inhale, full, exhale, done }

class _OnboardingState extends State<Onboarding>
    with SingleTickerProviderStateMixin {
  final _dot = Dot();
  final _bubbles = Bubbles([for (final s in starters) s.id]);
  final _picks = <String>[];
  final _frame = ValueNotifier(0);
  late final Ticker _ticker = createTicker(_tick);
  Duration _before = Duration.zero;
  double _time = 0;

  int _step = 0;
  bool _calm = false, _placed = false, _poked = false, _hasty = false;
  Offset? _finger, _grip;

  _Breath _breath = _Breath.ready;
  double _air = 0; // 0 empty, 1 full
  int _beat = 0;
  double _party = 9; // seconds since the first habit was done

  late _Places _places;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _calm = calm(context);
    if (!_calm && !_ticker.isActive) _ticker.start();
    if (_calm) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  // ---- Moving between steps

  void _go(int step) {
    HapticFeedback.lightImpact();
    if (step > 2) return _finish();
    setState(() {
      _step = math.max(0, step);
      _breath = _Breath.ready;
      _air = 0;
      _hasty = false;
      _finger = null;
    });
    if (_step == 1) _bubbles.refill();
    if (_step == 2) {
      for (final b in _bubbles.all) {
        b.dropped = !_picks.contains(b.id);
      }
    }
    if (!_calm) _dot.poke(.5);
    _settle();
  }

  void _finish() => widget.onDone([
    // In the order they are listed. Skipping keeps the suggestion.
    if (_picks.isEmpty)
      ...suggested
    else
      for (final s in starters)
        if (_picks.contains(s.id)) s.id,
    if (_breath == _Breath.done) firstBreath,
  ]);

  void _toggle(String id) {
    HapticFeedback.mediumImpact();
    final b = _bubbles[id];
    setState(() {
      if (_picks.remove(id)) {
        b.grow = _bubbles.size;
      } else {
        _picks.add(id);
        b.grow = _bubbles.size * 1.13;
        // It jumps, and so does Dot.
        b.push(const Offset(0, -4));
        _dot
          ..hop(420)
          ..cheer(.8);
      }
    });
    _settle();
  }

  // ---- Touching Dot

  void _press(DragStartDetails d) {
    if (_step == 2) return;
    _grip = _dot.at - d.localPosition;
    _dot
      ..held = true
      ..speed = Offset.zero;
  }

  void _pull(DragUpdateDetails d) {
    if (_grip == null) return;
    _dot.at = d.localPosition + _grip!;
    _finger = d.localPosition;
    if (_calm) _frame.value++;
  }

  void _throw(Velocity v) {
    if (_grip == null) return;
    _grip = _finger = null;
    _dot
      ..held = false
      ..speed = _calm ? Offset.zero : v.pixelsPerSecond
      ..cheer(1);
    HapticFeedback.lightImpact();
    setState(() => _poked = true);
    _settle();
  }

  void _poke() {
    if (_step == 2) return;
    HapticFeedback.mediumImpact();
    _dot
      ..poke()
      ..hop(260);
    setState(() => _poked = true);
  }

  // ---- The first habit: hold to breathe in, let go to breathe out

  void _inhale() {
    if (_step != 2 || _breath != _Breath.ready) return;
    HapticFeedback.lightImpact();
    _beat = 0;
    setState(() => _breath = _Breath.inhale);
    if (_calm) _ticker.start();
  }

  void _exhale() {
    if (_breath != _Breath.inhale && _breath != _Breath.full) return;
    HapticFeedback.lightImpact();
    setState(() {
      // Let go early and nothing is lost: try again.
      _hasty = _air < .8;
      _breath = _hasty ? _Breath.ready : _Breath.exhale;
    });
  }

  void _breathe(double dt) {
    switch (_breath) {
      case _Breath.inhale:
        _air = math.min(1, _air + dt / 3.2);
        // Knocks gently, closer together as you fill up.
        final beat = (_air * _air * 9).floor();
        if (beat != _beat) HapticFeedback.selectionClick();
        _beat = beat;
        if (_air < 1) return;
        HapticFeedback.mediumImpact();
        setState(() => _breath = _Breath.full);
      case _Breath.exhale:
        _air = math.max(0, _air - dt / 2.6);
        if (_air > 0) return;
        HapticFeedback.heavyImpact();
        _party = 0;
        _dot
          ..poke(1.2)
          ..hop(900)
          ..cheer(99);
        setState(() => _breath = _Breath.done);
      case _Breath.ready:
        _air = math.max(0, _air - dt * 1.6);
      case _Breath.full || _Breath.done:
        break;
    }
  }

  /// The whole breath at once, for people who can't hold or see it.
  void _breatheForMe() {
    if (_breath != _Breath.ready) return;
    setState(() => _breath = _Breath.done);
    _dot.cheer(99);
    _settle();
  }

  // ---- Every frame

  Offset get _home => switch (_step) {
    0 => _places.meet,
    1 => _places.watch,
    _ => _places.breathe,
  };

  double get _size => switch (_step) {
    0 => _places.big,
    1 => 31,
    _ =>
      _places.big * .8 +
          (_places.full - _places.big * .8) *
              Curves.easeInOutSine.transform(_air),
  };

  /// Looks at your finger, at the bubbles, or around.
  Offset get _gaze {
    if (_finger case final f? when !_dot.held) {
      final to = f - _dot.at;
      return to / math.max(120, to.distance);
    }
    if (_step == 1) return Offset(math.sin(_time * .9) * .5, .9);
    return Offset(math.sin(_time * .8) * .45, math.sin(_time * .53) * .3);
  }

  void _tick(Duration now) {
    final dt = ((now - _before).inMicroseconds / 1e6).clamp(0.0, .034);
    _before = now;
    _advance(dt);
    if (_calm && (_breath == _Breath.done || _air == 0 && !_holding)) {
      _ticker.stop();
      _before = Duration.zero;
      _settle();
    }
  }

  bool get _holding => _breath == _Breath.inhale || _breath == _Breath.full;

  void _advance(double dt) {
    _time += dt;
    _party += dt;
    if (_step == 2) _breathe(dt);
    // Out of the launch logo first, then the eyes open.
    _dot
      ..awake = ramp(_time, .35, .75)
      ..tick(
        dt,
        home: _home + Offset(0, _calm ? 0 : math.sin(_time * 2.1) * 3),
        size: _time < .12 && !_calm ? 14.25 : _size,
        gaze: _calm ? Offset.zero : _gaze,
        resting: _holding || _breath == _Breath.exhale,
      );
    if (_step > 0) _bubbles.tick(dt);
    if (_step == 2) _orbit(dt);
    _frame.value++;
  }

  /// Your habits circle Dot while you breathe.
  void _orbit(double dt) {
    final n = _picks.length;
    for (final (i, id) in _picks.indexed) {
      final b = _bubbles[id]..grow = 21;
      final a = i / n * math.pi * 2 - math.pi / 2 + _time * .35;
      final to = _dot.at + Offset(math.cos(a), math.sin(a)) * (_dot.r + 34);
      b
        ..held = true
        ..at = Offset.lerp(b.at, to, 1 - math.exp(-dt * 7))!;
    }
  }

  /// With reduced motion nothing travels: everything is simply in place.
  void _settle() {
    if (!_calm || !_placed || _ticker.isActive) return;
    _time = math.max(_time, 2);
    for (var i = 0; i < 260; i++) {
      _advance(1 / 60);
    }
    _dot.speed = Offset.zero;
  }

  // ---- What it looks like

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == 0,
    onPopInvokedWithResult: (did, _) {
      if (!did) _go(_step - 1);
    },
    child: Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, box) {
          _places = _Places(box.biggest, MediaQuery.paddingOf(context));
          _bubbles.box = _places.pit;
          if (!_placed) {
            // Where the launch screen left the logo's dot.
            _dot.at = _places.size.center(Offset.zero);
            _placed = true;
            _settle();
          }
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
            ),
            child: Listener(
              onPointerDown: (e) => _finger = e.localPosition,
              onPointerMove: (e) => _finger = e.localPosition,
              onPointerUp: (_) => _finger = null,
              child: Stack(
                children: [
                  Positioned.fill(child: _glow()),
                  if (_step == 2) Positioned.fill(child: _breathArea()),
                  if (_step > 0) Positioned.fill(child: _habits()),
                  Positioned.fill(child: _character()),
                  Positioned.fill(child: IgnorePointer(child: _words())),
                  Positioned.fromRect(rect: _places.header, child: _header()),
                  Positioned.fromRect(rect: _places.action, child: _action()),
                  Positioned.fill(child: IgnorePointer(child: _confetti())),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  /// Warm light that swells with your breath.
  Widget _glow() => AnimatedBuilder(
    animation: _frame,
    builder: (_, __) => CustomPaint(
      painter: _GlowPainter(_dot.at, _dot.r, _step == 2 ? _air : 0),
    ),
  );

  Widget _breathArea() => Semantics(
    button: true,
    label: 'Take a breath with Dot',
    onTap: _breatheForMe,
    child: Listener(
      key: const ValueKey('breathe'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => _inhale(),
      onPointerUp: (_) => _exhale(),
      onPointerCancel: (_) => _exhale(),
    ),
  );

  Widget _character() => AnimatedBuilder(
    animation: _frame,
    builder: (_, __) => Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(painter: DotPainter(_dot)),
            ),
          ),
        ),
        if (_step < 2)
          Positioned.fromRect(
            rect: Rect.fromCircle(
              center: _dot.at,
              radius: math.max(28, _dot.r),
            ),
            child: Semantics(
              button: true,
              label: 'Dot. Tap to say hello',
              onTap: _poke,
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('dot'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => _poke(),
                onPanStart: (d) => _press(_global(d)),
                onPanUpdate: (d) => _pull(_globalUpdate(d)),
                onPanEnd: (d) => _throw(d.velocity),
                onPanCancel: () => _throw(Velocity.zero),
              ),
            ),
          ),
      ],
    ),
  );

  // The touch area moves with Dot, so positions are read from the screen.
  Offset _local(Offset global) =>
      (context.findRenderObject()! as RenderBox).globalToLocal(global);
  DragStartDetails _global(DragStartDetails d) => DragStartDetails(
    globalPosition: d.globalPosition,
    localPosition: _local(d.globalPosition),
  );
  DragUpdateDetails _globalUpdate(DragUpdateDetails d) => DragUpdateDetails(
    globalPosition: d.globalPosition,
    localPosition: _local(d.globalPosition),
    delta: d.delta,
  );

  Widget _habits() => AnimatedBuilder(
    animation: _frame,
    builder: (_, __) => Stack(
      children: [
        for (final s in starters)
          if (_bubbles[s.id] case final b
              when b.at.dy < _places.size.height + 80 &&
                  (_step == 1 || !b.dropped || !_calm))
            Positioned.fromRect(
              key: ValueKey(s.id),
              rect: Rect.fromCircle(center: b.at, radius: b.r),
              child: IgnorePointer(
                ignoring: _step != 1,
                child: ExcludeSemantics(
                  excluding: _step != 1,
                  // They appear under the title, not across it.
                  child: Opacity(
                    opacity: _step == 1
                        ? ramp(
                            b.at.dy - b.r,
                            _places.pit.top - 46,
                            _places.pit.top,
                          )
                        : 1,
                    child: _bubble(b, s.name, s.emoji, C.habits[s.color]),
                  ),
                ),
              ),
            ),
      ],
    ),
  );

  Widget _bubble(Bubble b, String name, String emoji, Color color) {
    final on = _picks.contains(b.id), words = ramp(b.r, 28, 36);
    return Semantics(
      button: true,
      selected: on,
      label: name,
      onTap: () => _toggle(b.id),
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('pick-${b.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _toggle(b.id),
        onPanStart: (_) => b.held = true,
        onPanUpdate: (d) {
          b.place(_inPit(b.at + d.delta, b.r));
          if (_calm) _frame.value++;
        },
        onPanEnd: (d) {
          b.held = false;
          b.push(d.velocity.pixelsPerSecond / 120);
          _settle();
        },
        onPanCancel: () => b.held = false,
        child: AnimatedContainer(
          duration: M.quick,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: on ? color : Color.lerp(Colors.white, color, .13),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: b.r,
                height: b.r * (words > 0 ? .62 : .9),
                child: Emoji(emoji, b.r * (words > 0 ? .5 : .95)),
              ),
              if (words > 0)
                Opacity(
                  opacity: words,
                  child: SizedBox(
                    width: b.r * 1.62,
                    height: b.r * .62,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name.length > 9 ? _twoLines(name) : name,
                        textAlign: TextAlign.center,
                        style: T.strong.copyWith(
                          fontSize: 13,
                          height: 1.15,
                          color: on ? onColor(color) : C.ink,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Offset _inPit(Offset p, double r) => Offset(
    p.dx.clamp(_places.pit.left + r, _places.pit.right - r),
    p.dy.clamp(_places.pit.top + r, _places.pit.bottom - r),
  );

  /// Breaks at the space nearest the middle.
  static String _twoLines(String s) {
    final gaps = [
      for (var i = 0; i < s.length; i++)
        if (s[i] == ' ') i,
    ];
    if (gaps.isEmpty) return s;
    int off(int i) => (i - s.length ~/ 2).abs();
    final at = gaps.reduce((a, b) => off(b) < off(a) ? b : a);
    return s.replaceRange(at, at + 1, '\n');
  }

  Widget _words() {
    final (String big, String small) = switch ((_step, _breath)) {
      (0, _) when !_poked => ('Hi, I’m Dot.', 'Go on, give me a poke.'),
      (0, _) => ('Hehe. Hello!', 'Let’s build some small habits together.'),
      (1, _) => (
        'What matters to you?',
        'Tap a few. Toss them around if you like.',
      ),
      (_, _Breath.ready) when _hasty => (
        'Almost.',
        'Hold on until your lungs are full.',
      ),
      (_, _Breath.ready) => (
        'Let’s do the first one.',
        'Press and hold, and breathe in with me.',
      ),
      (_, _Breath.inhale) => ('Breathe in…', 'Slowly. Keep holding.'),
      (_, _Breath.full) => ('And let go.', 'Lift your finger.'),
      (_, _Breath.exhale) => ('Breathe out…', 'All the way.'),
      (_, _Breath.done) => (
        'That’s day one.',
        'Your first habit is already done.',
      ),
    };
    return Stack(
      children: [
        Positioned.fromRect(
          rect: _step == 0 ? _places.hello : _places.title,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            reverseDuration: const Duration(milliseconds: 140),
            switchInCurve: const Interval(.25, 1, curve: M.out),
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(
                  begin: Offset(0, _calm ? 0 : .12),
                  end: Offset.zero,
                ).animate(a),
                child: child,
              ),
            ),
            child: FittedBox(
              key: ValueKey(big),
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text(
                    big,
                    style: T.title.copyWith(fontSize: _step == 0 ? 36 : 29),
                  ),
                  const SizedBox(height: 6),
                  Text(small, style: T.small.copyWith(fontSize: 16)),
                ],
              ),
            ),
          ),
        ),
        if (_breath == _Breath.done)
          Positioned.fromRect(rect: _places.week, child: const _Week()),
      ],
    );
  }

  Widget _header() => Row(
    children: [
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: AnimatedOpacity(
            opacity: _step == 0 ? 0 : 1,
            duration: M.quick,
            child: IgnorePointer(
              ignoring: _step == 0,
              child: ExcludeSemantics(
                excluding: _step == 0,
                child: Press(
                  key: const ValueKey('back'),
                  label: 'Back',
                  scale: .9,
                  onTap: () => _go(_step - 1),
                  child: const SizedBox.square(
                    dimension: 48,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Icon(Icons.arrow_back, color: C.ink),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      Press(
        key: const ValueKey('skip'),
        onTap: _finish,
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: Text('Skip', style: T.strong),
        ),
      ),
    ],
  );

  /// While you breathe there is nothing to press but Dot.
  Widget _action() {
    final shown = _step < 2 || _breath == _Breath.done, n = _picks.length;
    return IgnorePointer(
      ignoring: !shown,
      child: ExcludeSemantics(
        excluding: !shown,
        child: AnimatedSlide(
          offset: Offset(0, shown || _calm ? 0 : .5),
          duration: M.base,
          curve: M.out,
          child: AnimatedOpacity(
            opacity: shown ? 1 : 0,
            duration: M.base,
            child: PillButton(
              switch (_step) {
                0 => 'Hi, Dot',
                1 when n == 0 => 'Pick at least one',
                1 => 'Start with $n',
                _ => 'Keep it going',
              },
              key: const ValueKey('next'),
              dark: true,
              onTap: _step == 1 && n == 0 ? null : () => _go(_step + 1),
            ),
          ),
        ),
      ),
    );
  }

  Widget _confetti() => AnimatedBuilder(
    animation: _frame,
    builder: (_, __) => _party > 2.4 || _calm
        ? const SizedBox()
        : CustomPaint(painter: _PartyPainter(_dot.at, _party)),
  );
}

/// The week ahead, with today already filled in.
class _Week extends StatelessWidget {
  const _Week();
  @override
  Widget build(BuildContext context) {
    final today = DateTime.now().weekday - 1;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          Enter(
            delay: 250 + wave(i),
            child: Column(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: i == 0 ? C.orange : C.fill,
                    shape: BoxShape.circle,
                  ),
                  child: i == 0
                      ? const Icon(Icons.check_rounded, color: C.ink, size: 22)
                      : null,
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: 38,
                  height: 18,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      i == 0 ? 'Today' : 'MTWTFSS'[(today + i) % 7],
                      textScaler: TextScaler.noScaling,
                      style: T.small.copyWith(
                        fontSize: 12,
                        color: i == 0 ? C.ink : C.grey,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.at, this.r, this.air);
  final Offset at;
  final double r, air;
  @override
  void paint(Canvas canvas, Size size) {
    if (air <= 0) return;
    for (final (reach, strength) in [(1.36, .16), (1.8, .1), (2.35, .06)]) {
      canvas.drawCircle(
        at,
        r * (1 + (reach - 1) * air),
        Paint()..color = C.orange.withValues(alpha: strength * air),
      );
    }
  }

  @override
  bool shouldRepaint(_GlowPainter o) => o.air != air || o.at != at;
}

class _PartyPainter extends CustomPainter {
  _PartyPainter(this.from, this.t);
  final Offset from;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(7);
    for (var i = 0; i < 70; i++) {
      final a = r.nextDouble() * math.pi * 2, v = 260 + r.nextDouble() * 520;
      final k = (1 - math.exp(-2.4 * t)) / 2.4, spin = r.nextDouble() * 12;
      final p =
          from +
          Offset(math.cos(a) * v * k, math.sin(a) * v * k - 60 * k) +
          Offset(0, 240 * t * t);
      canvas
        ..save()
        ..translate(p.dx, p.dy)
        ..rotate(spin * t);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: 6 + r.nextDouble() * 5,
            height: 11,
          ),
          const Radius.circular(3),
        ),
        Paint()
          ..color = [
            ...C.habits,
            C.lime,
          ][i % 7].withValues(alpha: 1 - ramp(t, 1.5, 2.4)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PartyPainter o) => true;
}

/// Where everything goes on this screen, from a small phone to a tablet.
class _Places {
  _Places(this.size, EdgeInsets pad) {
    final wide = math.min(size.width - 48, 420.0);
    final x = (size.width - wide) / 2, mid = size.width / 2;
    // On a tall tablet the content keeps together in the middle.
    final spare = math.max(0.0, size.height - pad.vertical - 860) / 2;
    header = Rect.fromLTWH(x, pad.top + spare + 4, wide, 48);
    final bottom = size.height - math.max(pad.bottom, 20) - spare - 4;
    action = Rect.fromLTWH(x, bottom - 58, wide, 58);
    final room = action.top - header.bottom, small = room < 480;

    big = (room * .17).clamp(56, 98);
    hello = Rect.fromLTWH(x, action.top - (small ? 112 : 150), wide, 84);
    meet = Offset(mid, (header.bottom + hello.top) / 2 - 4);

    watch = Offset(mid, header.top + 30);
    title = Rect.fromLTWH(x, header.bottom + 22, wide, 72);
    pit = Rect.fromLTRB(
      math.max(10, x - 14),
      title.bottom + 14,
      math.min(size.width - 10, x + wide + 14),
      action.top - 14,
    );

    week = Rect.fromLTWH(x, action.top - 84, wide, 64);
    final top = title.bottom, low = week.top;
    breathe = Offset(mid, (top + low) / 2 + 6);
    // Room for the habits circling outside.
    full = math.min((low + 84 - top) / 2 - 58, size.width / 2 - 62);
    full = full.clamp(big * .8 + 16, 150);
  }
  final Size size;
  late final Rect header, action, hello, title, pit, week;
  late final Offset meet, watch, breathe;
  late final double big;
  double full = 0;
}
