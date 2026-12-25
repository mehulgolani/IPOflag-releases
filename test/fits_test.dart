import 'package:flutter_test/flutter_test.dart';
import 'package:ipoflag/ui/parts.dart';
import 'package:ipoflag/ui/settings.dart';
import 'package:material_ui/material_ui.dart';

import 'stand.dart';

/// Opens every screen on small and large phones, also with large text. Flutter itself reports anything that doesn't fit.
void main() {
  setUpAll(realFont);

  Future<void> tap(WidgetTester t, Finder f) async {
    // To the middle, because the sections stay on top of the list
    await Scrollable.ensureVisible(t.element(f), alignment: .5);
    await t.pump();
    await t.tap(f);
    await settle(t);
  }

  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await settle(t);
  }

  /// Rolls the settings to one of the rows, and taps it.
  Future<void> setting(WidgetTester t, String row) async {
    await t.scrollUntilVisible(find.text(row), 150, scrollable: find.descendant(of: find.byType(SettingsTab), matching: find.byType(Scrollable)).first);
    await tap(t, find.text(row));
  }

  /// Rolls through a page from top to bottom, because only what is seen is laid out.
  Future<void> roll(WidgetTester t) async {
    final list = find.byType(ListView).hitTestable(), page = list.evaluate().isEmpty ? find.byType(PageView).last : list.last;
    for (var i = 0; i < 12; i++) {
      await t.drag(page, const Offset(0, -500), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pump(const Duration(seconds: 1));
  }

  /// A button that must always be in view, whole and not under the phone's own bars.
  void inView(WidgetTester t, Finder f, EdgeInsets bars) {
    final box = t.getRect(f), screen = Offset.zero & (t.view.physicalSize / t.view.devicePixelRatio);
    expect(box.top >= bars.top && box.bottom <= screen.bottom - bars.bottom && box.left >= 0 && box.right <= screen.right, true, reason: '$f is at $box');
  }

  for (final (size, bars) in const [
    (Size(320, 568), EdgeInsets.zero),
    (Size(360, 640), EdgeInsets.only(top: 24, bottom: 48)),
    (Size(360, 780), EdgeInsets.only(top: 32, bottom: 48)),
    (Size(393, 851), EdgeInsets.only(top: 40, bottom: 24)),
    (Size(412, 915), EdgeInsets.only(top: 45, bottom: 24)),
    (Size(800, 1280), EdgeInsets.only(top: 24, bottom: 24)),
  ]) {
    for (final text in [1.0, 1.3, 1.6]) {
      final phone = '${size.width.round()} by ${size.height.round()}, text $text';
      testWidgets('the main screens fit $phone', (t) async {
        await start(t, size: size, bars: bars, text: text, saved: {'pans': people, 'kinds': {'Mainboard': true, 'SME': true}, 'order': {'by': 'Closing date'}});
        for (final name in ['IPOs', 'Calendar', 'Allotment', 'Settings']) {
          await t.tap(find.text(name).last);
          await settle(t);
          inView(t, find.text(name).last, bars);
          final credit = find.bySemanticsLabel('Created with love by Mehul Golani');
          name == 'IPOs' ? expect(credit, findsNothing) : expect(t.getRect(credit).bottom, lessThan(t.getRect(find.text(name).last).top));
          await roll(t);
        }
        await t.tap(find.text('Calendar').last);
        await settle(t);
        await t.drag(find.byType(ListView).last, const Offset(0, 3000));
        await settle(t);
        await tap(t, find.text('IPO events'));
        await roll(t);
        await back(t);
        await t.drag(find.byType(PageView), const Offset(0, 9000));
        await settle(t);
        for (final tab in ['Upcoming', 'Closed', 'Open']) {
          await tap(t, find.text(tab).first);
          // On its figures: the middle of a card can be under the bar at the bottom
          await Scrollable.ensureVisible(t.element(find.byType(Tile).first), alignment: .5);
          await t.pump();
          await t.tapAt(t.getCenter(find.byType(Tile).first));
          await settle(t);
          expect(find.text('Full details'), findsOne, reason: tab);
          await roll(t);
          await t.drag(find.byType(PageView), const Offset(0, 9000));
          await settle(t);
        }
      });
      testWidgets('listed IPOs, the search and the clock fit $phone', (t) async {
        final h = half(), gone = (h.data['past']['gone'] as List).first as int;
        final all = await start(t, size: size, bars: bars, text: text, at: '2026-12-24T05:45:00Z', data: h.data, listed: h.listed, saved: {'pans': people, 'results': {'$gone': {'ABCDE1234F': 1135, 'FGHIJ5678K': 0}}});
        await t.tap(find.text('Closed').first);
        await settle(t);
        await t.tap(find.text('Carlsberg India').last);
        await settle(t);
        await roll(t);
        for (final name in ['Carlsberg India', 'Harit Industries', 'Atomberg Technologies', 'NSE', 'Clay Craft', 'Cube Highways Trust InvIT']) {
          all.phone.onGo!('#/ipo/${all.app.all.firstWhere((x) => x.name == name).id}');
          await settle(t);
          expect(find.byType(Bell).hitTestable(), findsNothing);
          await roll(t);
          await back(t);
        }
        await t.drag(find.byType(PageView), const Offset(0, 9000));
        await settle(t);
        await t.tap(find.text('Search any IPO, new or past'));
        await settle(t);
        inView(t, find.byType(TextField), bars);
        inView(t, find.text('Close'), bars);
        await roll(t);
        await back(t);
        await t.tap(find.text('Allotment').last);
        await settle(t);
        await tap(t, find.text('Search past IPOs'));
        await roll(t);
        await t.enterText(find.byType(TextField), all.app.ipo(gone)!.name);
        await settle(t);
        await tap(t, find.text('Result').last);
        inView(t, find.text('Close').last, bars);
        await tap(t, find.text('Close').last);
        await back(t);
        await t.tap(find.text('Settings').last);
        await settle(t);
        await setting(t, 'Reminder time');
        inView(t, find.text('Set'), bars);
        await tap(t, find.text('Cancel'));
        expect(all.app.remindAt, '10:00');
      });
      testWidgets('the other screens fit $phone', (t) async {
        final all = await start(t, size: size, bars: bars, text: text, saved: {'pans': [...people, {'name': 'A very long name that somebody typed in', 'pan': 'PQRST3456U'}]});
        for (final id in [for (final x in all.app.all) x.id].take(21)) {
          all.phone.onGo!('#/ipo/$id');
          await settle(t);
          // The bar with the buttons lies on the bottom edge, without a gap below it, also when the page is short.
          final bar = find.ancestor(of: find.byType(Bell), matching: find.byType(SafeArea));
          expect(bar, all.app.ipo(id)!.over ? findsNothing : findsWidgets);
          if (bar.evaluate().isNotEmpty) expect(t.getRect(bar.first).bottom, size.height);
          await roll(t);
          await back(t);
        }
        await tap(t, find.bySemanticsLabel('Filter and sort').first);
        inView(t, find.text('Done'), bars);
        await back(t);
        await t.tap(find.text('Settings').last);
        await settle(t);
        for (final row in ['Saved PANs', 'How it works', 'Google backup']) {
          await setting(t, row);
          await roll(t);
          await back(t);
        }
        await t.tap(find.text('Allotment').last);
        await settle(t);
        all.desk.answers.addAll({'ABCDE1234F': (word: 'yes', shares: 1135), 'FGHIJ5678K': (word: 'no', shares: 0), 'KLMNO9012P': (word: 'odd', shares: 0)});
        await tap(t, find.text('Check').first);
        await settle(t);
        inView(t, find.text('Close'), bars);
        await t.drag(find.byType(SingleChildScrollView).last, const Offset(0, -900));
        await settle(t);
        inView(t, find.text('Check again'), bars);
      });
    }
  }
}
