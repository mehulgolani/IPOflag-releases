import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ipoflag/app/carry.dart';
import 'package:ipoflag/app/desk.dart';
import 'package:ipoflag/app/updates.dart';
import 'package:ipoflag/core/ipo.dart';
import 'package:material_ui/material_ui.dart';

import 'stand.dart';

void main() {
  setUpAll(realFont);

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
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
      await tap(t, find.text('Applied, tap to undo'));
      expect(jsonDecode(all.app.saved.getString('applied')!), isEmpty);
      all.app.toggleApplied(id);
      await t.drag(find.byType(ListView).last, const Offset(0, 3000));
      await settle(t);
      expect(t.widget<Text>(find.text('Krishna Buildspace').first).style!.fontSize, greaterThan(15)); // the best one left, on top
    });

    testWidgets('nothing is hidden without saying so', (t) async {
      final all = await start(t, saved: {'kinds': {'Mainboard': false, 'SME': true}, 'order': {'by': 'Earning'}});
      expect(find.text('SME only, sorted by earning'), findsOne);
      await tap(t, find.text('Reset'));
      expect(find.text('SME only, sorted by earning'), findsNothing);
      expect(all.app.kinds, {'Mainboard': true, 'SME': true});
      await tap(t, find.bySemanticsLabel('Filter and sort').first);
      await tap(t, find.text('Mainboard'));
      await tap(t, find.text('SME'));
      await tap(t, find.text('Done'));
      expect(find.text('Choose Mainboard or SME in the filter to see IPOs.'), findsOne);
      expect(find.text('No IPOs shown'), findsOne);
    });

    testWidgets('Back leads to the list before it leaves the app', (t) async {
      await start(t);
      await tab(t, 'Allotment');
      expect(find.text('Out'), findsOne);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.text('Best open now').hitTestable(), findsOne);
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
    await tap(t, find.text('Purple'));
    expect(jsonDecode(all.app.saved.getString('look')!), {'theme': 'Dark', 'color': 'Purple'});
    expect(all.phone.dark, true);
    expect(Theme.of(t.element(find.text('Theme'))).colorScheme.primary, const Color(0xFFC0A3FF));
  });

  testWidgets('reminders off tells the phone nothing, and a bell turns them on again', (t) async {
    final all = await start(t);
    await tab(t, 'Settings');
    await tap(t, find.text('Daily reminder'));
    expect(jsonDecode(all.phone.mine), {'applied': {}, 'kinds': {'Mainboard': false, 'SME': false}, 'bells': {}});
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
      await tap(t, find.text('Check').first);
      expect(all.desk.asked.length, 4); // only the unclear one is asked again
      await tap(t, find.text('Check again'));
      expect(all.desk.asked.length, 7);
    });

    testWidgets('stops when the registrar has no result yet', (t) async {
      final all = await open(t, {'ABCDE1234F': (word: 'missing', shares: 0)});
      expect(find.text('Result not out yet'), findsOne);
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
          if (r.url.path.endsWith('app.json')) return say(utf8.encode(jsonEncode({'code': code, 'name': '2.1', 'size': 1000})));
          if (r.url.path.endsWith('IPO-Flag.apk') && (works?.call() ?? true)) return say(file);
          return http.StreamedResponse(const Stream.empty(), 404);
        });

    testWidgets('fetches the new version and hands it to Android', (t) async {
      final all = await start(t, web: site(8, List.filled(1000, 1)));
      expect(find.bySemanticsLabel('Settings, update ready'), findsOne);
      await tab(t, 'Settings');
      expect(find.text('Version 2.1 is ready'), findsOne);
      expect(find.text('Didn’t work?'), findsNothing);
      await tap(t, find.text('Update'));
      await settle(t);
      expect(all.phone.asked, contains('install 1000'));
      expect(find.text('Install'), findsOne);
      expect(find.text('Didn’t work?'), findsOne);
    });

    testWidgets('half a file is not installed, and it can be tried again', (t) async {
      var works = false;
      final all = await start(t, web: site(8, List.filled(1000, 1), works: () => works));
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
      final p = FakePhone()..refuse = PlatformException(code: 'refused');
      await start(t, phone: p, web: site(8, List.filled(1000, 1)));
      await tab(t, 'Settings');
      await tap(t, find.text('Update'));
      await settle(t);
      expect(find.text('Your phone refused to install it'), findsOne);
      expect(find.text('Get it in your browser instead'), findsOne);
    });

    testWidgets('the newest version offers nothing', (t) async {
      final all = await start(t, web: site(7, const []));
      await tab(t, 'Settings');
      expect(all.updates.step, Stand.newest);
      expect(find.text('Version 2.0, you have the newest'), findsOne);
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
    // The same list as the one that decides which links reach the app at all.
    final py = RegExp(r"REGISTRARS\s*=\s*[\{\[\(]([^\}\]\)]*)").firstMatch(File('tools/update.py').readAsStringSync())![1]!;
    expect(RegExp(r"'([a-z.]+\.[a-z]+)'").allMatches(py).map((m) => m[1]).toSet(), registrars);
    expect(File('assets/fill.js').readAsStringSync(), File('site/fill.js').readAsStringSync());
  });
}
