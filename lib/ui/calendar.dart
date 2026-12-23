import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';
import '../core/lists.dart';
import '../core/when.dart';
import 'details.dart';
import 'filter.dart';
import 'look.dart';
import 'parts.dart';
import 'scope.dart';
import 'shell.dart';

/// All coming days, as a timeline or day by day.
class CalendarTab extends StatelessWidget {
  const CalendarTab(this.scroll, {super.key});
  final ScrollController scroll;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context), ipos = app.ipos.toList();
    final none = Padding(padding: const EdgeInsets.symmetric(vertical: 40), child: Text(only(app) == 'Nothing chosen' ? nothing : 'No dates coming up.', style: txt(16, 22, color: l.ink)));
    final days = app.timeline ? const <String, Map<Happens, List<Ipo>>>{} : diary(ipos);
    return MainPage(
      scroll: scroll,
      bar: const MainBar('Calendar', end: Funnel()),
      children: [
        if (Picked.needed(app)) const Picked(),
        Choice(const {true: 'Timeline', false: 'By day'}, app.timeline, (v) => app.timeline = v, back: l.line),
        if (app.timeline ? ipos.isEmpty : days.isEmpty) none else if (app.timeline) _Timeline(lanes(ipos)) else for (final MapEntry(:key, :value) in days.entries) _Day(key, value),
        const Small('Dates can still change.'),
      ],
    );
  }
}

/// One bar per IPO: bidding days, then allotment and listing. The names stay in view while the days move sideways.
class _Timeline extends StatefulWidget {
  const _Timeline(this.all);
  final List<Ipo> all;
  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline> {
  static const day1 = 34.0;
  ScrollController? _side;

  @override
  void dispose() {
    _side?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), t = today(), all = widget.all, scale = MediaQuery.textScalerOf(context);
    final from = all.map((x) => x.facts.open).followedBy([t]).reduce((a, b) => a.compareTo(b) < 0 ? a : b);
    final to = all.map((x) => x.facts.list).followedBy([t]).reduce((a, b) => a.compareTo(b) > 0 ? a : b);
    final n = days(from, to) + 1 < 12 ? 12 : days(from, to) + 1;
    double x(String d) => days(from, d) * day1;
    final side = _side ??= ScrollController(initialScrollOffset: (x(t) - day1).clamp(0, double.infinity));
    final head = scale.scale(34) + 22, name = scale.scale(20), high = name + 42;

    Widget key(Widget sign, String word) => Row(mainAxisSize: MainAxisSize.min, children: [sign, const SizedBox(width: 6), Text(word, style: txt(12, 20, color: l.dim))]);
    final allot = Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: l.card, border: Border.all(color: l.mid, width: 3)));
    final list = Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: l.mid));

    Widget lane(Ipo i) {
      final f = i.facts, y = name + 18;
      return Semantics(
        button: true,
        label: '${i.name}, ${i.level.word}. Bidding ${span(f.open, f.close)}, allotment ${day(f.allot)}, listing ${day(f.list)}',
        excludeSemantics: true,
        onTap: () => openIpo(context, i.id),
        child: InkWell(
          onTap: () => openIpo(context, i.id),
          child: Container(
            height: high,
            width: n * day1,
            decoration: BoxDecoration(border: Border(top: BorderSide(color: l.line))),
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(left: x(f.close) + day1 / 2, width: x(f.list) - x(f.close), top: y + 5, height: 2, child: ColoredBox(color: l.track)),
              Positioned(
                left: x(f.open) + 4,
                width: x(f.close) - x(f.open) + day1 - 8,
                top: y,
                height: 12,
                child: DecoratedBox(decoration: BoxDecoration(color: Look.bar(i.level), borderRadius: BorderRadius.circular(6))),
              ),
              Positioned(left: x(f.allot) + day1 / 2 - 6, top: y, child: allot),
              Positioned(left: x(f.list) + day1 / 2 - 6, top: y, child: list),
              AnimatedBuilder(
                animation: side,
                builder: (_, child) => Positioned(left: side.hasClients ? side.offset.clamp(0, double.infinity) : side.initialScrollOffset, top: 8, child: child!),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text.rich(
                    TextSpan(text: i.name, style: txt(14, 20, w: 500, color: l.ink), children: [TextSpan(text: '   GMP ${i.pct}', style: txt(12, 20, color: l.dim))]),
                    softWrap: false,
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
        child: ExcludeSemantics(
          child: Wrap(spacing: 16, runSpacing: 6, children: [
            key(Container(width: 22, height: 12, decoration: BoxDecoration(color: const Color(0xFF9A9EA5), borderRadius: BorderRadius.circular(6))), 'Apply'),
            key(allot, 'Allotment'),
            key(list, 'Listing'),
          ]),
        ),
      ),
      Material(
        color: l.card,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          controller: side,
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          child: SizedBox(
            width: n * day1,
            child: Stack(children: [
              Positioned(left: x(t), top: head - 4, bottom: 0, width: day1, child: ColoredBox(color: l.soft)),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ExcludeSemantics(
                  child: SizedBox(
                    height: head,
                    child: Row(children: [
                      for (var k = 0; k < n; k++)
                        if (plus(from, k) case final d)
                          SizedBox(
                            width: day1,
                            child: Column(children: [
                              const SizedBox(height: 12),
                              Text(k == 0 || d.endsWith('-01') ? month(d) : weekday(d)[0], maxLines: 1, softWrap: false, overflow: TextOverflow.visible, style: txt(11, 17, color: l.dim)),
                              Container(
                                width: 26,
                                alignment: Alignment.center,
                                decoration: d == t ? BoxDecoration(color: l.own, borderRadius: BorderRadius.circular(9)) : null,
                                child: Text('${at(d).day}', maxLines: 1, softWrap: false, overflow: TextOverflow.visible, style: txt(13, 17, w: 500, color: d == t ? l.onOwn : weekend(d) ? l.dim : l.ink)),
                              ),
                            ]),
                          ),
                    ]),
                  ),
                ),
                for (final i in all) lane(i),
                const SizedBox(height: 10),
              ]),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// One day with everything that happens on it.
class _Day extends StatelessWidget {
  const _Day(this.date, this.what);
  final String date;
  final Map<Happens, List<Ipo>> what;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), now = date == today(), late = now && tooLate();
    String word(Happens h) => switch (h) { Happens.closes => late ? 'Closed' : 'Closes', Happens.opens => 'Opens', Happens.allotment => 'Allotment', Happens.lists => 'Lists' };
    return Panel(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(76),
          child: Semantics(
            header: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (now)
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                  decoration: BoxDecoration(color: l.ownSoft, borderRadius: BorderRadius.circular(11)),
                  child: Text('Today', style: txt(12, 18, w: 600, color: l.ownInk)),
                ),
              Text('${at(date).day}', style: txt(28, 32, w: 600, color: l.ink, track: -.03)),
              Text('${month(date)}, ${weekday(date)}', style: txt(13, 18, w: 500, color: l.dim)),
            ]),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, MapEntry(:key, :value)) in what.entries.indexed) ...[
              if (i > 0) const SizedBox(height: 10),
              if (key == Happens.closes && now && !late)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
                  decoration: BoxDecoration(color: l.badSoft, borderRadius: BorderRadius.circular(12)),
                  child: Text(word(key), style: txt(12, 20, w: 600, color: l.bad)),
                )
              else
                Text(word(key), style: txt(12, 20, color: l.dim)),
              for (final x in value)
                Tap(
                  radius: 10,
                  label: '${x.name}, ${x.level.word}, GMP ${x.pct}',
                  onTap: () => openIpo(context, x.id),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Row(children: [
                      Expanded(child: Text(x.name, style: txt(14, 20, w: 500, color: l.ink))),
                      const SizedBox(width: 9),
                      Text(x.pct, style: txt(13, 20, w: 600, color: l.tone(x.level))),
                      const SizedBox(width: 9),
                      Bars(x.level, width: 14),
                    ]),
                  ),
                ),
            ],
          ]),
        ),
      ]),
    ]);
  }
}
