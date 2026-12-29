import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ipoflag/app/carry.dart';
import 'package:ipoflag/app/desk.dart';
import 'package:ipoflag/app/updates.dart';
import 'package:ipoflag/core/ipo.dart';
import 'package:ipoflag/core/lists.dart';
import 'package:ipoflag/main.dart';
import 'package:ipoflag/ui/card.dart';
import 'package:ipoflag/ui/look.dart';
import 'package:ipoflag/ui/parts.dart';
import 'package:ipoflag/ui/settings.dart';
import 'package:ipoflag/ui/ticker.dart';
import 'package:material_ui/material_ui.dart';

import 'stand.dart';

void main() {
  setUpAll(realFont);

  Future<void> tap(WidgetTester t, Finder f) async {
    // To the middle, because the sections stay on top of the list
    await Scrollable.ensureVisible(t.element(f), alignment: .5);
    await t.pump();
    await t.tap(f);
    await settle(t);
  }

  Future<void> tab(WidgetTester t, String name) async {
    await t.tap(find.text(name).last);
    await settle(t);
  }

  Ipo find1(Everything all, String name) => all.app.all.firstWhere((x) => x.name == name);

  group('the list', () {
    testWidgets('applying is saved, shown and told to the reminder, and can be undone', (t) async {
      final all = await start(t);
      final id = find1(all, 'Supreet Chemicals').id;
      await tap(t, find.text('Supreet Chemicals').last);
      await tap(t, find.text('I’ve applied'));
      expect(find.text('Applied, tap to undo'), findsOne);
      expect(find.textContaining('Applied. Closing today'), findsOne);
      expect(jsonDecode(all.app.saved.getString('applied')!), {'$id': '2026-12-24'});
      expect(jsonDecode(all.phone.mine)['applied'], {'$id': '2026-12-24'});
      await t.pump(const Duration(seconds: 6)); // the message at the bottom goes away
      await settle(t);
      await tap(t, find.text('Applied, tap to undo'));
      expect(jsonDecode(all.app.saved.getString('applied')!), isEmpty);
    });

    testWidgets('the filter keeps its choice, and the sections follow it', (t) async {
      final all = await start(t, saved: {'kinds': {'Mainboard': true, 'SME': false}, 'order': {'by': 'Earning'}});
      expect(all.app.order, Order.profit); // saved by 2.0 under its old word
      expect(find.textContaining('Mainboard only'), findsNothing);
      expect(find.text('Reset'), findsNothing);
      expect(find.text('Maharaja Polyfab'), findsNothing);
      await tap(t, find.bySemanticsLabel('Filter and sort').first);
      await tap(t, find.text('SME').last);
      expect(all.app.kinds, {'Mainboard': true, 'SME': true});
      await tap(t, find.text('Mainboard'));
      await tap(t, find.text('SME').last);
      await tap(t, find.text('Done'));
      expect(find.text('Choose Mainboard or SME in the filter to see IPOs.'), findsOne);
      expect(find.byType(GmpTicker), findsOne); // empty then, and without height
      expect(t.getSize(find.byType(GmpTicker)).height, 0);
    });

    testWidgets('a swipe leads from Open to Upcoming, Closed and back', (t) async {
      await start(t);
      Future<void> swipe(double x) async {
        await t.fling(find.byType(PageView), Offset(x, 0), 1200);
        await settle(t);
      }

      Finder card(String name) => find.descendant(of: find.byType(IpoCard), matching: find.text(name)).hitTestable();
      expect(card('Supreet Chemicals'), findsOne);
      await swipe(-300);
      expect(card('Supreet Chemicals'), findsNothing);
      expect(card('Conceptia Technologies'), findsOne);
      await swipe(-300);
      expect(card('Carlsberg India'), findsOne);
      await swipe(-300); // the last one
      expect(card('Carlsberg India'), findsOne);
      await swipe(300);
      expect(card('Conceptia Technologies'), findsOne);
      await tap(t, find.text('Open').first);
      expect(card('Supreet Chemicals'), findsOne);
    });

    testWidgets('GMP and Profit are one size and line up', (t) async {
      await start(t);
      expect(find.byType(Tile), findsWidgets);
      for (final tile in find.byType(Tile).evaluate().toList()) {
        Finder inside(Finder what) => find.descendant(of: find.byWidget(tile.widget), matching: what);
        final gmp = inside(find.text('GMP')), profit = inside(find.text('Profit')), pct = inside(find.textContaining('%')), sum = inside(find.textContaining('₹'));
        expect(t.getRect(gmp).left, closeTo(t.getRect(profit).left, .1));
        expect(t.getRect(pct).left, closeTo(t.getRect(sum).left, .1));
        expect(t.widget<Text>(gmp).style, t.widget<Text>(profit).style);
        expect(t.widget<Text>(pct).style, t.widget<Text>(sum).style);
      }
    });

    testWidgets('the band of the picked day starts at the line under the days', (t) async {
      await start(t);
      await tap(t, find.text('Calendar').last);
      final day = find.ancestor(of: find.text('24').first, matching: find.byType(InkWell)).first;
      expect(t.getRect(find.byKey(const Key('band'))).top, closeTo(t.getRect(day).bottom, .1));
    });

    testWidgets('the line under the sections follows the finger', (t) async {
      await start(t);
      Rect line() => t.getRect(find.byKey(const Key('line')));
      final open = line(), hand = await t.startGesture(const Offset(300, 500));
      var last = open;
      for (var i = 0; i < 9; i++) {
        await hand.moveBy(const Offset(-20, 0));
        await t.pump();
        if (i > 1) expect(line().right, greaterThan(last.right));
        last = line();
      }
      expect(last.left, greaterThan(open.left));
      expect(last.width, greaterThan(open.width * 1.5)); // stretched half way
      await hand.moveBy(const Offset(-100, 0));
      await hand.up();
      await settle(t);
      // It is as wide as the word with its number
      expect(line().left, closeTo(t.getRect(find.text('Upcoming').first).left, 4));
      expect(line().right, closeTo(t.getRect(find.byKey(const Key('count-Upcoming'))).right, 4));
    });

    testWidgets('pulling down fetches fresh figures', (t) async {
      var n = 0;
      await start(t, web: MockClient((r) async {
        if (r.url.path.endsWith('data.json')) n++;
        return r.url.path.endsWith('data.json') ? http.Response.bytes(utf8.encode(jsonEncode(figures())), 200) : http.Response('', 404);
      }));
      expect(n, 1);
      await t.fling(find.byType(IpoCard).first, const Offset(0, 400), 1500);
      await settle(t);
      expect(n, 2);
    });

    testWidgets('applied and the bell say what they do', (t) async {
      final all = await start(t);
      await tap(t, find.text('Supreet Chemicals').last);
      await tap(t, find.text('I’ve applied'));
      expect(find.text('Marked as applied. You’ll get a reminder at 10 am: allotment 28 Dec, listing 30 Dec.'), findsOne);
      await t.pump(const Duration(seconds: 6));
      await settle(t);
      await tap(t, find.text('Applied, tap to undo'));
      expect(find.text('No longer marked as applied.'), findsOne);
      await tap(t, find.bySemanticsLabel('Remind me on closing day').first);
      expect(find.text('Reminder on, at 10 am: allotment 28 Dec, listing 30 Dec.'), findsOne); // 11 am on the closing day
      all.phone.onGo!('#/ipo/${find1(all, 'Conceptia Technologies').id}');
      await settle(t);
      await tap(t, find.text('Remind me when it opens'));
      expect(find.text('Reminder on, at 10 am: opening 28 Dec, closing 30 Dec, allotment 31 Dec, listing 4 Jan.'), findsOne);
    });

    testWidgets('Back leads to the list before it leaves the app', (t) async {
      await start(t);
      await tab(t, 'Allotment');
      expect(find.text('Recent'), findsOne);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.text('Search any IPO, new or past').hitTestable(), findsOne);
    });

    testWidgets('a reminder opens its IPO, once', (t) async {
      final p = FakePhone(), id = (figures()['ipos'] as List).firstWhere((r) => r['name'] == 'Carlsberg India')['id'];
      p.place = '#/ipo/$id';
      await start(t, phone: p);
      expect(find.text('IPO details'), findsOne);
      expect(find.text('Carlsberg India'), findsOne);
      p.onGo!('#/ipo/$id');
      await settle(t);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.text('IPO details'), findsNothing);
    });
  });

  group('the calendar', () {
    testWidgets('a tapped date moves the line, and its events open', (t) async {
      await start(t);
      await tab(t, 'Calendar');
      expect(find.text('Today, Thu 24 Dec'), findsOne);
      await tap(t, find.bySemanticsLabel('Mon 28 Dec'));
      expect(find.text('Mon 28 Dec'), findsOne);
      await tap(t, find.text('See events'));
      expect(find.text('December 2026'), findsOne);
      expect(find.text('Mon 28 Dec'), findsOne);
      expect(find.text('Opening'), findsWidgets);
      expect(find.text('Allotment').evaluate().length, greaterThan(1));
      await tap(t, find.bySemanticsLabel('Back to today'));
      expect(find.text('Today, Thu 24 Dec'), findsOne);
      expect(find.text('Closing'), findsWidgets);
      expect(find.text('Listing'), findsWidgets);
      await tap(t, find.bySemanticsLabel('Fri 25 Dec'));
      expect(find.text('No IPO events on this day.'), findsOne);
      await tap(t, find.text('Go to Mon 28 Dec'));
      expect(find.text('Opening'), findsWidgets);
    });

    testWidgets('weeks go on as long as there is something', (t) async {
      await start(t, saved: {'view': {'by': 'By day'}});
      await tab(t, 'Calendar');
      await tap(t, find.bySemanticsLabel('Next week'));
      expect(find.bySemanticsLabel('Mon 4 Jan'), findsNothing);
      expect(find.bySemanticsLabel('Thu 31 Dec'), findsOne);
      await tap(t, find.bySemanticsLabel('Next week'));
      expect(find.text('January 2027'), findsOne);
      expect(find.bySemanticsLabel('Mon 4 Jan'), findsOne);
      await tap(t, find.bySemanticsLabel('Next week'));
      expect(find.bySemanticsLabel('Mon 4 Jan'), findsOne);
    });
  });

  testWidgets('only announced allotments are listed', (t) async {
    final all = await start(t);
    await tab(t, 'Allotment');
    final out = all.app.all.where((x) => x.facts.out).toList();
    expect(out, isNotEmpty);
    expect(find.text('Check'), findsNWidgets(out.length));
    for (final x in all.app.all.where((x) => !x.facts.out)) {
      expect(find.text(x.name).hitTestable(), findsNothing, reason: x.name);
    }
    expect(find.textContaining('Due'), findsNothing);
  });

  testWidgets('allotments of the last 24 hours come first', (t) async {
    final data = figures(), all = (data['ipos'] as List).cast<Map<String, dynamic>>().where((x) => (x['close'] as String).compareTo('2026-12-24') < 0 && (x['list'] as String).compareTo('2026-12-24') >= 0).toList();
    expect(all.length, greaterThan(4));
    for (final x in all) {
      x
        ..['out'] = true
        ..['allot'] = '2026-12-22';
    }
    // It is 11 am on the 24th
    all[0]['outAt'] = '2026-12-24T01:47+05:30';
    all[1]['outAt'] = '2026-12-23T11:05+05:30';
    all[2]['outAt'] = '2026-12-23T10:55+05:30';
    all[3]
      ..['allot'] = '2026-12-23'
      ..['outAt'] = '2026-12-23';
    await start(t, data: data);
    await tab(t, 'Allotment');
    double y(Object name) => t.getTopLeft(find.text('$name')).dy;
    final split = y('December 2026');
    expect(find.text('Last 24 hours'), findsOne);
    expect([for (final x in all.take(4)) y(x['name']) < split], [true, true, false, true]);
    expect(y(all[0]['name']), lessThan(y(all[3]['name'])));
    expect(y(all[3]['name']), lessThan(y(all[1]['name'])));
    expect(find.textContaining('today, 1:47 am'), findsOne);
    expect(find.textContaining('23 Dec, 10:55 am'), findsOne);
  });

  group('without internet', () {
    final down = MockClient((_) async => throw const SocketException('down'));
    testWidgets('the last figures stay, and it says so', (t) async {
      await start(t, web: down, saved: {'figures': figures()});
      expect(find.text('Supreet Chemicals'), findsWidgets);
      expect(find.textContaining('Couldn’t reach the internet'), findsOne);
    });

    testWidgets('the first start can be tried again', (t) async {
      var up = false;
      await start(t, web: MockClient((r) async => up && r.url.path.endsWith('data.json') ? http.Response.bytes(utf8.encode(jsonEncode(figures())), 200) : throw const SocketException('down')));
      expect(find.textContaining('Couldn’t load the IPOs'), findsOne);
      up = true;
      await tap(t, find.text('Try again'));
      expect(find.text('Supreet Chemicals'), findsWidgets);
    });

    testWidgets('a page that is not the figures changes nothing', (t) async {
      final all = await start(t, web: MockClient((_) async => http.Response('<html>', 200)), saved: {'figures': figures()});
      expect(all.app.failed, true);
      expect(find.text('Supreet Chemicals'), findsWidgets);
    });
  });

  testWidgets('theme and colour change at once and are kept', (t) async {
    final all = await start(t);
    await tab(t, 'Settings');
    await tap(t, find.text('Dark'));
    expect(find.text('White'), findsNothing);
    await tap(t, find.text('Green'));
    expect(jsonDecode(all.app.saved.getString('look')!), {'theme': 'Dark', 'paint': 'Green'});
    expect(all.phone.dark, true);
    expect(Look.of(t.element(find.text('Theme')), listen: false).top, const Color(0xFF10402D));
  });

  for (final before in ['Green', 'Blue']) {
    testWidgets('who had $before of the four colours before keeps the white header', (t) async {
      final all = await start(t, saved: {'look': {'theme': 'Light', 'color': before}});
      expect(all.app.green, false);
      expect(Look.of(t.element(find.text('Settings').first), listen: false).top, Colors.white);
    });
  }

  testWidgets('reminders off tells the phone nothing, and a bell turns them on again', (t) async {
    final all = await start(t);
    await tab(t, 'Settings');
    await tap(t, find.text('Daily reminder'));
    expect(jsonDecode(all.phone.mine), containsPair('news', {'Mainboard': true, 'SME': true})); // these have their own switch
    await tap(t, find.text('New IPO and allotment'));
    expect(jsonDecode(all.phone.mine), {'at': '10:00', 'applied': {}, 'kinds': {'Mainboard': false, 'SME': false}, 'bells': {}});
    all.app.toggleBell(7);
    expect(all.app.reminds, true);
    expect(jsonDecode(all.phone.mine)['bells'], {'7': 1});
  });

  testWidgets('PANs are checked, hidden, and removed only after a second tap', (t) async {
    final all = await start(t);
    await tab(t, 'Settings');
    await tap(t, find.text('Saved PANs'));
    Future<void> add(String name, String pan) async {
      await t.enterText(find.byType(TextField).first, name);
      await t.enterText(find.byType(TextField).last, pan);
      await tap(t, find.text('Save on this phone'));
    }

    await add('', '');
    expect(find.text('Enter a name.'), findsOne);
    await add('Asha', 'ABC12');
    expect(find.text('A PAN has 5 letters, 4 numbers and 1 letter.'), findsOne);
    await add('Asha', 'abcde1234f');
    expect(all.app.people, [(name: 'Asha', pan: 'ABCDE1234F')]);
    expect(find.text('••••••234F'), findsOne);
    expect(find.textContaining('ABCDE1234F'), findsOne); // only the example in the empty field
    await add('Asha', 'ABCDE1234F');
    expect(find.text('This PAN is already saved.'), findsOne);
    await tap(t, find.text('Remove'));
    expect(all.app.people.length, 1);
    await tap(t, find.text('Tap again to remove'));
    expect(all.app.people, isEmpty);
    expect(all.phone.asked.where((a) => a.contains('ABCDE')), isEmpty);
  });

  group('checking an allotment', () {
    Future<Everything> open(WidgetTester t, Map<String, Answer> answers, {List<Object> who = people}) async {
      final all = await start(t, saved: {'pans': who});
      all.desk.answers.addAll(answers);
      await tab(t, 'Allotment');
      await tap(t, find.text('Check').first);
      return all;
    }

    testWidgets('sorts everyone by the answer of the registrar', (t) async {
      final all = await open(t, {'ABCDE1234F': (word: 'yes', shares: 35), 'FGHIJ5678K': (word: 'no', shares: 0)});
      expect(all.desk.asked.length, 3);
      for (final s in ['Allotted  1', 'Not allotted  1', 'No application found  1', '35 shares', 'Total shares allotted']) {
        expect(find.text(s), findsOne, reason: s);
      }
      await tap(t, find.text('Close'));
      expect(find.text('1 of 2 allotted'), findsOne);
      await tap(t, find.text('Result').first);
      expect(find.text('No application found  1'), findsOne);
      expect(all.desk.asked.length, 3); // opening it again asks nobody again
      await tap(t, find.text('Check again'));
      expect(all.desk.asked.length, 4); // only the one without a result
      all.desk.answers['KLMNO9012P'] = (word: 'no', shares: 0);
      expect(find.text('Recheck'), findsNothing);
      await tap(t, find.text('Check again'));
      expect(all.desk.asked.length, 5);
      expect(find.text('Not allotted  2'), findsOne);
      expect(find.text('Recheck'), findsNothing);
      await tap(t, find.text('Check again'));
      expect(all.desk.asked.length, 8); // everyone has a result: all of them
    });

    testWidgets('one person is rechecked, the others keep their results', (t) async {
      final all = await open(t, {'ABCDE1234F': (word: 'yes', shares: 35), 'FGHIJ5678K': (word: 'busy', shares: 0), 'KLMNO9012P': (word: 'fail', shares: 0)});
      expect(find.text('No answer yet  2'), findsOne);
      expect(find.text('Open page'), findsNothing);
      expect(find.text('Open the registrar’s page'), findsOne);
      all.desk.asked.clear();
      all.desk.answers['KLMNO9012P'] = (word: 'yes', shares: 70);
      await tap(t, find.bySemanticsLabel('Recheck ${people.last['name']}'));
      expect(all.desk.asked.single, endsWith('KLMNO9012P'));
      expect(find.text('Allotted  2'), findsOne);
      expect(find.text('No answer yet  1'), findsOne);
    });

    /// Second by second, as the clock on the screen goes.
    Future<void> seconds(WidgetTester t, int n) async {
      for (var i = 0; i < n; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      await t.pump();
    }

    testWidgets('goes on by itself until everyone has an answer', (t) async {
      final all = await open(t, {'ABCDE1234F': (word: 'yes', shares: 35), 'FGHIJ5678K': (word: 'busy', shares: 0), 'KLMNO9012P': (word: 'fail', shares: 0)});
      /// Seconds until the next round.
      Future<int> round() async {
        all.desk.asked.clear();
        var n = 0;
        for (; all.desk.asked.isEmpty && n < 100; n++) {
          expect(find.textContaining('Checks again by itself in '), findsOne);
          await seconds(t, 1);
        }
        return n;
      }

      expect(await round(), lessThanOrEqualTo(5));
      expect(all.desk.asked.length, 2); // not the one who has an answer
      expect(await round(), 10); // with longer and longer rests
      all.desk.answers['FGHIJ5678K'] = (word: 'no', shares: 0);
      expect(await round(), 20);
      expect(find.text('Not allotted  1'), findsOne);
      expect(find.text('No answer yet  1'), findsOne);
      expect(await round(), 30);
      expect(await round(), 60);
      all.desk.answers['KLMNO9012P'] = (word: 'yes', shares: 70);
      expect(await round(), 60);
      expect(find.text('Allotted  2'), findsOne);
      expect(find.textContaining('Checks again'), findsNothing);
      all.desk.asked.clear();
      await seconds(t, 200);
      expect(all.desk.asked, isEmpty); // done
    });

    testWidgets('rests while the app is in the background, and ends with the popup', (t) async {
      final all = await open(t, {'ABCDE1234F': (word: 'fail', shares: 0)});
      all.desk.asked.clear();
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      await seconds(t, 60);
      expect(all.desk.asked, isEmpty);
      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      await seconds(t, 5);
      expect(all.desk.asked.length, 1);
      await tap(t, find.text('Close'));
      await seconds(t, 100);
      expect(all.desk.asked.length, 1);
    });

    testWidgets('a page that is down is not tried for one person after the other', (t) async {
      final all = await open(t, {for (final p in people) '${p['pan']}': (word: 'fail', shares: 0)});
      expect(all.desk.asked.length, 1);
      expect(find.text('No answer yet  1'), findsOne);
      expect(find.text('Waiting  2'), findsOne);
      expect(find.textContaining('isn’t responding. Checks again by itself in '), findsOne);
      all.desk.answers.clear();
      await seconds(t, 5);
      expect(all.desk.asked.length, 4);
      expect(find.text('No application found  3'), findsOne);
      expect(find.text('Not applied'), findsNWidgets(3));
      expect(find.text('Recheck'), findsNothing); // that is an answer
    });

    testWidgets('waits for an IPO that is not on the page yet', (t) async {
      final all = await open(t, {'ABCDE1234F': (word: 'missing', shares: 0)});
      expect(find.textContaining('Checks again by itself in '), findsOne);
      all.desk.answers['ABCDE1234F'] = (word: 'yes', shares: 35);
      await seconds(t, 5);
      expect(find.text('35 shares'), findsOne);
      expect(all.desk.asked.length, 4);
    });

    /// The figures with the first announced IPO at another registrar.
    Map<String, dynamic> at(String page) {
      final all = figures();
      for (final x in all['ipos'] as List) {
        if ((x as Map)['out'] == true) x['check'] = page;
      }
      return all;
    }

    for (final page in ['https://www.skylinerta.com/ipo.php', 'https://maashitla.com/allotment-status/public-issues']) {
      testWidgets('nobody has to open the page of ${Uri.parse(page).host}', (t) async {
        final all = await start(t, saved: {'pans': people}, data: at(page));
        all.desk.answers['ABCDE1234F'] = (word: 'yes', shares: 1600);
        await tab(t, 'Allotment');
        await tap(t, find.text('Check').first);
        expect(all.desk.asked.length, 3);
        expect(find.text('1,600 shares'), findsOne);
        expect(find.text('No application found  2'), findsOne);
        expect(find.textContaining('Open'), findsNothing);
      });
    }

    for (final (page, what) in [('https://www.integratedregistry.in/RegistrarsToSTA.aspx?OD=1', 'the answer to a small sum'), ('https://www.purvashare.com/investor-service/ipo-query', 'the code from a picture'), ('https://ipo.cameoindia.com/', 'the code from a picture')]) {
      testWidgets('only $what is left for the person at ${Uri.parse(page).host}', (t) async {
        final all = await start(t, data: at(page), saved: {'pans': people});
        final x = all.app.all.firstWhere((x) => x.facts.out && x.facts.check == page);
        all.app.keepResult(x.id, 'FGHIJ5678K', 1600);
        await tab(t, 'Allotment');
        await tap(t, find.text('Result').first);
        expect(find.textContaining('This registrar wants $what from you each time.'), findsOne);
        expect(find.textContaining('Open page'), findsNothing);
        expect(find.bySemanticsLabel('Check ${people.first['name']}'), findsOne);
        expect(find.text('1,600 shares'), findsOne); // what is known already stays
        expect(all.desk.asked, isEmpty);
      });
    }

    testWidgets('stops when the registrar does not show the IPO', (t) async {
      final all = await open(t, {'ABCDE1234F': (word: 'missing', shares: 0)});
      expect(find.text('Not on the registrar’s page'), findsOne); // never "not out", when the app itself says that it is out
      expect(find.text('Result not out yet'), findsNothing);
      expect(find.text('Check again'), findsOne);
      expect(all.desk.asked.length, 1);
    });

    testWidgets('without PANs it leads to saving one', (t) async {
      final all = await open(t, {}, who: []);
      expect(all.desk.asked, isEmpty);
      await tap(t, find.text('Save a PAN'));
      expect(find.text('Add a PAN'), findsOne);
    });

    testWidgets('closing the popup stops asking', (t) async {
      final all = await start(t, saved: {'pans': people});
      all.desk.never = true;
      await tab(t, 'Allotment');
      await tap(t, find.text('Check').first);
      expect(find.text('Checking 1 of 3'), findsOne);
      await tap(t, find.text('Close'));
      await t.pump(const Duration(days: 2));
      expect(all.desk.asked.length, 1);
    });
  });

  group('the Google backup', () {
    Future<Everything> open(WidgetTester t, {FakePhone? phone, Map<String, Object> saved = const {}}) async {
      final all = await start(t, phone: phone, saved: {'pans': people, ...saved});
      await tab(t, 'Settings');
      await tap(t, find.text('Google backup'));
      return all;
    }

    Future<void> password(WidgetTester t, List<String> words) async {
      for (final (i, w) in words.indexed) {
        await t.enterText(find.byType(TextField).at(i), w);
      }
    }

    testWidgets('leaves PANs out until they are locked with a password', (t) async {
      final all = await open(t);
      await tap(t, find.text('Sign in with Google'));
      expect(find.text('Backup is on'), findsOne);
      expect(jsonDecode(all.phone.drive!)['pans'], null);
      expect(all.phone.drive, isNot(contains('ABCDE')));
      await tap(t, find.text('Include saved PANs'));
      await password(t, ['short', 'short']);
      await tap(t, find.text('Lock and back up'));
      expect(find.text('Use at least 8 characters.'), findsOne);
      await password(t, ['long enough', 'long enougj']);
      await tap(t, find.text('Lock and back up'));
      expect(find.text('The two passwords don’t match.'), findsOne);
      await password(t, ['long enough', 'long enough']);
      await tap(t, find.text('Lock and back up'));
      expect(jsonDecode(all.phone.drive!)['pans'].keys, ['salt', 'iv', 'data']);
      expect(all.phone.drive, isNot(contains('ABCDE')));
      expect(all.phone.drive, isNot(contains('long enough')));
    });

    testWidgets('saves by itself after a change', (t) async {
      final all = await open(t);
      await tap(t, find.text('Sign in with Google'));
      all.app.toggleApplied(5);
      await t.pump(const Duration(seconds: 5));
      await settle(t);
      expect(jsonDecode(all.phone.drive!)['all']['applied'], {'5': '2026-12-24'});
      final n = all.phone.asked.length;
      all.app.save('view', all.app.load('view')); // nothing really changed
      await t.pump(const Duration(seconds: 5));
      expect(all.phone.asked.length, n);
    });

    testWidgets('brings a backup from another phone back, also one made by the website', (t) async {
      final other = FakePhone(), box = await other.lock(await other.key('long enough', 'c2FsdA=='), '[{"name":"Dad","pan":"PQRST3456U"}]');
      other.drive = jsonEncode({
        'v': 1,
        'at': '2026-12-22T10:00:00.000Z',
        'all': {'applied': {'9': '2026-12-20'}, 'kinds': {}, 'bells': {}, 'order': {'by': 'GMP'}, 'view': {}, 'look': {'theme': 'Dark'}, 'remind': {}},
        'pans': {'salt': 'c2FsdA==', 'iv': box.iv, 'data': box.data},
      });
      final all = await open(t, phone: other);
      await tap(t, find.text('Sign in with Google'));
      expect(find.text('Backup found'), findsOne);
      expect(find.textContaining('From 22 Dec, 3:30 pm'), findsOne);
      await password(t, ['wrong one']);
      await tap(t, find.text('Restore with PANs'));
      expect(find.text('That password doesn’t open this backup.'), findsOne);
      await password(t, ['long enough']);
      await tap(t, find.text('Restore with PANs'));
      expect(find.text('Backup is on'), findsOne);
      expect(all.app.applied(9), true);
      expect(all.app.dark, true);
      expect([for (final p in all.app.people) p.name], ['Asha', 'Ravi Kumar', 'Meena', 'Dad']);
    });

    testWidgets('asks before it replaces what another phone saved', (t) async {
      final all = await open(t);
      await tap(t, find.text('Sign in with Google'));
      all.phone.drive = all.phone.drive!.replaceFirst(RegExp('"at":"[^"]*"'), '"at":"2026-12-24T01:00:00.000Z"');
      await tap(t, find.text('Back up now'));
      expect(find.text('Backup found'), findsOne);
      await tap(t, find.text('Use this phone’s data instead'));
      expect(all.phone.drive, contains('01:00:00'));
      await tap(t, find.text('Tap again to replace it'));
      expect(all.phone.drive, isNot(contains('01:00:00')));
    });

    testWidgets('says what went wrong, and deletes only after a second tap', (t) async {
      final all = await open(t);
      all.phone.word = 'offline';
      await tap(t, find.text('Sign in with Google'));
      expect(find.textContaining('Couldn’t reach Google'), findsOne);
      all.phone.word = 'ok';
      await tap(t, find.text('Sign in with Google'));
      await tap(t, find.text('Delete backup'));
      expect(all.phone.drive, isNotNull);
      await tap(t, find.text('Tap again to delete the backup'));
      expect(all.phone.drive, null);
      expect(find.text('Backup deleted from your Google Drive.'), findsOne);
    });
  });

  group('updating', () {
    http.Client site(int code, List<int> file, {bool Function()? works}) => MockClient.streaming((r, _) async {
          http.StreamedResponse say(List<int> b) => http.StreamedResponse(Stream.fromIterable([b.sublist(0, b.length ~/ 2), b.sublist(b.length ~/ 2)]), 200);
          if (r.url.path.endsWith('data.json')) return say(utf8.encode(jsonEncode(figures())));
          if (r.url.path.endsWith('app.json')) return say(utf8.encode(jsonEncode({'code': code, 'name': '2.2', 'size': 1000})));
          if (r.url.path.endsWith('IPO-Flag.apk') && (works?.call() ?? true)) return say(file);
          return http.StreamedResponse(const Stream.empty(), 404);
        });

    testWidgets('fetches the new version and has it installed', (t) async {
      final all = await start(t, web: site(9, List.filled(1000, 1)));
      expect(find.bySemanticsLabel('Settings, update ready'), findsOne);
      await tab(t, 'Settings');
      expect(find.text('Version 2.2 is ready'), findsOne);
      expect(find.text('Didn’t work?'), findsNothing);
      await tap(t, find.text('Update'));
      await settle(t);
      expect(all.phone.asked, contains('install 1000'));
      expect(all.phone.asked, isNot(contains('allowInstall')));
      expect(find.text('Install'), findsOne);
      expect(find.text('Didn’t work?'), findsOne);
    });

    testWidgets('asks for the permission first, and goes on when the person comes back', (t) async {
      final p = FakePhone()..may = false;
      await start(t, phone: p, web: site(9, List.filled(1000, 1)));
      await tab(t, 'Settings');
      await tap(t, find.text('Update'));
      await settle(t);
      expect(p.asked.where((a) => a.contains('nstall')), ['allowInstall', 'install 1000']);
    });

    testWidgets('without the permission it says what to turn on', (t) async {
      final p = FakePhone()
        ..may = false
        ..allows = false;
      await start(t, phone: p, web: site(9, List.filled(1000, 1)));
      await tab(t, 'Settings');
      await tap(t, find.text('Update'));
      await settle(t);
      expect(find.text('Turn on “Allow from this source” for IPO Flag'), findsOne);
      expect(find.text('Get it in your browser instead'), findsOne);
      expect(p.asked.where((a) => a.startsWith('install')), isEmpty);
    });

    testWidgets('goes on by itself when the phone closed the app after allowing it', (t) async {
      final p = FakePhone(), folder = Directory.systemTemp.createTempSync('ipoflag-going');
      addTearDown(() => folder.deleteSync(recursive: true));
      File('${folder.path}/update/going')
        ..createSync(recursive: true)
        ..writeAsStringSync('9');
      final u = Updates(p, site(9, List.filled(1000, 1)), Directory('${folder.path}/update'));
      await t.runAsync(() async {
        await u.look();
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      expect(p.asked, ['install 1000']);
      expect(File('${folder.path}/update/going').existsSync(), false);
    });

    testWidgets('half a file is not installed, and it can be tried again', (t) async {
      var works = false;
      final all = await start(t, web: site(9, List.filled(1000, 1), works: () => works));
      await tab(t, 'Settings');
      await tap(t, find.text('Update'));
      await settle(t);
      expect(find.text('Couldn’t download it. Check your internet'), findsOne);
      expect(all.phone.asked.where((a) => a.startsWith('install')), isEmpty);
      works = true;
      await tap(t, find.text('Try again'));
      await settle(t);
      expect(all.phone.asked, contains('install 1000'));
    });

    testWidgets('a phone that refuses is told about the browser', (t) async {
      final p = FakePhone()..installs = 'refused';
      await start(t, phone: p, web: site(9, List.filled(1000, 1)));
      await tab(t, 'Settings');
      await tap(t, find.text('Update'));
      await settle(t);
      expect(find.text('Your phone refused to install it'), findsOne);
      expect(find.text('Get it in your browser instead'), findsOne);
    });

    testWidgets('the newest version can still be asked for news', (t) async {
      final all = await start(t, web: site(8, const []));
      await tab(t, 'Settings');
      expect(all.updates.step, Stand.newest);
      expect(find.text('Version $version, the newest'), findsOne);
      await tap(t, find.text('App update'));
      expect(find.text('Version $version. Checked just now'), findsOne);
    });
  });

  group('what version 1 had saved', () {
    test('is understood the way Android and an iPhone hand it over', () {
      final things = {'applied': '{"5":"2026-12-20"}', 'pans': '[{"name":"Asha","pan":"ABCDE1234F"}]', 'odd': 'not json'};
      final text = jsonEncode(things), want = {'applied': {'5': '2026-12-20'}, 'pans': [{'name': 'Asha', 'pan': 'ABCDE1234F'}]};
      expect(Carry.understood(text), want);
      expect(Carry.understood(jsonEncode(text)), want);
    });

    testWidgets('comes over without losing what was done in the meantime', (t) async {
      final all = await start(t, saved: {'pans': people.take(1).toList(), 'applied': {'7': '2026-12-24'}, 'look': {'theme': 'Light'}});
      await all.app.adopt(Carry.joined({
        'pans': [{'name': 'Asha', 'pan': 'ABCDE1234F'}, {'name': 'Dad', 'pan': 'PQRST3456U'}],
        'applied': {'5': '2026-12-20'},
        'look': {'theme': 'Dark'},
        'order': {'by': 'GMP'},
        'odd': {'a': 1},
      }, all.app));
      expect([for (final p in all.app.people) p.name], ['Asha', 'Dad']);
      expect(all.app.load('applied').keys, ['5', '7']);
      expect(all.app.dark, false);
      expect(all.app.order.word, 'GMP');
      expect(all.app.saved.containsKey('odd'), false);
    });
  });

  test('a PAN goes to official registrar pages only', () {
    for (final (u, ok) in const [
      ('https://in.mpms.mufg.com/Initial_Offer/public-issues.html', true),
      ('http://in.mpms.mufg.com/', false),
      ('https://in.mpms.mufg.com.example.com/', false),
      ('https://a@in.mpms.mufg.com/', false),
      ('https://in.mpms.mufg.com:8443/', false),
      ('https://example.com/', false),
    ]) {
      expect(allowed(Uri.parse(u)), ok, reason: u);
    }
    // The same list as the one that decides which links reach the app at all, and the other servers of the same registrar.
    final spare = {for (final h in registrars) for (final u in servers(Uri.https(h)).skip(1)) u.host};
    final py = RegExp(r"REGISTRARS\s*=\s*[\{\[\(]([^\}\]\)]*)").firstMatch(File('tools/update.py').readAsStringSync())![1]!;
    expect(RegExp(r"'([a-z.]+\.[a-z]+)'").allMatches(py).map((m) => m[1]).toSet(), registrars.difference({...spare, for (final n in [1, 2, 3]) 'ipostatus$n.cameoindia.com'})); // Cameo's own page only leads to these
    expect(spare, {'ipo1.bigshareonline.com', 'ipo2.bigshareonline.com', 'ipostatus2.cameoindia.com', 'ipostatus3.cameoindia.com'});
    expect(registrars.containsAll(readable) && registrars.containsAll(asks.keys), true);
    expect(File('assets/fill.js').readAsStringSync(), File('site/fill.js').readAsStringSync());
  });

  testWidgets('pressing Check paints no grey behind the row and moves nothing', (t) async {
    await start(t);
    await t.tap(find.text('Settings').last);
    await settle(t);
    final row = find.widgetWithText(Option, 'App update'), before = t.getRect(row);
    expect(t.widget<Option>(row).still, isTrue);
    final look = Theme.of(t.element(row));
    expect((look.splashFactory, look.highlightColor), (NoSplash.splashFactory, Colors.transparent));
    await t.tap(find.text('Check'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.descendant(of: row, matching: find.byType(CircularProgressIndicator)), findsOneWidget);
    expect(t.getRect(row), before);
    await t.pump(const Duration(milliseconds: 400));
    await settle(t);
    expect(find.descendant(of: row, matching: find.byType(CircularProgressIndicator)), findsNothing);
  });

  group('the website', () {
    for (final (size, text) in const [(Size(390, 844), 1.0), (Size(320, 568), 1.6)]) {
      testWidgets('leaves out what a browser can’t do, ${size.width.round()} wide', (t) async {
        final all = await start(t, size: size, text: text, phone: FakePhone()..browser = true, saved: {'pans': people});
        await t.tap(find.text('Settings').last);
        await settle(t);
        void none() {
          for (final gone in ['Daily reminder', 'App update', 'Google backup']) {
            expect(find.text(gone), findsNothing, reason: gone);
          }
        }

        none();
        await t.scrollUntilVisible(find.text('3 saved in this browser'), 100, scrollable: find.descendant(of: find.byType(SettingsTab), matching: find.byType(Scrollable)).first);
        await settle(t);
        none();
        expect(find.text('Get the Android app'), findsOneWidget);
        expect(find.text('3 saved in this browser'), findsOneWidget);
        await t.tap(find.text('Allotment').last);
        await settle(t);
        if (text > 1) await t.drag(find.byType(ListView).last, const Offset(0, -250)); // large letters fill the first screen
        await settle(t);
        await t.tap(find.text('Check').first);
        await settle(t);
        expect(find.text('Copy and open'), findsNWidgets(3));
        expect(all.desk.asked, isEmpty);
        expect(all.updates.step, Stand.newest);
      });
    }

    testWidgets('opens at the IPO of a shared link, and another address leads there', (t) async {
      t.platformDispatcher.defaultRouteNameTestValue = '/ipo/1882';
      addTearDown(t.platformDispatcher.clearDefaultRouteNameTestValue);
      await start(t, phone: FakePhone()..browser = true);
      expect(find.text('IPO details'), findsOneWidget);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.text('IPO details'), findsNothing);
      await t.binding.handlePushRoute('/ipo/1882');
      await settle(t);
      expect(find.text('IPO details'), findsOneWidget);
    });

    test('the bell fills in Google Calendar', () {
      final x = Ipo(Figures.read(figures()).all.first), u = calendar(x);
      expect(u.host, 'calendar.google.com');
      expect(u.queryParameters['dates'], matches(r'^\d{8}T100000/\d{8}T103000$'));
    });
  });
}
