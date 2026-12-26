import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../insights/insights.dart';
import '../profile/profile.dart';
import 'habit_editor.dart';
import 'today.dart';

/// Three tabs and the add button.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  bool _adding = false;
  static const _tabs = [
    (Icons.check_circle_rounded, 'Today'),
    (Icons.bar_chart_rounded, 'Insights'),
    (Icons.person_rounded, 'Profile'),
  ];

  Future<void> _add() async {
    HapticFeedback.lightImpact();
    setState(() => _adding = true);
    await showSheet<void>(context, const HabitEditor());
    if (mounted) setState(() => _adding = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: true,
    body: Layers(index: _tab, children: const [Today(), Insights(), Profile()]),
    bottomNavigationBar: Stack(
      children: [
        // Lets the list fade out behind the bar. Taps still reach the list.
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, .5],
                  colors: [Color(0x00FAFAFA), C.page],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          minimum: const EdgeInsets.only(top: 26, bottom: 14),
          child: Enter(
            delay: 120,
            from: const Offset(0, 40),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _bar(),
                const SizedBox(width: 12),
                Press(
                  key: const ValueKey('add'),
                  scale: .94,
                  label: 'Add habit',
                  onTap: _add,
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                      color: C.lime,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x24000000),
                          blurRadius: 24,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: AnimatedRotation(
                      turns: _adding ? .375 : 0,
                      duration: M.of(context, M.base),
                      curve: M.out,
                      child: const Icon(Icons.add, size: 30, color: C.ink),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _bar() {
    const small = 54.0, wide = 118.0;
    final move = M.of(context, M.base);
    return Container(
      width: small * 2 + wide + 12,
      height: 64,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: const [
          BoxShadow(
            color: Color(0x24000000),
            blurRadius: 28,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: move,
            curve: M.out,
            left: 6 + _tab * small,
            top: 6,
            width: wide,
            height: 52,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: C.ink,
                borderRadius: BorderRadius.circular(26),
              ),
            ),
          ),
          for (final (i, (icon, label)) in _tabs.indexed)
            AnimatedPositioned(
              duration: move,
              curve: M.out,
              left: 6 + i * small + (i > _tab ? wide - small : 0),
              top: 6,
              width: i == _tab ? wide : small,
              height: 52,
              child: Press(
                key: ValueKey('tab$i'),
                label: label,
                selected: i == _tab,
                onTap: () {
                  if (i == _tab) return;
                  HapticFeedback.selectionClick();
                  setState(() => _tab = i);
                },
                child: ClipRect(
                  child: OverflowBox(
                    minWidth: 0,
                    maxWidth: double.infinity,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TweenAnimationBuilder(
                          tween: ColorTween(
                            end: i == _tab ? Colors.white : C.grey,
                          ),
                          duration: M.quick,
                          builder: (_, color, __) =>
                              Icon(icon, size: 24, color: color),
                        ),
                        AnimatedSize(
                          duration: move,
                          curve: M.out,
                          child: i == _tab
                              ? Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: Text(
                                    label,
                                    textScaler: TextScaler.noScaling,
                                    style: T.strong.copyWith(
                                      fontSize: 15,
                                      color: Colors.white,
                                    ),
                                  ),
                                )
                              : const SizedBox(height: 24),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A page whose title stays put while the content scrolls beneath it.
class TabPage extends StatelessWidget {
  const TabPage({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  static double side(BuildContext c) =>
      ((MediaQuery.sizeOf(c).width - 560) / 2).clamp(20.0, 999.0);

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context), side = TabPage.side(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(side, pad.top + 14, side, 0),
          child: Text(title, style: T.title),
        ),
        Expanded(
          child: FadeTop(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(side, 18, side, pad.bottom + 20),
              // The page slides in as one. Its charts do the rest.
              child: Column(children: children),
            ),
          ),
        ),
      ],
    );
  }
}

/// Softens content as it slides under a fixed header.
class FadeTop extends StatelessWidget {
  const FadeTop({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: child),
      const Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: 16,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [C.page, Color(0x00FAFAFA)],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
