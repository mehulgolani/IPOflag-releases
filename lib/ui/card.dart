import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';
import '../core/when.dart';
import 'ask.dart';
import 'details.dart';
import 'icons.dart';
import 'look.dart';
import 'parts.dart';
import 'scope.dart';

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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: l.rim)),
      clipBehavior: Clip.antiAlias,
      child: Fire.on(x, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            onTap: onTap,
            hoverColor: Colors.transparent, // a mouse would turn only this part of an open card grey
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  LogoBox(x.facts, size: 38, kind: true),
                  SizedBox(width: wide <= 350 ? 9 : 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(x.name, style: txt(14, 19, w: 500, color: l.ink)),
                      Status(x),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Tile(x),
                ]),
                const SizedBox(height: 14),
                _Facts(x),
                if (x.phase == Phase.listed)
                  Padding(padding: const EdgeInsets.only(top: 12), child: Prices(x))
                else if (Differ.needed(x))
                  Padding(padding: const EdgeInsets.only(top: 10), child: Differ(x)),
              ]),
            ),
          ),
        ),
        Unfold(open: open, builder: (_) => _More(x)),
      ])),
    );
  }
}

/// The line under the name. What happens today stands out: red while there is something to do, green for a listing.
class Status extends StatelessWidget {
  const Status(this.ipo, {super.key});
  final Ipo ipo;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), x = ipo, t = today();
    if (x.last && !x.done) return Countdown(x);
    final chip = x.over && x.facts.list == t
        ? (l.goodSoft, l.goodInk)
        : x.phase == Phase.closed && x.facts.close == t
            ? (l.soft, l.mid)
            : null;
    if (chip == null) return Padding(padding: const EdgeInsets.only(top: 3), child: Text(x.when, style: txt(12, 17, color: l.dim)));
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: chip.$1, borderRadius: BorderRadius.circular(8)),
      // One line, on the narrowest phones a touch smaller
      child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(x.when, softWrap: false, style: txt(11, 13, w: 500, color: chip.$2))),
    );
  }
}

/// The time left to bid, second by second until 5 pm in India: hours, minutes and seconds on a red tile each.
class Countdown extends StatefulWidget {
  const Countdown(this.ipo, {super.key});
  final Ipo ipo;
  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _next;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  // Right after the next full second, so that it neither skips one nor drifts
  void _wait() => _next = Timer(Duration(milliseconds: 1005 - clock().millisecond), () {
        if (left() == Duration.zero) return AppScope.of(context, listen: false).ranOut();
        setState(() {});
        _wait();
      });

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = (left().inMilliseconds / 1000).ceil(), h = s ~/ 3600, m = s ~/ 60 % 60, l = Look.of(context), scaled = MediaQuery.textScalerOf(context);
    final colon = Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Text(':', style: txt(12, 16, w: 500, color: l.bad)));
    Widget tile(int n) => Container(
          constraints: BoxConstraints(minWidth: scaled.scale(24)),
          padding: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(color: Look.alarm, borderRadius: BorderRadius.circular(6)),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [_Roll(n ~/ 10), _Roll(n % 10)]),
        );
    return Semantics(
      label: 'Closes in ${h > 0 ? '$h hours ' : ''}$m minutes',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 5),
        child: RepaintBoundary(
          // One line, on the narrowest phones a touch smaller
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(children: [tile(h), colon, tile(m), colon, tile(s % 60), const SizedBox(width: 6), Text('left', style: txt(12, 16, color: l.dim))]),
          ),
        ),
      ),
    );
  }
}

/// One figure. The next one pushes it down and out.
class _Roll extends StatelessWidget {
  const _Roll(this.n);
  final int n;
  @override
  Widget build(BuildContext context) => ClipRect(
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, a) => SlideTransition(position: Tween(begin: Offset(0, child.key == ValueKey(n) ? -1 : 1), end: Offset.zero).animate(a), child: child),
          child: Text('$n', key: ValueKey(n), style: txt(12, 16, w: 500, color: Colors.white).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
        ),
      );
}

/// Opens downwards and closes again, and holds nothing while it is closed.
class Unfold extends StatefulWidget {
  const Unfold({super.key, required this.open, required this.builder});
  final bool open;
  final WidgetBuilder builder;
  @override
  State<Unfold> createState() => _UnfoldState();
}

class _UnfoldState extends State<Unfold> with SingleTickerProviderStateMixin {
  late final _move = AnimationController(vsync: this, value: widget.open ? 1 : 0, duration: const Duration(milliseconds: 280), reverseDuration: const Duration(milliseconds: 220))
    ..addStatusListener((_) => setState(() {}));
  late final _high = CurvedAnimation(parent: _move, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
  late final _seen = CurvedAnimation(parent: _move, curve: const Interval(.25, 1), reverseCurve: const Interval(.4, 1));

  @override
  void didUpdateWidget(Unfold old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _move.value = widget.open ? 1 : 0;
    } else {
      widget.open ? _move.forward() : _move.reverse();
    }
  }

  @override
  void dispose() {
    _high.dispose();
    _seen.dispose();
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _move.isDismissed
      ? const SizedBox()
      : SizeTransition(sizeFactor: _high, alignment: Alignment.topCenter, child: FadeTransition(opacity: _seen, child: widget.builder(context)));
}

/// A name and its value, at both ends of one line.
Widget _line(BuildContext context, String name, String value, double gap) {
  final l = Look.of(context);
  return SizedBox(
    height: MediaQuery.textScalerOf(context).scale(18) + 6,
    child: MergeSemantics(
      child: Row(children: [
        Text(name, style: txt(12, 18, color: l.dim), softWrap: false),
        SizedBox(width: gap),
        const Spacer(),
        Text(value, style: txt(12, 18, w: 500, color: l.ink), softWrap: false),
      ]),
    ),
  );
}

/// The days on the left as a line with three dots, and what it costs on the right. Below each other when the phone's text is very large.
class _Facts extends StatelessWidget {
  const _Facts(this.ipo);
  final Ipo ipo;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), f = ipo.facts, wide = MediaQuery.sizeOf(context).width, high = MediaQuery.textScalerOf(context).scale(18) + 6, gap = wide <= 385 ? 6.0 : 8.0;
    // The right half starts where the box with the current price does, on every card
    return LayoutBuilder(
      builder: (context, room) => Wrap(alignment: WrapAlignment.spaceBetween, spacing: wide <= 385 ? 8 : 12, runSpacing: 6, children: [
        IntrinsicWidth(
          child: Row(children: [
            CustomPaint(size: Size(9, high * 3), painter: _Dots(stages([(f.open, f.close), (f.allot, f.allot), (f.list, f.list)]), l.mark, l.track)),
            SizedBox(width: gap),
            Expanded(
              child: Column(children: [
                for (final (k, v) in [('Apply', span(f.open, f.close)), ('Allotment', day(f.allot)), ('Listing', day(f.list))]) _line(context, k, v, gap),
              ]),
            ),
          ]),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: (room.maxWidth - Prices.gap) / 2),
          child: IntrinsicWidth(
            child: Column(children: [
              for (final (k, v) in [('Issue size', ipo.size), ('Price', ipo.band), (wide <= 350 ? 'Chance' : 'Retail chance', ipo.chance)]) _line(context, k, v, wide <= 385 ? 6 : 8),
            ]),
          ),
        ),
      ]),
    );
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
    final line = Container(height: 1, color: l.line), total = f.bids['total'];
    const gap = SizedBox(height: 18);
    return Padding(
      padding: EdgeInsets.fromLTRB(17, 0, 17, x.over ? 8 : 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        line,
        gap,
        if (x.phase == Phase.listed) ...[
          Profits(x),
          gap,
          line,
          gap,
          Grid(flex: MediaQuery.sizeOf(context).width < 350 ? const [1, 1] : const [20, 19, 16], [Kv('Minimum amount', rs(x.pay)), Kv('Minimum shares', inr(f.qty)), Kv('Type', f.type)]),
        ] else
          Grid(flex: MediaQuery.sizeOf(context).width < 375 ? const [1, 1] : const [21, 20, 20], [
            Kv('Minimum amount', rs(x.pay)),
            Kv('Minimum shares', inr(f.qty)),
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
            for (final (k, name) in const [('total', 'Total'), ('qib', 'QIB'), ('hni', 'HNI'), ('retail', 'Retail')]) 
              if (f.bids.length > 1 || k == 'total') Kv(name, x.times(k) ?? '–', size: 13, w: 500),
          ]),
        ],
        if (x.phase == Phase.open && total != null && total.times < .9) const Small('Under 90% subscribed so far. If it closes below 90%, the IPO is usually cancelled and refunded.', top: 10),
        const SizedBox(height: 8),
        if (AskButton.has(AppScope.of(context), x.id))
          // Side by side, and below each other where the letters are large
          Wrap(alignment: WrapAlignment.spaceBetween, children: [
            Tap(
              radius: 10,
              onTap: () => openIpo(context, x.id),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(mainAxisSize: MainAxisSize.min, children: [Text('Full details', style: txt(14, 20, w: 500, color: l.own)), const SizedBox(width: 4), Draw(Sign.next, color: l.own)]),
              ),
            ),
            AskButton(x.id),
          ])
        else
        Tap(
          radius: 10,
          onTap: () => openIpo(context, x.id),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(children: [Expanded(child: Text('Full details', style: txt(14, 20, w: 500, color: l.own))), Draw(Sign.next, color: l.own)]),
          ),
        ),
        if (!x.over) const SizedBox(height: 8),
        if (x.phase == Phase.open)
          Row(children: [Expanded(child: Applied(x, high: 46)), const SizedBox(width: 8), Bell(x, high: 46)])
        else if (x.phase == Phase.upcoming)
          Bell(x, wide: true, high: 46),
        if (x.last) const Small('Approve the UPI request by 5 pm today', top: 8, align: TextAlign.center),
      ]),
    );
  }
}
