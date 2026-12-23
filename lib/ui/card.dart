import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';
import '../core/when.dart';
import 'details.dart';
import 'icons.dart';
import 'look.dart';
import 'parts.dart';

/// One IPO in the list. A tap opens the rest of the figures in place.
class IpoCard extends StatelessWidget {
  const IpoCard(this.ipo, {super.key, required this.open, required this.onTap});
  final Ipo ipo;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), wide = MediaQuery.sizeOf(context).width, x = ipo;
    return Material(
      color: l.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: l.tone(x.level).withValues(alpha: .35))),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  LogoBox(x.facts, size: 40),
                  SizedBox(width: wide <= 350 ? 9 : 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(x.name, style: txt(14, 19, w: 600, color: l.ink, track: -.015)),
                      if (x.last && !x.done)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(color: l.badSoft, borderRadius: BorderRadius.circular(8)),
                          child: Text(x.when, style: txt(10, 13, w: 600, color: l.bad)),
                        )
                      else
                        Padding(padding: const EdgeInsets.only(top: 3), child: Text(x.when, style: txt(12, 17, color: l.dim))),
                    ]),
                  ),
                  SizedBox(width: wide <= 350 ? 9 : 12),
                  Tile(x),
                ]),
                const SizedBox(height: 14),
                _Facts(x),
                if (Differ.needed(x)) Padding(padding: const EdgeInsets.only(top: 10), child: Differ(x)),
              ]),
            ),
          ),
        ),
        if (open) _More(x),
      ]),
    );
  }
}

/// The days on the left as a line with three dots, and what it costs on the right.
class _Facts extends StatelessWidget {
  const _Facts(this.ipo);
  final Ipo ipo;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), f = ipo.facts, wide = MediaQuery.sizeOf(context).width;
    final high = MediaQuery.textScalerOf(context).scale(18) + 6, gap = wide <= 385 ? 6.0 : 8.0;
    final k = txt(11, 18, color: l.dim), v = txt(12, 18, w: 500, color: l.ink);
    Widget line(String name, String value, double gap) => SizedBox(
          height: high,
          child: MergeSemantics(
            child: Row(children: [Text(name, style: k, softWrap: false), SizedBox(width: gap), const Spacer(), Text(value, style: v, softWrap: false)]),
          ),
        );
    final days = IntrinsicWidth(
      child: Row(children: [
        CustomPaint(size: Size(9, high * 3), painter: _Dots(stages([(f.open, f.close), (f.allot, f.allot), (f.list, f.list)]), l.mark, l.track)),
        SizedBox(width: gap),
        Expanded(child: Column(children: [line('Apply', span(f.open, f.close), gap), line('Allotment', day(f.allot), gap), line('Listing', day(f.list), gap)])),
      ]),
    );
    final cost = IntrinsicWidth(
      child: Column(children: [
        line('You pay', rs(ipo.pay), wide <= 385 ? 6 : 10),
        line('Price', ipo.band, wide <= 385 ? 6 : 10),
        line(wide <= 350 ? 'Chance' : 'Retail chance', ipo.chance, wide <= 385 ? 6 : 10),
      ]),
    );
    // Side by side, or below each other when the phone's text is set very large.
    return Wrap(alignment: WrapAlignment.spaceBetween, spacing: wide <= 385 ? 8 : 12, runSpacing: 6, children: [days, cost]);
  }
}

/// How far an IPO is: each step is over, going on, or still to come, and the line to the next one is walked or not.
typedef Stage = ({bool done, bool on, bool go});
List<Stage> stages(List<(String, String)> steps) {
  final t = today();
  return [
    for (final (i, (from, to)) in steps.indexed)
      (done: to.compareTo(t) < 0, on: to.compareTo(t) >= 0 && from.compareTo(t) <= 0, go: i + 1 < steps.length && steps[i + 1].$1.compareTo(t) <= 0),
  ];
}

class _Dots extends CustomPainter {
  const _Dots(this.all, this.on, this.off);
  final List<Stage> all;
  final Color on, off;
  @override
  void paint(Canvas canvas, Size size) {
    final high = size.height / all.length;
    for (final (i, s) in all.indexed) {
      final at = Offset(4.5, high * (i + .5));
      if (i + 1 < all.length) canvas.drawRect(Rect.fromLTRB(3.75, at.dy + 6, 5.25, at.dy + high - 6), Paint()..color = s.go ? on : off);
      dot(canvas, at, 4.5, s, on, off, s.on ? 2.5 : 1.5);
    }
  }

  @override
  bool shouldRepaint(_Dots old) => !_same(old.all, all) || old.on != on || old.off != off;
  static bool _same(List<Stage> a, List<Stage> b) => a.length == b.length && a.indexed.every((x) => x.$2 == b[x.$1]);
}

void dot(Canvas canvas, Offset at, double r, Stage s, Color on, Color off, double line) => s.done
    ? canvas.drawCircle(at, r, Paint()..color = on)
    : canvas.drawCircle(
        at,
        r - line / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = line
          ..color = s.on ? on : off,
      );

/// The open part of a card.
class _More extends StatelessWidget {
  const _More(this.ipo);
  final Ipo ipo;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), x = ipo, f = x.facts;
    String times(String k) => f.bids[k] == null ? '–' : '${f.bids[k]!.times.toStringAsFixed(f.bids[k]!.times >= 100 ? 0 : 2)}x';
    final line = Container(height: 1, color: l.line), total = f.bids['total'];
    const gap = SizedBox(height: 18);
    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 0, 17, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        line,
        gap,
        Grid(flex: MediaQuery.sizeOf(context).width < 375 ? const [1, 1] : const [19, 20, 22], [
          Kv('Issue size', x.size),
          Kv('Minimum', '${inr(f.qty)} shares'),
          Kv('May list near', x.nearly),
          Kv('InvestorGain', f.gmp1 == null ? 'No GMP' : '${rs(f.gmp1!)} GMP'),
          Kv('Alphave', f.gmp2 == null ? 'No GMP' : '${rs(f.gmp2!)} GMP'),
          Kv('Type', f.type),
        ]),
        gap,
        line,
        gap,
        Small(f.subAt == null ? 'Subscription starts when bidding opens' : 'Subscription at ${stamp(f.subAt!)}'),
        if (f.subAt != null) ...[
          const SizedBox(height: 12),
          Grid(flex: const [1, 1, 1, 1], gap: 0, [
            for (final (k, name) in const [('total', 'Total'), ('qib', 'QIB'), ('hni', 'HNI'), ('retail', 'Retail')]) Kv(name, times(k), size: 13, w: 600),
          ]),
        ],
        if (x.phase == Phase.open && total != null && total.times < .9) const Small('Under 90% subscribed so far. If it closes below 90%, the IPO is usually cancelled and refunded.', top: 10),
        const SizedBox(height: 8),
        Tap(
          radius: 10,
          onTap: () => openIpo(context, x.id),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(children: [Expanded(child: Text('Full details', style: txt(14, 20, w: 600, color: l.own))), Draw(Sign.next, color: l.own)]),
          ),
        ),
        const SizedBox(height: 8),
        if (x.phase == Phase.open)
          Row(children: [Expanded(child: Applied(x, high: 46)), const SizedBox(width: 8), Bell(x, high: 46)])
        else if (x.phase == Phase.upcoming)
          Bell(x, wide: true, high: 46),
        if (x.last) const Small('Approve the UPI request by 5 pm today', top: 8, align: TextAlign.center),
      ]),
    );
  }
}
