import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Habit {
  const Habit({
    required this.id,
    required this.name,
    required this.emoji,
    required this.created,
    this.color = 0,
    this.goal = 1,
    this.unit = 'time',
    this.days = const {1, 2, 3, 4, 5, 6, 7},
  });
  final String id, name, emoji, unit;
  final int color, goal;

  /// Weekdays it is due, Monday = 1.
  final Set<int> days;
  final DateTime created;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'emoji': emoji,
    'unit': unit,
    'color': color,
    'goal': goal,
    'days': days.toList(),
    'created': dayKey(created),
  };
  factory Habit.fromJson(Map<String, dynamic> j) => Habit(
    id: j['id'],
    name: j['name'],
    emoji: j['emoji'],
    unit: j['unit'],
    color: j['color'],
    goal: j['goal'],
    days: Set<int>.from(j['days']),
    created: DateTime.parse(j['created']),
  );
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
String dayKey(DateTime d) =>
    '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

/// The habits offered on the way in. The first five are the suggestion.
const starters = [
  (
    id: 'water',
    name: 'Drink water',
    emoji: '💧',
    color: 1,
    goal: 6,
    unit: 'glasses',
  ),
  (
    id: 'walk',
    name: 'Morning walk',
    emoji: '👟',
    color: 0,
    goal: 1,
    unit: 'time',
  ),
  (id: 'read', name: 'Read', emoji: '📚', color: 3, goal: 2, unit: 'chapters'),
  (
    id: 'stretch',
    name: 'Stretch',
    emoji: '🧘',
    color: 2,
    goal: 1,
    unit: 'time',
  ),
  (
    id: 'sleep',
    name: 'Lights out by 11',
    emoji: '🌙',
    color: 4,
    goal: 1,
    unit: 'time',
  ),
  (
    id: 'journal',
    name: 'Journal',
    emoji: '✍️',
    color: 5,
    goal: 1,
    unit: 'time',
  ),
  (
    id: 'fruit',
    name: 'Eat fruit',
    emoji: '🍎',
    color: 2,
    goal: 2,
    unit: 'pieces',
  ),
  (
    id: 'guitar',
    name: 'Play music',
    emoji: '🎸',
    color: 1,
    goal: 1,
    unit: 'time',
  ),
];
const suggested = ['water', 'walk', 'read', 'stretch', 'sleep'];

/// Done during onboarding, so the first day never starts empty.
const firstBreath = 'breathe';

enum Stage { onboarding, signIn, home }

/// All app state, saved on the device as one JSON document.
/// To add a backend, replace [_save] and [load].
class Store extends ChangeNotifier {
  Store(this._prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;
  final SharedPreferences _prefs;
  final DateTime Function() _clock;
  static const _key = 'habit_app_v1';

  Stage stage = Stage.onboarding;
  String name = '', email = '';

  /// Chosen on the way in, by id. They become habits after signing in.
  List<String> picks = suggested;

  /// When the day starts, in minutes after midnight.
  int start = 7 * 60;
  List<Habit> habits = [];
  Map<String, Map<String, int>> _log = {};
  Map<String, int> _moods = {};

  DateTime get now => _clock();
  DateTime get today => dayOf(now);

  /// Counts from when your day starts, so it fits early birds and night shifts.
  String get greeting {
    final hours = (now.hour * 60 + now.minute - start) % 1440 / 60;
    return hours < 5
        ? 'Good morning'
        : hours < 10
        ? 'Good afternoon'
        : hours < 17
        ? 'Good evening'
        : 'Hello';
  }

  static Future<Store> load({DateTime Function()? clock}) async {
    final s = Store(await SharedPreferences.getInstance(), clock: clock);
    final raw = s._prefs.getString(_key);
    if (raw != null) {
      try {
        s._read(jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        // Unreadable save: keep a copy for debugging and start clean.
        debugPrint('Could not read saved data: $e');
        await s._prefs.setString('${_key}_unreadable', raw);
        return Store(s._prefs, clock: clock);
      }
    }
    return s;
  }

  void _read(Map<String, dynamic> j) {
    stage = Stage.values.byName(j['stage']);
    name = j['name'];
    email = j['email'];
    picks = List<String>.from(j['picks'] ?? suggested);
    start = j['start'] ?? start;
    habits = [for (final h in j['habits']) Habit.fromJson(h)];
    _log = {
      for (final e in (j['log'] as Map).entries)
        e.key: Map<String, int>.from(e.value),
    };
    _moods = Map<String, int>.from(j['moods']);
    // Saved before moods became a scale from rough to great.
    if (j['start'] == null) {
      _moods.updateAll((_, m) => const [4, 1, 0, 4, 0, 2, 3][m]);
    }
  }

  void _save() {
    notifyListeners();
    _prefs.setString(
      _key,
      jsonEncode({
        'stage': stage.name,
        'name': name,
        'email': email,
        'picks': picks,
        'start': start,
        'habits': habits,
        'log': _log,
        'moods': _moods,
      }),
    );
  }

  // ---- Account. Demo only: nothing leaves the device.
  void finishOnboarding([List<String> picks = suggested]) {
    this.picks = picks;
    stage = Stage.signIn;
    _save();
  }

  void signIn(String name, String email) {
    this.name = name;
    this.email = email;
    if (habits.isEmpty) _seed();
    stage = Stage.home;
    _save();
  }

  void setStart(int minutes) {
    start = minutes;
    _save();
  }

  void signOut() {
    stage = Stage.signIn;
    _save();
  }

  /// Removes every habit, check-in and mood.
  void clearData() {
    habits = [];
    _log = {};
    _moods = {};
    _save();
  }

  void restartDemo() {
    clearData();
    name = email = '';
    picks = suggested;
    start = 7 * 60;
    stage = Stage.onboarding;
    _save();
  }

  // ---- Habits
  void put(Habit h) {
    final i = habits.indexWhere((x) => x.id == h.id);
    habits = [...habits];
    i < 0 ? habits.add(h) : habits[i] = h;
    _save();
  }

  /// Returns a function that undoes the removal.
  VoidCallback remove(Habit h) {
    final i = habits.indexWhere((x) => x.id == h.id);
    if (i < 0) return () {};
    habits = [...habits]..removeAt(i);
    _save();
    return () {
      if (habits.any((x) => x.id == h.id)) return;
      habits = [...habits]..insert(math.min(i, habits.length), h);
      _save();
    };
  }

  bool isDue(Habit h, DateTime d) =>
      h.days.contains(d.weekday) && !d.isBefore(h.created);
  List<Habit> due(DateTime d) => [
    for (final h in habits)
      if (isDue(h, d)) h,
  ];
  int count(Habit h, DateTime d) => _log[dayKey(d)]?[h.id] ?? 0;
  bool isDone(Habit h, DateTime d) => count(h, d) >= h.goal;

  void setCount(Habit h, DateTime d, int n) {
    (_log[dayKey(d)] ??= {})[h.id] = n.clamp(0, h.goal);
    _save();
  }

  /// One more, or back to zero if it was already complete.
  void bump(Habit h, DateTime d) =>
      setCount(h, d, isDone(h, d) ? 0 : count(h, d) + 1);

  /// 0..1 across everything due that day, or null if nothing was due.
  double? progress(DateTime d) {
    final all = due(d);
    if (all.isEmpty) return null;
    return all.fold(0.0, (a, h) => a + math.min(1, count(h, d) / h.goal)) /
        all.length;
  }

  /// Days on which a current habit was completed, all time.
  int get checkIns => _log.values.fold(
    0,
    (a, day) => a + habits.where((h) => (day[h.id] ?? 0) >= h.goal).length,
  );

  /// Due days completed in a row. An unfinished today does not break it.
  int streak(Habit h) {
    var n = 0;
    for (var d = today; !d.isBefore(h.created); d = addDays(d, -1)) {
      if (!isDue(h, d)) continue;
      if (isDone(h, d)) {
        n++;
      } else if (d != today) {
        break;
      }
    }
    return n;
  }

  /// Share of due days completed over the last [span] days.
  double rate(Habit h, int span) {
    var all = 0, done = 0;
    for (var i = 0; i < span; i++) {
      final d = addDays(today, -i);
      if (!isDue(h, d) || (i == 0 && !isDone(h, d))) continue;
      all++;
      if (isDone(h, d)) done++;
    }
    return all == 0 ? 0 : done / all;
  }

  // ---- Mood
  int? mood(DateTime d) => _moods[dayKey(d)];
  void setMood(DateTime d, int m) {
    _moods[dayKey(d)] = m;
    _save();
  }

  /// The habits you picked with five weeks of history, so the demo is never empty.
  void _seed() {
    final since = addDays(today, -34);
    habits = [
      for (final x in starters)
        if (picks.contains(x.id))
          Habit(
            id: x.id,
            name: x.name,
            emoji: x.emoji,
            color: x.color,
            goal: x.goal,
            unit: x.unit,
            created: since,
          ),
    ];
    final r = math.Random(4);
    for (var i = 34; i > 0; i--) {
      final d = addDays(today, -i);
      for (final (n, x) in habits.indexed) {
        // Gets better over time; the first habits are the strongest.
        final chance = .93 - n * .08 - i * .009;
        final hit = i <= 5 - n || r.nextDouble() < chance;
        (_log[dayKey(d)] ??= {})[x.id] = hit ? x.goal : r.nextInt(x.goal);
      }
      _moods[dayKey(d)] = const [3, 4, 3, 1, 2, 4, 3, 0, 3][r.nextInt(9)];
    }
    _log[dayKey(today)] = {
      for (final x in habits)
        if (x.id == 'water' || x.id == 'walk') x.id: x.id == 'water' ? 2 : 1,
    };
    if (picks.contains(firstBreath)) {
      habits.add(
        Habit(
          id: firstBreath,
          name: 'Take a breath',
          emoji: '🌬️',
          color: 0,
          created: today,
        ),
      );
      _log[dayKey(today)]![firstBreath] = 1;
    }
  }
}

/// Gives every screen access to the [Store] and rebuilds on change.
class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child})
    : super(notifier: store);
  static Store of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
