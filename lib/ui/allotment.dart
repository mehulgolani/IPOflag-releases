import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';
import '../core/lists.dart';
import '../core/when.dart';
import 'check.dart';
import 'details.dart';
import 'empty.dart';
import 'filter.dart';
import 'find.dart';
import 'icons.dart';
import 'look.dart';
import 'pans.dart';
import 'parts.dart';
import 'scope.dart';
import 'shell.dart';

/// Fills itself: an IPO is here from the moment its registrar has published the result, and stays for six months.
class AllotmentTab extends StatelessWidget {
  const AllotmentTab(this.scroll, {super.key});
  final ScrollController scroll;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final (:recent, :earlier) = announced(app.ipos);
    final people = app.people.length;
    return MainPage(
      scroll: scroll,
      bar: const MainBar('Allotment', end: Funnel()),
      children: [
        const FindBar('Search past IPOs', allotments: true),
        if (recent.isEmpty && earlier.isEmpty)
          only(app) == 'Nothing chosen'
              ? Empty('Nothing chosen', text: nothing, sign: Sign.filter, action: 'Open filter', onTap: () => openFilter(context))
              : const Empty('No allotment out right now', text: _late, sign: Sign.tick)
        else
          _group(context, 'Recent', 'Last 24 hours', recent),
        // Above the months, because nobody rolls to the end of those
        Lead(people == 0 ? 'Save PANs for faster checking' : 'Saved PANs, $people', onTap: () => openPans(context)),
        for (final MapEntry(key: month, value: all) in earlier.entries) _group(context, month, '${all.length} IPO${all.length == 1 ? '' : 's'}', all),
        if (recent.isNotEmpty || earlier.isNotEmpty) const Small(_late),
      ],
    );
  }

  static const _late = 'An IPO appears here by itself as soon as its registrar publishes the result, often late in the evening. Registrars take old results down.';

  Widget _group(BuildContext context, String title, String side, List<Ipo> all) => Panel(title: title, side: side, children: [
        const SizedBox(height: 12),
        for (final (i, x) in all.indexed) AllotmentRow(x, _when(x), first: i == 0),
        if (all.isEmpty) Text('Nothing new in the last 24 hours.', style: txt(14, 20, color: Look.of(context).dim)),
      ]);

  /// The time, or only the day when that is all that is known.
  static String _when(Ipo x) => (x.facts.outAt?.length ?? 0) > 10 ? '${x.facts.outAt!.startsWith(today()) ? 'today, ' : ''}${stamp(x.facts.outAt!)}' : day(x.facts.allot);

}

/// One IPO with a button to check it. What is known already stands in its place, also when the registrar has taken it down.
class AllotmentRow extends StatelessWidget {
  const AllotmentRow(this.ipo, this.when, {super.key, this.first = false});
  final Ipo ipo;
  final String when;
  final bool first;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), app = AppScope.of(context), x = ipo;
    final known = [for (final p in app.people) ?app.result(x.id, p.pan)], won = known.where((n) => n > 0).length;
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      decoration: first ? null : BoxDecoration(border: Border(top: BorderSide(color: l.line))),
      child: Row(children: [
        Expanded(
          child: Tap(
            onTap: () => openIpo(context, x.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                LogoBox(x.facts),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(x.name, style: txt(14, 20, color: l.ink)),
                    Text('${x.facts.type}, $when${x.done ? ', applied' : ''}', style: txt(12, 18, color: l.dim)),
                    if (known.isNotEmpty) Text('$won of ${known.length} allotted', style: txt(12, 18, w: 500, color: won > 0 ? l.good : l.mid)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        CheckButton(x),
      ]),
    );
  }
}

/// Asks the registrar, or shows what is known already.
class CheckButton extends StatelessWidget {
  const CheckButton(this.ipo, {super.key});
  final Ipo ipo;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), app = AppScope.of(context), x = ipo, none = !app.people.any((p) => app.result(x.id, p.pan) != null);
    if (x.facts.gone && none) return Padding(padding: const EdgeInsets.only(left: 12), child: Text('Taken down', style: txt(12, 18, color: l.dim)));
    if (x.facts.check == null) return const SizedBox();
    return Tap(
      radius: 22,
      label: '${none ? 'Check' : 'See'} ${x.name} allotment',
      onTap: () => openCheck(context, x),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        alignment: Alignment.center,
        padding: const EdgeInsets.only(left: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          decoration: BoxDecoration(color: l.ownSoft, borderRadius: BorderRadius.circular(18)),
          child: Text(none ? 'Check' : 'Result', style: txt(14, 20, w: 500, color: l.ownInk)),
        ),
      ),
    );
  }
}
