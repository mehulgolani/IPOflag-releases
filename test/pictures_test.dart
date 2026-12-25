import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ipoflag/core/ipo.dart';
import 'package:ipoflag/ui/card.dart';
import 'package:ipoflag/ui/parts.dart';
import 'package:material_ui/material_ui.dart';

import 'stand.dart';

/// PICTURES=folder flutter test test/pictures_test.dart draws every screen into that folder.
void main() {
  final on = Platform.environment['PICTURES'] != null;
  setUpAll(realFont);

  void shot(String name, Future<void> Function(WidgetTester t) run) => testWidgets(name, (t) async {
        await run(t);
        for (var i = 0; i < 4; i++) {
          await settle(t); // the logos come one step at a time
        }
        await picture(t, name);
      }, skip: !on);
  Future<void> tab(WidgetTester t, String name) async {
    await t.tap(find.text(name).last);
    await settle(t);
  }

  /// Makes the screen exactly as tall as the page that is open.
  Future<void> whole(WidgetTester t) async {
    final d = t.view.devicePixelRatio, wide = t.view.physicalSize.width;
    t.view.physicalSize = Size(wide, 4000 * d);
    await settle(t);
    final page = t.getRect(find.byType(ListView).last), end = t.getRect(find.byType(Panel).last).bottom;
    t.view.physicalSize = Size(wide, (4000 - page.bottom + end + 24) * d);
    await settle(t);
  }

  shot('list', (t) => start(t));
  shot('closed', (t) async {
    await start(t);
    await t.tap(find.text('Closed').first);
  });
  shot('more', (t) async {
    await start(t);
    await t.tap(find.byType(Countdown).first);
  });
  for (final color in ['White', 'Green']) {
    for (final theme in ['Light', 'Dark']) {
      final look = {'look': {'theme': theme, 'paint': color}};
      shot('home-$color-$theme', (t) => start(t, saved: look));
      shot('details-$color-$theme', (t) async {
        final all = await start(t, saved: look);
        all.phone.onGo!('#/ipo/${all.app.all.firstWhere((x) => x.name == 'Supreet Chemicals').id}');
      });
      shot('events-$color-$theme', (t) async {
        await start(t, saved: {...look, 'view': {'by': 'By day'}});
        await tab(t, 'Calendar');
      });
      shot('line-$color-$theme', (t) async {
        await start(t, saved: look);
        await tab(t, 'Calendar');
        await t.tap(find.bySemanticsLabel('Mon 28 Dec'));
      });
      shot('allotment-$color-$theme', (t) async {
        await start(t, saved: look);
        await tab(t, 'Allotment');
      });
      shot('settings-$color-$theme', (t) async {
        await start(t, saved: {...look, 'pans': people});
        await tab(t, 'Settings');
      });
    }
  }
  for (final color in ['White', 'Green']) {
    for (final far in [0, 120, 240]) {
      shot('drag$far-$color', (t) async {
        await start(t, saved: {'look': {'theme': 'Light', 'paint': color}});
        final hand = await t.startGesture(const Offset(340, 500));
        await hand.moveBy(const Offset(-20, 0));
        await hand.moveBy(Offset(-far.toDouble(), 0));
      });
    }
  }
  for (final color in ['White', 'Green']) {
    shot('soon-$color', (t) async {
      await start(t, saved: {'look': {'theme': 'Light', 'paint': color}});
      await t.tap(find.text('Upcoming').first);
      await settle(t);
    });
  }
  // What came with 2.3, with the figures of the morning of 24 December
  for (final (color, theme) in [('White', 'Light'), ('Green', 'Light'), ('White', 'Dark')]) {
    final look = {'look': {'theme': theme, 'paint': color}};
    Future<Everything> now(WidgetTester t, {Map<String, Object> saved = const {}}) {
      final h = half();
      return start(t, at: '2026-12-24T05:45:00Z', data: h.data, listed: h.listed, saved: {...look, ...saved});
    }

    Future<void> to(WidgetTester t, String part) async {
      await t.tap(find.text(part).first);
      await settle(t);
    }

    Future<void> page(WidgetTester t, String name) async {
      final all = await now(t);
      all.phone.onGo!('#/ipo/${all.app.all.firstWhere((x) => x.name == name).id}');
      await settle(t);
      await whole(t);
    }

    final s = '-$color-$theme';
    shot('n-open$s', now);
    shot('n-closed$s', (t) async {
      await now(t);
      await to(t, 'Closed');
    });
    shot('n-listed$s', (t) async {
      await now(t);
      await to(t, 'Closed');
    });
    shot('n-older$s', (t) async {
      await now(t);
      await to(t, 'Closed');
      for (var i = 0; i < 40 && find.text('Sillverton Industries').hitTestable().evaluate().isEmpty; i++) {
        await t.drag(find.byType(PageView), const Offset(0, -200));
        await settle(t);
      }
      await Scrollable.ensureVisible(t.element(find.text('Sillverton Industries')), alignment: .16);
    });
    shot('n-unfold$s', (t) async {
      await now(t);
      await to(t, 'Closed');
      await t.tap(find.text('Carlsberg India').last);
    });
    shot('n-film$s', (t) async {
      await now(t);
      var frame = 0;
      Future<void> film(int frames) async {
        for (var i = 0; i < frames; i++) {
          await picture(t, 'film$s-${'${frame++}'.padLeft(3, '0')}');
          await t.pump(const Duration(milliseconds: 33));
        }
      }

      await film(8);
      await t.tap(find.byType(Countdown).first);
      await t.pump();
      await film(26);
      await t.tap(find.byType(Countdown).first);
      await t.pump();
      await film(18);
    });
    shot('n-debut$s', (t) => page(t, 'Carlsberg India'));
    shot('n-price$s', (t) => page(t, 'Atomberg Technologies'));
    shot('n-sme$s', (t) => page(t, 'Harit Industries'));
    shot('n-allot$s', (t) async {
      await now(t, saved: {'pans': people, 'results': {'2381': {'ABCDE1234F': 118, 'FGHIJ5678K': 0, 'KLMNO9012P': 0}}});
      await tab(t, 'Allotment');
    });
    shot('n-search$s', (t) async {
      await now(t, saved: {'pans': people, 'results': {'2381': {'ABCDE1234F': 118, 'FGHIJ5678K': 0, 'KLMNO9012P': 0}}});
      await tab(t, 'Allotment');
      await t.tap(find.text('Search past IPOs'));
      await settle(t);
      await t.enterText(find.byType(TextField), 'tech');
    });
    shot('n-saved$s', (t) async {
      await now(t, saved: {'pans': people, 'results': {'2381': {'ABCDE1234F': 118, 'FGHIJ5678K': 0, 'KLMNO9012P': 0}}});
      await tab(t, 'Allotment');
      await t.tap(find.text('Search past IPOs'));
      await settle(t);
      await t.enterText(find.byType(TextField), 'atom');
      await settle(t);
      await t.tap(find.text('Result').last);
    });
    shot('n-settings$s', (t) async {
      await now(t, saved: {'pans': people});
      await tab(t, 'Settings');
    });
    shot('n-clock$s', (t) async {
      await now(t, saved: {'remind': {'at': '08:30'}});
      await tab(t, 'Settings');
      await t.tap(find.text('Reminder time'));
    });
    shot('n-rules$s', (t) async {
      await now(t);
      await tab(t, 'Settings');
      await t.tap(find.text('How it works'));
      await settle(t);
    });
    shot('n-out$s', (t) => page(t, 'Anjali Labtech'));
    shot('n-small$s', (t) async {
      final h = half();
      await start(t, size: const Size(320, 640), at: '2026-12-24T05:45:00Z', data: h.data, listed: h.listed, saved: look);
      await to(t, 'Closed');
    });
  }
  shot('said', (t) async {
    await start(t);
    await t.tap(find.byType(Countdown).first);
    await settle(t);
    await t.drag(find.byType(PageView), const Offset(0, -170));
    await settle(t);
    await t.tap(find.text('I’ve applied'));
  });
  shot('scrolled', (t) async {
    await start(t);
    await t.drag(find.byType(PageView), const Offset(0, -500));
  });
  shot('in', (t) async {
    await start(t);
    await t.tap(find.text('Search any IPO, new or past'));
    await whole(t);
  });
  shot('inclosed', (t) async {
    await start(t);
    await tab(t, 'Allotment');
    await t.tap(find.text('Carlsberg India'));
    await whole(t);
  });
  shot('short', (t) async {
    final all = await start(t);
    all.phone.onGo!('#/ipo/${all.app.all.firstWhere((x) => x.phase == Phase.upcoming).id}');
  });
  shot('cal', (t) async {
    await start(t);
    await tab(t, 'Calendar');
  });
  shot('day', (t) async {
    await start(t, saved: {'view': {'by': 'By day'}});
    await tab(t, 'Calendar');
  });
  shot('allot', (t) async {
    await start(t);
    await tab(t, 'Allotment');
  });
  shot('set', (t) async {
    await start(t, saved: {'pans': people});
    await tab(t, 'Settings');
  });
  for (final (name, row) in [('pans', 'Saved PANs'), ('rules', 'How it works'), ('backup', 'Google backup')]) {
    shot(name, (t) async {
      await start(t, saved: {'pans': people});
      await tab(t, 'Settings');
      await t.tap(find.text(row));
    });
  }
  shot('pick', (t) async {
    await start(t);
    await t.tap(find.bySemanticsLabel('Filter and sort').first);
  });
  shot('list360', (t) => start(t, size: const Size(360, 780)));
  shot('list320', (t) => start(t, size: const Size(320, 640)));
  shot('up', (t) async {
    await start(t);
    await t.tap(find.textContaining('Upcoming'));
  });
  shot('closed', (t) async {
    await start(t);
    await t.tap(find.textContaining('Closed'));
  });
  shot('big', (t) => start(t, text: 1.6));
  shot('wide', (t) => start(t, size: const Size(800, 1100)));
}
