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
    final out = allotments(app.ipos).out;
    final people = app.people.length;
    return MainPage(
      scroll: scroll,
      bar: const MainBar('Allotment', end: Funnel()),
      children: [
        if (out.isNotEmpty)
          Panel(title: 'Announced', side: '${out.length} IPO${out.length == 1 ? '' : 's'}', children: [
            const SizedBox(height: 12),
            for (final (i, x) in out.indexed) _row(context, x, i == 0),
          ])
        else
          Panel(title: only(app) == 'Nothing chosen' ? nothing : 'No allotment announced right now', children: const []),
        const Small('An IPO appears here by itself as soon as its registrar publishes the result, often late in the evening.'),
        Lead(people == 0 ? 'Save PANs for faster checking' : 'Saved PANs, $people', onTap: () => openPans(context)),
      ],
    );
  }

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
                    Text('${x.facts.type}, ${day(x.facts.allot)}${x.done ? ', applied' : ''}', style: txt(12, 18, color: l.dim)),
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
