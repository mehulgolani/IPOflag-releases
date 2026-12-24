import 'package:flutter_test/flutter_test.dart';
import 'package:ipoflag/ui/empty.dart';
import 'package:material_ui/material_ui.dart';

import 'stand.dart';

/// What the app shows where nothing is: 24 December 2026 after 5 pm, when the last open IPOs have closed.
void main() {
  setUpAll(realFont);
  final h = half(), ipos = (h.data['ipos'] as List).cast<Map<String, dynamic>>();
  const at = '2026-12-24T11:45:00Z';
  Map<String, dynamic> only(bool Function(Map<String, dynamic>) keep) => {...h.data, 'at': '2026-12-24T17:03+05:30', 'ipos': [for (final x in ipos) if (keep(x)) x]};
  Map<String, Object> saved({Map<String, bool>? kinds, bool dark = false}) => {
        'kinds': ?kinds,
        'look': {'theme': dark ? 'Dark' : 'Light'},
        'read': {for (final x in ipos) for (final k in ['out', 'new']) '${x['id']}-$k': 1},
      };
  final empty = find.byType(Empty);
  Finder words(String s) => find.descendant(of: find.byType(Empty), matching: find.textContaining(s));

  testWidgets('no IPO open: says when the next ones open, and leads there', (t) async {
    await start(t, at: at, data: only((_) => true), listed: h.listed, saved: saved());
    await settle(t);
    final soon = ipos.where((x) => (x['open'] as String).compareTo('2026-12-24') > 0).toList();
    final first = soon.where((x) => x['open'] == '2026-12-28').length;
    expect(first, greaterThan(1));
    expect(words('No IPO open right now'), findsOne);
    expect(words('$first IPOs open Mon 28 Dec'), findsOne);
    await t.tap(words('See upcoming IPOs'));
    await settle(t);
    expect(empty, findsNothing);
    expect(find.text('Opens Mon 28 Dec'), findsWidgets);
  });

  testWidgets('one IPO that opens next is named', (t) async {
    final one = ipos.firstWhere((x) => x['open'] == '2026-12-28');
    await start(t, at: at, data: only((x) => x == one), listed: h.listed, saved: saved());
    await settle(t);
    expect(words('${one['name']} opens Mon 28 Dec'), findsOne);
  });

  testWidgets('nothing chosen in the filter: opens it', (t) async {
    await start(t, at: at, data: only((_) => true), listed: h.listed, saved: saved(kinds: {'Mainboard': false, 'SME': false}));
    await settle(t);
    await t.tap(words('Open filter'));
    await settle(t);
    await t.tap(find.text('Mainboard').last);
    await t.tap(find.text('Done'));
    await settle(t);
    expect(words('No Mainboard IPO open right now'), findsOne);
  });

  for (final (size, text) in const [(Size(320, 568), 1.0), (Size(320, 568), 1.6), (Size(360, 780), 1.3), (Size(393, 851), 1.0), (Size(800, 1280), 1.6)]) {
    for (final dark in text == 1 && size.width == 393 ? [false, true] : [false]) {
      final name = '${size.width.round()} by ${size.height.round()}, text $text${dark ? ', dark' : ''}';
      testWidgets('every empty screen fits $name', (t) async {
        await start(t, size: size, text: text, at: at, data: only((x) => false), listed: const [], saved: saved(dark: dark));
        await settle(t);
        Future<void> look(String word) async {
          await settle(t);
          expect(empty, findsOne, reason: word);
          final art = t.getRect(find.descendant(of: empty, matching: find.byType(CustomPaint)).first);
          expect(art.center.dx, closeTo(size.width / 2, .5), reason: word);
          expect(art.top + 100, lessThan(size.height - 60), reason: word); // seen without scrolling
          expect(t.takeException(), isNull, reason: word);
          await picture(t, 'empty-${word.toLowerCase()}-${size.width.round()}-$text${dark ? '-dark' : ''}');
        }

        for (final tab in ['Open', 'Upcoming', 'Closed']) {
          await t.tap(find.text(tab).first);
          await look(tab);
        }
        // Large letters are not cut off, neither above the sections nor at the bottom
        expect(t.getRect(find.text('Search any IPO, new or past')).bottom, lessThan(t.getRect(find.text('Open').first).top + 1));
        for (final name in ['Calendar', 'Allotment', 'Settings']) {
          final word = t.getRect(find.text(name).last);
          expect(word.left, greaterThanOrEqualTo(0));
          expect(word.right, lessThanOrEqualTo(size.width));
        }
        expect(t.getRect(find.text('Calendar').last).right, lessThan(t.getRect(find.text('Allotment').last).left - 4));
        for (final tab in ['Calendar', 'Allotment']) {
          await t.tap(find.text(tab).last);
          await look(tab);
        }
        await t.tap(find.text('IPOs').last);
        await settle(t);
        await t.tap(find.bySemanticsLabel(RegExp('Notifications')).first);
        await look('Notifications');
      });
    }
  }

}
