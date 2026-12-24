/// Which IPOs are shown where, and in what order.
library;

import 'ipo.dart';
import 'when.dart';

enum Order {
  rating('Rating'),
  gmp('GMP'),
  closing('Closing date'),
  profit('Profit'),
  chance('Retail chance');

  const Order(this.word);
  final String word;

  /// Up to 2.0 profit was called earning, and is still saved like that on phones and in backups.
  static Order named(Object? word) => word == 'Earning' ? profit : values.firstWhere((o) => o.word == word, orElse: () => rating);
}

/// Says which of two IPOs comes first.
typedef By = int Function(Ipo, Ipo);
int _good(Ipo a, Ipo b) => b.level.index - a.level.index;
int _high(Ipo a, Ipo b) => b.raw.compareTo(a.raw);
int _first(String a, String b) => a.compareTo(b);

/// Sorts by the first of these that tells two IPOs apart. Equal ones keep their places.
List<Ipo> sorted(Iterable<Ipo> all, List<By> by) {
  final list = all.indexed.toList();
  list.sort((a, b) {
    for (final f in by) {
      final c = f(a.$2, b.$2);
      if (c != 0) return c;
    }
    return a.$1 - b.$1;
  });
  return [for (final (_, x) in list) x];
}

/// The newest listing first.
int _late(Ipo a, Ipo b) => _first(b.facts.list, a.facts.list);

/// What a listed IPO makes of the smallest bid now, or made on its first day.
int _made(Ipo x) => x.made(x.facts.now ?? x.facts.listed!);

/// One tab of the list: open, upcoming or closed. The closed ones begin with those listed today, then come those that wait for
/// their allotment or listing, and then the ones listed in the last six months.
List<Ipo> part(Iterable<Ipo> all, Phase phase, Order order) => [
      if (phase == Phase.closed) ..._part(all.where((x) => x.debut), Phase.listed, order),
      ..._part(all.where((x) => x.phase == phase), phase, order),
      if (phase == Phase.closed) ..._part(all.where((x) => x.phase == Phase.listed && !x.debut), Phase.listed, order),
    ];

List<Ipo> _part(Iterable<Ipo> all, Phase phase, Order order) => sorted(all, switch (order) {
      Order.closing when phase == Phase.listed => [_late, (a, b) => _first(b.facts.close, a.facts.close)],
      Order.profit when phase == Phase.listed => [(a, b) => _made(b) - _made(a)],
      Order.gmp => [_high],
      Order.closing => [(a, b) => _first(a.facts.close, b.facts.close), _high],
      Order.profit => [(a, b) => b.earn - a.earn],
      Order.chance => [(a, b) => (a.retail?.times ?? 1e9).compareTo(b.retail?.times ?? 1e9)],
      Order.rating => switch (phase) {
          Phase.open => [_good, (a, b) => _first(a.facts.close, b.facts.close), _high],
          Phase.upcoming => [(a, b) => _first(a.facts.open, b.facts.open), _good, _high],
          Phase.closed => [_good, (a, b) => _first(a.facts.list, b.facts.list), _high],
          Phase.listed => [_late, (a, b) => b.gain(b.facts.listed!).compareTo(a.gain(a.facts.listed!))],
        },
    });

/// The headings among the closed ones: the first IPO under each, and its words. What waits for its allotment or listing stands by
/// itself, since that is what the number at the section counts. The listed ones are told apart by month while they are sorted by date.
Map<int, String> headings(List<Ipo> closed, Order order) {
  final names = <int, String>{}, dated = order == Order.rating || order == Order.closing;
  var last = '';
  for (final x in closed) {
    final name = x.phase == Phase.closed
        ? 'Waiting to list'
        : x.debut
            ? 'Listed today'
            : dated
                ? monthOf(x.facts.list)
                : 'Already listed';
    if (name != last) names[x.id] = name;
    last = name;
  }
  return names;
}

/// The line on top of the list: a good IPO to look at now with [label] in front, or only words.
typedef Headline = ({String label, Ipo? ipo});

Headline headline(Iterable<Ipo> all, {required bool mainboard, required bool sme}) {
  Ipo? top(Iterable<Ipo> l) => sorted(l.where((x) => x.level != Level.ignore && !x.done), [_good, _high]).firstOrNull;
  final open = all.where((x) => x.phase == Phase.open), soon = all.where((x) => x.phase == Phase.upcoming);
  final best = top(open);
  if (best != null) return (label: 'Best open now', ipo: best);
  if (open.any((x) => x.level != Level.ignore)) return (label: 'All good IPOs applied', ipo: null);
  if (open.isNotEmpty) return (label: 'Nothing worth applying for today', ipo: null);
  if (!mainboard && !sme) return (label: 'No IPOs shown', ipo: null);
  final kind = mainboard == sme ? '' : sme ? 'SME ' : 'Mainboard ';
  if (soon.isEmpty) return (label: 'No ${kind}IPO open now', ipo: null);
  final first = soon.map((x) => x.facts.open).reduce((a, b) => a.compareTo(b) < 0 ? a : b);
  final next = top(soon.where((x) => x.facts.open == first));
  return next == null ? (label: 'Next ${kind}IPO opens ${near(first)}', ipo: null) : (label: 'Opens ${near(first)}', ipo: next);
}

/// Those that still have a day ahead of them, or have one today. The calendar is about these, and so are the allotments.
Iterable<Ipo> current(Iterable<Ipo> all) => all.where((x) => x.phase != Phase.listed || x.debut);

/// The timeline: still running first, then by closing day.
List<Ipo> lanes(Iterable<Ipo> all) => sorted(all, [
      (a, b) => (a.over ? 1 : 0) - (b.over ? 1 : 0),
      (a, b) => _first(a.facts.close, b.facts.close),
      _good,
      _high,
    ]);

enum Happens { closes, opens, allotment, lists }

/// From today on, what happens on which day. With [past] also the days before.
Map<String, Map<Happens, List<Ipo>>> diary(Iterable<Ipo> all, {bool past = false}) {
  final t = today(), map = <String, Map<Happens, List<Ipo>>>{};
  for (final what in Happens.values) {
    for (final x in sorted(all, [_good, _high])) {
      final f = x.facts, d = switch (what) { Happens.closes => f.close, Happens.opens => f.open, Happens.allotment => f.allot, Happens.lists => f.list };
      if (past || d.compareTo(t) >= 0) ((map[d] ??= {})[what] ??= []).add(x);
    }
  }
  return {for (final d in map.keys.toList()..sort()) d: map[d]!};
}

/// Closed IPOs whose allotment is out, due, or still to come. They stay until the end of the listing day.
({List<Ipo> out, List<Ipo> due, List<Ipo> coming}) allotments(Iterable<Ipo> all) {
  int name(Ipo a, Ipo b) => _first(a.name.toLowerCase(), b.name.toLowerCase());
  int late(Ipo a, Ipo b) => _first(b.facts.allot, a.facts.allot);
  final closed = current(all).where((x) => x.over);
  return (
    out: sorted(closed.where((x) => x.due && x.facts.out), [late, name]),
    due: sorted(closed.where((x) => x.due && !x.facts.out), [late, name]),
    coming: sorted(closed.where((x) => !x.due), [(a, b) => late(b, a), (a, b) => name(b, a)]),
  );
}

/// Everything whose allotment is out, also long ago, with [words] in its name. The newest comes first.
List<Ipo> search(Iterable<Ipo> all, String words) {
  String plain(String s) => s.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
  final want = plain(words).split(' ');
  return sorted(all.where((x) => x.over && x.due && x.facts.out && want.every((w) => ' ${plain(x.name)}'.contains(' $w') || plain(x.name).replaceAll(' ', '').startsWith(want.join()))), [
    (a, b) => _first(b.facts.allot, a.facts.allot),
    (a, b) => _first(a.name.toLowerCase(), b.name.toLowerCase()),
  ]);
}

/// Announced allotments, the newest first: those of the last 24 hours, and those before. They stay for a week after the listing,
/// unless the registrar has taken the result down and it is not [known] here.
({List<Ipo> recent, List<Ipo> earlier}) announced(Iterable<Ipo> all, {bool Function(Ipo)? known}) {
  final since = plus(today(), -7);
  final here = all.where((x) => x.over && x.due && x.facts.out && x.facts.list.compareTo(since) >= 0 && (!x.facts.gone || (known?.call(x) ?? false)));
  final out = sorted(here, [(a, b) => b.announced.compareTo(a.announced), (a, b) => _first(a.name.toLowerCase(), b.name.toLowerCase())]);
  return (recent: out.where((x) => x.fresh).toList(), earlier: out.where((x) => !x.fresh).toList());
}
