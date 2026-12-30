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

/// One tab of the list: open, upcoming or closed. The closed ones begin with those listed today and those about to be, then come those that wait for
/// their allotment or listing, and then the ones listed in the last six months.
List<Ipo> part(Iterable<Ipo> all, Phase phase, Order order) => [
      if (phase == Phase.closed) ..._part(all.where((x) => x.debut), Phase.listed, order),
      if (phase == Phase.closed) ..._part(all.where((x) => x.listing), phase, order),
      ..._part(all.where((x) => x.phase == phase && !x.listing), phase, order),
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
    final name = x.listing
        ? 'Listing today'
        : x.phase == Phase.closed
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

String _plain(String s) => s.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();

/// Whether [words] are in its name, each at the beginning of one of its words, or all together at the beginning.
bool _named(Ipo x, String words) {
  final want = _plain(words).split(' '), name = _plain(x.name);
  return want.every((w) => ' $name'.contains(' $w') || name.replaceAll(' ', '').startsWith(want.join()));
}

/// Every IPO with [words] in its name: open ones first, then those coming up, those closed, and the listed ones, the newest first.
List<Ipo> named(Iterable<Ipo> all, String words) => sorted(all.where((x) => _named(x, words)), [
      (a, b) => _stage(a) - _stage(b),
      (a, b) => a.phase == Phase.listed ? _late(a, b) : _first(a.facts.close, b.facts.close),
      _high,
      (a, b) => _first(a.name.toLowerCase(), b.name.toLowerCase()),
    ]);
int _stage(Ipo x) => const [Phase.open, Phase.upcoming, Phase.closed, Phase.listed].indexOf(x.phase);

/// Everything whose allotment is out, also long ago, with [words] in its name. The newest comes first.
List<Ipo> search(Iterable<Ipo> all, String words) => sorted(all.where((x) => x.over && x.due && x.facts.out && _named(x, words)), [
      (a, b) => _first(b.facts.allot, a.facts.allot),
      (a, b) => _first(a.name.toLowerCase(), b.name.toLowerCase()),
    ]);

/// Announced allotments of the last six months, the newest first: those of the last 24 hours, and those before by month, also
/// where the registrar has taken the result down.
({List<Ipo> recent, Map<String, List<Ipo>> earlier}) announced(Iterable<Ipo> all) {
  final out = sorted(all.where((x) => x.over && x.due && x.facts.out), [(a, b) => b.announced.compareTo(a.announced), (a, b) => _first(a.name.toLowerCase(), b.name.toLowerCase())]);
  final earlier = <String, List<Ipo>>{};
  for (final x in out.where((x) => !x.fresh)) {
    (earlier[monthOf(dayOf(x.announced))] ??= []).add(x);
  }
  return (recent: out.where((x) => x.fresh).toList(), earlier: earlier);
}
