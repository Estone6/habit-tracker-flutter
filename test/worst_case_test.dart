// Realistic worst-case data on the smallest and largest text and screens.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/core/store.dart';
import 'package:habit_tracker/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 3, 30, 9);
Habit _h(
  String id,
  String name,
  String emoji,
  int color,
  int goal,
  String unit,
) => Habit(
  id: id,
  name: name,
  emoji: emoji,
  color: color,
  goal: goal,
  unit: unit,
  created: DateTime(2023, 1, 1),
);

/// Swap these in for the sample habits. Same shape, unkind values.
final worstCase = [
  _h(
    'long',
    'Benachrichtigungseinstellungen prüfen 🙃',
    '👩🏽‍💻',
    0,
    30,
    'Trinkgläser XL',
  ),
  _h('one', 'J', '✍️', 1, 1, 'times'),
  _h('viet', 'Đặng Thị Ngọc Hân: đọc sách mỗi tối', '📚', 3, 2, 'chương'),
  _h('rtl', 'قراءة عشر صفحات كل يوم', '🌙', 4, 1, 'times'),
  _h('tag', '<b>bold</b> &amp; **stars**', '🧠', 5, 12, 'x'),
];

void main() {
  Finder key(String k) => find.byKey(ValueKey(k));
  final sets = {
    'worst case': worstCase,
    'one habit': [worstCase[1]],
    'thirty habits': [
      for (var i = 0; i < 30; i++)
        _h('n$i', 'Habit number ${i + 1}', '💪', i % 6, 1 + i % 3, 'times'),
    ],
  };
  for (final (size, scale) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(402, 874), 2.0),
  ]) {
    for (final MapEntry(key: name, value: habits) in sets.entries) {
      testWidgets('$name at ${size.width.round()} x$scale', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearAllTestValues);
        SharedPreferences.setMockInitialValues({});
        final s = await Store.load(clock: () => _now);
        final bad = <String>[];
        final old = FlutterError.onError;
        var where = '';
        FlutterError.onError = (d) =>
            bad.add('$where: ${d.exceptionAsString().split('\n').first}');
        Future<void> go(String at, [Finder? f]) async {
          where = at;
          if (f != null) await t.tap(f, warnIfMissed: false);
          for (var i = 0; i < 90; i++) {
            await t.pump(const Duration(milliseconds: 25));
          }
        }

        s.finishOnboarding();
        await t.pumpWidget(HabitApp(store: s));
        await go('sign in');
        s.signIn(
          'Aleksandra Wiśniewska-Kowalczyk',
          'bartholomew.fitzgerald@northwind-industries-holdings.example.com',
        );
        s.clearData();
        habits.forEach(s.put);
        await go('home');
        await go('editor', key('add'));
        t.state<NavigatorState>(find.byType(Navigator).first).pop();
        await go('mood');
        await go('mood', key('mood'));
        t.state<NavigatorState>(find.byType(Navigator).first).pop();
        await go('home again');
        await t.ensureVisible(find.text(habits.first.name).first);
        await go('detail', find.text(habits.first.name).first);
        final nav = t.state<NavigatorState>(find.byType(Navigator).first);
        if (nav.canPop()) nav.pop();
        await go('home');
        await go('insights', key('tab1'));
        await go('profile', key('tab2'));
        FlutterError.onError = old;
        await t.pumpWidget(const SizedBox());
        expect(bad.toSet().join('\n'), isEmpty);
      });
    }
  }

  testWidgets('counts of one read properly', (t) async {
    t.view.physicalSize = const Size(402, 874);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final s = await Store.load(clock: () => _now);
    s
      ..finishOnboarding()
      ..signIn('Jo', 'a@b.test')
      ..clearData()
      ..put(worstCase[1]);
    await t.pumpWidget(HabitApp(store: s));
    Future<void> wait() async {
      for (var i = 0; i < 120; i++) {
        await t.pump(const Duration(milliseconds: 25));
      }
    }

    await wait();
    expect(find.text('0 of 1 habit done'), findsOneWidget);
    await t.tap(key('tab2'));
    await wait();
    expect(find.text('habit'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
