import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';
import '../core/lists.dart';
import '../core/when.dart';
import 'check.dart';
import 'details.dart';
import 'empty.dart';
import 'filter.dart';
import 'icons.dart';
import 'look.dart';
import 'pans.dart';
import 'parts.dart';
import 'scope.dart';
import 'shell.dart';

/// Fills itself: an IPO is here from the moment its registrar has published the result until a week after it lists.
class AllotmentTab extends StatelessWidget {
  const AllotmentTab(this.scroll, {super.key});
  final ScrollController scroll;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final (:recent, :earlier) = announced(app.ipos, known: (x) => app.people.any((p) => app.result(x.id, p.pan) != null));
    final people = app.people.length;
    return MainPage(
      scroll: scroll,
      bar: const MainBar('Allotment', end: Funnel()),
      children: [
        const _Find(),
        if (recent.isEmpty && earlier.isEmpty)
          only(app) == 'Nothing chosen'
              ? Empty('Nothing chosen', text: nothing, sign: Sign.filter, action: 'Open filter', onTap: () => openFilter(context))
              : const Empty('No allotment out right now', text: _late, sign: Sign.tick)
        else ...[
          _group(context, 'Recent', 'Last 24 hours', recent),
          if (earlier.isNotEmpty) _group(context, 'Earlier', '${earlier.length} IPO${earlier.length == 1 ? '' : 's'}', earlier),
        ],
        if (recent.isNotEmpty || earlier.isNotEmpty) const Small(_late),
        Lead(people == 0 ? 'Save PANs for faster checking' : 'Saved PANs, $people', onTap: () => openPans(context)),
      ],
    );
  }

  static const _late = 'An IPO appears here by itself as soon as its registrar publishes the result, often late in the evening. It stays for a week after listing. Search finds older ones.';

  Widget _group(BuildContext context, String title, String side, List<Ipo> all) => Panel(title: title, side: side, children: [
        const SizedBox(height: 12),
        for (final (i, x) in all.indexed) _Row(x, _when(x), first: i == 0),
        if (all.isEmpty) Text('Nothing new in the last 24 hours.', style: txt(14, 20, color: Look.of(context).dim)),
      ]);

  /// The time, or only the day when that is all that is known.
  static String _when(Ipo x) => (x.facts.outAt?.length ?? 0) > 10 ? '${x.facts.outAt!.startsWith(today()) ? 'today, ' : ''}${stamp(x.facts.outAt!)}' : day(x.facts.allot);

}

/// One IPO with a button to check it. What is known already stands in its place, also when the registrar has taken it down.
class _Row extends StatelessWidget {
  const _Row(this.ipo, this.when, {this.first = false});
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

/// Looks like a field to type in, and leads to the page with one.
class _Find extends StatelessWidget {
  const _Find();
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Tap(
      radius: 25,
      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SearchPage())),
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(color: l.card, borderRadius: BorderRadius.circular(25), border: Border.all(color: l.rim)),
        child: Row(children: [Draw(Sign.look, size: 20, color: l.mid), const SizedBox(width: 12), Expanded(child: Text('Search past IPOs', style: txt(14, 20, color: l.dim)))]),
      ),
    );
  }
}

/// Every allotment of the last six months, by name.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context), wide = MediaQuery.sizeOf(context).width, side = (wide < 375 ? 12.0 : 20.0) + (wide > 560 ? (wide - 560) / 2 : 0);
    final all = search(app.all, _text.text);
    OutlineInputBorder edge(Color c, double w) => OutlineInputBorder(borderRadius: BorderRadius.circular(25), borderSide: BorderSide(color: c, width: w));
    return Scaffold(
      body: Column(children: [
        const TopBar('Search allotments'),
        Padding(
          padding: EdgeInsets.fromLTRB(side, 16, side, 12),
          child: Semantics(
            label: 'Name of the IPO',
            child: TextField(
              controller: _text,
              autofocus: true,
              autocorrect: false,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              style: txt(16, 24, w: 500, color: l.ink),
              decoration: InputDecoration(
                hintText: 'Name of the IPO',
                hintStyle: txt(16, 24, color: l.dim),
                filled: true,
                fillColor: l.card,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                prefixIcon: Padding(padding: const EdgeInsets.only(left: 18, right: 10), child: Draw(Sign.look, size: 20, color: l.mid)),
                prefixIconConstraints: const BoxConstraints(),
                suffixIcon: _text.text.isEmpty ? null : Tap(radius: 22, onTap: () => setState(_text.clear), child: Padding(padding: const EdgeInsets.fromLTRB(10, 12, 18, 12), child: Text('Clear', style: txt(14, 20, w: 500, color: l.own)))),
                suffixIconConstraints: const BoxConstraints(),
                enabledBorder: edge(l.rim, 1),
                focusedBorder: edge(l.own, 2),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.fromLTRB(side, 4, side, 24 + MediaQuery.paddingOf(context).bottom),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: all.length + 1,
            itemBuilder: (context, i) {
              if (i == all.length) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
                  child: Small(all.isEmpty
                      ? 'No allotment with this name in the last six months.'
                      : 'Registrars take results down some time after the listing. Results you check here stay on this phone.'),
                );
              }
              final x = all[i], line = BorderSide(color: l.rim), one = all.length == 1;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: l.card,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(i == 0 ? 20 : 0), bottom: Radius.circular(i == all.length - 1 ? 20 : 0)),
                ),
                foregroundDecoration: one ? BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.fromBorderSide(line)) : null,
                child: _Row(x, x.phase == Phase.listed ? 'listed ${day(x.facts.list)}' : 'allotted ${day(x.facts.allot)}', first: i == 0),
              );
            },
          ),
        ),
      ]),
    );
  }
}
