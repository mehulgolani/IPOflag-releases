import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ipoflag/app/state.dart';
import 'package:ipoflag/core/ipo.dart';
import 'package:ipoflag/core/lists.dart';
import 'package:ipoflag/core/when.dart';
import 'package:ipoflag/ui/find.dart';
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

  test('the words for a price that is not there yet', () {
    final f = half().data['ipos'].firstWhere((x) => x['name'] == 'Carlsberg India') as Map<String, dynamic>;
    String at(String t) {
      clock = () => DateTime.parse('${t}Z').subtract(const Duration(minutes: 330));
      return Ipo(Facts.of({...f, 'now': null, 'nowAt': null})).blank;
    }

    expect(at('2026-12-24T15:29:00'), 'After close');
    expect(at('2026-12-24T19:00:00'), 'Not in yet');
    expect(at('2026-12-27T12:00:00'), 'Not in yet');
    expect(at('2027-01-05T12:00:00'), 'Not known');
  });

  group('a listed IPO', () {
    testWidgets('shows its price, the profit of a lot, and stands out on its first day', (t) async {
      final all = await begin(t);
      await t.tap(find.text('Closed').first);
      await settle(t);
      // 425 a share, first trade at 509, 35 shares in a lot
      Finder price(String s) => find.descendant(of: find.ancestor(of: find.text('Carlsberg India'), matching: find.byType(IpoCard)), matching: find.textContaining(s, findRichText: true));
      expect(on('Carlsberg India', 'Listed today'), findsOne);
      for (final s in ['Listing price', '₹509  +19.8%', 'Current price', 'After close']) {
        expect(price(s), findsOne, reason: s);
      }
      expect(on('Carlsberg India', 'GMP'), findsOne);
      await tap(t, find.text('Carlsberg India').last);
      for (final s in ['By GMP', 'At listing', '₹2,940', 'Now']) {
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
      expect(find.text('GMP, listing and current'), findsOne);
      for (final s in ['GMP said', '₹176', '+38.6%', '₹5,782', 'Listing', '₹166', '+30.7%', '₹4,602', 'Current']) {
        expect(find.text(s), findsWidgets, reason: s); // the GMP is the lower one of 49 and 49.50
      }
      expect(find.text('GMP was 8% too high.'), findsOne);
      expect(find.byType(Bell), findsNothing);
    });

    test('stands under Closed: those of today, those that wait, then the older ones by month', () {
      final h = half();
      clock = () => DateTime.parse('2026-12-24T05:45:00Z');
      final all = [for (final f in Figures.read(h.data, h.listed).all) Ipo(f)];
      for (final order in Order.values) {
        final closed = part(all, Phase.closed, order), at = [for (final x in closed) x.debut ? 0 : x.phase == Phase.closed ? 1 : 2];
        expect(closed.toSet(), all.where((x) => x.over).toSet());
        expect(at, [...at]..sort(), reason: '$order');
        expect(at.toSet(), {0, 1, 2});
      }
      final closed = part(all, Phase.closed, Order.rating), old = closed.where((x) => x.phase == Phase.listed && !x.debut).toList();
      expect(closed.first.name, 'Carlsberg India');
      for (var i = 1; i < old.length; i++) {
        expect(old[i].facts.list.compareTo(old[i - 1].facts.list), lessThanOrEqualTo(0));
      }
      final names = headings(closed, Order.rating);
      expect(names.values, ['Listed today', 'Waiting to list', 'December 2026', 'November 2026', 'October 2026', 'September 2026', 'August 2026', 'July 2026', 'June 2026']);
      String under(String name) => names.entries.firstWhere((e) => e.value == name).key.toString();
      Ipo first(String name) => closed.firstWhere((x) => '${x.id}' == under(name));
      expect(first('November 2026').facts.list, startsWith('2026-11'));
      expect(first('Waiting to list').phase, Phase.closed);
      for (final order in [Order.gmp, Order.profit, Order.chance]) {
        expect(headings(part(all, Phase.closed, order), order).values, ['Listed today', 'Waiting to list', 'Already listed']);
      }
      expect([percent(0), percent(.04), percent(5), percent(-7.216)], ['0%', '0%', '+5%', '−7.2%']);
      // 5% below a GMP of 0 is still within 5%
      expect(Ipo(Facts.of({'id': 1, 'name': 'A', 'type': 'SME', 'price': 120, 'qty': 2400, 'gmp': 0, 'listed': 114, 'open': '2026-12-17', 'close': '2026-12-21', 'allot': '2026-12-22', 'list': '2026-12-24'})).off, -5);
    });

    test('one that lists today has its own heading until there is a price, in every order', () {
      clock = () => DateTime.parse('2026-12-30T04:00:00Z');
      Ipo one(int id, String list, [Map<String, Object> more = const {}]) =>
          Ipo(Facts.of({'id': id, 'name': 'A$id', 'type': 'Mainboard', 'price': 100, 'qty': 10, 'gmp': id * 9, 'open': '2026-12-18', 'close': '2026-12-22', 'allot': '2026-12-28', 'list': list, ...more}));
      final all = [one(3, '2027-01-04'), one(1, '2026-12-30'), one(4, '2026-12-30', {'listed': 120}), one(2, '2026-12-30'), one(5, '2026-12-29', {'listed': 90})];
      for (final order in Order.values) {
        final closed = part(all, Phase.closed, order), names = headings(closed, order);
        expect(closed, hasLength(all.length));
        expect(names.values.take(3), ['Listed today', 'Listing today', 'Waiting to list'], reason: '$order');
        expect(names, hasLength(4));
        expect(closed.where((x) => x.listing).map((x) => x.id).toSet(), {1, 2});
      }
    });

    testWidgets('can be reached by scrolling, down to the oldest', (t) async {
      final all = await begin(t), last = part(all.app.ipos, Phase.closed, Order.rating).last;
      await t.tap(find.text('Closed').first);
      await settle(t);
      expect(find.text('Carlsberg India').hitTestable(), findsOne);
      final seen = <String>{};
      for (var i = 0; i < 60 && find.text(last.name).hitTestable().evaluate().isEmpty; i++) {
        await t.drag(find.byType(PageView), const Offset(0, -500));
        await t.pump(const Duration(milliseconds: 50));
        for (final m in ['November', 'October', 'September', 'August', 'July', 'June']) {
          if (find.text('$m 2026').evaluate().isNotEmpty) seen.add(m);
        }
      }
      expect(find.text(last.name).hitTestable(), findsOne);
      expect(seen, ['November', 'October', 'September', 'August', 'July', 'June']);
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

    testWidgets('leaves the calendar the day after, but stays with the allotments', (t) async {
      final all = await begin(t);
      expect([for (final x in current(all.app.all)) if (x.phase == Phase.listed) x.name], hasLength(5));
      clock = () => DateTime.parse('2026-12-25T05:45:00Z');
      expect(current(all.app.all).where((x) => x.phase == Phase.listed), isEmpty);
      final (:recent, :earlier) = announced(all.app.all);
      expect(earlier.keys, ['December 2026', 'November 2026', 'October 2026', 'September 2026', 'August 2026', 'July 2026', 'June 2026']);
      expect(earlier.values.first.map((x) => x.name), containsAll(['Carlsberg India', 'Hotel Polo Towers', 'Paptech Corp']));
      // Everything the search knows is on the page too
      expect({...recent, ...earlier.values.expand((x) => x)}.map((x) => x.name).toSet(), search(all.app.all, '').map((x) => x.name).toSet());
    });

    testWidgets('stands on the allotment page by month, down to the oldest', (t) async {
      final all = await begin(t, at: '2026-12-24T18:45:00Z', saved: {'pans': people}), last = announced(all.app.ipos).earlier.values.last.last;
      await t.tap(find.text('Allotment').last);
      await settle(t);
      expect(find.text('Saved PANs, 3').hitTestable(), findsOne); // not below six months of names
      expect(find.text('December 2026'), findsOne);
      expect(find.bySemanticsLabel('Check Carlsberg India allotment'), findsOne);
      expect(find.text('Taken down'), findsWidgets);
      for (var i = 0; i < 80 && find.text(last.name).hitTestable().evaluate().isEmpty; i++) {
        await t.drag(find.byType(ListView).last, const Offset(0, -700));
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(find.text(last.name).hitTestable(), findsOne);
      expect(find.text('June 2026'), findsOne);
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
    expect(clocks(t), contains('00:00:30'));
    all.app.didChangeAppLifecycleState(AppLifecycleState.resumed); // so that the clock of the test drives it
    await settle(t);
    clock = () => DateTime.parse('2026-12-24T11:30:30Z');
    await t.pump(const Duration(minutes: 1));
    await settle(t);
    expect(clocks(t), isEmpty);
    expect(all.app.all.where((x) => x.next == 'Closed today').length, n);
  });

  testWidgets('the numbers follow the filter and the clock', (t) async {
    final all = await begin(t, at: '2026-12-24T11:29:30Z');
    int count(String s) => int.parse(t.widget<Text>(find.descendant(of: find.byKey(Key('count-$s')), matching: find.byType(Text))).data!);
    final open = count('Open'), closed = count('Closed'), last = all.app.all.where((x) => x.last).length;
    all.app.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await settle(t);
    clock = () => DateTime.parse('2026-12-24T11:30:30Z');
    await t.pump(const Duration(minutes: 1));
    await settle(t);
    expect([count('Open'), count('Closed')], [open - last, closed + last]);
    await t.tap(find.bySemanticsLabel(RegExp('filter', caseSensitive: false)).first);
    await settle(t);
    await t.tap(find.text('SME').last);
    await settle(t);
    await t.tap(find.text('Done'));
    await settle(t);
    expect(count('Closed'), all.app.all.where((x) => x.phase == Phase.closed && x.facts.type == 'Mainboard').length);
    expect(count('Closed'), lessThan(closed + last));
    await t.tap(find.text('Closed').first);
    await settle(t);
    expect(find.text('Listed today'), findsWidgets);
    for (var i = 0; i < 10 && find.text('Waiting to list').evaluate().isEmpty; i++) {
      await t.drag(find.byType(PageView), const Offset(0, -300));
      await settle(t);
    }
    expect(find.text('Waiting to list'), findsOne);
  });

  testWidgets('the first screen has a number at each section, no QIB on closed cards and no credit', (t) async {
    final all = await begin(t);
    // Closed counts what is still to be listed, not the listed ones of six months below them
    for (final phase in [Phase.open, Phase.upcoming, Phase.closed]) {
      final n = all.app.ipos.where((x) => x.phase == phase).length;
      expect(n, greaterThan(0));
      expect(find.descendant(of: find.byKey(Key('count-${phase.word}')), matching: find.text('$n')), findsOne, reason: phase.word);
      expect(find.bySemanticsLabel('${phase.word}, $n${phase == Phase.closed ? ' waiting to list' : ''}'), findsOne);
    }
    expect(find.text('All'), findsNothing);
    expect(find.text('Listed'), findsNothing);
    expect(find.text('QIB'), findsNothing);
    expect(find.byType(Credit), findsNothing);
    // It is still there once a card is open
    await tap(t, find.text(all.app.all.firstWhere((x) => x.phase == Phase.open && x.facts.bids['qib'] != null).name).last);
    expect(find.text('QIB'), findsOne);
    await t.tap(find.text('Settings').last);
    await settle(t);
    expect(find.byType(Credit), findsOne);
  });

  test('a fire needs more than 50 times QIB', () {
    expect([for (final n in [null, 49.99, 50, 50.01]) Ipo(Facts.of({'id': 1, 'name': 'A', 'type': 'SME', 'price': 1, 'qty': 1, 'open': '2026-12-22', 'close': '2026-12-24', 'allot': '2026-12-28', 'list': '2026-12-30',
      if (n != null) 'sub': {'at': '2026-12-24T10:00', 'rows': {'qib': [100, n * 100, n]}}})).hot], [false, false, false, true]);
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('a fire is on the right cards and on no text, ${width.round()} wide', (t) async {
      final h = half(), all = await start(t, size: Size(width, 844), at: '2026-12-24T05:45:00Z', data: h.data, listed: h.listed);
      await t.tap(find.text('Closed').first);
      await settle(t);
      var fires = 0;
      for (var i = 0; i < 12; i++) {
        for (final e in find.byType(IpoCard).evaluate()) {
          final x = (e.widget as IpoCard).ipo, card = find.byWidget(e.widget), fire = find.descendant(of: card, matching: find.byType(Fire));
          expect(fire, x.hot ? findsOne : findsNothing, reason: x.name);
          if (!x.hot) continue;
          fires++;
          final at = t.getRect(fire);
          expect([at.top, at.right], [t.getRect(card).top, t.getRect(card).right]);
          final figures = find.descendant(of: find.descendant(of: card, matching: find.byType(Tile)), matching: find.byType(RichText));
          for (final w in figures.evaluate()) {
            final box = t.getRect(find.byElementPredicate((o) => o == w));
            expect(at.left - box.right >= 12 || box.top - at.bottom >= 6, true, reason: x.name);
          }
          // The figures start at the same place as on the cards without a fire
          final profit = find.descendant(of: find.descendant(of: card, matching: find.byType(Tile)), matching: find.text(rs(x.earn)));
          if (width > 350 && x.gmp != null && t.getSize(profit).width <= 57 && x.raw < 100) expect((at.right - t.getRect(profit).left).round(), 74, reason: x.name);
          // The right half of the figures starts where the box below them does
          if (x.phase == Phase.listed) {
            final pay = t.getRect(find.descendant(of: card, matching: find.text('Issue size'))).left, now = t.getRect(find.descendant(of: card, matching: find.text('Current price'))).left - 10;
            expect(pay, moreOrLessEquals(now, epsilon: 2), reason: '${x.name}, ${x.chance}');
          }
          if (fires == 1) await picture(t, 'fire-${width.round()}');
          for (final w in find.descendant(of: card, matching: find.byType(RichText)).evaluate()) {
            expect(t.getRect(find.byElementPredicate((o) => o == w)).overlaps(at), false, reason: '${x.name}: ${(w.widget as RichText).text.toPlainText()}');
          }
        }
        await t.drag(find.byType(PageView), const Offset(0, -500));
        await settle(t);
      }
      expect(fires, greaterThan(3));
      // Full details do without it
      for (final name in ['Carlsberg India', 'Anjali Labtech']) {
        expect(named(all, name).hot, true);
        all.phone.onGo!('#/ipo/${named(all, name).id}');
        await settle(t);
        expect(find.byType(Fire), findsNothing);
        await t.binding.handlePopRoute();
        await settle(t);
      }
    });
  }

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
      expect(find.descendant(of: find.byType(SearchSheet), matching: find.text('Taken down')), findsOne);
      expect(find.descendant(of: find.byType(SearchSheet), matching: find.text('Check')), findsNothing);
      await t.enterText(find.byType(TextField), 'atom');
      await settle(t);
      expect(search(all.app.all, 'atom').map((x) => x.name), ['Atomberg Technologies']);
      expect(find.descendant(of: find.byType(SearchSheet), matching: find.text('Atomberg Technologies')), findsOne);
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
      expect(find.descendant(of: find.byType(SearchSheet), matching: find.text('1 of 2 allotted')), findsOne);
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
