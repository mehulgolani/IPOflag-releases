/// The notifications inside the app: a new IPO, and an allotment that is out. Rules.java tells the same from the phone.
library;

import 'ipo.dart';
import 'when.dart' as when;

/// One notification. Its [key] stays the same, so that it is new only once. [at] is India time, and only the day counts when the
/// [hour] is not known.
typedef Note = ({String key, DateTime at, bool hour, bool out, Ipo ipo});

extension Words on Note {
  String get day => when.dayOf(at);
  String get title => out ? '${ipo.name} allotment is out' : 'New IPO: ${ipo.name}';
  String get text => out ? 'Tap to check if you got shares.' : '${ipo.facts.type}, bidding ${when.span(ipo.facts.open, ipo.facts.close)}.';

  /// Not older than a day, and so worth a banner.
  bool get late => when.india().difference(at) < const Duration(hours: 24);
}

/// Those of the last seven days, the newest first.
List<Note> notes(Iterable<Ipo> all) {
  final from = when.plus(when.today(), -6), now = when.india();
  final list = <Note>[
    for (final x in all) ...[
      if (x.facts.newAt case final t?) (key: '${x.id}-new', at: DateTime.parse('${t.substring(0, 16)}:00Z'), hour: true, out: false, ipo: x),
      if (x.facts.out && x.due) (key: '${x.id}-out', at: x.announced.isAfter(now) ? now : x.announced, hour: (x.facts.outAt?.length ?? 0) > 10, out: true, ipo: x),
    ],
  ].where((n) => n.day.compareTo(from) >= 0).toList();
  return list..sort((a, b) => switch (b.at.compareTo(a.at)) { 0 => a.ipo.name.toLowerCase().compareTo(b.ipo.name.toLowerCase()), final c => c });
}
