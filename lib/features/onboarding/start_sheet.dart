import 'package:flutter/material.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'days.dart';
import 'sun_dial.dart';

/// The last onboarding step again, to change your mind later.
class StartSheet extends StatefulWidget {
  const StartSheet({super.key});
  @override
  State<StartSheet> createState() => _StartSheetState();
}

class _StartSheetState extends State<StartSheet> {
  ValueNotifier<double>? _sun;
  final _held = ValueNotifier(0.0);

  @override
  void dispose() {
    _sun?.dispose();
    _held.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final sun = _sun ??= ValueNotifier(minutesToSun(s.start));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Your Day Starts',
          textAlign: TextAlign.center,
          style: T.title,
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (_, box) {
            final r = (box.maxWidth / 2 - 30).clamp(90.0, 150.0);
            final c = Offset(box.maxWidth / 2, r + 30);
            return SizedBox(
              height: r + 62,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([sun, _held]),
                      builder: (_, __) => CustomPaint(
                        painter: DaysPainter(
                          layout: DayLayout(sky: c, skyR: r),
                          page: 2,
                          sun: sun.value,
                          held: _held.value,
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: SunDial(centre: c, radius: r, sun: sun, held: _held),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        PillButton(
          'Save',
          key: const ValueKey('saveStart'),
          onTap: () {
            s.setStart(sunToMinutes(sun.value));
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
