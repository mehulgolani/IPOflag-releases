import 'package:material_ui/material_ui.dart';

import '../app/state.dart';
import '../core/lists.dart';
import 'icons.dart';
import 'look.dart';
import 'parts.dart';
import 'scope.dart';

/// One button for Mainboard, SME and the order. Anything hidden or re-ordered is said on the page, so that no IPO goes
/// missing unnoticed.
const nothing = 'Choose Mainboard or SME in the filter to see IPOs.';

String only(AppState app) => switch ((app.kinds['Mainboard']!, app.kinds['SME']!)) {
      (true, true) => '',
      (true, false) => 'Mainboard only',
      (false, true) => 'SME only',
      _ => 'Nothing chosen',
    };

String _sorted(AppState app) => app.order == Order.rating ? '' : 'sorted by ${app.order == Order.gmp ? 'GMP' : app.order.word.toLowerCase()}';

/// The button in the header. Only the list of IPOs can be [sort]ed.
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
      dot: only(app).isNotEmpty || sort && _sorted(app).isNotEmpty,
      onTap: () => showSheet(context, (_) => _Choices(sort)),
    );
  }
}

/// Says what is hidden or re-ordered, with a way back. Nothing when everything is shown.
class Picked extends StatelessWidget {
  const Picked({super.key, this.sort = false});
  final bool sort;
  static bool needed(AppState app, {bool sort = false}) => only(app).isNotEmpty || sort && _sorted(app).isNotEmpty;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context);
    final text = [only(app), if (sort) _sorted(app)].where((t) => t.isNotEmpty).join(', ');
    return Row(children: [
      Expanded(child: Text('${text[0].toUpperCase()}${text.substring(1)}', style: txt(13, 20, color: l.mid))),
      Tap(
        radius: 10,
        onTap: () {
          app.save('kinds', {'Mainboard': true, 'SME': true});
          if (sort) app.order = Order.rating;
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(left: 16),
          child: Text('Reset', style: txt(13, 20, w: 600, color: l.own)),
        ),
      ),
    ]);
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
                    child: Row(children: [Expanded(child: Text(name, style: txt(15, 20, w: 500, color: l.ink))), ?end]),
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
        Padding(padding: const EdgeInsets.only(top: 20, bottom: 8), child: Semantics(header: true, child: Text('Sort by', style: txt(13, 18, w: 600, color: l.mid)))),
        set(one: true, [
          for (final o in Order.values) (o.word, o == app.order ? Draw(Sign.yes, color: l.own) : null, o == app.order, () => app.order = o),
        ]),
      ],
    ]);
  }
}
