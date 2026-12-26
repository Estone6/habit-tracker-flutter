import 'package:flutter/material.dart';
import 'core/motion.dart';
import 'core/store.dart';
import 'core/theme.dart';
import 'features/auth/sign_in.dart';
import 'features/home/shell.dart';
import 'features/launch.dart';
import 'features/onboarding/onboarding.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(HabitApp(store: await Store.load()));
}

class HabitApp extends StatelessWidget {
  const HabitApp({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) => StoreScope(
    store: store,
    child: MaterialApp(
      title: 'Habit Tracker',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: const _Stages(),
    ),
  );
}

class _Stages extends StatefulWidget {
  const _Stages();
  @override
  State<_Stages> createState() => _StagesState();
}

class _StagesState extends State<_Stages> {
  bool _launching = true, _opening = false;
  double _y = .5; // where the next circle opens from
  Key? _shown;
  final _runs = <Key, Animation<double>>{};

  /// Screens replaced before they had finished opening. They close again from
  /// where they were instead of snapping open first.
  final _cut = <Key>{};

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final key = ValueKey(_launching ? 'launch' : store.stage.name);
    if (_shown != key) {
      _cut.remove(key);
      if ((_runs[_shown]?.value ?? 1) < 1) _cut.add(_shown!);
      _y = _opening
          ? .5
          : store.stage == Stage.home
          ? .37
          : .46;
      _opening = _launching;
      _shown = key;
    }
    return AnimatedSwitcher(
      duration: Duration(milliseconds: calm(context) ? 200 : 700),
      layoutBuilder: (now, before) =>
          Stack(fit: StackFit.expand, children: [...before, ?now]),
      transitionBuilder: (child, a) {
        // The old screen waits, fully shown, underneath the new one.
        if (child.key == key) _runs[key] = a;
        final run = child.key == key || _cut.contains(child.key)
            ? a
            : kAlwaysCompleteAnimation;
        // The logo's dot is already Dot: only the letter fades around it.
        if (child.key == const ValueKey('onboarding')) {
          return FadeTransition(
            opacity: run.drive(CurveTween(curve: const Interval(0, .1))),
            child: child,
          );
        }
        return calm(context)
            ? FadeTransition(opacity: run, child: child)
            : CircleReveal(animation: run, y: _y, child: child);
      },
      child: _launching
          ? Launch(
              key: key,
              brief: store.stage == Stage.home,
              onDone: () => setState(() => _launching = false),
            )
          : switch (store.stage) {
              Stage.onboarding => ColoredBox(
                key: key,
                color: Colors.white,
                child: Onboarding(onDone: store.finishOnboarding),
              ),
              Stage.signIn => SignIn(key: key),
              Stage.home => Shell(key: key),
            },
    );
  }
}
