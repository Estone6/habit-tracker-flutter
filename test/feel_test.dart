// How the app behaves when you change your mind half way through an animation.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/core/store.dart';
import 'package:habit_tracker/core/theme.dart';
import 'package:habit_tracker/features/home/habit_card.dart';
import 'package:habit_tracker/features/home/habit_detail.dart';
import 'package:habit_tracker/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String k) => find.byKey(ValueKey(k));
const frame = Duration(milliseconds: 16);

Future<void> wait(WidgetTester t, [int ms = 2400]) async {
  for (var i = 0; i < ms; i += 16) {
    await t.pump(frame);
  }
}

Future<Store> home(
  WidgetTester t, {
  bool calm = false,
  bool signedIn = true,
}) async {
  t.view.physicalSize = const Size(402, 874);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  if (calm) {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAllTestValues);
  }
  SharedPreferences.setMockInitialValues({});
  final s = await Store.load(clock: () => DateTime(2026, 3, 30, 9));
  s.finishOnboarding();
  if (signedIn) s.signIn('Maya', 'maya@example.com');
  await t.pumpWidget(HabitApp(store: s));
  await wait(t, 4000);
  addTearDown(() => t.pumpWidget(const SizedBox()));
  return s;
}

Future<void> breathe(WidgetTester t) async {
  final g = await t.startGesture(
    t.getCenter(find.byKey(const ValueKey('breathe'))),
  );
  await wait(t, 3600);
  await g.up();
  await wait(t, 4000);
}

void main() {
  double pageWidth(WidgetTester t) => t
      .getSize(
        find
            .ancestor(
              of: find.byType(HabitDetail),
              matching: find.byType(Container),
            )
            .first,
      )
      .width;

  for (final ms in [96, 192, 320]) {
    testWidgets('closing a habit $ms ms after opening does not jump', (
      t,
    ) async {
      await home(t);
      await t.tap(find.text('Morning walk'));
      await t.pump();
      await wait(t, ms);
      final a = pageWidth(t);
      await t.pump(frame);
      final b = pageWidth(t);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pump(frame);
      final c = pageWidth(t);
      debugPrint('close at $ms ms: ${a.round()} ${b.round()} -> ${c.round()}');
      expect((c - b).abs(), lessThan((b - a).abs() + 8));
      await wait(t);
      expect(find.byType(HabitDetail), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('logging twice quickly carries on from where the ring is', (
    t,
  ) async {
    await home(t);
    double ring() =>
        (t
                    .widget<CustomPaint>(
                      find.descendant(
                        of: key('bump-water'),
                        matching: find.byType(CustomPaint),
                      ),
                    )
                    .painter!
                as CheckPainter)
            .v;
    await t.tap(key('bump-water'));
    await wait(t, 96);
    final before = ring();
    await t.tap(key('bump-water'));
    await t.pump();
    final after = ring();
    debugPrint(
      'ring ${before.toStringAsFixed(3)} -> ${after.toStringAsFixed(3)}',
    );
    expect(after, closeTo(before, .02));
  });

  testWidgets('a quick tap still gives press feedback', (t) async {
    await home(t);
    final g = await t.startGesture(t.getCenter(key('add')));
    var low = 1.0;
    for (var i = 0; i < 5; i++) {
      await t.pump(frame);
      final m = t
          .renderObject<RenderBox>(
            find.descendant(of: key('add'), matching: find.byIcon(Icons.add)),
          )
          .getTransformTo(t.renderObject(key('add')));
      low = math.min(
        low,
        math.sqrt(
          m.entry(0, 0) * m.entry(0, 0) + m.entry(1, 0) * m.entry(1, 0),
        ),
      );
    }
    await g.up();
    debugPrint('scale within 80 ms: ${low.toStringAsFixed(3)}');
    expect(low, lessThan(.99));
    await wait(t);
  });

  testWidgets('there and back between tabs, then open a habit', (t) async {
    await home(t);
    await t.tap(key('tab1'));
    await wait(t, 80);
    await t.tap(key('tab0'));
    await wait(t, 80);
    await t.tap(find.text('Morning walk').last, warnIfMissed: false);
    await wait(t);
    expect(t.takeException(), isNull);
  });

  testWidgets('a tab keeps its place when you come back', (t) async {
    await home(t);
    await t.tap(key('day2'));
    await wait(t);
    await t.tap(key('tab1'));
    await wait(t);
    await t.tap(key('tab0'));
    await wait(t);
    expect(find.text('Sat'), findsNWidgets(2)); // the strip and the heading
  });

  testWidgets('the detail page follows the finger, and can be put back', (
    t,
  ) async {
    await home(t);
    await t.tap(find.text('Morning walk'));
    await wait(t);
    double x() => t.getTopLeft(find.byType(HabitDetail)).dx;
    expect(x(), 0);
    final g = await t.startGesture(const Offset(100, 300));
    await g.moveBy(const Offset(30, 0));
    await t.pump(frame);
    final at = x();
    await g.moveBy(const Offset(50, 0));
    await t.pump(frame);
    debugPrint('finger moved 50, page moved ${(x() - at).round()}');
    expect(x() - at, closeTo(50, 1));
    await t.pump(const Duration(milliseconds: 200)); // held still
    await g.up();
    await wait(t);
    expect(find.byType(HabitDetail), findsOneWidget);
    expect(x(), closeTo(0, .5));
    await t.flingFrom(const Offset(100, 300), const Offset(140, 0), 1200);
    await wait(t);
    expect(find.byType(HabitDetail), findsNothing);
  });

  testWidgets('back and forth on sign-in keeps working', (t) async {
    final s = await home(t, signedIn: false);
    Finder input(String k) =>
        find.descendant(of: key(k), matching: find.byType(TextField));
    await t.enterText(input('name'), 'Maya');
    await t.enterText(input('email'), 'maya@example.com');
    await t.pump();
    await t.tap(key('continue'));
    await wait(t, 96);
    await t.tap(find.text('Change email'));
    await wait(t, 96);
    await t.tap(key('continue').last);
    await wait(t, 96);
    expect(t.takeException(), isNull);
    await wait(t, 600);
    t.testTextInput.enterText('1234');
    await wait(t);
    expect(s.stage, Stage.home);
    expect(t.takeException(), isNull);
  });

  for (final calm in [false, true]) {
    testWidgets('comes to rest when nothing happens, reduced motion: $calm', (
      t,
    ) async {
      await home(t, calm: calm);
      await wait(t, 6000);
      debugPrint(
        'home still animating: ${SchedulerBinding.instance.transientCallbackCount > 0}',
      );
      final homeBusy = SchedulerBinding.instance.transientCallbackCount;
      await t.tap(key('tab2'));
      await wait(t, 10000);
      final profileBusy = SchedulerBinding.instance.transientCallbackCount;
      debugPrint('profile still animating: ${profileBusy > 0}');
      expect((homeBusy, profileBusy), (0, 0));
    });
  }

  testWidgets('a sheet closed while opening turns round where it is', (
    t,
  ) async {
    await home(t);
    double top() => t.getTopLeft(find.byType(BottomSheet)).dy;
    await t.tap(key('add'));
    await t.pump();
    await wait(t, 112);
    final a = top();
    await t.pump(frame);
    final b = top();
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pump(frame);
    final c = top();
    debugPrint('sheet ${a.round()} ${b.round()} -> ${c.round()}');
    expect((c - b).abs(), lessThan((b - a).abs() + 30));
    await wait(t);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets(
    'removing a habit takes effect at once and closes the gap smoothly',
    (t) async {
      final s = await home(t);
      await t.tap(find.text('Morning walk'));
      await wait(t);
      await t.tap(key('remove'));
      await t.pump();
      expect(s.habits.any((h) => h.id == 'walk'), isFalse);
      var y = t.getTopLeft(key('habit-read')).dy, step = 0.0;
      final start = y;
      for (var i = 0; i < 60; i++) {
        await t.pump(frame);
        final now = t.getTopLeft(key('habit-read')).dy;
        step = math.max(step, (y - now).abs());
        y = now;
      }
      debugPrint(
        'gap closed ${(start - y).round()} px, biggest step ${step.round()}',
      );
      expect(start - y, greaterThan(70));
      expect(step, lessThan(45));
      await t.tap(find.text('Undo'));
      await wait(t);
      expect(find.text('Morning walk'), findsOneWidget);
      // And again by swiping, which has its own way of closing the gap.
      await t.fling(find.text('Morning walk'), const Offset(-300, 0), 1500);
      await wait(t, 1200);
      expect(s.habits.any((h) => h.id == 'walk'), isFalse);
      await t.tap(find.text('Undo'));
      await wait(t);
      expect(find.text('Morning walk'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('looking at another day keeps the cards and sets off no bursts', (
    t,
  ) async {
    await home(t);
    final before = t.state(key('habit-water'));
    for (final d in [3, 1, 4, 0, 2]) {
      await t.tap(key('day$d'));
      await wait(t, 64);
      expect(
        t
            .widget<Opacity>(
              find
                  .ancestor(
                    of: key('habit-water'),
                    matching: find.byType(Opacity),
                  )
                  .first,
            )
            .opacity,
        1,
      );
    }
    expect(t.state(key('habit-water')), same(before));
    await wait(t);
    expect(t.takeException(), isNull);
  });

  testWidgets('five quick tab changes end on the last one', (t) async {
    await home(t);
    for (final i in [1, 2, 0, 2, 1]) {
      await t.tap(key('tab$i'));
      await wait(t, 48);
    }
    await wait(t);
    expect(find.text('Last 30 Days'), findsOneWidget);
    expect(find.text('best streak'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a page behind a closing one takes taps straight away', (
    t,
  ) async {
    await home(t);
    await t.tap(find.text('Morning walk'));
    await wait(t);
    await t.tap(key('close'));
    await wait(t, 64);
    await t.tap(key('tab1'));
    await wait(t);
    expect(find.text('Last 30 Days'), findsOneWidget);
  });

  testWidgets('reduced motion still lets you swipe back', (t) async {
    await home(t, calm: true);
    await t.tap(find.text('Morning walk'));
    await wait(t);
    await t.flingFrom(const Offset(100, 300), const Offset(140, 0), 1200);
    await wait(t);
    expect(find.byType(HabitDetail), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('reduced motion onboarding', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    SharedPreferences.setMockInitialValues({});
    final s = await Store.load(clock: () => DateTime(2026, 3, 30, 9));
    await t.pumpWidget(HabitApp(store: s));
    await wait(t);
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    for (var i = 0; i < 3; i++) {
      if (i == 1) await t.tap(key('pick-read'));
      if (i == 2) await breathe(t);
      await t.pump();
      await t.tap(key('next').last);
      await wait(t, 640);
    }
    expect(s.stage, Stage.signIn);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('digits are all the same width', (t) async {
    // The test font is always monospaced, so check the setting itself.
    expect(T.number.fontFeatures, contains(const FontFeature.tabularFigures()));
  });

  for (final gap in [48, 96, 160, 320, 640]) {
    testWidgets('a tap $gap ms after swiping a page away counts', (t) async {
      await home(t);
      await t.tap(find.text('Morning walk'));
      await wait(t);
      await t.flingFrom(const Offset(80, 400), const Offset(180, 5), 1000);
      await wait(t, gap);
      await t.tap(key('tab1'), warnIfMissed: false);
      await wait(t);
      expect(find.text('Last 30 Days'), findsOneWidget);
    });
  }

  testWidgets('a swipe catches the page while it is still opening', (t) async {
    await home(t);
    await t.tap(find.text('Morning walk'));
    await t.pump();
    await wait(t, 48);
    await t.flingFrom(const Offset(80, 440), const Offset(180, 5), 1000);
    await wait(t);
    expect(find.byType(HabitDetail), findsNothing);
    expect(t.takeException(), isNull);
  });
}
