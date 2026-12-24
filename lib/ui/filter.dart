import 'package:material_ui/material_ui.dart';

import '../app/state.dart';
import '../core/lists.dart';
import 'icons.dart';
import 'look.dart';
import 'parts.dart';
import 'scope.dart';

/// One button for Mainboard, SME and the order. It has a mark while something is hidden or re-ordered.
const nothing = 'Choose Mainboard or SME in the filter to see IPOs.';

String only(AppState app) => switch ((app.kinds['Mainboard']!, app.kinds['SME']!)) {
      (true, true) => '',
      (true, false) => 'Mainboard only',
      (false, true) => 'SME only',
      _ => 'Nothing chosen',
    };

String _sorted(AppState app) => app.order == Order.rating ? '' : 'sorted by ${app.order == Order.gmp ? 'GMP' : app.order.word.toLowerCase()}';

/// The button in the header. Only the list of IPOs can be [sort]ed.
void openFilter(BuildContext context, {bool sort = false}) => showSheet(context, (_) => _Choices(sort));

class Funnel extends StatelessWidget {
  const Funnel({super.key, this.sort = false});
  final bool sort;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return SignButton(
      Sign.filter,
      label: 'Filter and sort',
      size: 21,
      color: Look.of(context).onTop,
      dot: only(app).isNotEmpty || sort && _sorted(app).isNotEmpty,
      onTap: () => openFilter(context, sort: sort),
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices(this.sort);
  final bool sort;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context);
    Widget set(List<(String, Widget?, bool, VoidCallback)> all, {bool one = false}) => Material(
          color: l.card,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (final (i, (name, end, on, tap)) in all.indexed)
              Semantics(
                checked: on,
                inMutuallyExclusiveGroup: one,
                child: InkWell(
                  onTap: tap,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    constraints: const BoxConstraints(minHeight: 48),
                    decoration: i == 0 ? null : BoxDecoration(border: Border(top: BorderSide(color: l.line))),
                    child: Row(children: [Expanded(child: Text(name, style: txt(16, 20, w: 500, color: l.ink))), ?end]),
                  ),
                ),
              ),
          ]),
        );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SheetHead('Show'),
      set([
        for (final MapEntry(:key, :value) in app.kinds.entries) (key, Tick(value), value, () => app.toggleKind(key)),
      ]),
      if (sort) ...[
        Padding(padding: const EdgeInsets.only(top: 20, bottom: 8), child: Semantics(header: true, child: Text('Sort by', style: txt(14, 20, w: 500, color: l.mid)))),
        set(one: true, [
          for (final o in Order.values) (o.word, o == app.order ? Draw(Sign.yes, color: l.own) : null, o == app.order, () => app.order = o),
        ]),
      ],
    ]);
  }
}
