import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ipoflag/app/state.dart';
import 'package:ipoflag/core/ipo.dart';
import 'package:ipoflag/core/notes.dart';
import 'package:ipoflag/core/when.dart';
import 'package:ipoflag/ui/card.dart';
import 'package:ipoflag/ui/details.dart';
import 'package:ipoflag/ui/news.dart';
import 'package:ipoflag/ui/parts.dart';
import 'package:ipoflag/ui/shell.dart';
import 'package:material_ui/material_ui.dart';

import 'stand.dart';

/// The notifications inside the app, which are only about new IPOs and allotments: the bell with its page, and the banner.
/// 24 December 2026, 11:15 am.
void main() {
  setUpAll(realFont);
  tearDown(() => clock = DateTime.now);

  /// Two IPOs are new, and one allotment came out last night at a known time.
  ({Map<String, dynamic> data, List<Object?> listed}) sample({bool quiet = false}) {
    final h = half();
    for (final x in [...h.data['ipos'] as List, ...h.listed].cast<Map<String, dynamic>>()) {
      x.remove('newAt');
      if (x['out'] == true) x['outAt'] = '2026-12-10';
      if (quiet) continue;
      if (x['id'] == 2301) x['newAt'] = '2026-12-24T10:35+05:30';
      if (x['id'] == 1863) x['newAt'] = '2026-12-22T18:05+05:30';
      if (x['id'] == 2040) x['outAt'] = '2026-12-23T22:24+05:30';
      if (x['id'] == 2343) x['outAt'] = '2026-12-22';
    }
    return h;
  }

  Future<Everything> begin(WidgetTester t, {String at = '2026-12-24T05:45:00Z', bool quiet = false, Map<String, Object> saved = const {}, FakePhone? phone, Size size = const Size(390, 844), double text = 1}) {
    final h = sample(quiet: quiet);
    return start(t, at: at, data: h.data, listed: h.listed, saved: saved, phone: phone, size: size, text: text);
  }

  List<String> titles(AppState app) => [for (final n in app.notes) '${n.day.substring(8)} ${n.title}'];
  Finder bell(String label) => find.bySemanticsLabel(label);
  final banner = find.descendant(of: find.byType(NewsBanner), matching: find.byType(InkWell));

  testWidgets('tells only about new IPOs and allotments, the newest first, whether I applied or not', (t) async {
    final all = await begin(t, saved: {'bells': {'1882': 1}, 'applied': {'1634': '2026-12-22'}});
    expect(titles(all.app), [
      '24 New IPO: Utazzo Services',
      '23 Anjali Labtech allotment is out',
      '22 Carlsberg India allotment is out',
      '22 New IPO: Transline Technologies',
    ]);
    expect(all.app.notes[0].text, 'SME, bidding 28–30 Dec.');
    expect(all.app.notes.map((n) => n.hour), [true, true, false, true]);
    // A week later they are gone
    clock = () => DateTime.parse('2026-12-31T05:30:00Z');
    expect(titles(all.app), isNot(contains(contains('Anjali'))));
  });

  testWidgets('an allotment that only the registrar tells the phone about is out at once, and stays so', (t) async {
    final h = sample(), waits = (h.data['ipos'] as List).firstWhere((x) => x['name'] == 'Neptune Holidays') as Map<String, dynamic>, id = waits['id'] as int;
    waits['allot'] = '2026-12-28'; // planned later
    final phone = FakePhone()..out = {id: '2026-12-24T11:12', 2301: '2026-12-24T11:12'};
    final all = await start(t, at: '2026-12-24T05:45:00Z', data: h.data, listed: h.listed, phone: phone);
    Ipo now() => all.app.all.firstWhere((x) => x.id == id);
    expect(phone.asked.where((x) => x.startsWith('announced')), hasLength(1));
    expect((now().facts.out, now().facts.outAt, now().facts.allot), (true, '2026-12-24T11:12', '2026-12-24'));
    expect(titles(all.app).first, '24 Neptune Holidays allotment is out');
    expect(all.app.ipo(2301)!.facts.out, isFalse, reason: 'bidding has not even begun');
    // The next figures still don't know it
    phone.out = {};
    clock = () => DateTime.parse('2026-12-25T05:45:00Z');
    await t.runAsync(all.app.pull);
    await settle(t);
    expect((now().facts.outAt, now().facts.allot), ('2026-12-24T11:12', '2026-12-24'), reason: 'the day stays, also tomorrow');
    expect(jsonDecode(all.app.saved.getString('own')!), {'$id': '2026-12-24T11:12'});
    // Neither do the saved ones, with which the app starts
    expect(AppState(all.app.saved, FakePhone()).ipo(id)!.facts.out, isTrue);
  });

  testWidgets('a browser asks no registrar', (t) async {
    final phone = FakePhone()..browser = true;
    await begin(t, phone: phone);
    expect(phone.asked.where((x) => x.startsWith('announced')), isEmpty);
  });

  testWidgets('without an answer from the registrar nothing changes', (t) async {
    final all = await begin(t);
    expect(all.app.all.firstWhere((x) => x.name == 'Neptune Holidays').facts.out, isFalse);
  });

  testWidgets('leaves out the kind I have hidden', (t) async {
    final all = await begin(t);
    all.app.toggleKind('SME');
    expect(titles(all.app).where((n) => n.contains('Utazzo')), isEmpty);
    expect(titles(all.app).where((n) => n.contains('Transline')), hasLength(1));
  });

  testWidgets('has nothing to say on a quiet week', (t) async {
    final all = await begin(t, quiet: true);
    expect(titles(all.app), isEmpty);
    expect(banner, findsNothing);
    await t.tap(bell('Notifications'));
    await settle(t);
    expect(find.text('Nothing new'), findsOne);
  });

  testWidgets('slides in once for the last day, and the bell keeps its mark until the page is read', (t) async {
    await begin(t);
    expect(find.text('New IPO: Utazzo Services'), findsOne);
    expect(find.text('And 1 more. Tap to see all.'), findsOne);
    expect(t.getRect(banner).top, greaterThanOrEqualTo(8));
    await t.pump(NewsBanner.stays);
    await settle(t);
    expect(banner, findsNothing);

    await t.tap(bell('Notifications, 4 new'));
    await settle(t);
    for (final s in ['Today', 'Yesterday', 'Tue 22 Dec', '10:35 am, SME', 'New IPO', '28–30 Dec']) {
      expect(find.text(s), findsWidgets, reason: s);
    }
    expect(find.textContaining('10:24 pm, '), findsOne);
    await t.tap(find.text('Utazzo Services').last);
    await settle(t);
    expect(find.byType(DetailsPage), findsOne);
    await t.binding.handlePopRoute();
    await settle(t);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(bell('Notifications'), findsOne);
    expect(banner, findsNothing);
  });

  testWidgets('an allotment can be checked right there', (t) async {
    await begin(t, saved: {'pans': people});
    await t.pump(NewsBanner.stays);
    await settle(t);
    await t.tap(bell('Notifications, 4 new'));
    await settle(t);
    await t.tap(find.bySemanticsLabel(RegExp('^(Check|See) Anjali Labtech allotment')));
    await settle(t);
    expect(find.byType(BottomSheet), findsOne);
  });

  testWidgets('a banner about one IPO leads to it, and can be pushed away', (t) async {
    final all = await begin(t, saved: {'read': {'2040-out': 1}});
    expect(find.text('SME, bidding 28–30 Dec.'), findsOne);
    await t.fling(banner, const Offset(0, -80), 900);
    await settle(t);
    expect(banner, findsNothing);
    all.app.save('read', {'2040-out': 1});
    await settle(t);
    await t.tap(banner);
    await settle(t);
    expect(find.descendant(of: find.byType(DetailsPage), matching: find.text('Utazzo Services')), findsOne);
  });

  testWidgets('shows no banner once they are switched off, but the bell keeps them', (t) async {
    final all = await begin(t, saved: {'remind': {'news': false}});
    expect(all.app.news, false);
    expect(banner, findsNothing);
    expect(bell('Notifications, 4 new'), findsOne);
    expect(all.phone.mine, isNot(contains('"news"')));
    all.app.news = true;
    await settle(t);
    expect(all.phone.mine, contains('"news"'));
    expect(all.app.reminds, true);
  });

  testWidgets('the phone does not repeat what the app has shown', (t) async {
    final all = await begin(t);
    expect(all.phone.mine, allOf(contains('"2301-new"'), contains('"2040-out"')));
  });

  testWidgets('a tap on the phone’s notification opens the IPO, and for an allotment the check too', (t) async {
    final all = await begin(t, phone: FakePhone()..place = '#/check/2040');
    expect(find.byType(DetailsPage), findsOne);
    expect(find.byType(BottomSheet), findsOne);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.byType(BottomSheet), findsNothing);
    all.phone.onGo!('#/ipo/2301');
    await settle(t);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.descendant(of: find.byType(DetailsPage), matching: find.text('Utazzo Services')), findsWidgets);
  });

  testWidgets('the key dates say whether an IPO is open, upcoming or closed', (t) async {
    final all = await begin(t, quiet: true);
    for (final (id, word) in [(1882, 'Open'), (1863, 'Upcoming'), (2040, 'Closed'), (2343, 'Closed'), (2374, 'Closed')]) {
      all.phone.onGo!('#/ipo/$id');
      await settle(t);
      final chip = find.descendant(of: find.byType(DetailsPage), matching: find.byType(PhaseChip));
      expect(find.descendant(of: chip, matching: find.text(word)), findsOne, reason: '$id');
      if (id != 2343 && id != 2374) await picture(t, 'chip-$word');
    }
  });

  testWidgets('shares or crores is a small switch next to the total', (t) async {
    final all = await begin(t, quiet: true, size: const Size(360, 780));
    for (final id in [1882, 2040]) {
      all.phone.onGo!('#/ipo/$id');
      await settle(t);
      final total = t.getRect(find.textContaining('in total', findRichText: true).last), cr = t.getRect(find.text('₹ Cr')), box = t.getRect(find.byType(SmallChoice<bool>));
      expect((cr.center.dy - total.center.dy).abs(), lessThan(8), reason: '$id: on one line');
      expect(box.height, 44);
      expect(box.width, lessThan(130));
      await Scrollable.ensureVisible(t.element(find.text('₹ Cr')), alignment: .4);
      await settle(t);
      await picture(t, 'switch-$id');
      await t.tap(find.text('₹ Cr'));
      await settle(t);
      expect(find.textContaining('Value at ₹'), findsOne);
      await picture(t, 'switched-$id');
    }
  });

  for (final (name, look) in const [('White', {'paint': 'White'}), ('Green', {'paint': 'Green'}), ('Dark', {'paint': 'White', 'theme': 'Dark'})]) {
    testWidgets('the website names its maker the same way on every screen, in $name', (t) async {
      Shell.website = true;
      addTearDown(() => Shell.website = false);
      await begin(t, quiet: true, saved: {'look': look}, size: name == 'Dark' ? const Size(320, 568) : const Size(390, 844));
      Rect? place;
      for (final tab in ['IPOs', 'Calendar', 'Allotment', 'Settings']) {
        await t.tap(find.text(tab).last);
        await settle(t);
        final all = t.widgetList<Credit>(find.byType(Credit)).toList();
        expect(all.length, 1, reason: tab);
        expect(all.single.clear, true, reason: tab);
        expect(t.getRect(find.byType(Credit)), place ??= t.getRect(find.byType(Credit)), reason: tab);
        expect(place.bottom, lessThan(t.getRect(find.text('Settings').last).top), reason: tab);
        await picture(t, 'credit-$name-$tab');
      }
    });
  }

  for (final size in const [Size(320, 568), Size(390, 844), Size(800, 1280)]) {
    testWidgets('the header buttons have equal spaces at ${size.width}', (t) async {
      await begin(t, quiet: true, size: size);
      final [a, b, c] = [for (final s in ['Filter and sort', 'Notifications', 'Refresh']) t.getCenter(find.byWidgetPredicate((w) => w is SignButton && w.label == s))];
      expect(b.dx - a.dx, c.dx - b.dx);
      expect([a.dy, b.dy], [c.dy, c.dy]);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('the app has no credit on its first screen, and no SME under a name', (t) async {
    await begin(t, quiet: true);
    expect(find.byType(Credit), findsNothing);
    expect(find.text('left'), findsWidgets);
    for (final tab in ['Open', 'Upcoming', 'Closed']) {
      await t.tap(find.text(tab).first);
      await settle(t);
      expect(find.textContaining(', SME'), findsNothing, reason: tab);
    }
  });

  group('the time left to bid', () {
    testWidgets('runs second by second on the card and in full details', (t) async {
      await begin(t, quiet: true, at: '2026-12-24T07:19:02Z');
      expect(clocks(t).toSet(), {'04:10:58'});
      expect(clocks(t).length, greaterThan(1));
      clock = () => DateTime.parse('2026-12-24T07:19:03Z');
      await t.pump(const Duration(milliseconds: 1010));
      await t.pump(const Duration(milliseconds: 120));
      await picture(t, 'timer-rolls');
      await settle(t);
      expect(clocks(t).toSet(), {'04:10:57'});
      expect(find.bySemanticsLabel(RegExp('Closes in 4 hours 10 minutes')), findsWidgets);
      openIpo(t.element(find.byType(IpoCard).first), 1882);
      await settle(t);
      expect(find.descendant(of: find.byType(DetailsPage), matching: find.byType(Countdown)), findsOne);
      expect(clocks(t).toSet(), {'04:10:57'});
    });

    testWidgets('ends at 5 pm on the second', (t) async {
      final all = await begin(t, quiet: true, at: '2026-12-24T11:29:59Z');
      expect(clocks(t), contains('00:00:01'));
      clock = () => DateTime.parse('2026-12-24T11:30:00Z');
      await t.pump(const Duration(milliseconds: 1010));
      await settle(t);
      expect(clocks(t), isEmpty);
      expect(all.app.all.where((x) => x.last), isEmpty);
    });

    testWidgets('is not shown to someone who has applied', (t) async {
      await begin(t, quiet: true, saved: {'applied': {'1882': '2026-12-22'}});
      final card = find.ancestor(of: find.text('Supreet Chemicals'), matching: find.byType(IpoCard));
      expect(find.descendant(of: card, matching: find.textContaining('Applied. Closing today')), findsOne);
      expect(find.descendant(of: card, matching: find.byType(Countdown)), findsNothing);
    });
  });

  for (final width in [320.0, 390.0]) {
    for (final text in [1.0, 1.6]) {
      testWidgets('fits a phone $width wide, text $text', (t) async {
        await begin(t, size: Size(width, 700), text: text);
        expect(t.getRect(banner).right, lessThanOrEqualTo(width - 12));
        await t.pump(NewsBanner.stays);
        await settle(t);
        await t.tap(bell('Notifications, 4 new'));
        await settle(t);
        await t.drag(find.byType(ListView).last, const Offset(0, -1500));
        await settle(t);
        expect(find.textContaining('of the last 7 days'), findsOne);
        if (text == 1) await picture(t, 'news-page-${width.round()}');
      });
    }
  }

  for (final (name, look) in const [('White', {'paint': 'White'}), ('Green', {'paint': 'Green'}), ('Dark', {'paint': 'White', 'theme': 'Dark'})]) {
    testWidgets('picture $name', (t) async {
      await begin(t, saved: {'look': look});
      await picture(t, 'news-banner-$name');
      await t.pump(NewsBanner.stays);
      await settle(t);
      await picture(t, 'news-bell-$name');
      await t.tap(bell('Notifications, 4 new'));
      await settle(t);
      await picture(t, 'news-page-$name');
    });
  }

  for (final wide in [360.0, 393.0, 412.0]) {
    testWidgets('Main or SME stands along the lower edge of the logo, ${wide.round()} wide', (t) async {
      final h = half();
      await start(t, size: Size(wide, 900), data: h.data, listed: h.listed);
      await settle(t);
      for (final tab in ['Open', 'Upcoming', 'Closed']) {
        await t.tap(find.text(tab).first);
        await settle(t);
        final cards = find.byType(IpoCard).hitTestable();
        expect(cards, findsWidgets, reason: tab);
        for (final card in t.widgetList<IpoCard>(cards).toList()) {
          final box = find.descendant(of: find.byWidget(card), matching: find.byType(LogoBox));
          final word = find.descendant(of: box, matching: find.text(card.ipo.sme ? 'SME' : 'Main'));
          final logo = t.getRect(box), text = t.getRect(word);
          expect(logo.size, const Size(38, 44), reason: card.ipo.name); // as high as the name and the timer beside it
          expect(text.center.dx, closeTo(logo.center.dx, .1), reason: card.ipo.name);
          expect(logo.bottom - text.bottom, closeTo(1.5, .6), reason: card.ipo.name);
          expect(t.getSemantics(box).label, contains(card.ipo.facts.type));
        }
      }
    });
  }
}
