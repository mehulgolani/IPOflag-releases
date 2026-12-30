/// The figures of an IPO and what they mean right now. site/app.js has the same rules, and a test compares the two.
library;

import 'when.dart';

/// GMP in percent of the price: from here on an IPO is Must apply, Can apply or Risky. Below that it is Ignore.
const mustAt = 50, canAt = 20, riskyAt = 2;

enum Level {
  ignore('Ignore'),
  risky('Risky'),
  can('Can apply'),
  must('Must apply');

  const Level(this.word);
  final String word;
}

enum Phase {
  open('Open'),
  upcoming('Upcoming'),
  closed('Closed'),
  listed('Listed');

  const Phase(this.word);
  final String word;
}

/// Shares on offer, shares asked for, and how many times over that is.
typedef Bids = ({num offered, num asked, num times});
typedef Review = ({String name, String view, String link});

/// 14910 becomes 14,910 and 28169013 becomes 2,81,69,013. Paise only when there are any.
String inr(num v) {
  // Through paise, because 76.425 is a little less than that inside a computer and would become 76.42.
  final s = v % 1 == 0 ? v.toStringAsFixed(0) : (double.parse((v * 100).toStringAsFixed(6)).round() / 100).toStringAsFixed(2);
  final minus = s.startsWith('-');
  final [whole, ...rest] = s.replaceFirst('-', '').split('.');
  final cut = whole.length > 3 ? whole.length - 3 : 0;
  final head = whole.substring(0, cut).replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+$)'), (m) => '${m[1]},');
  return '${minus ? '-' : ''}$head${cut > 0 ? ',' : ''}${whole.substring(cut)}${rest.isEmpty ? '' : '.${rest.first}'}';
}

/// +19.8%, −5% or 0%
String percent(num v) {
  final s = v.abs().toStringAsFixed(1).replaceFirst('.0', '');
  return '${s == '0' ? '' : v < 0 ? '−' : '+'}$s%';
}

String rs(num v) => '${v < 0 ? '−₹' : '₹'}${inr(v.abs())}';

/// How often retail is subscribed gives the estimated chance of getting a lot: 2.03 times is 49%, 1 in 2.
String odds(num times) {
  if (times <= 1) return '100%, 1 in 1';
  final c = 100 / times;
  final one = times < 10 ? times.toStringAsFixed(1).replaceFirst('.0', '') : '${times.round()}';
  return '${c < 1 ? c.toStringAsFixed(1) : c.round().clamp(0, 99)}%, 1 in $one';
}

/// One IPO as it came from the server.
class Facts {
  Facts.of(Map<String, dynamic> j)
      : id = j['id'] as int,
        name = j['name'] as String,
        type = j['type'] as String,
        open = _day(j['open']),
        close = _day(j['close']),
        allot = _day(j['allot']),
        list = _day(j['list']),
        low = j['low'] as num? ?? j['price'] as num,
        price = j['price'] as num,
        size = j['size'] as num? ?? 0,
        qty = j['qty'] as int,
        hni = j['hni'] as int? ?? 0,
        big = j['big'] as int? ?? 0,
        gmp1 = j['gmp'] as num?,
        gmp2 = j['gmp2'] as num?,
        out = j['out'] == true,
        outAt = j['outAt'] as String?,
        newAt = switch (j['newAt']) { final String t when t.length > 15 && DateTime.tryParse('${t.substring(0, 16)}:00Z') != null => t, _ => null },
        check = j['check'] as String?,
        logo = j['logo'] as String?,
        listed = j['listed'] as num?,
        now = j['now'] as num?,
        nowAt = j['nowAt'] as String?,
        gone = j['gone'] == true,
        subAt = j['sub']?['at'] as String?,
        bids = {
          for (final MapEntry(:key, :value) in ((j['sub']?['rows'] ?? const <String, dynamic>{}) as Map<String, dynamic>).entries)
            key: (offered: value[0] as num, asked: value[1] as num, times: value[2] as num),
        },
        share = {for (final MapEntry(:key, :value) in ((j['share'] ?? const <String, dynamic>{}) as Map<String, dynamic>).entries) key: value as int},
        reviews = [
          for (final v in (j['reviews'] ?? const []) as List) (name: '${v['name']}', view: '${v['view']}', link: '${v['link'] ?? ''}'),
        ] {
    if (price <= 0 || qty <= 0) throw const FormatException('no price');
  }

  static String _day(Object? d) => dayOf(at(d as String));

  final int id, qty, hni, big;
  final String name, type, open, close, allot, list;
  final num low, price, size;
  final num? gmp1, gmp2;
  final bool out;
  final String? check, logo, subAt;

  /// When the allotment was first seen at the registrar, like 2026-12-24T21:47+05:30, or only the day.
  final String? outAt;

  /// When it was first seen, like 2026-12-24T10:35+05:30. Not known for those that were there from the beginning.
  final String? newAt;

  /// The price of the first trade on the listing day, and the last one now with its time. The day after the listing is the first
  /// with a price for now.
  final num? listed, now;
  final String? nowAt;

  /// The registrar has taken the result off its page. They all do that some time after the listing.
  final bool gone;
  final Map<String, Bids> bids;
  final Map<String, int> share;
  final List<Review> reviews;
}

/// An IPO as it stands right now.
class Ipo {
  Ipo(this.facts, {this.done = false}) {
    final f = facts, t = today();
    phase = f.listed != null
        ? Phase.listed
        : f.open.compareTo(t) > 0
        ? Phase.upcoming
        : f.close.compareTo(t) > 0 || (f.close == t && !tooLate())
            ? Phase.open
            : Phase.closed;
    last = phase == Phase.open && f.close == t;
    // Two sites: the lower GMP counts. With only one of them, an IPO is Risky at best.
    final sites = [?f.gmp1, ?f.gmp2]..sort();
    final two = sites.length > 1, high = sites.isEmpty || sites.last < 0 ? 0 : sites.last / f.price * 100;
    gmp = sites.firstOrNull;
    raw = (gmp ?? 0) / f.price * 100;
    level = two && raw >= mustAt
        ? Level.must
        : two && raw >= canAt
            ? Level.can
            : high >= riskyAt
                ? Level.risky
                : Level.ignore;
    // Worth a warning: the sites are apart by 3% of the price or more, about ₹450 on a retail bid.
    apart = two && high - raw >= 3 ? (sites.first, sites.last) : null;
    lone = !two && level == Level.risky;
  }

  final Facts facts;

  /// The person has applied for it.
  final bool done;
  late final Phase phase;
  late final Level level;

  /// Closes today, and there is still time.
  late final bool last;
  late final bool lone;
  late final num? gmp;
  late final num raw;
  late final (num, num)? apart;

  int get id => facts.id;
  String get name => facts.name;
  bool get sme => facts.type == 'SME';

  /// Must and Can are good, and shown in the colour of the app.
  bool get good => level.index > 1;

  String get pct => gmp == null ? '–' : '${raw > 0 && raw < 1 ? '<1' : raw.floor()}%';
  num get pay => facts.price * facts.qty;
  /// Bidding is over, whether it is listed or not.
  bool get over => phase == Phase.closed || phase == Phase.listed;

  /// It lists today, and has no listing price yet.
  bool get listing => phase == Phase.closed && facts.list == today();

  /// It was listed today.
  bool get debut => phase == Phase.listed && facts.list == today();

  /// What stands in place of the current price while there is none. The first one is that of the end of the first day. It comes some
  /// hours later, or on the next trading day, which can be days away.
  bool get awaited => phase == Phase.listed && facts.now == null && days(facts.list, today()) < 7;
  String get blank {
    final n = india();
    return !awaited ? 'Not known' : debut && (n.hour < 15 || n.hour == 15 && n.minute < 30) ? 'After close' : 'Not in yet';
  }

  /// How many % the listing was away from the last GMP, rounded like the numbers people see.
  double get off => ((gain(facts.listed!) - raw) * 10).round() / 10;

  /// How far a price is from that of the IPO, in percent, and what it makes of the smallest bid.
  num gain(num price) => (price / facts.price - 1) * 100;
  int made(num price) => ((price - facts.price) * facts.qty).round();
  int get earn => ((gmp ?? 0) * facts.qty + .5).floor();
  Bids? get retail => facts.bids['retail'];
  String get chance => phase == Phase.upcoming || facts.subAt == null ? 'Not open yet' : retail == null ? (phase == Phase.listed && (facts.share['retail'] ?? 0) > 0 ? 'Not known' : 'No retail part') : odds(retail!.times);
  String get band => facts.low == facts.price ? rs(facts.price) : '${rs(facts.low)}–${inr(facts.price)}';
  String get size => facts.size == 0 ? 'Not known' : '${rs(facts.size >= 100 ? facts.size.round() : facts.size)} Cr';
  String get nearly => gmp == null ? 'Not known' : rs(facts.price + gmp!);

  /// What happens next, without the kind of IPO.
  String get next {
    final f = facts, t = today();
    return switch (phase) {
      Phase.upcoming => 'Opens ${near(f.open)}',
      Phase.open => last ? 'Closing today' : 'Closes ${near(f.close)}',
      Phase.listed => f.list == t ? 'Listed today' : 'Listed ${day(f.list)}',
      Phase.closed when listing => 'Listing today',
      Phase.closed when f.close == t => 'Closed today',
      Phase.closed when f.out && f.allot.compareTo(t) <= 0 => 'Allotment out',
      Phase.closed when f.allot.compareTo(t) >= 0 => 'Allotment ${near(f.allot)}',
      Phase.closed => 'Lists ${near(f.list)}',
    };
  }

  /// How many times over an investor's part is subscribed, like 239x or 26.5x. Null when there is no such part, or no figure yet.
  String? times(String who) {
    final n = facts.bids[who]?.times;
    return n == null ? null : '${n.toStringAsFixed(n >= 100 ? 0 : n >= 10 ? 1 : 2)}x';
  }

  /// Big investors want far more than there is for them.
  bool get hot => (facts.bids['qib']?.times ?? 0) > 50;

  /// The line under the name.
  String get when => done ? 'Applied. $next' : next;

  /// The registrar can be asked, or is about to say.
  bool get due => facts.allot.compareTo(today()) <= 0;

  /// The moment of the allotment. Results mostly come in the evening, so that is taken where only the day is known.
  DateTime get announced {
    final t = facts.outAt ?? facts.allot;
    return DateTime.parse(t.length > 10 ? '${t.substring(0, 16)}:00Z' : '${t}T20:00:00Z');
  }

  /// Announced in the last 24 hours.
  bool get fresh => india().difference(announced) < const Duration(hours: 24);
}

/// Everything the server sent.
class Figures {
  Figures(this.at, this.all);

  /// [j] is data.json, and [past] is listed.json with the IPOs listed before today. Their prices are in data.json, because only
  /// those change during the day. Throws a [FormatException] when data.json makes no sense. One odd IPO does not spoil the rest.
  factory Figures.read(Object? j, [List<Object?> past = const []]) {
    if (j is! Map<String, dynamic> || j['at'] is! String || j['ipos'] is! List) throw const FormatException('not the figures');
    final all = <Facts>[];
    void add(Object? x) {
      try {
        all.add(Facts.of(x as Map<String, dynamic>));
      } catch (_) {/* a new kind of record, or a broken one */}
    }

    (j['ipos'] as List).forEach(add);
    if (all.isEmpty && (j['ipos'] as List).isNotEmpty) throw const FormatException('no IPO makes sense');
    hour(j['at'] as String);
    if (j['past'] case {'now': final Map prices, 'gone': final List gone}) {
      final here = {for (final f in all) f.id}, off = gone.toSet();
      for (final x in past) {
        if (x case {'id': final int id, 'listed': num _} when !here.contains(id)) {
          final now = prices['$id'];
          add({...x as Map<String, dynamic>, if (now is List && now.length == 2) ...{'now': now[0], 'nowAt': now[1]}, 'gone': off.contains(id)});
        }
      }
    }
    return Figures(j['at'] as String, all);
  }

  /// Which listed.json belongs to these figures.
  static String? version(Object? j) => j is Map && j['past'] is Map ? j['past']['v'] as String? : null;

  final String at;
  final List<Facts> all;

  /// Bidding hours, yet the figures are over 90 minutes old. Or older than a day at any time.
  bool get old {
    final n = india(), age = n.difference(DateTime.parse('${at.substring(0, 16)}:00Z')).inSeconds / 60;
    return age > 1500 || (n.weekday < 6 && n.hour >= 11 && n.hour < 18 && age > 90);
  }
}
