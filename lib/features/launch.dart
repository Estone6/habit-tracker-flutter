import 'package:flutter/material.dart';
import '../core/logo.dart';
import '../core/motion.dart';

/// The logo draws itself, then its dot opens into the first screen.
class Launch extends StatefulWidget {
  const Launch({super.key, required this.onDone, this.brief = false});

  /// Shorter for people who already use the app.
  final bool brief;
  final VoidCallback onDone;
  @override
  State<Launch> createState() => _LaunchState();
}

class _LaunchState extends State<Launch> with SingleTickerProviderStateMixin {
  static const _size = 150.0;
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.brief ? 550 : 1050),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _c.isCompleted) return;
    if (calm(context)) _c.duration = const Duration(milliseconds: 1);
    _c.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.white,
    // The dot sits in the exact middle, where the circle opens from.
    child: Center(
      child: Transform.translate(
        offset: const Offset(0, _size * (.5 - Logo.dotY)),
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Logo(size: _size, t: _c.value),
        ),
      ),
    ),
  );
}
