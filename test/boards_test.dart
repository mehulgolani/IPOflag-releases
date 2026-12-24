import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ipoflag/ui/card.dart';
import 'package:ipoflag/ui/parts.dart';
import 'package:material_ui/material_ui.dart';

import 'stand.dart';

/// PICTURES=folder flutter test test/boards_test.dart draws every screen once for the design canvas, named after its board.
/// FIGURES and LISTED name the files with the figures.
void main() {
  final on = Platform.environment['PICTURES'] != null;
  setUpAll(realFont);

  const results = {'2381': {'ABCDE1234F': 118, 'FGHIJ5678K': 0, 'KLMNO9012P': 0}};

  void looks(String paint, String theme, String end, Set<String>? only) {
    void board(String name, Future<void> Function(WidgetTester t, Everything all) run, {Map<String, Object> saved = const {}, bool news = false}) {
      if (only != null && !only.contains(name)) return;
      testWidgets('$name$end', (t) async {
        final h = half();
        for (final x in [...h.data['ipos'] as List, ...h.listed].cast<Map<String, dynamic>>()) {
          x.remove('newAt');
          if (!news) continue;
          // Two new IPOs, and two allotments with one of them at a known time
          if (x['out'] == true) x['outAt'] = switch (x['id']) { 2040 => '2026-12-23T22:24+05:30', 2343 => '2026-12-22', _ => '2026-12-10' };
          if (x['id'] == 2301) x['newAt'] = '2026-12-24T10:35+05:30';
          if (x['id'] == 1863) x['newAt'] = '2026-12-22T18:05+05:30';
        }
        final all = await start(t, at: '2026-12-24T05:55:00Z', data: h.data, listed: h.listed, saved: {
          'look': {'theme': theme, 'paint': paint},
          if (!news) 'read': {for (final x in h.data['ipos'] as List) '${(x as Map)['id']}-out': 1},
          ...saved,
        });
        await run(t, all);
        for (var i = 0; i < 4; i++) {
          await settle(t);
        }
        await picture(t, '$name$end');
      }, skip: !on);
    }

    Future<void> tap(WidgetTester t, Finder f) async {
      await t.tap(f);
      await settle(t);
    }

    Future<void> tab(WidgetTester t, String name) => tap(t, find.text(name).last);
    Future<void> part(WidgetTester t, String name) => tap(t, find.text(name).first);

    /// As tall as all of its panels, with [more] for what stands below them.
    Future<void> whole(WidgetTester t, {double more = 24}) async {
      final d = t.view.devicePixelRatio;
      t.view.physicalSize = Size(390 * d, 4000 * d);
      await settle(t);
      final end = find.byType(Panel).evaluate().map((e) => t.getRect(find.byWidget(e.widget)).bottom).reduce((a, b) => a > b ? a : b);
      t.view.physicalSize = Size(390 * d, (end + more < 844 ? 844 : end + more) * d);
      await settle(t);
    }

    Future<void> page(WidgetTester t, Everything all, String name, {double more = 24}) async {
      all.phone.onGo!('#/ipo/${all.app.all.firstWhere((x) => x.name == name).id}');
      await settle(t);
      await whole(t, more: more);
    }

    board('Open', (t, all) async {});
    board('Upcoming', (t, all) => part(t, 'Upcoming'));
    board('Closed', (t, all) => part(t, 'Closed'));
    board('All', (t, all) => part(t, 'All'));
    board('Older', (t, all) async {
      await part(t, 'Closed');
      for (var i = 0; i < 40 && find.text('Sillverton Industries').hitTestable().evaluate().isEmpty; i++) {
        await t.drag(find.byType(PageView), const Offset(0, -200));
        await settle(t);
      }
      await Scrollable.ensureVisible(t.element(find.text('Sillverton Industries')), alignment: .16);
    });
    board('CardOpen', (t, all) => tap(t, find.byType(Countdown).first));
    board('CardListed', (t, all) async {
      await part(t, 'Closed');
      await tap(t, find.text('Carlsberg India').last);
    });
    board('Filter', (t, all) => tap(t, find.bySemanticsLabel('Filter and sort').first));

    board('Banner', (t, all) async {}, news: true);
    board('Notifications', (t, all) => tap(t, find.bySemanticsLabel(RegExp('^Notifications')).first), news: true);

    board('DetailsOpen', (t, all) => page(t, all, 'Supreet Chemicals', more: 104));
    board('DetailsUpcoming', (t, all) => page(t, all, 'Transline Technologies', more: 104));
    board('DetailsAllotment', (t, all) => page(t, all, 'Anjali Labtech'));
    board('DetailsListedToday', (t, all) => page(t, all, 'Carlsberg India'));
    board('DetailsListed', (t, all) => page(t, all, 'Atomberg Technologies'));

    board('Timeline', (t, all) => tab(t, 'Calendar'));
    board('TimelineDate', (t, all) async {
      await tab(t, 'Calendar');
      await tap(t, find.bySemanticsLabel('Mon 28 Dec'));
    });
    board('Events', (t, all) => tab(t, 'Calendar'), saved: {'view': {'by': 'By day'}});

    board('Allotment', (t, all) => tab(t, 'Allotment'), saved: {'pans': people, 'results': results});
    board('AllotmentResult', (t, all) async {
      all.desk.answers.addAll({'ABCDE1234F': (word: 'yes', shares: 35), 'FGHIJ5678K': (word: 'no', shares: 0)});
      await tab(t, 'Allotment');
      await tap(t, find.text('Check').first);
    }, saved: {'pans': people});
    board('AllotmentSearch', (t, all) async {
      await tab(t, 'Allotment');
      await tap(t, find.text('Search past IPOs'));
      await t.enterText(find.byType(TextField), 'tech');
    }, saved: {'pans': people, 'results': results});
    board('SavedPans', (t, all) async {
      await tab(t, 'Settings');
      await tap(t, find.text('Saved PANs'));
    }, saved: {'pans': people});

    board('Settings', (t, all) async {
      await tab(t, 'Settings');
      await whole(t, more: 260);
    }, saved: {'pans': people});
    board('ReminderClock', (t, all) async {
      await tab(t, 'Settings');
      await tap(t, find.text('Reminder time'));
    }, saved: {'remind': {'at': '08:30'}});
    board('Backup', (t, all) async {
      await tab(t, 'Settings');
      await tap(t, find.text('Google backup'));
    }, saved: {'pans': people});
    board('HowItWorks', (t, all) async {
      await tab(t, 'Settings');
      await tap(t, find.text('How it works'));
      await whole(t);
    });
  }

  looks('White', 'Light', '', null);
  const some = {'Open', 'Notifications', 'Closed', 'CardListed', 'DetailsListedToday', 'Timeline', 'Allotment', 'AllotmentResult', 'Settings'};
  looks('Green', 'Light', 'Green', some);
  looks('White', 'Dark', 'Dark', some);
}
