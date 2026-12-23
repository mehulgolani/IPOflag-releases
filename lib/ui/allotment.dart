import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';
import '../core/lists.dart';
import '../core/when.dart';
import 'check.dart';
import 'details.dart';
import 'filter.dart';
import 'look.dart';
import 'pans.dart';
import 'parts.dart';
import 'scope.dart';
import 'shell.dart';

/// Fills itself: an IPO is here from the moment its registrar has published the result until it lists.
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
        if (recent.isEmpty && earlier.isEmpty)
          Panel(title: only(app) == 'Nothing chosen' ? nothing : 'No allotment announced right now', children: const [])
        else ...[
          _group(context, 'Recent', 'Last 24 hours', recent),
          if (earlier.isNotEmpty) _group(context, 'Earlier', '${earlier.length} IPO${earlier.length == 1 ? '' : 's'}', earlier),
        ],
        const Small('An IPO appears here by itself as soon as its registrar publishes the result, often late in the evening.'),
        Lead(people == 0 ? 'Save PANs for faster checking' : 'Saved PANs, $people', onTap: () => openPans(context)),
      ],
    );
  }

  Widget _group(BuildContext context, String title, String side, List<Ipo> all) => Panel(title: title, side: side, children: [
        const SizedBox(height: 12),
        for (final (i, x) in all.indexed) _row(context, x, i == 0),
        if (all.isEmpty) Text('Nothing new in the last 24 hours.', style: txt(14, 20, color: Look.of(context).dim)),
      ]);

  /// The time, or only the day when that is all that is known.
  static String _when(Ipo x) => (x.facts.outAt?.length ?? 0) > 10 ? '${x.facts.outAt!.startsWith(today()) ? 'today, ' : ''}${stamp(x.facts.outAt!)}' : day(x.facts.allot);

  Widget _row(BuildContext context, Ipo x, bool first) {
    final l = Look.of(context);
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
                    Text(x.name, style: txt(16, 20, w: 500, color: l.ink)),
                    Text('${x.facts.type}, ${_when(x)}${x.done ? ', applied' : ''}', style: txt(12, 18, color: l.dim)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        if (x.facts.check != null)
          Tap(
            radius: 22,
            label: 'Check ${x.name} allotment',
            onTap: () => openCheck(context, x),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.only(left: 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                decoration: BoxDecoration(color: l.ownSoft, borderRadius: BorderRadius.circular(18)),
                child: Text('Check', style: txt(14, 20, w: 600, color: l.ownInk)),
              ),
            ),
          ),
      ]),
    );
  }
}
