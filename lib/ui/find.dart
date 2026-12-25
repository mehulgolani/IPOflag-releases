import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';
import '../core/lists.dart';
import '../core/when.dart';
import 'allotment.dart';
import 'details.dart';
import 'icons.dart';
import 'look.dart';
import 'parts.dart';
import 'scope.dart';

/// Looks like a field to type in, and opens the sheet with one.
class FindBar extends StatelessWidget {
  const FindBar(this.hint, {super.key, this.allotments = false, this.top = false});
  final String hint;

  /// Looks for allotments only, or for every IPO.
  final bool allotments;

  /// In the header, which has colours of its own.
  final bool top;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Tap(
      radius: 25,
      onTap: () => showSheet(context, tall: true, (_) => SearchSheet(allotments: allotments)),
      child: Container(
        constraints: BoxConstraints(minHeight: top ? 42 : 50),
        padding: EdgeInsets.symmetric(horizontal: top ? 15 : 18),
        decoration: BoxDecoration(color: top ? l.countOff : l.card, borderRadius: BorderRadius.circular(25), border: top ? null : Border.all(color: l.rim)),
        child: Row(children: [Draw(Sign.look, size: 20, color: top ? l.onTopDim : l.mid), const SizedBox(width: 12), Expanded(child: Text(hint, style: txt(14, 20, color: top ? l.onTopDim : l.dim)))]),
      ),
    );
  }
}

/// Every IPO of today and of the last six months by name, or only those with an allotment. The list follows every letter.
class SearchSheet extends StatefulWidget {
  const SearchSheet({super.key, this.allotments = false});
  final bool allotments;
  @override
  State<SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<SearchSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context), side = MediaQuery.sizeOf(context).width < 375 ? 12.0 : 20.0;
    final past = widget.allotments, all = past ? search(app.all, _text.text) : named(app.all, _text.text);
    OutlineInputBorder edge(Color c, double w) => OutlineInputBorder(borderRadius: BorderRadius.circular(25), borderSide: BorderSide(color: c, width: w));
    return Column(children: [
      Padding(
        padding: EdgeInsets.fromLTRB(side, 16, side, 12),
        child: Row(children: [
          Expanded(
            child: Semantics(
              label: 'Name of the IPO',
              child: TextField(
                controller: _text,
                autofocus: true,
                autocorrect: false,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(), // so that the keyboard is gone on the way back from an IPO
                style: txt(16, 24, w: 500, color: l.ink),
                decoration: InputDecoration(
                  hintText: past ? 'Search past IPOs' : 'Search any IPO',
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
          Tap(
            radius: 10,
            onTap: () => Navigator.pop(context),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(left: 12),
              child: Text('Close', style: txt(14, 20, w: 500, color: l.green ? l.own : l.mid)),
            ),
          ),
        ]),
      ),
      Expanded(
        child: ListView.builder(
          padding: EdgeInsets.fromLTRB(side, 4, side, 24 + MediaQuery.paddingOf(context).bottom + MediaQuery.viewInsetsOf(context).bottom),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: all.length + 1,
          itemBuilder: (context, i) {
            if (i == all.length) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
                child: Small(all.isEmpty
                    ? 'No ${past ? 'allotment' : 'IPO'} with this name in the last six months.'
                    : !past
                    ? 'All IPOs of the last six months and those coming up.'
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
              child: past ? AllotmentRow(x, x.phase == Phase.listed ? 'listed ${day(x.facts.list)}' : 'allotted ${day(x.facts.allot)}', first: i == 0) : _Row(x, first: i == 0),
            );
          },
        ),
      ),
    ]);
  }
}

/// One IPO: where it stands, and its GMP, or what it listed at.
class _Row extends StatelessWidget {
  const _Row(this.ipo, {this.first = false});
  final Ipo ipo;
  final bool first;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), x = ipo, listed = x.facts.listed, gain = listed == null ? null : x.gain(listed);
    return Tap(
      onTap: () => openIpo(context, x.id),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: first ? null : BoxDecoration(border: Border(top: BorderSide(color: l.line))),
        child: Row(children: [
          LogoBox(x.facts, size: 38, kind: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x.name, style: txt(14, 20, color: l.ink)),
              Text(x.when, style: txt(12, 18, color: l.dim)),
            ]),
          ),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(gain == null ? 'GMP' : 'Listing', style: txt(12, 18, color: l.dim)),
            Text(gain == null ? x.pct : percent(gain), style: txt(14, 20, w: 500, color: gain == null ? l.tone(x.level) : l.change(gain))),
          ]),
        ]),
      ),
    );
  }
}
