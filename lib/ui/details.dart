import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/state.dart';
import '../core/ipo.dart';
import '../core/when.dart';
import 'ask.dart';
import 'card.dart';
import 'check.dart';
import 'icons.dart';
import 'look.dart';
import 'pans.dart';
import 'parts.dart';
import 'scope.dart';

void openIpo(BuildContext context, int id) => Navigator.push(context, detailsRoute(id));

/// Its name is what the website shows in the address bar.
Route<void> detailsRoute(int id) => MaterialPageRoute(settings: RouteSettings(name: '/ipo/$id'), builder: (_) => DetailsPage(id));

/// A bar with an arrow back, for everything that opens over the four main screens.
class TopBar extends StatelessWidget {
  const TopBar(this.title, {super.key, this.end});
  final String title;
  final Widget? end;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Container(
      decoration: BoxDecoration(color: l.top, border: l.topLine),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            SignButton(Sign.back, label: 'Back', color: l.onTop, onTap: () => Navigator.maybePop(context)),
            Expanded(child: Semantics(header: true, child: Text(title, textAlign: TextAlign.center, style: txt(16, 20, w: 500, color: l.onTop)))),
            end ?? const SizedBox(width: 44),
          ]),
        ),
      ),
    );
  }
}

/// A page of cards below each other.
class CardPage extends StatelessWidget {
  const CardPage({super.key, required this.top, required this.children, this.foot, this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 24)});
  final Widget top;
  final List<Widget> children;
  final Widget? foot;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), wide = MediaQuery.sizeOf(context).width, side = wide < 375 ? 12.0 : 20.0;
    return Scaffold(
      body: Column(children: [
        top,
        Expanded(
          child: ListView(
            padding: padding.copyWith(left: side + (wide > 560 ? (wide - 560) / 2 : 0), right: side + (wide > 560 ? (wide - 560) / 2 : 0), bottom: padding.bottom + (foot == null ? MediaQuery.paddingOf(context).bottom : 0)),
            children: [
              for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(height: 14), c],
            ],
          ),
        ),
        if (foot != null)
          Container(
            decoration: BoxDecoration(color: l.card, border: Border(top: BorderSide(color: l.line))),
            child: SafeArea(
              top: false,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 16), child: foot)),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Everything about one IPO.
class DetailsPage extends StatefulWidget {
  const DetailsPage(this.id, {super.key});
  final int id;
  @override
  State<DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  bool _money = false;

  /// Whoever sees the page of an IPO has read its notifications, also when the phone's own reminder led here.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context), told = [for (final n in app.notes) if (n.ipo.id == widget.id && app.unread(n)) n];
    if (told.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => app.mark(told, read: true));
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), x = AppScope.of(context).ipo(widget.id);
    if (x == null) return const CardPage(top: TopBar('IPO details'), children: [Small('This IPO is no longer listed.')]);
    final f = x.facts;
    return CardPage(
      top: TopBar(
        'IPO details',
        end: SignButton(Sign.share, label: 'Share this IPO', color: l.onTop, onTap: () => share(context, '${x.name} IPO\n$site#/ipo/${x.id}', about: '${x.name} IPO')),
      ),
      foot: x.over ? null : x.phase == Phase.open ? Row(children: [Expanded(child: Applied(x)), const SizedBox(width: 8), Bell(x)]) : Row(children: [Expanded(child: Bell(x, wide: true))]),
      children: [
        _top(x),
        if (f.listed != null) _market(x),
        if (x.over) _allotment(x),
        _dates(x),
        _subscription(x),
        _applications(x),
        _reservation(f),
        _reviewers(f),
      ],
    );
  }

  Widget _top(Ipo x) {
    final l = Look.of(context), f = x.facts;
    return Material(
      color: l.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: l.rim)),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          LogoBox(f, kind: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(header: true, child: Text(x.name, style: txt(18, 24, w: 500, color: l.ink))),
              const SizedBox(height: 3),
              Status(x),
            ]),
          ),
          // After the listing the GMP stands next to the real prices below
          if (x.phase != Phase.listed) ...[const SizedBox(width: 12), Tile(x, big: true)],
        ]),
        const SizedBox(height: 18),
        Grid(flex: const [21, 20, 20], [
          Kv(x.phase == Phase.listed ? 'It cost' : 'Minimum amount', rs(x.pay)),
          Kv('Minimum shares', inr(f.qty)),
          Kv('Retail chance', x.chance),
          Kv('Price', x.band),
          Kv('Issue size', x.size),
          x.phase == Phase.listed ? Kv('Type', f.type) : Kv('May list near', x.nearly),
        ]),
        if (x.phase != Phase.listed && Differ.needed(x)) Padding(padding: const EdgeInsets.only(top: 14), child: Differ(x)),
        if (AskButton.has(AppScope.of(context), x.id)) Padding(padding: const EdgeInsets.only(top: 18), child: AskButton(x.id, wide: true)),
      ])),
    );
  }

  /// What the GMP said, what the listing brought and what a share costs now, next to each other.
  Widget _market(Ipo x) {
    final l = Look.of(context), f = x.facts, off = x.off.abs();
    Widget price(String name, num? v, {bool guess = false}) => MergeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: txt(12, 16, color: l.dim)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(v != null ? rs(v) : guess ? 'No GMP' : x.blank, softWrap: false, style: txt(18, 24, w: 500, color: v == null ? l.dim : l.ink)),
            ),
            if (v != null) Text(percent(x.gain(v)), style: txt(14, 20, w: 500, color: guess ? l.mid : l.change(x.gain(v)))),
          ]),
        );
    return Panel(title: 'GMP, listing and current', side: f.now == null ? null : stamp(f.nowAt!), children: [
      const SizedBox(height: 16),
      Grid(flex: const [1, 1, 1], [
        price('GMP said', x.gmp == null ? null : f.price + x.gmp!, guess: true),
        price('Listing', f.listed),
        price('Current', f.now),
      ]),
      const SizedBox(height: 16),
      Container(height: 1, color: l.line),
      const SizedBox(height: 14),
      Profits(x),
      const SizedBox(height: 16),
      Container(height: 1, color: l.line),
      const SizedBox(height: 14),
      if (x.gmp != null)
        Text(
          off <= 5 ? 'GMP was right, within 5% of the listing.' : 'GMP was ${off.toStringAsFixed(0)}% too ${x.off > 0 ? 'low' : 'high'}.',
          style: txt(14, 20, w: 500, color: l.ink),
        ),
      Small(
        f.now != null
            ? 'The current price can be about 15 minutes old. Not for trading.'
            : x.awaited
                ? 'The first current price comes in the evening of the listing day, or on the next trading day.'
                : 'There is no current price for this share right now.',
        top: x.gmp == null ? 0 : 6,
      ),
    ]);
  }

  Widget _allotment(Ipo x) {
    final f = x.facts, t = today();
    if (x.phase == Phase.listed) {
      return Panel(title: 'Allotment', children: [
        Small(f.gone ? 'The registrar has taken this result off its page. Results you checked before are still here.' : 'Registrars take a result off their page some time after the listing.', top: 10),
        if (f.check != null) ...[const SizedBox(height: 16), Pill(f.gone ? 'See saved results' : 'Check allotment', good: !f.gone, onTap: () => openCheck(context, x))],
      ]);
    }
    final (head, text) = !x.due
        ? ('Expected ${day(f.allot)}', 'The button to check your result appears here that day.')
        : f.out
            ? ('Allotment is out', 'See if you got shares on the registrar’s official page.')
            : (f.allot == t ? 'Expected today' : 'Was due ${day(f.allot)}', 'It often comes late in the evening. Check the registrar’s official page.');
    return Panel(title: 'Allotment', children: [
      Large(head, ''),
      Small(text, top: 10),
      if (x.due && f.check != null) ...[
        const SizedBox(height: 16),
        Pill('Check allotment', good: true, onTap: () => openCheck(context, x)),
        Lead(AppScope.of(context).people.isEmpty ? 'Save PANs to see everyone’s result' : 'Add or remove PANs', onTap: () => openPans(context)),
      ],
    ]);
  }

  Widget _dates(Ipo x) {
    final l = Look.of(context), f = x.facts, t = today();
    final all = stages([(f.open, f.open), (f.open, f.close), (f.allot, f.allot), (f.list, f.list)]);
    final names = [
      (f.open.compareTo(t) > 0 ? 'Opens' : 'Opened', f.open),
      (x.over ? 'Closed' : 'Closes', f.close),
      ('Allotment', f.allot),
      (x.phase == Phase.listed ? 'Listed' : 'Listing', f.list),
    ];
    return Panel(title: 'Key dates', chip: PhaseChip(x.phase), children: [
      const SizedBox(height: 18),
      CustomPaint(size: const Size(double.infinity, 11), painter: _Steps(all, l.mark, l.track)),
      const SizedBox(height: 8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (name, d) in names) Expanded(child: Kv(name, day(d), size: 13)),
      ]),
      if (x.phase != Phase.listed) const Small('Allotment and listing dates can still change.', top: 16),
    ]);
  }

  static const _investors = [('qib', 'QIB'), ('hni', 'HNI'), ('big', 'Over ₹10L'), ('small', '₹2–10L'), ('retail', 'Retail'), ('staff', 'Employees'), ('holders', 'Shareholders'), ('total', 'Total')];

  Widget _subscription(Ipo x) {
    final f = x.facts, total = f.bids['total'];
    String part(num v) => (_money ? v * f.price / 1e7 : v / 1e5).toStringAsFixed(2);
    return Panel(
      title: x.over ? 'Final subscription' : 'Live subscription',
      side: f.subAt == null ? null : 'Updated ${stamp(f.subAt!)}',
      children: f.subAt == null
          ? const [Small('Starts when bidding opens.', top: 10)]
          : [
              // Side by side, and below each other where the letters are large
              Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, children: [
                Large(total == null ? '–' : '${total.times.toStringAsFixed(2)}x', 'in total'),
                SmallChoice(const {false: 'Shares', true: '₹ Cr'}, _money, (v) => setState(() => _money = v)),
              ]),
              Sheet(const ['Investor', 'Offered', 'Applied', 'Times'], const [28, 26, 26, 20], [
                for (final (k, name) in _investors)
                  if (f.bids[k] case final b?) (cells: [name, part(b.offered), part(b.asked), '${b.times.toStringAsFixed(2)}x'], part: k == 'big' || k == 'small'),
              ]),
              if (f.bids.length == 1 && x.over) const Small('For this older IPO only the total is still published.', top: 10),
              Small(_money ? 'Value at ${rs(f.price)} a share.' : 'Shares in lakh.', top: 10),
            ],
    );
  }

  Widget _applications(Ipo x) {
    final f = x.facts;
    final lots = [
      for (final (k, name, qty) in [('retail', 'Retail', f.qty), ('small', 'HNI ₹2–10L', f.hni), ('big', 'HNI over ₹10L', f.big)])
        if (f.bids[k] case final b? when qty > 0 && (k == 'retail' || f.big > f.hni))
          (cells: [name, inr((b.offered / qty).floor()), inr((b.asked / qty).floor()), '${b.times.toStringAsFixed(2)}x'], part: false),
    ];
    return Panel(title: 'Applications', children: [
      if (lots.isEmpty)
        Small(f.subAt == null ? 'Starts when bidding opens.' : 'Not available for this IPO.', top: 10)
      else ...[
        Sheet(const ['Investor', 'Reserved', 'Applied, max', 'Times'], const [30, 22, 28, 20], lots),
        const Small('Worked out from shares applied for. The real count is lower, because some people bid for more than the minimum.', top: 10),
      ],
    ]);
  }

  Widget _reservation(Facts f) {
    const names = [('anchor', 'Anchor'), ('qib', 'QIB'), ('hni', 'HNI'), ('retail', 'Retail'), ('staff', 'Employees'), ('holders', 'Shareholders'), ('maker', 'Market maker'), ('other', 'Others')];
    final sum = f.share['total'] ?? 0;
    return Panel(title: 'IPO reservation', children: [
      if (sum == 0)
        const Small('Not announced yet.', top: 10)
      else
        Sheet(const ['Investor', 'Shares', 'Share of issue'], const [34, 33, 33], [
          for (final (k, name) in names)
            if (f.share[k] case final n? when n > 0) (cells: [name, inr(n), '${(n / sum * 100).toStringAsFixed(n / sum < .1 ? 1 : 0)}%'], part: false),
          (cells: ['Total', inr(sum), '100%'], part: false),
        ]),
    ]);
  }

  Widget _reviewers(Facts f) {
    final l = Look.of(context);
    int kind(String v) => RegExp('avoid', caseSensitive: false).hasMatch(v)
        ? 2
        : RegExp('not rated', caseSensitive: false).hasMatch(v)
            ? 3
            : RegExp('^(apply|subscribe)', caseSensitive: false).hasMatch(v)
                ? 0
                : 1;
    final all = [for (var k = 0; k < 4; k++) for (final r in f.reviews) if (kind(r.view) == k) (r, k)];
    final count = [for (var k = 0; k < 4; k++) all.where((r) => r.$2 == k).length];
    final tone = [(l.good, 'apply'), (const Color(0xFF9A9EA5), 'neutral or may apply'), (l.bad, 'avoid'), (l.track, 'not rated')];
    return Panel(title: 'Reviewers', padding: const EdgeInsets.fromLTRB(24, 20, 24, 10), children: [
      if (all.isEmpty)
        const Padding(padding: EdgeInsets.only(bottom: 12), child: Small('No reviews yet.', top: 10))
      else ...[
        Large('${count[0]} of ${all.length}', 'say${count[0] == 1 && all.length == 1 ? 's' : ''} apply'),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Row(children: [
            for (final (k, c) in count.indexed)
              if (c > 0) ...[
                if (count.take(k).any((n) => n > 0)) const SizedBox(width: 3),
                Expanded(flex: c, child: Container(height: 8, color: tone[k].$1)),
              ],
          ]),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 14, runSpacing: 6, children: [
          for (final (k, c) in count.indexed)
            if (c > 0)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: tone[k].$1)),
                const SizedBox(width: 6),
                Text('$c ${tone[k].$2}', style: txt(12, 16, color: l.dim)),
              ]),
        ]),
        const SizedBox(height: 12),
        for (final (r, k) in all)
          Container(
            constraints: const BoxConstraints(minHeight: 45),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: l.line))),
            child: Row(children: [
              Expanded(child: Text(r.name, style: txt(14, 20, w: 500, color: l.ink))),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .36),
                child: Text(r.view, textAlign: TextAlign.end, style: txt(14, 20, w: 500, color: [l.good, l.ink, l.bad, l.dim][k])),
              ),
              Transform.translate(
                offset: const Offset(13, 0),
                child: r.link.startsWith('https://')
                    ? SignButton(Sign.file, label: 'Open the ${r.name} report', onTap: () => launchUrl(Uri.parse(r.link), mode: LaunchMode.externalApplication))
                    : const SizedBox(width: 44),
              ),
            ]),
          ),
      ],
    ]);
  }
}

/// Four dots on a line.
class _Steps extends CustomPainter {
  const _Steps(this.all, this.on, this.off);
  final List<Stage> all;
  final Color on, off;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / all.length;
    for (final (i, s) in all.indexed) {
      if (i + 1 < all.length) canvas.drawRect(Rect.fromLTRB(w * i + 11, 5, w * (i + 1), 6.5), Paint()..color = s.go ? on : off);
      dot(canvas, Offset(w * i + 5.5, 5.5), 5.5, s, on, off, s.on ? 3 : 1.5);
    }
  }

  @override
  bool shouldRepaint(_Steps old) => true;
}
