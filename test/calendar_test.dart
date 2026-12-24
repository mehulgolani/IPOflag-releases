import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'stand.dart';

void main() {
  setUpAll(realFont);
  final h = half();
  const at = '2026-12-24T09:30:00Z';
  final quiet = {'read': {for (final x in h.data['ipos'] as List) '${(x as Map)['id']}-out': 1}};

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch, PointerDeviceKind.trackpad]) {
    testWidgets('the days of the timeline are pulled by ${kind.name}', (t) async {
      await start(t, size: const Size(390, 844), at: at, data: h.data, listed: h.listed, saved: quiet);
      await t.tap(find.text('Calendar').last);
      await settle(t);
      final side = t.state<ScrollableState>(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.right).last).position;
      final was = side.pixels;
      await t.dragFrom(const Offset(200, 420), const Offset(-80, 0), kind: kind);
      await settle(t);
      expect(side.pixels, greaterThan(was + 20));
      await t.dragFrom(const Offset(200, 420), const Offset(120, 0), kind: kind);
      await settle(t);
      expect(side.pixels, lessThan(was + 20));
      expect(find.text('Full details'), findsNothing); // pulling opens no IPO
    });
  }

  for (final wide in [360.0, 390.0, 412.0]) {
    testWidgets('minimum amount stays on one line, ${wide.round()} wide', (t) async {
      await start(t, size: Size(wide, 1000), at: at, data: h.data, listed: h.listed, saved: quiet);
      await t.tap(find.text('Supreet Chemicals').last);
      await settle(t);
      for (final word in ['Minimum amount', 'Minimum shares', 'May list near']) {
        expect(t.getSize(find.text(word)).height, 16, reason: word);
      }
      await picture(t, 'open-${wide.round()}');
      await t.tap(find.text('Closed').first);
      await settle(t);
      await t.tap(find.text('Carlsberg India').last);
      await settle(t);
      expect(t.getSize(find.text('Minimum amount')).height, 16);
      await picture(t, 'open-listed-${wide.round()}');
    });
  }
}
