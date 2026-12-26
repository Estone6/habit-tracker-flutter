import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/motion.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Creates a habit, or edits [habit].
class HabitEditor extends StatefulWidget {
  const HabitEditor({super.key, this.habit});
  final Habit? habit;
  @override
  State<HabitEditor> createState() => _HabitEditorState();
}

class _HabitEditorState extends State<HabitEditor> {
  static const _emoji = [
    '💧', '👟', '📚', '🧘', '🌙', '🥗', '💪', '✍️', '🎸', '🧠', '🌱', '☕️', //
  ];
  late final _old = widget.habit;
  late final _name = TextEditingController(text: _old?.name);
  late final _unit = TextEditingController(
    text: _old == null || _old.goal == 1 ? 'times' : _old.unit,
  );
  late String _icon = _old?.emoji ?? _emoji.first;
  late int _color = _old?.color ?? 0, _goal = _old?.goal ?? 1;
  late final Set<int> _days = {...?_old?.days};

  @override
  void initState() {
    super.initState();
    if (_days.isEmpty) _days.addAll([1, 2, 3, 4, 5, 6, 7]);
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  void _save() {
    final s = StoreScope.of(context), unit = _unit.text.trim();
    HapticFeedback.mediumImpact();
    s.put(
      Habit(
        id: _old?.id ?? '${s.now.microsecondsSinceEpoch}',
        name: _name.text.trim(),
        emoji: _icon,
        color: _color,
        goal: _goal,
        unit: unit.isEmpty ? 'times' : unit,
        days: {..._days},
        created: _old?.created ?? s.today,
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final color = C.habits[_color];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _old == null ? 'New Habit' : 'Edit Habit',
                style: T.title,
              ),
            ),
            // Live preview of the icon and colour.
            TweenAnimationBuilder(
              tween: ColorTween(end: color),
              duration: M.quick,
              builder: (_, shade, __) => AnimatedSwitcher(
                duration: M.base,
                switchInCurve: M.out,
                switchOutCurve: M.out.flipped,
                transitionBuilder: swap,
                child: EmojiDisc(
                  _icon,
                  shade ?? color,
                  key: ValueKey(_icon),
                  size: 56,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Field(
          'Name',
          _name,
          key: const ValueKey('habitName'),
          hint: 'Practice guitar',
          maxLength: 40,
          action: TextInputAction.done,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e
                in {_icon, ..._emoji}.toList()..sort(
                  (a, b) => _emoji.indexOf(a).compareTo(_emoji.indexOf(b)),
                ))
              Press(
                label: 'Icon $e',
                selected: e == _icon,
                onTap: () => setState(() => _icon = e),
                child: AnimatedContainer(
                  duration: M.quick,
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: e == _icon
                        ? Color.lerp(Colors.white, color, .25)
                        : C.fill,
                    border: Border.all(
                      color: e == _icon ? color : C.fill,
                      width: 2,
                    ),
                  ),
                  child: Center(child: Emoji(e, 25)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            for (var i = 0; i < C.habits.length; i++)
              Expanded(
                child: Press(
                  label: 'Color ${i + 1}',
                  scale: .92,
                  selected: i == _color,
                  onTap: () => setState(() => _color = i),
                  child: SizedBox(
                    height: 46, // the dot is smaller than the touch area
                    child: Center(
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: C.habits[i],
                          shape: BoxShape.circle,
                        ),
                        child: AnimatedOpacity(
                          opacity: i == _color ? 1 : 0,
                          duration: M.quick,
                          child: Icon(
                            Icons.check,
                            color: onColor(C.habits[i]),
                            size: 21,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            const Expanded(child: Text('Goal per day', style: T.strong)),
            _step(
              Icons.remove,
              'Lower goal',
              _goal > 1 ? () => setState(() => _goal--) : null,
            ),
            Container(
              width: 48,
              margin: const EdgeInsets.symmetric(horizontal: 5),
              child: Text(
                '$_goal',
                key: const ValueKey('goal'),
                textAlign: TextAlign.center,
                style: T.number.copyWith(fontSize: 20),
              ),
            ),
            _step(
              Icons.add,
              'Raise goal',
              _goal < 30 ? () => setState(() => _goal++) : null,
            ),
          ],
        ),
        // Opens its own space, so the rest of the sheet doesn't jump.
        Reflow(
          children: [
            if (_goal > 1)
              Padding(
                key: const ValueKey('unit'),
                padding: const EdgeInsets.only(top: 14),
                child: Field(
                  'Counted in',
                  _unit,
                  hint: 'glasses',
                  maxLength: 14,
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        const Text('Repeat on', style: T.strong),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var d = 1; d <= 7; d++)
              Expanded(
                child: Press(
                  label: const [
                    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', //
                    'Saturday', 'Sunday',
                  ][d - 1],
                  selected: _days.contains(d),
                  onTap: () => setState(() {
                    // At least one day stays on.
                    if (!_days.remove(d)) {
                      _days.add(d);
                    } else if (_days.isEmpty) {
                      _days.add(d);
                    }
                  }),
                  child: AnimatedContainer(
                    duration: M.quick,
                    height: 44,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _days.contains(d) ? C.ink : C.fill,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'MTWTFSS'[d - 1],
                      textScaler: TextScaler.noScaling,
                      style: T.strong.copyWith(
                        color: _days.contains(d) ? Colors.white : C.grey,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 26),
        PillButton(
          _old == null ? 'Add habit' : 'Save changes',
          key: const ValueKey('saveHabit'),
          onTap: _name.text.trim().isEmpty ? null : _save,
        ),
      ],
    );
  }

  Widget _step(IconData i, String label, VoidCallback? onTap) => Press(
    label: label,
    scale: .92,
    onTap: onTap,
    child: Container(
      width: 44,
      height: 44,
      decoration: const BoxDecoration(color: C.fill, shape: BoxShape.circle),
      child: Icon(i, color: onTap == null ? const Color(0xFF9A9AA0) : C.ink),
    ),
  );
}
