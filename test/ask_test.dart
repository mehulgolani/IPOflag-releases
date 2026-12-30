import 'package:flutter_test/flutter_test.dart';
import 'package:ipoflag/app/state.dart';
import 'package:ipoflag/core/ask.dart';
import 'package:ipoflag/ui/admin.dart';
import 'package:ipoflag/ui/ask.dart';
import 'package:ipoflag/ui/code.dart';
import 'package:ipoflag/ui/details.dart';
import 'package:material_ui/material_ui.dart';

import 'stand.dart';

/// The questions about an IPO: the ready ones, and those for the server.
void main() {
  setUpAll(realFont);
  const now = '2026-12-30T07:30:00Z';
  const oswal = 1942, transline = 1863, sagar = 2387, trust = 2390, shriram = 1893;

  Future<Everything> open(WidgetTester t, {int id = oswal, bool server = true, String? code = 'my-own-code', Object Function(Map<String, dynamic>)? ai, Size size = const Size(390, 844), double text = 1}) async {
    final c = companies();
    if (!server) c.data.remove('own');
    final all = await start(t, data: c.data, about: c.about, at: now, ai: ai, size: size, text: text, saved: {'code': ?code});
    openIpo(t.element(find.text('IPOs').last), id);
    await settle(t);
    await t.tap(find.byType(AskButton).last);
    await settle(t);
    return all;
  }

  Future<void> type(WidgetTester t, String q) async {
    await t.enterText(find.byType(TextField).last, q);
    await t.tap(find.bySemanticsLabel('Send'));
    await settle(t);
  }

  testWidgets('every answer makes sense for every IPO', (t) async {
    final c = companies(), all = await start(t, data: c.data, about: c.about, at: now);
    Reply? ask(int id, Ask q) => answer(q, all.app.ipo(id)!, all.app.about(id)!);
    for (final x in all.app.all) {
      for (final q in Ask.values) {
        final r = answer(q, x, all.app.about(x.id)!);
        if (r == null) continue;
        final whole = [r.text, ...r.points, r.note].join(' ');
        expect(whole, isNot(matches(RegExp(r'null|NaN|Infinity|\$|<|  |\.\.(?!\.)'.replaceFirst('|<', '')))), reason: '${x.name}, ${q.word}');
        expect(r.text.isNotEmpty || r.points.isNotEmpty, true);
      }
    }
    expect(ask(oswal, Ask.profit)!.text, 'Yes. ₹28.93 crore in the year to March 2026, 3% less than the year before. In the 6 months after that it made ₹44.23 crore.');
    expect(ask(oswal, Ask.profit)!.bars, [('FY24', 26.74), ('FY25', 29.77), ('FY26', 28.93)]);
    expect(ask(sagar, Ask.profit)!.bars.first, ('FY24', -6.26));
    expect(ask(oswal, Ask.pe)!.text, contains('69.28, on last year’s profit'));
    expect(ask(trust, Ask.pe), null); // a trust has none
    expect(ask(transline, Ask.use)!.text, 'None of it goes to the company. All ₹429.07 crore go to owners who sell their shares.');
    expect(ask(oswal, Ask.risks)!.points, hasLength(5));
    expect(ask(oswal, Ask.risks)!.text, contains('82 risks'));
    expect(ask(shriram, Ask.risks), null); // its document is not read yet
    expect(ask(oswal, Ask.dates)!.text, 'Closing today at 5 pm.');
    expect(ask(oswal, Ask.price)!.text, '₹14,946 for 141 shares, the smallest bid.');
    expect(ask(shriram, Ask.grey)!.text, startsWith('Nothing more than the price of ₹57'));
  });

  test('a loss and missing facts', () {
    final a = About.of({'years': [[2025, 10, -2.0], [2026, 12, 3]], 'part': ['2027-02-28', 9, -1]});
    expect(a.years[2025]!.profit, -2);
    expect(a.part!.to, '2027-02-28');
    expect(About.of({}).risks, isEmpty);
  });

  test('what somebody means', () {
    const typed = {
      'What is the lot size?': Ask.price, 'is it risky': Ask.risks, 'gmp today': Ask.grey, 'When will it list? date': Ask.dates, 'who are the promoters': Ask.people,
      'is it profitable': Ask.profit, 'PE ratio': Ask.pe, 'how many times subscribed': Ask.status, 'what does it do? which business': Ask.business, 'allotment link': Ask.check,
      'Should I apply?': Ask.summary, 'hello': null,
    };
    for (final MapEntry(:key, :value) in typed.entries) {
      expect(Ask.guess(key), value, reason: key);
    }
  });

  testWidgets('a tap answers at once, and the chat is still there later', (t) async {
    final all = await open(t);
    await t.tap(find.text('Strengths'));
    await settle(t);
    expect(find.text('What are its strengths?'), findsOne);
    expect(find.text('Strong Manufacturing Capabilities'), findsOne);
    expect(find.text('11 more'), findsOne);
    await t.tap(find.text('11 more'));
    await settle(t);
    expect(find.text('Managers'), findsOne);
    await t.tap(find.text('Close'));
    await settle(t);
    await t.tap(find.byType(AskButton).last);
    await settle(t);
    expect(find.text('What are its strengths?'), findsOne);
    expect(all.app.talks[oswal], hasLength(1));
  });

  testWidgets('a typed question goes to the server with the IPO and the last answers only', (t) async {
    final got = <Map<String, dynamic>>[];
    await open(t, ai: (q) {
      got.add(q);
      return {'answer': 'Answer ${got.length}'};
    });
    for (final q in ['One question', 'Two questions', 'Three questions', 'Four questions']) {
      await type(t, q);
    }
    expect(got.first, {'key': 'my-own-code', 'id': oswal, 'question': 'One question', 'before': <Object>[]});
    expect(got.last, {'key': 'my-own-code', 'id': oswal, 'question': 'Four questions', 'before': [{'q': 'Two questions', 'a': 'Answer 2'}, {'q': 'Three questions', 'a': 'Answer 3'}]});
    expect(find.text('Answer 4'), findsOne);
    expect(find.textContaining('Written by AI'), findsWidgets);
    // A ready question that is typed needs no server
    await type(t, 'what is the p/e?');
    expect(got, hasLength(4));
    expect(find.textContaining('69.28, on last year'), findsOne);
  });

  testWidgets('a PAN is never sent', (t) async {
    final got = <Object>[];
    await open(t, ai: (q) {
      got.add(q);
      return {'answer': 'x'};
    });
    await type(t, 'Did abcde1234f get shares?');
    expect(got, isEmpty);
    expect(find.textContaining('It was not sent'), findsOne);
  });

  testWidgets('without an answer it says why, and offers the closest ready one', (t) async {
    Object say = {'full': true};
    await open(t, ai: (_) => say);
    await type(t, 'How risky is this one really');
    expect(find.textContaining('work again from 5:30 am. This may help:'), findsOne);
    expect(find.textContaining('names 82 risks'), findsOne);
    say = {'slow': true};
    await type(t, 'hello there');
    expect(find.text('That was quick. Please wait a minute before the next question.'), findsOne);
    say = {'error': 'Private'};
    await type(t, 'hello once more');
    expect(find.text('This code for Ask AI no longer works.'), findsOne);
    say = {'error': 'x'};
    await type(t, 'hello again');
    expect(find.text('The AI can’t be reached right now. Please try again later.'), findsOne);
  });

  testWidgets('without a server there are only ready questions, and nothing is called AI', (t) async {
    final all = await open(t, server: false);
    expect(all.app.ai, null);
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('AI'), findsNothing);
    expect(find.text('Ask about it'), findsWidgets);
    expect(find.text('Not investment advice.'), findsOne);
  });

  testWidgets('without the code nobody sees anything of the AI', (t) async {
    final all = await open(t, code: null);
    expect(all.app.ai, null);
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('AI'), findsNothing);
    expect(find.text('Ask about it'), findsWidgets);
  });

  for (final (size, text) in const [(Size(390, 844), 1.0), (Size(320, 568), 1.6)]) {
    testWidgets('seven taps on the icon and the right code turn it on, ${size.width.round()} wide', (t) async {
      final got = <Object>[], c = companies();
      Object say = {'error': 'Private'};
      final all = await start(t, data: c.data, about: c.about, at: now, size: size, text: text, ai: (q) {
        got.add(q);
        return say;
      });
      await t.tap(find.text('Settings').last);
      await settle(t);
      expect(find.text('Ask AI'), findsNothing);
      await t.scrollUntilVisible(find.byType(CodeDoor), 300, scrollable: find.byType(Scrollable).hitTestable().first);
      await Scrollable.ensureVisible(t.element(find.byType(CodeDoor)), alignment: .5);
      await t.pump();
      for (var i = 0; i < 6; i++) {
        await t.tap(find.byType(CodeDoor));
      }
      await settle(t);
      expect(find.byType(CodePage), findsNothing);
      await t.tap(find.byType(CodeDoor));
      await settle(t);
      await picture(t, 'code-${size.width.round()}');
      await t.tap(find.text('Turn on'));
      await settle(t);
      expect(find.text('Enter the code.'), findsOne);
      expect(got, isEmpty);
      await t.enterText(find.byType(TextField), 'wrong');
      await t.tap(find.text('Turn on'));
      await settle(t);
      expect(find.text('That code is not right.'), findsOne);
      expect((all.app.code, all.app.ai), (null, null));
      say = {'open': true};
      await t.enterText(find.byType(TextField), ' my-own-code ');
      await t.tap(find.text('Turn on'));
      await settle(t);
      expect(got.last, {'key': 'my-own-code', 'open': true});
      expect(find.text('Ask AI is on'), findsOne);
      expect(all.app.ai, Uri.parse('https://ask.example/'));
      await picture(t, 'code-on-${size.width.round()}');
      expect(AppState.kept, isNot(contains('code'))); // not in the backup
      await t.tap(find.text('Turn off on this phone'));
      await settle(t);
      expect((all.app.code, all.app.ai), (null, null));
    });
  }

  /// The server's side of the admin panel.
  Object Function(Map<String, dynamic>) keeper(List<Map<String, dynamic>> got, List<Map<String, Object?>> codes) => (q) {
        got.add(q);
        if (q['pass'] == 'pass-1' && got.length > 6) return {'error': 'Private'}; // it has become too old
        if (q['answer'] == null && q['question'] != null) return {'answer': 'Yes.'};
        switch (q['admin']) {
          case 'add':
            codes.add({'id': 'id${codes.length}', 'name': q['name'], 'on': true, 'made': '2026-12-31', 'today': codes.length * 3, 'total': codes.length * 12, 'last': codes.isEmpty ? null : '2026-12-31'});
            return {'codes': codes, 'code': 'k7mf-2xqt-9hp${codes.length + 1}'};
          case 'switch':
            codes.firstWhere((c) => c['id'] == q['id'])['on'] = q['on'];
          case 'drop':
            codes.removeWhere((c) => c['id'] == q['id']);
        }
        return {'codes': codes};
      };

  for (final (size, text, dark) in const [(Size(390, 844), 1.0, false), (Size(320, 568), 1.6, false), (Size(412, 915), 1.3, true)]) {
    testWidgets('the owner makes codes, ${size.width.round()} wide, text $text', (t) async {
      final got = <Map<String, dynamic>>[], codes = <Map<String, Object?>>[], c = companies(), phone = FakePhone()..who = 'print-of-the-owner';
      final all = await start(t, data: c.data, about: c.about, at: now, size: size, text: text, phone: phone, saved: {'cloud': {'on': true}, if (dark) 'look': {'theme': 'Dark'}}, ai: keeper(got, codes));
      expect(all.app.owner, true);
      expect(all.app.ai, isNotNull); // without any code
      Future<void> tap(Finder f) async {
        await Scrollable.ensureVisible(t.element(f), alignment: .5);
        await t.pump();
        await t.tap(f);
        await settle(t);
      }

      await t.tap(find.text('Settings').last);
      await settle(t);
      await t.scrollUntilVisible(find.text('Admin panel'), 200, scrollable: find.byType(Scrollable).hitTestable().first);
      await picture(t, 'admin-row-${size.width.round()}');
      await tap(find.text('Admin panel'));
      expect(got.single, {'pass': 'pass-1', 'admin': 'list'});
      expect(find.text('No codes yet'), findsOne);
      await tap(find.text('Generate code'));
      expect(find.text('Enter a name.'), findsOne);
      for (final n in ['Asha', 'Ravi Kumar']) {
        await t.enterText(find.byType(TextField), n);
        await settle(t);
        await tap(find.text('Generate code'));
      }
      expect(got.last, {'pass': 'pass-1', 'admin': 'add', 'name': 'Ravi Kumar'});
      await t.drag(find.byType(AdminPage), const Offset(0, 2000));
      await settle(t);
      expect(find.text('Code for Ravi Kumar'), findsOne);
      expect(find.text('k7mf-2xqt-9hp3'), findsOne);
      expect(phone.passes, 1);
      await picture(t, 'admin-${size.width.round()}');
      await t.scrollUntilVisible(find.text('2 codes'), 200, scrollable: find.byType(Scrollable).hitTestable().first);
      expect(find.text('Used today: 3 questions, 12 in all'), findsOne);
      await tap(find.text('Asha'));
      expect(got.last, {'pass': 'pass-1', 'admin': 'switch', 'id': 'id0', 'on': false});
      expect(find.text('Switched off. Not used yet, made 31 Dec'), findsOne);
      await tap(find.text('Delete').last);
      expect(codes, hasLength(2)); // not before the second tap
      await tap(find.text('Tap again to delete'));
      expect(find.text('Asha'), findsNothing);
      expect(find.text('1 code'), findsOne);
      await picture(t, 'admin-list-${size.width.round()}');
      // An old pass is changed for a new one without a word
      await tap(find.text('Ravi Kumar'));
      await tap(find.text('Ravi Kumar'));
      expect(phone.passes, 2);
      expect(got.last['pass'], 'pass-2');
      // Signed out, everything is gone
      all.backup.off();
      await settle(t);
      expect((all.app.owner, all.app.ai), (false, null));
    });
  }

  testWidgets('the owner asks without a code', (t) async {
    final got = <Map<String, dynamic>>[], c = companies(), phone = FakePhone()..who = 'print-of-the-owner';
    final all = await start(t, data: c.data, about: c.about, at: now, phone: phone, saved: {'cloud': {'on': true}}, ai: keeper(got, []));
    final (said, text) = (await t.runAsync(() => all.app.askAi(oswal, 'Is it good?', [])))!;
    expect((said, text), (Said.ok, 'Yes.'));
    expect(got.single, {'pass': 'pass-1', 'id': oswal, 'question': 'Is it good?', 'before': <Object>[]});
    expect(got.single.containsKey('key'), false);
  });

  testWidgets('without a Google pass the admin panel says so', (t) async {
    final got = <Map<String, dynamic>>[], c = companies(), phone = FakePhone()..who = 'print-of-the-owner'..pass = 'cancel';
    await start(t, data: c.data, about: c.about, at: now, phone: phone, saved: {'cloud': {'on': true}}, ai: keeper(got, []));
    openAdmin(t.element(find.text('IPOs').last));
    await settle(t);
    expect(find.text('Sign-in was cancelled.'), findsOne);
    expect(got, isEmpty);
    phone.pass = 'ok';
    await t.tap(find.text('Try again'));
    await settle(t);
    expect(find.text('No codes yet'), findsOne);
  });

  testWidgets('another Google account sees nothing of it, and nothing about it is sent', (t) async {
    final got = <Map<String, dynamic>>[], c = companies();
    final all = await start(t, data: c.data, about: c.about, at: now, size: const Size(800, 2400), saved: {'cloud': {'on': true}}, ai: keeper(got, []));
    expect((all.app.owner, all.app.ai), (false, null));
    await t.tap(find.text('Settings').last);
    await settle(t);
    expect(find.text('Google backup'), findsOne);
    expect(find.text('Admin panel'), findsNothing);
    expect(find.text('Ask AI'), findsNothing);
    expect(got, isEmpty);
    expect(all.phone.passes, 0);
  });

  for (final (size, text) in const [(Size(390, 844), 1.0), (Size(320, 568), 1.6), (Size(320, 568), 1.0), (Size(412, 915), 1.3)]) {
    testWidgets('the field keeps the keyboard while it opens and closes, ${size.width.round()} wide, text $text', (t) async {
      final c = companies(), got = <Map<String, dynamic>>[];
      await start(t, data: c.data, about: c.about, at: now, size: size, text: text, saved: {'code': 'a-code-of-the-tests'}, ai: (q) {
        got.add(q);
        return {'answer': 'Yes.'};
      });
      openAsk(t.element(find.text('IPOs').last), oswal);
      await settle(t);
      await t.tap(find.byType(TextField));
      await t.pump();
      final field = t.state(find.byType(EditableText)), ratio = t.view.devicePixelRatio;
      // As Android does it: the keyboard slides up in small steps
      for (final up in [0.0, 4.0, 60.0, 150.0, 240.0, 300.0]) {
        t.view.viewInsets = FakeViewPadding(bottom: up * ratio);
        await t.pump(const Duration(milliseconds: 16));
        expect(t.state(find.byType(EditableText)), same(field), reason: 'at $up');
        expect(t.testTextInput.isVisible, true, reason: 'at $up');
      }
      await settle(t);
      expect(t.getBottomLeft(find.byType(TextField)).dy, lessThan(size.height - 300));
      await picture(t, 'keyboard-${size.width.round()}');
      t.testTextInput.enterText('Is it good?');
      await t.pump();
      for (final up in [200.0, 20.0, 0.0]) {
        t.view.viewInsets = FakeViewPadding(bottom: up * ratio);
        await t.pump(const Duration(milliseconds: 16));
        expect(t.state(find.byType(EditableText)), same(field), reason: 'down to $up');
      }
      expect(find.text('Is it good?'), findsOne);
      t.view.resetViewInsets();
    });
  }

  testWidgets('without facts there is no button', (t) async {
    final c = companies(), all = await start(t, data: c.data, at: now);
    expect(all.app.about(oswal), null);
    openIpo(t.element(find.text('IPOs').last), oswal);
    await settle(t);
    expect(find.byType(AskButton), findsNothing);
  });

  for (final (size, text) in const [(Size(320, 568), 1.0), (Size(320, 568), 1.6), (Size(360, 640), 1.3), (Size(360, 640), 1.6), (Size(412, 915), 1.0), (Size(800, 1280), 1.6)]) {
    testWidgets('the chat fits ${size.width.round()} by ${size.height.round()}, text $text', (t) async {
      final all = await open(t, id: sagar, size: size, text: text, ai: (_) => {'answer': 'A long answer. ' * 40});
      for (final q in Ask.values) {
        final more = find.textContaining(' more');
        if (find.text(q.word).evaluate().isEmpty && more.evaluate().isNotEmpty) {
          await Scrollable.ensureVisible(t.element(more.last), alignment: .5);
          await t.tap(more.last);
          await settle(t);
        }
        if (find.text(q.word).evaluate().isEmpty) continue;
        await Scrollable.ensureVisible(t.element(find.text(q.word).last), alignment: .5);
        await t.pump();
        await t.tap(find.text(q.word).last, warnIfMissed: false);
        await settle(t);
      }
      t.view.viewInsets = FakeViewPadding(bottom: size.height * .42 * t.view.devicePixelRatio); // the keyboard
      await settle(t);
      await type(t, 'A question of some length, to see what happens when it needs two or three lines');
      t.view.viewInsets = FakeViewPadding.zero;
      await settle(t);
      expect(all.app.talks[sagar]!.length, greaterThan(5));
      expect(t.takeException(), null);
    });
  }
}
