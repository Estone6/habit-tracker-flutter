import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/core/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  var now = DateTime(2026, 3, 30, 9); // a Monday, just after a clock change
  Future<Store> open() => Store.load(clock: () => now);
  Habit habit({int goal = 1, Set<int> days = const {1, 2, 3, 4, 5, 6, 7}}) =>
      Habit(
        id: 'a',
        name: 'A',
        emoji: '💧',
        goal: goal,
        days: days,
        created: DateTime(2026, 3, 1),
      );

  setUp(() {
    now = DateTime(2026, 3, 30, 9);
    SharedPreferences.setMockInitialValues({});
  });

  test('streak survives an unfinished today, breaks on a miss', () async {
    final s = await open(), h = habit();
    s.put(h);
    for (final i in [1, 2, 3, 5]) {
      s.setCount(h, addDays(s.today, -i), 1);
    }
    expect(s.streak(h), 3);
    s.bump(h, s.today);
    expect(s.streak(h), 4);
  });

  test('streak skips days the habit is not due', () async {
    final s = await open(), h = habit(days: {1, 5}); // Mon, Fri
    s.put(h);
    s.setCount(h, DateTime(2026, 3, 27), 1);
    s.setCount(h, DateTime(2026, 3, 23), 1);
    expect(s.streak(h), 2);
    expect(s.due(DateTime(2026, 3, 28)), isEmpty);
  });

  test('counts build to the goal, then clear', () async {
    final s = await open(), h = habit(goal: 3);
    s.put(h);
    s.bump(h, s.today);
    expect(s.progress(s.today), closeTo(1 / 3, .001));
    s.bump(h, s.today);
    s.bump(h, s.today);
    expect(s.isDone(h, s.today), isTrue);
    s.bump(h, s.today);
    expect(s.count(h, s.today), 0);
  });

  test('undo restores position and history', () async {
    final s = await open();
    s.signIn('Maya', 'm@x.co');
    final h = s.habits[1], order = [for (final x in s.habits) x.id];
    final streak = s.streak(h), undo = s.remove(h);
    expect(s.habits.length, 4);
    undo();
    undo();
    expect([for (final x in s.habits) x.id], order);
    expect(s.streak(h), streak);
  });

  test('everything survives a restart, and a new day starts empty', () async {
    final a = await open();
    a.finishOnboarding(['read', 'water', firstBreath]);
    a.setStart(6 * 60);
    a.signIn('Maya', 'm@x.co');
    a.setMood(a.today, 4);
    a.bump(a.habits.first, a.today);
    final b = await open();
    expect(b.stage, Stage.home);
    expect((b.name, b.start, b.mood(b.today)), ('Maya', 360, 4));
    expect([for (final h in b.habits) h.id], ['water', 'read', firstBreath]);
    expect(b.streak(b.habits.last), 1);
    expect(b.count(b.habits.first, b.today), 3);
    now = DateTime(2026, 3, 31, 0, 1);
    expect(b.progress(b.today), 0);
    expect(b.streak(b.habits[1]), a.streak(a.habits[1]));
  });

  test('unreadable data is set aside instead of crashing', () async {
    SharedPreferences.setMockInitialValues({'habit_app_v1': '{"stage":"??"}'});
    expect((await open()).stage, Stage.onboarding);
    final p = await SharedPreferences.getInstance();
    expect(p.getString('habit_app_v1_unreadable'), isNotNull);
  });

  test('a save from before the new onboarding still opens', () async {
    final a = await open();
    a.finishOnboarding();
    a.signIn('Maya', 'm@x.co');
    final p = await SharedPreferences.getInstance();
    final old = jsonDecode(p.getString('habit_app_v1')!) as Map;
    old
      ..remove('picks')
      ..remove('start')
      ..['gender'] = 1
      ..['moods'] = {dayKey(a.today): 6, dayKey(addDays(a.today, -1)): 5};
    SharedPreferences.setMockInitialValues({'habit_app_v1': jsonEncode(old)});
    final b = await open();
    expect((b.stage, b.start, b.habits.length), (Stage.home, 420, 5));
    expect((b.mood(b.today), b.mood(addDays(b.today, -1))), (3, 2));
  });

  test('greetings follow the start of your day', () async {
    final s = await open();
    String at(int hour, int start) {
      now = DateTime(2026, 3, 30, hour);
      s.start = start * 60;
      return s.greeting;
    }

    expect(at(9, 7), 'Good morning');
    expect(at(13, 7), 'Good afternoon');
    expect(at(13, 11), 'Good morning');
    expect(at(20, 7), 'Good evening');
    expect(at(3, 7), 'Hello');
  });
}
