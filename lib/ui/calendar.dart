import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';
import '../core/lists.dart';
import '../core/when.dart';
import 'details.dart';
import 'empty.dart';
import 'filter.dart';
import 'icons.dart';
import 'look.dart';
import 'parts.dart';
import 'scope.dart';
import 'shell.dart';

/// All days, as a timeline or as the events of one day. Both are about the same day, which the person can pick.
class CalendarTab extends StatefulWidget {
  const CalendarTab(this.scroll, {super.key});
  final ScrollController scroll;
  @override
  State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  /// Null is today, also after midnight.
  String? _day;
  void _pick(String d) => setState(() => _day = d == today() ? null : d);

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context), ipos = current(app.ipos).toList(), chosen = _day ?? today();
    final days = diary(ipos, past: true);
    return MainPage(
      scroll: widget.scroll,
      bar: const MainBar('Calendar', end: Funnel()),
      children: [
        Choice(const {true: 'Timeline', false: 'IPO events'}, app.timeline, (v) => app.timeline = v, back: l.green ? l.card : l.line),
        if (ipos.isEmpty)
          only(app) == 'Nothing chosen'
              ? Empty('Nothing chosen', text: nothing, sign: Sign.filter, action: 'Open filter', onTap: () => openFilter(context))
              : const Empty('No dates coming up', text: 'The days of a new IPO show up here by themselves.')
        else if (app.timeline) ...[
          _Brief(chosen, days[chosen] ?? const {}, () => app.timeline = false),
          _Timeline(lanes(ipos), chosen, _pick),
          const Small('Tap a date to move the line. Dates can still change.'),
        ] else ...[
          _Week(chosen, days, _pick),
          _Events(chosen, days, _pick),
          const Small('Dates can still change.'),
        ],
      ],
    );
  }
}

/// Today, Thu 24 Dec
String _named(String d) => '${d == today() ? 'Today, ' : ''}${weekday(d)} ${day(d)}';

/// The picked day in a few words, which lead to its events.
class _Brief extends StatelessWidget {
  const _Brief(this.date, this.what, this.onTap);
  final String date;
  final Map<Happens, List<Ipo>> what;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final words = [
      for (final MapEntry(:key, :value) in what.entries) '${value.length} ${switch (key) { Happens.closes => 'closing', Happens.opens => 'opening', Happens.allotment => 'allotment', Happens.lists => 'listing' }}',
    ];
    return Material(
      color: l.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: l.rim)),
      clipBehavior: Clip.antiAlias,
      child: Tap(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_named(date), style: txt(16, 20, w: 500, color: l.ink)),
                Text(words.isEmpty ? 'Nothing on this day' : words.join(', '), style: txt(12, 18, color: l.dim)),
              ]),
            ),
            const SizedBox(width: 12),
            Text('See events', style: txt(14, 20, w: 500, color: l.own)),
            const SizedBox(width: 4),
            Draw(Sign.next, color: l.own),
          ]),
        ),
      ),
    );
  }
}

/// One bar per IPO: bidding days, then allotment and listing. The names stay in view while the days move sideways.
class _Timeline extends StatefulWidget {
  const _Timeline(this.all, this.chosen, this.onPick);
  final List<Ipo> all;
  final String chosen;
  final ValueChanged<String> onPick;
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
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, room) => _build(context, room.maxWidth));

  Widget _build(BuildContext context, double wide) {
    final l = Look.of(context), t = today(), all = widget.all, scale = MediaQuery.textScalerOf(context);
    final from = all.map((x) => x.facts.open).followedBy([t]).reduce((a, b) => a.compareTo(b) < 0 ? a : b);
    final to = all.map((x) => x.facts.list).followedBy([t]).reduce((a, b) => a.compareTo(b) > 0 ? a : b);
    final n = days(from, to) + 1 < 12 ? 12 : days(from, to) + 1;
    double x(String d) => days(from, d) * day1;
    // Today near the left edge, but not past the last day: the names would stand too far to the right
    final end = n * day1 > wide ? n * day1 - wide : 0.0;
    final side = _side ??= ScrollController(initialScrollOffset: (x(t) - day1).clamp(0, end));
    final head = scale.scale(34) + 22, name = scale.scale(20), high = name + 42;

    Widget key(Widget sign, String word) => Row(mainAxisSize: MainAxisSize.min, children: [sign, const SizedBox(width: 6), Text(word, style: txt(12, 20, color: l.dim))]);
    final allot = Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: l.card, border: Border.all(color: l.mark, width: 3)));
    final list = Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: l.mark));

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
                child: DecoratedBox(decoration: BoxDecoration(color: l.bar(i.level), borderRadius: BorderRadius.circular(6))),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: l.rim)),
        clipBehavior: Clip.antiAlias,
        // A mouse can pull the days too, which it can't by itself
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
          child: SingleChildScrollView(
            controller: side,
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            child: SizedBox(
              width: n * day1,
              child: Stack(children: [
                AnimatedPositioned(duration: const Duration(milliseconds: 200), curve: Curves.easeOut, left: x(widget.chosen), top: head, bottom: 0, width: day1, child: ColoredBox(key: const Key('band'), color: l.green ? l.chip.withValues(alpha: .5) : l.chip)),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    height: head,
                    child: Row(children: [
                      for (var k = 0; k < n; k++)
                        if (plus(from, k) case final d)
                          Semantics(
                            button: true,
                            selected: d == widget.chosen,
                            label: _named(d),
                            excludeSemantics: true,
                            onTap: () => widget.onPick(d),
                            child: InkWell(
                              onTap: () => widget.onPick(d),
                              child: SizedBox(
                                width: day1,
                                height: head,
                                child: Column(children: [
                                  const SizedBox(height: 12),
                                  Text(k == 0 || d.endsWith('-01') ? month(d) : weekday(d)[0], maxLines: 1, softWrap: false, overflow: TextOverflow.visible, style: txt(12, 17, color: l.dim)),
                                  Container(
                                    width: 28,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: d == widget.chosen ? l.own : null,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    foregroundDecoration: d == t && d != widget.chosen ? BoxDecoration(border: Border.all(color: l.own, width: 1.5), borderRadius: BorderRadius.circular(10)) : null,
                                    child: Text(
                                      '${at(d).day}',
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.visible,
                                      style: txt(14, 20, w: 500, color: d == widget.chosen ? l.onOwn : d == t ? l.own : weekend(d) ? l.dim : l.ink),
                                    ),
                                  ),
                                ]),
                              ),
                            ),
                          ),
                    ]),
                  ),
                  for (final i in all) lane(i),
                  const SizedBox(height: 10),
                ]),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// One week, with a dot under each day on which something happens.
class _Week extends StatefulWidget {
  const _Week(this.chosen, this.days, this.onPick);
  final String chosen;
  final Map<String, Object> days;
  final ValueChanged<String> onPick;
  @override
  State<_Week> createState() => _WeekState();
}

class _WeekState extends State<_Week> {
  late String _from = sunday(widget.chosen);

  @override
  void didUpdateWidget(_Week old) {
    super.didUpdateWidget(old);
    if (old.chosen != widget.chosen) _from = sunday(widget.chosen);
  }

  /// To the week before or after, as long as there is something in that direction.
  bool _more(int to) {
    final all = [...widget.days.keys, today()];
    return to < 0 ? all.any((d) => d.compareTo(_from) < 0) : all.any((d) => d.compareTo(plus(_from, 6)) > 0);
  }

  void _move(int to) => _more(to) ? setState(() => _from = plus(_from, 7 * to)) : null;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), t = today();
    Widget arrow(int to, String label) => Opacity(
          opacity: _more(to) ? 1 : .25,
          child: SignButton(to < 0 ? Sign.back : Sign.next, label: label, size: to < 0 ? 20 : 17, color: l.own, onTap: () => _move(to)),
        );
    return GestureDetector(
      onHorizontalDragEnd: (d) => (d.primaryVelocity ?? 0).abs() > 150 ? _move(d.primaryVelocity! > 0 ? -1 : 1) : null,
      child: Panel(padding: const EdgeInsets.fromLTRB(16, 8, 16, 14), children: [
        Row(children: [
          arrow(-1, 'Week before'),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Flexible(child: Text(monthOf(plus(_from, 3)), textAlign: TextAlign.center, style: txt(16, 22, w: 500, color: l.ink))),
              if (widget.chosen != t || _from != sunday(t))
                Tap(
                  radius: 22,
                  label: 'Back to today',
                  onTap: () {
                    widget.onPick(t);
                    setState(() => _from = sunday(t));
                  },
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.only(left: 10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: l.ownSoft, borderRadius: BorderRadius.circular(12)),
                      child: Text('Today', style: txt(12, 18, w: 500, color: l.ownInk)),
                    ),
                  ),
                ),
            ]),
          ),
          arrow(1, 'Next week'),
        ]),
        Container(height: 1, margin: const EdgeInsets.only(top: 4, bottom: 12), color: l.line),
        Row(children: [
          for (var k = 0; k < 7; k++)
            if (plus(_from, k) case final d)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: d == widget.chosen,
                  label: _named(d),
                  excludeSemantics: true,
                  onTap: () => widget.onPick(d),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => widget.onPick(d),
                    child: Column(children: [
                      FittedBox(fit: BoxFit.scaleDown, child: Text(weekday(d), maxLines: 1, style: txt(12, 18, color: l.dim))),
                      const SizedBox(height: 4),
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: d == widget.chosen ? l.own : null,
                          border: d == t && d != widget.chosen ? Border.all(color: l.own, width: 1.5) : null,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('${at(d).day}', style: txt(16, 22, w: 500, color: d == widget.chosen ? l.onOwn : d == t ? l.own : weekend(d) ? l.dim : l.ink)),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(width: 5, height: 5, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.days.containsKey(d) ? l.own : Colors.transparent)),
                    ]),
                  ),
                ),
              ),
        ]),
      ]),
    );
  }
}

/// Everything that happens on one day, the closing IPOs first.
class _Events extends StatelessWidget {
  const _Events(this.date, this.days, this.onPick);
  final String date;
  final Map<String, Map<Happens, List<Ipo>>> days;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), t = today(), over = date.compareTo(t) < 0 || date == t && tooLate();
    final all = [for (final MapEntry(:key, :value) in (days[date] ?? const {}).entries) for (final x in value) (key, x)];
    final next = days.keys.where((d) => d.compareTo(date) > 0).firstOrNull;
    return Panel(
      title: _named(date),
      side: all.isEmpty ? null : '${all.length} event${all.length == 1 ? '' : 's'}',
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
      children: [
        const SizedBox(height: 8),
        if (all.isEmpty) ...[
          Text('No IPO events on this day.', style: txt(14, 20, color: l.dim)),
          if (next != null) Lead('Go to ${weekday(next)} ${day(next)}', onTap: () => onPick(next)) else const SizedBox(height: 10),
        ],
        for (final (i, (what, x)) in all.indexed)
          Tap(
            onTap: () => openIpo(context, x.id),
            child: Container(
              constraints: const BoxConstraints(minHeight: 66),
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: i == 0 ? null : BoxDecoration(border: Border(top: BorderSide(color: l.line))),
              child: Row(children: [
                LogoBox(x.facts),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(x.name, style: txt(14, 20, color: l.ink)),
                    Text('${x.facts.type}, ${span(x.facts.open, x.facts.close)}', style: txt(12, 18, color: l.dim)),
                  ]),
                ),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  _mark(l, what, over),
                  const SizedBox(height: 3),
                  Text('GMP ${x.pct}', semanticsLabel: '${x.level.word}, GMP ${x.pct}', style: txt(12, 18, w: 500, color: l.tone(x.level))),
                ]),
              ]),
            ),
          ),
      ],
    );
  }

  Widget _mark(Look l, Happens what, bool over) {
    final (word, back, ink) = switch (what) {
      Happens.closes => (over ? 'Closed' : 'Closing', l.badSoft, l.bad),
      Happens.opens => (over ? 'Opened' : 'Opening', l.goodSoft, l.goodInk),
      Happens.allotment => ('Allotment', l.ownSoft, l.ownInk),
      Happens.lists => (date.compareTo(today()) < 0 ? 'Listed' : 'Listing', l.soft, l.mid),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(9)),
      child: Text(word, style: txt(12, 18, w: 500, color: ink)),
    );
  }
}
