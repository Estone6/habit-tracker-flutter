import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/badge.dart';
import '../../core/motion.dart';
import '../../core/logo.dart';
import '../../core/store.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../home/shell.dart';
import '../onboarding/start_sheet.dart';

class Profile extends StatelessWidget {
  const Profile({super.key});

  Future<void> _confirm(
    BuildContext context,
    String title,
    String body,
    String action,
    VoidCallback run,
  ) async {
    final yes = await showSheet<bool>(
      context,
      Builder(
        builder: (c) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: T.title),
            const SizedBox(height: 8),
            Text(body, style: T.small.copyWith(fontSize: 16)),
            const SizedBox(height: 24),
            PillButton(
              action,
              key: const ValueKey('confirm'),
              dark: true,
              onTap: () => Navigator.pop(c, true),
            ),
            const SizedBox(height: 6),
            Press(
              onTap: () => Navigator.pop(c, false),
              child: const Padding(
                padding: EdgeInsets.all(15),
                child: Text(
                  'Cancel',
                  textAlign: TextAlign.center,
                  style: T.strong,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (yes ?? false) run();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    Widget row(
      String key,
      IconData i,
      String text,
      VoidCallback onTap, {
      Color color = C.ink,
    }) => Press(
      key: ValueKey(key),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Icon(i, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Text(text, style: T.strong.copyWith(color: color)),
            ),
            const Icon(Icons.chevron_right, color: C.grey),
          ],
        ),
      ),
    );
    final (time, half) = clock(s.start);
    final best = s.habits.fold(0, (a, h) => math.max(a, s.streak(h)));
    return TabPage(
      title: 'Profile',
      children: [
        NameBadge(name: s.name, progress: s.progress(s.today) ?? 0),
        const SizedBox(height: 10),
        Text(s.name, textAlign: TextAlign.center, style: T.title),
        Text(s.email, textAlign: TextAlign.center, style: T.small),
        const SizedBox(height: 22),
        Panel(
          child: Row(
            children: [
              _stat(best, 'best streak'),
              _stat(s.checkIns, plural(s.checkIns, 'check-in')),
              _stat(s.habits.length, plural(s.habits.length, 'habit')),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Column(
            children: [
              row(
                'start',
                Icons.wb_twilight,
                'Day starts at $time $half',
                () => showSheet<void>(context, const StartSheet()),
              ),
              const Divider(height: 1, color: C.line),
              row(
                'clear',
                Icons.delete_sweep_outlined,
                'Clear all habits',
                () => _confirm(
                  context,
                  'Clear All Habits?',
                  'This removes every habit, check-in and mood from this phone. It can’t be undone.',
                  'Clear everything',
                  s.clearData,
                ),
              ),
              const Divider(height: 1, color: C.line),
              row(
                'restart',
                Icons.replay,
                'Restart the demo',
                () => _confirm(
                  context,
                  'Restart the Demo?',
                  'You’ll go back to onboarding, and everything on this phone is reset.',
                  'Restart',
                  s.restartDemo,
                ),
              ),
              const Divider(height: 1, color: C.line),
              row('signOut', Icons.logout, 'Sign out', s.signOut),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ExcludeSemantics(child: Logo(size: 34)),
            SizedBox(width: 6),
            Flexible(child: Text('Habit Tracker', style: T.heading)),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Demo app. Everything stays on this phone.',
          textAlign: TextAlign.center,
          style: T.small,
        ),
      ],
    );
  }

  Widget _stat(int n, String label) => Expanded(
    child: Column(
      children: [
        CountUp(n, style: T.number.copyWith(fontSize: 30)),
        Text(label, textAlign: TextAlign.center, style: T.small),
      ],
    ),
  );
}
