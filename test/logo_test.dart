import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/core/logo.dart';
import 'package:habit_tracker/core/store.dart';
import 'package:habit_tracker/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the launch dot sits in the middle, where the circle opens', (
    t,
  ) async {
    t.view.physicalSize = const Size(402, 874);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(HabitApp(store: await Store.load()));
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 32));
      final box = t.getRect(find.byType(Logo));
      expect(box.top + box.height * Logo.dotY, closeTo(437, .5));
      expect(t.takeException(), isNull);
    }
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 32));
    }
    expect(find.byType(Logo), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
