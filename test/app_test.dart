import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/core/store.dart';
import 'package:habit_tracker/features/home/day_arc.dart';
import 'package:habit_tracker/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Finder key(String k) => find.byKey(ValueKey(k));

  for (final (size, scale) in const [
    (Size(375, 667), 1.0),
    (Size(402, 874), 1.0),
    (Size(402, 874), 1.3),
    (Size(1024, 1366), 1.0),
  ]) {
    testWidgets('new user to finished day at $size x$scale', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      SharedPreferences.setMockInitialValues({});
      final s = await Store.load(clock: () => DateTime(2026, 3, 30, 9));

      Future<void> wait([int frames = 80]) async {
        for (var i = 0; i < frames; i++) {
          await t.pump(const Duration(milliseconds: 25));
        }
      }

      // Scrolls the way a thumb does, until [f] is clear of the header and bar.
      Future<void> reveal(Finder f) async {
        for (var i = 0; i < 40; i++) {
          final top = t.getRect(find.byType(DayArc)).bottom;
          final low = t.getRect(key('tab0')).top - 8;
          final y = t.getCenter(f).dy;
          if (y > top + 12 && y < low) return;
          await t.dragFrom(
            Offset(size.width / 2, (top + low) / 2),
            Offset(0, y >= low ? -70 : 70),
          );
          await wait(16);
        }
        fail('could not scroll to $f');
      }

      Future<void> tap(Finder f, {bool scroll = true}) async {
        if (scroll) await t.ensureVisible(f);
        await t.pump();
        await t.tap(f);
        await wait();
      }

      await t.pumpWidget(HabitApp(store: s));
      await wait();
      for (var i = 0; i < 3; i++) {
        if (i == 1) {
          for (final id in suggested) {
            await tap(key('pick-$id'));
          }
        }
        if (i == 2) {
          final g = await t.startGesture(t.getCenter(key('breathe')));
          await wait(150);
          await g.up();
          await wait(160);
        }
        await tap(key('next'));
      }
      expect(s.stage, Stage.signIn);
      expect(s.picks, [...suggested, firstBreath]);

      // Bad input is explained, not accepted.
      await tap(key('continue'));
      expect(find.text('Enter your name'), findsOneWidget);
      Finder input(String k) =>
          find.descendant(of: key(k), matching: find.byType(TextField));
      await t.enterText(input('name'), 'Maya');
      await t.enterText(input('email'), 'nope');
      await tap(key('continue'));
      expect(find.textContaining('Enter an email'), findsOneWidget);
      await t.enterText(input('email'), 'maya@example.com');
      await tap(key('continue'));
      // Typed straight away, without tapping the boxes first.
      final code = t.widget<EditableText>(
        find.descendant(
          of: key('codeField'),
          matching: find.byType(EditableText),
        ),
      );
      expect(code.focusNode.hasFocus, isTrue);
      t.testTextInput.enterText('1234');
      await wait();
      expect(s.stage, Stage.home);
      await wait(); // the reveal
      expect(find.textContaining('Good morning'), findsOneWidget);

      // Finish the day.
      for (final h in [...s.habits]) {
        for (var i = 0; i < h.goal && !s.isDone(h, s.today); i++) {
          await reveal(key('bump-${h.id}'));
          await t.tap(key('bump-${h.id}'));
          await t.pump(const Duration(milliseconds: 700));
        }
      }
      expect(s.progress(s.today), 1);
      await wait();

      // The greeting and dates stay put while the list moves.
      final before = t.getTopLeft(key('day0'));
      await t.drag(find.byType(DayArc), const Offset(0, -400));
      await wait();
      expect(t.getTopLeft(key('day0')), before);
      // A tablet has room for everything, so nothing needs to close.
      expect(
        t.getSize(find.byType(DayArc)).height,
        size.width > 900 ? DayArc.tall : DayArc.slim,
      );

      // Add one.
      await tap(key('add'));
      await t.enterText(input('habitName'), 'Guitar');
      await t.pump();
      await tap(key('saveHabit'));
      expect(s.habits.last.name, 'Guitar');

      // Mood
      await tap(key('mood'), scroll: false);
      await tap(key('saveMood'));
      expect(s.mood(s.today), 3);

      // Details, remove, undo
      await reveal(find.text('Morning walk'));
      await tap(find.text('Morning walk'), scroll: false);
      expect(find.text('last 30 days'), findsOneWidget);
      await tap(key('remove'));
      expect(s.habits.any((h) => h.id == 'walk'), isFalse);
      await t.tap(find.text('Undo'));
      await wait();
      expect(s.habits.any((h) => h.id == 'walk'), isTrue);

      await tap(key('tab1'));
      expect(find.text('Last 30 Days'), findsOneWidget);
      await tap(key('tab2'));
      await tap(key('clear'));
      await tap(key('confirm'));
      expect(s.habits, isEmpty);
      await tap(key('tab0'));
      expect(find.text('Start with one small habit'), findsOneWidget);
      await tap(key('tab2'));
      await tap(key('signOut'));
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('reduced motion shows every screen at once', (t) async {
    t.view.physicalSize = const Size(402, 874);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    SharedPreferences.setMockInitialValues({});
    final s = await Store.load(clock: () => DateTime(2026, 3, 30, 9));
    s.finishOnboarding();
    s.signIn('Maya', 'maya@example.com');
    await t.pumpWidget(HabitApp(store: s));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 25));
    }
    expect(find.text('Morning walk'), findsOneWidget);
    final faded = t
        .widgetList<Opacity>(
          find.ancestor(
            of: find.text('Morning walk'),
            matching: find.byType(Opacity),
          ),
        )
        .where((o) => o.opacity < 1);
    expect(faded, isEmpty);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
