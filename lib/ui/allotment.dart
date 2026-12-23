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

/// Fills itself: every IPO is here from the moment bidding closes until it lists.
class AllotmentTab extends StatelessWidget {
  const AllotmentTab(this.scroll, {super.key});
  final ScrollController scroll;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context);
    final (:out, :due, :coming) = allotments(app.ipos);
    final people = app.people.length;
    return MainPage(
      scroll: scroll,
      bar: const MainBar('Allotment', end: Funnel()),
      children: [
        if (Picked.needed(app)) const Picked(),
        for (final (name, list) in [('Out', out), ('Due, can be out any time', due), ('Coming up', coming)])
          if (list.isNotEmpty)
            Panel(title: name, children: [
              const SizedBox(height: 12),
              for (final (i, x) in list.indexed) _row(context, x, i == 0),
            ]),
        if (out.isEmpty && due.isEmpty && coming.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 40), child: Text(only(app) == 'Nothing chosen' ? nothing : 'No allotments right now.', style: txt(16, 22, color: l.ink))),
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
                    Text('${x.facts.type}, ${day(x.facts.allot)}', style: txt(12, 18, color: l.dim)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        if (x.due && x.facts.check != null)
          Tap(
            radius: 10,
            label: 'Check ${x.name} allotment',
            onTap: () => openCheck(context, x),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.only(left: 12),
              child: Text('Check', style: txt(14, 20, w: 600, color: l.own)),
            ),
          ),
      ]),
    );
  }
}
