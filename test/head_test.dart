import 'package:flutter_test/flutter_test.dart';
import 'package:ipoflag/app/state.dart';
import 'package:ipoflag/core/ipo.dart';
import 'package:ipoflag/core/lists.dart';
import 'package:ipoflag/ui/find.dart';
import 'package:ipoflag/ui/ticker.dart';
import 'package:material_ui/material_ui.dart';

import 'stand.dart';

/// The search and the moving GMP line on top of the first screen.
void main() {
  setUpAll(realFont);

  final line = find.descendant(of: find.byType(GmpTicker), matching: find.byType(CustomScrollView));
  double at(WidgetTester t) => t.widget<CustomScrollView>(line).controller!.offset;
  Future<double> gone(WidgetTester t, [int seconds = 1]) async {
    final before = at(t);
    for (var i = 0; i < seconds * 20; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    return at(t) - before;
  }

  testWidgets('the GMP line shows every current IPO, moves, and rests under a finger', (t) async {
    final all = await start(t), names = GmpTicker.of(all.app.ipos);
    expect({for (final x in names) x.id}, {for (final x in all.app.ipos) if (x.phase != Phase.listed && x.gmp != null) x.id});
    expect(names.first.phase, Phase.open);
    expect(await gone(t), closeTo(26, 3));
    final finger = await t.startGesture(t.getCenter(line));
    await t.pump();
    expect(await gone(t), 0);
    final before = at(t);
    await finger.moveBy(const Offset(-30, 0));
    await finger.moveBy(const Offset(-60, 0));
    await finger.up();
    expect(at(t) - before, greaterThan(50)); // pulled
    await gone(t);
    await t.pump(const Duration(seconds: 2));
    expect(await gone(t), closeTo(26, 3));
    expect(find.byType(GmpTicker), findsOne);
    expect(t.takeException(), isNull);
  });

  testWidgets('a tap on the GMP line leads to the IPO', (t) async {
    final all = await start(t), first = GmpTicker.of(all.app.ipos).first;
    await t.tapAt(t.getTopLeft(line) + const Offset(40, 16));
    await settle(t);
    expect(find.text('IPO details'), findsOne);
    expect(find.text(first.name), findsWidgets);
  });

  testWidgets('it rests while it is out of sight', (t) async {
    await start(t);
    await t.drag(find.byType(PageView), const Offset(0, -500));
    await settle(t);
    final off = find.descendant(of: find.byType(GmpTicker, skipOffstage: false), matching: find.byType(CustomScrollView, skipOffstage: false), skipOffstage: false);
    double now() => t.widget<CustomScrollView>(off).controller!.offset;
    var was = now();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(now(), was);
    await t.drag(find.byType(PageView), const Offset(0, 900));
    await settle(t);
    expect(await gone(t), greaterThan(20));
    await t.tap(find.text('Calendar').last);
    await settle(t);
    was = now();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(now(), was);
    await t.tap(find.text('IPOs').last);
    await settle(t);
    expect(await gone(t), greaterThan(20));
  });

  testWidgets('it stands still for people who switched movement off, and can be pulled', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await start(t);
    expect(await gone(t), 0);
    await t.drag(line, const Offset(-120, 0));
    await t.pump();
    expect(at(t), greaterThan(60));
  });

  testWidgets('few IPOs just stand there, and without any the line is gone', (t) async {
    final one = figures();
    one['ipos'] = [(one['ipos'] as List).firstWhere((x) => x['name'] == 'Conceptia Technologies')];
    await start(t, data: one, size: const Size(412, 860));
    expect(find.byType(GmpTicker), findsOne);
    expect(line, findsNothing);
    expect(find.textContaining('Conceptia Technologies  '), findsOne);
  });

  testWidgets('the search finds every IPO, new or past', (t) async {
    final h = half();
    final all = await start(t, at: '2026-12-24T05:45:00Z', data: h.data, listed: h.listed);
    await t.tap(find.text('Search any IPO, new or past'));
    await settle(t);
    expect(t.testTextInput.isVisible, true); // ready to type in at once
    final every = named(all.app.all, '');
    expect(every.length, all.app.all.length);
    final stages = [for (final x in every) const [Phase.open, Phase.upcoming, Phase.closed, Phase.listed].indexOf(x.phase)];
    expect(stages, [...stages]..sort());
    Finder on(String s) => find.descendant(of: find.byType(SearchSheet), matching: find.text(s));
    for (final (words, name) in [('concep', 'Conceptia Technologies'), ('hotelpolo', 'Hotel Polo Towers'), ('technologies atom', 'Atomberg Technologies')]) {
      await t.enterText(find.byType(TextField), words);
      await settle(t);
      expect(on(name), findsOne, reason: words);
    }
    await t.tap(on('Atomberg Technologies'));
    await settle(t);
    expect(find.text('IPO details'), findsOne);
    await t.binding.handlePopRoute();
    await settle(t);
    await t.enterText(find.byType(TextField), 'zzz');
    await settle(t);
    expect(find.text('No IPO with this name in the last six months.'), findsOne);
  });

  testWidgets('Settings chooses the search, the ticker, both or none, and keeps it', (t) async {
    final all = await start(t);
    final bar = find.text('Search any IPO, new or past');
    for (final (word, search, ticker) in [('Search', true, false), ('Ticker', false, true), ('None', false, false), ('Both', true, true)]) {
      await t.tap(find.text('Settings').last);
      await settle(t);
      await t.tap(find.text(word));
      await settle(t);
      expect(all.app.head.word, word);
      expect((all.app.load('look') as Map)['head'], word);
      await t.tap(find.text('IPOs').last);
      await settle(t);
      expect(bar, search ? findsOne : findsNothing, reason: word);
      expect(find.byType(GmpTicker), ticker ? findsOne : findsNothing, reason: word);
      expect(t.takeException(), isNull);
    }
    all.app.green = true; // changing the colour does not touch it
    all.app.head = Head.ticker;
    all.app.dark = true;
    expect((all.app.head, all.app.green), (Head.ticker, true));
  });
}
