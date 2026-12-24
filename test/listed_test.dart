import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ipoflag/app/state.dart';
import 'package:ipoflag/core/ipo.dart';
import 'package:ipoflag/core/lists.dart';
import 'package:ipoflag/core/when.dart';
import 'package:ipoflag/ui/allotment.dart';
import 'package:ipoflag/ui/card.dart';
import 'package:ipoflag/ui/parts.dart';
import 'package:material_ui/material_ui.dart';

import 'stand.dart';

/// The IPOs of the last six months, the statuses of a day, QIB, saved results and the time of the reminders.
void main() {
  setUpAll(realFont);
  tearDown(() => clock = DateTime.now);

  Future<void> tap(WidgetTester t, Finder f) async {
    await Scrollable.ensureVisible(t.element(f), alignment: .5);
    await t.pump();
    await t.tap(f);
    await settle(t);
  }

  Future<Everything> begin(WidgetTester t, {String at = '2026-12-24T05:45:00Z', Map<String, Object> saved = const {}, FakePhone? phone}) {
    final h = half();
    return start(t, at: at, data: h.data, listed: h.listed, saved: saved, phone: phone);
  }

  Finder on(String name, String text) => find.descendant(of: find.ancestor(of: find.text(name), matching: find.byType(IpoCard)), matching: find.text(text));
  Ipo named(Everything all, String name) => all.app.all.firstWhere((x) => x.name == name);

  group('a listed IPO', () {
    testWidgets('shows its price, the profit of a lot, and stands out on its first day', (t) async {
      final all = await begin(t);
      await t.tap(find.textContaining('Listed ').first);
      await settle(t);
      // 425 a share, first trade at 509, 35 shares in a lot
      for (final s in ['Listed today', '₹425', '₹509', 'Not yet', '35 shares', '₹2,940', '+19.8%']) {
        expect(on('Carlsberg India', s), findsOne, reason: s);
      }
      final x = named(all, 'Atomberg Technologies'), f = x.facts;
      expect([f.price, f.listed, f.qty], [127, 166, 118]);
      expect([x.phase, x.next, x.made(166), percent(x.gain(166))], [Phase.listed, 'Listed 18 Dec', 4602, '+30.7%']);
      expect(f.now, isNotNull);
      expect(named(all, 'Hotel Polo Towers').made(240), -1540);
      expect(rs(-1540), '−₹1,540');
    });

    testWidgets('has a page that compares the GMP with the listing', (t) async {
      final all = await begin(t);
      all.phone.onGo!('#/ipo/${named(all, 'Atomberg Technologies').id}');
      await settle(t);
      expect(find.text('Price now'), findsOne);
      await t.scrollUntilVisible(find.text('Was the GMP right?'), 200, scrollable: find.byType(Scrollable).last);
      expect(find.text('+38.6%'), findsOne); // the lower one of 49 and 49.50
      expect(find.text('No, it listed 8% lower than the GMP said.'), findsOne);
      expect(find.byType(Bell), findsNothing);
    });

    test('months and how they went', () {
      final h = half();
      clock = () => DateTime.parse('2026-12-24T05:45:00Z');
      final all = [for (final f in Figures.read(h.data, h.listed).all) Ipo(f)].where((x) => x.phase == Phase.listed).toList();
      expect(months(all), ['2026-12', '2026-11', '2026-10', '2026-09', '2026-08', '2026-07', '2026-06']);
      final n = went(all);
      expect(n.all, all.length);
      expect(n.up, all.where((x) => x.facts.listed! > x.facts.price).length);
      expect(n.right, lessThan(n.said));
      expect([percent(0), percent(.04), percent(5), percent(-7.216)], ['0%', '0%', '+5%', '−7.2%']);
      // 5% below a GMP of 0 is still within 5%
      expect(Ipo(Facts.of({'id': 1, 'name': 'A', 'type': 'SME', 'price': 120, 'qty': 2400, 'gmp': 0, 'listed': 114, 'open': '2026-12-17', 'close': '2026-12-21', 'allot': '2026-12-22', 'list': '2026-12-24'})).off, -5);
      final order = part(all, Phase.listed, Order.rating);
      expect(order.first.name, 'Carlsberg India');
      for (var i = 1; i < order.length; i++) {
        expect(order[i].facts.list.compareTo(order[i - 1].facts.list), lessThanOrEqualTo(0));
      }
    });

    testWidgets('a month can be picked, and the count is of all months', (t) async {
      final all = await begin(t);
      final n = all.app.ipos.where((x) => x.phase == Phase.listed).length;
      await t.tap(find.textContaining('Listed $n').first);
      await settle(t);
      expect(find.text('Carlsberg India').hitTestable(), findsOne);
      await tap(t, find.text('Sep'));
      expect(find.text('Carlsberg India').hitTestable(), findsNothing);
      for (final c in t.widgetList<IpoCard>(find.byType(IpoCard).hitTestable())) {
        expect(c.ipo.facts.list, startsWith('2026-09'));
      }
    });

    testWidgets('is fetched once and stays without internet', (t) async {
      final h = half(), asked = <String>[];
      var down = false;
      final web = MockClient((r) async {
        asked.add(r.url.pathSegments.last);
        if (down) throw http.ClientException('down');
        return r.url.path.endsWith('data.json')
            ? http.Response.bytes(utf8.encode(jsonEncode(h.data)), 200)
            : r.url.path.endsWith('listed.json')
                ? http.Response.bytes(utf8.encode(jsonEncode(h.listed)), 200)
                : http.Response('', 404);
      });
      final all = await start(t, at: '2026-12-24T05:45:00Z', web: web);
      await t.runAsync(all.app.pull);
      expect(asked.where((a) => a == 'data.json').length, 2);
      expect(asked.where((a) => a == 'listed.json').length, 1);
      final n = all.app.all.length;
      expect(n, h.listed.length + (h.data['ipos'] as List).length);
      // The next start has everything before anything is fetched
      final again = AppState(all.app.saved, FakePhone(), web: web);
      expect(again.all.length, n);
      expect(again.ipo(2381)!.facts.now, isNotNull);
      down = true;
      await t.runAsync(again.pull);
      expect([again.failed, again.all.length], [true, n]);
      again.dispose();
    });

    testWidgets('leaves the calendar and the allotments the day after', (t) async {
      final all = await begin(t);
      expect([for (final x in current(all.app.all)) if (x.phase == Phase.listed) x.name], hasLength(5));
      expect(announced(all.app.all).earlier.followedBy(announced(all.app.all).recent).map((x) => x.name), contains('Carlsberg India'));
      clock = () => DateTime.parse('2026-12-25T05:45:00Z');
      expect(current(all.app.all).where((x) => x.phase == Phase.listed), isEmpty);
    });

    test('version 2.2 of the app and older ones see the same IPOs as before', () {
      final h = half();
      final ids = {for (final x in h.data['ipos'] as List) x['id']};
      expect(ids.intersection({for (final x in h.listed) (x as Map)['id']}), isEmpty);
      expect({for (final f in Figures.read(h.data).all) f.id}, ids);
      expect((h.data['ipos'] as List).every((x) => (x['list'] as String).compareTo('2026-12-24') >= 0), true);
    });
  });

  test('the status follows the clock', () {
    final one = {'id': 1, 'name': 'A', 'type': 'Mainboard', 'open': '2026-12-22', 'close': '2026-12-24', 'allot': '2026-12-28', 'list': '2026-12-30', 'price': 100, 'qty': 10};
    String at(String t, [Map<String, Object> more = const {}]) {
      clock = () => DateTime.parse('$t+05:30');
      return Ipo(Facts.of({...one, ...more})).when;
    }

    expect(at('2026-12-21T12:00:00'), 'Opens tomorrow');
    expect(at('2026-12-23T12:00:00'), 'Closes tomorrow');
    expect(at('2026-12-24T16:59:00'), 'Closing today');
    expect(at('2026-12-24T17:00:00'), 'Closed today');
    expect(at('2026-12-25T00:00:00'), 'Allotment Mon 28 Dec');
    expect(at('2026-12-28T21:00:00', {'out': true}), 'Allotment out');
    expect(at('2026-12-30T00:00:00', {'out': true}), 'Listing today');
    expect(at('2026-12-30T10:02:00', {'out': true, 'listed': 120}), 'Listed today');
    expect(at('2026-12-31T00:00:00', {'out': true, 'listed': 120}), 'Listed 30 Dec');
  });

  testWidgets('at 5 pm a closing IPO turns to closed by itself', (t) async {
    final all = await begin(t, at: '2026-12-24T11:29:30Z'), n = all.app.all.where((x) => x.last).length;
    expect(n, greaterThan(0));
    expect(find.text('Closing today'), findsWidgets);
    all.app.didChangeAppLifecycleState(AppLifecycleState.resumed); // so that the clock of the test drives it
    await settle(t);
    clock = () => DateTime.parse('2026-12-24T11:30:30Z');
    await t.pump(const Duration(minutes: 1));
    await settle(t);
    expect(find.text('Closing today'), findsNothing);
    expect(all.app.all.where((x) => x.next == 'Closed today').length, n);
  });

  testWidgets('QIB is a highlight where there is such a part', (t) async {
    final all = await begin(t);
    final x = all.app.all.firstWhere((x) => x.phase == Phase.open && x.facts.bids['qib'] != null), n = x.times('qib')!;
    expect(find.descendant(of: find.descendant(of: find.ancestor(of: find.text(x.name).last, matching: find.byType(IpoCard)), matching: find.byType(Tile)), matching: find.text(n)), findsOne);
    expect(all.app.all.where((x) => x.phase == Phase.upcoming).every((x) => x.times('qib') == null), true);
  });

  testWidgets('a card unfolds and folds again', (t) async {
    await begin(t);
    final card = find.byType(IpoCard).first;
    double high() => t.getSize(card).height;
    final small = high();
    await t.tapAt(t.getTopLeft(card) + const Offset(120, 30));
    await t.pump();
    await t.pump(const Duration(milliseconds: 90));
    final between = high();
    await t.pump(const Duration(milliseconds: 400));
    final full = high();
    expect(between, allOf(greaterThan(small + 10), lessThan(full - 10)));
    await t.tapAt(t.getTopLeft(card) + const Offset(120, 30));
    await t.pump();
    await t.pump(const Duration(milliseconds: 90));
    expect(high(), allOf(greaterThan(small + 10), lessThan(full - 10)));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump();
    expect(high(), small);
    expect(find.descendant(of: card, matching: find.text('Full details')), findsNothing);
  });

  group('past allotments', () {
    testWidgets('are found by name, and say which the registrar has taken down', (t) async {
      final all = await begin(t);
      await t.tap(find.text('Allotment').last);
      await settle(t);
      await tap(t, find.text('Search past IPOs'));
      final every = search(all.app.all, '');
      expect(every.length, greaterThan(50));
      await t.enterText(find.byType(TextField), 'paptech');
      await settle(t);
      expect(find.descendant(of: find.byType(SearchPage), matching: find.text('Taken down')), findsOne);
      expect(find.descendant(of: find.byType(SearchPage), matching: find.text('Check')), findsNothing);
      await t.enterText(find.byType(TextField), 'atom');
      await settle(t);
      expect(search(all.app.all, 'atom').map((x) => x.name), ['Atomberg Technologies']);
      expect(find.descendant(of: find.byType(SearchPage), matching: find.text('Atomberg Technologies')), findsOne);
      for (final (words, name) in [('technologies atom', 'Atomberg Technologies'), ('hotelpolo', 'Hotel Polo Towers'), ('CARLSBERG', 'Carlsberg India')]) {
        expect(search(all.app.all, words).map((x) => x.name), contains(name), reason: words);
      }
      await t.enterText(find.byType(TextField), 'zzz');
      await settle(t);
      expect(find.text('No allotment with this name in the last six months.'), findsOne);
    });

    testWidgets('a checked result stays, also when the registrar has taken it down', (t) async {
      final h = half(), gone = (h.data['past']['gone'] as List).first as int;
      final all = await begin(t, saved: {'pans': people, 'results': {'$gone': {'ABCDE1234F': 118, 'FGHIJ5678K': 0}}});
      final x = all.app.ipo(gone)!;
      expect(x.facts.gone, true);
      await t.tap(find.text('Allotment').last);
      await settle(t);
      await tap(t, find.text('Search past IPOs'));
      await t.enterText(find.byType(TextField), x.name);
      await settle(t);
      expect(find.text('1 of 2 allotted'), findsOne);
      await tap(t, find.text('Result').last);
      for (final s in ['Allotted  1', 'Not allotted  1', 'Not checked  1', '118 shares']) {
        expect(find.text(s), findsOne, reason: s);
      }
      expect(all.desk.asked, isEmpty);
      expect(find.text('Check again'), findsNothing);
      // Removing a PAN removes what is known about it
      all.app.people = [for (final p in all.app.people) if (p.name != 'Asha') p];
      expect(jsonDecode(all.app.saved.getString('results')!), {'$gone': {'FGHIJ5678K': 0}});
    });

    testWidgets('a result survives when the registrar takes it down later', (t) async {
      final all = await begin(t, saved: {'pans': people.take(1).toList(), 'results': {'2343': {'ABCDE1234F': 35}}});
      await t.tap(find.text('Allotment').last);
      await settle(t);
      all.desk.answers['ABCDE1234F'] = (word: 'missing', shares: 0);
      await tap(t, find.text('Result').first);
      expect(all.desk.asked, isEmpty);
      await tap(t, find.text('Check again'));
      expect(all.desk.asked, hasLength(1));
      expect(find.text('35 shares'), findsOne);
      expect(all.app.result(2343, 'ABCDE1234F'), 35);
    });

    testWidgets('results are not in the Google backup', (t) async {
      expect(AppState.kept, isNot(contains('results')));
      expect(AppState.kept, contains('remind'));
    });
  });

  group('the time of the reminders', () {
    Future<Everything> clockOf(WidgetTester t, {Map<String, Object> saved = const {}}) async {
      final all = await begin(t, saved: saved);
      await t.tap(find.text('Settings').last);
      await settle(t);
      await tap(t, find.text('Reminder time'));
      return all;
    }

    /// The middle of the clock face, and from there to a number: 0 is on top, 3 at the right.
    Future<void> dial(WidgetTester t, double hour) async {
      final face = t.getCenter(find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Dial'));
      await t.tapAt(face + Offset.fromDirection((hour - 3) * 3.14159265 / 6, 90));
      await settle(t);
    }

    testWidgets('is picked on a clock and told to the phone', (t) async {
      final all = await clockOf(t);
      expect(jsonDecode(all.phone.mine)['at'], '10:00');
      await dial(t, 8);
      await dial(t, 6); // half past
      await tap(t, find.text('Set'));
      expect(all.app.remindAt, '08:30');
      expect(jsonDecode(all.phone.mine)['at'], '08:30');
      expect(find.text('8:30 am'), findsOne);
      all.app.reminds = false;
      all.app.reminds = true;
      expect(all.app.remindAt, '08:30');
    });

    testWidgets('can’t be so late that bidding is over', (t) async {
      final all = await clockOf(t, saved: {'remind': {'at': '15:30'}});
      await dial(t, 6);
      await dial(t, 0);
      await tap(t, find.text('Set'));
      expect(all.app.remindAt, '15:30');
      expect(find.textContaining('Bidding closes at 5 pm'), findsOne);
    });

    testWidgets('is 10 am for everyone who has not picked one', (t) async {
      for (final odd in [null, '', '25:00', '18:00', 7]) {
        final all = await begin(t, saved: {'remind': {'off': false, 'at': ?odd}});
        expect(all.app.remindAt, '10:00', reason: '$odd');
      }
      expect([oclock('10:00'), oclock('08:30'), oclock('12:00'), oclock('00:05')], ['10 am', '8:30 am', '12 pm', '12:05 am']);
    });
  });
}
