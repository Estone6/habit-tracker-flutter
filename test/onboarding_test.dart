import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/core/store.dart';
import 'package:habit_tracker/features/onboarding/onboarding.dart';

void main() {
  Finder key(String k) => find.byKey(ValueKey(k));
  Future<void> wait(WidgetTester t, [int ms = 2400]) async {
    for (var i = 0; i < ms ~/ 16; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  Future<List<List<String>>> open(
    WidgetTester t, {
    Size size = const Size(402, 874),
    double scale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final done = <List<String>>[];
    await t.pumpWidget(MaterialApp(home: Onboarding(onDone: done.add)));
    addTearDown(() => t.pumpWidget(const SizedBox()));
    await wait(t);
    return done;
  }

  Future<void> hold(WidgetTester t, int ms) async {
    final g = await t.startGesture(t.getCenter(key('breathe')));
    await wait(t, ms);
    await g.up();
    await wait(t, 3200);
  }

  for (final (size, scale) in const [
    (Size(320, 568), 1.0),
    (Size(375, 667), 1.0),
    (Size(375, 667), 2.0),
    (Size(402, 874), 1.0),
    (Size(402, 874), 1.4),
    (Size(1024, 1366), 1.0),
  ]) {
    testWidgets('the whole way at $size x$scale', (t) async {
      final done = await open(t, size: size, scale: scale);
      await t.tap(key('dot'));
      await wait(t, 600);
      expect(find.text('Hehe. Hello!'), findsOneWidget);
      await t.tap(key('next'));
      await wait(t, 4000);

      // The bubbles have landed: big enough, inside, and not on each other.
      final title = t.getRect(find.text('What matters to you?'));
      final next = t.getRect(key('next'));
      final all = [for (final s in starters) t.getRect(key('pick-${s.id}'))];
      for (final (i, a) in all.indexed) {
        expect(a.width, greaterThanOrEqualTo(60));
        expect(a.top, greaterThan(title.bottom));
        expect(a.bottom, lessThanOrEqualTo(next.top));
        expect(a.left, greaterThanOrEqualTo(0));
        expect(a.right, lessThanOrEqualTo(size.width));
        for (final b in all.skip(i + 1)) {
          final gap = (a.center - b.center).distance;
          expect(gap, greaterThan((a.width + b.width) / 2 - 3));
        }
      }

      // It waits for one habit. Tapping again puts it back.
      await t.tap(key('next'));
      await t.pump();
      expect(find.text('Pick at least one'), findsOneWidget);
      for (final id in ['read', 'water', 'fruit', 'fruit']) {
        await t.tap(key('pick-$id'));
        await wait(t, 300);
      }
      expect(find.text('Start with 2'), findsOneWidget);
      await t.tap(key('next'));
      await wait(t);

      // Letting go early asks again. A full breath finishes the first day.
      await hold(t, 700);
      expect(find.text('Almost.'), findsOneWidget);
      await hold(t, 3500);
      expect(find.text('That’s day one.'), findsOneWidget);
      await t.tap(key('next'));
      expect(done.single, ['water', 'read', firstBreath]);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('skipping keeps the suggested habits', (t) async {
    final done = await open(t);
    await t.tap(key('skip'));
    expect(done.single, suggested);
  });

  testWidgets('Dot follows the finger and comes back', (t) async {
    await open(t);
    final home = t.getCenter(key('dot'));
    final g = await t.startGesture(home);
    await g.moveBy(const Offset(40, 0));
    await wait(t, 32);
    final from = t.getCenter(key('dot'));
    await g.moveBy(const Offset(50, 60));
    await wait(t, 32);
    expect(
      (t.getCenter(key('dot')) - from - const Offset(50, 60)).distance,
      lessThan(1),
    );
    await g.up();
    await wait(t);
    expect((t.getCenter(key('dot')) - home).distance, lessThan(6));
  });

  testWidgets('a thrown bubble stays in the box and off the others', (t) async {
    await open(t);
    await t.tap(key('next'));
    await wait(t, 4000);
    await t.fling(key('pick-read'), const Offset(-160, -200), 3000);
    await wait(t, 3000);
    final r = t.getRect(key('pick-read'));
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.bottom, lessThanOrEqualTo(t.getRect(key('next')).top));
    expect(find.text('Pick at least one'), findsOneWidget); // not a tap
  });

  testWidgets('hurrying never gets stuck', (t) async {
    final done = await open(t);
    await t.tap(key('next'));
    await wait(t, 700);
    await t.tap(key('pick-walk'));
    await t.pump();
    await t.tap(key('next'));
    await wait(t, 64);
    // Leaving in the middle of a breath starts it fresh.
    final g = await t.startGesture(t.getCenter(key('breathe')));
    await wait(t, 500);
    await g.up();
    await t.tap(key('back'));
    await wait(t, 64);
    await t.tap(key('next'));
    await wait(t, 64);
    await t.tap(key('skip'));
    expect(done.single, ['walk']);
    expect(t.takeException(), isNull);
  });

  testWidgets('works with a screen reader', (t) async {
    final semantics = t.ensureSemantics();
    final done = await open(t);
    await t.tap(key('next'));
    await wait(t, 4000);
    final read = t.getSemantics(find.bySemanticsLabel('Read'));
    t.semantics.tap(find.semantics.byLabel('Read'));
    await wait(t, 300);
    expect(read.label, 'Read');
    await t.tap(key('next'));
    await wait(t);
    t.semantics.tap(find.semantics.byLabel('Take a breath with Dot'));
    await wait(t, 600);
    await t.tap(key('next'));
    expect(done.single, ['read', firstBreath]);
    semantics.dispose();
  });
}
