import 'package:material_ui/material_ui.dart';

import '../app/state.dart';
import '../core/ipo.dart';
import '../core/lists.dart';
import '../core/when.dart';
import 'card.dart';
import 'details.dart';
import 'filter.dart';
import 'icons.dart';
import 'look.dart';
import 'parts.dart';
import 'rules.dart';
import 'scope.dart';
import 'shell.dart';

/// The first screen: which IPOs to apply for.
class ListTab extends StatefulWidget {
  const ListTab(this.scroll, {super.key});
  final ScrollController scroll;
  @override
  State<ListTab> createState() => _ListTabState();
}

class _ListTabState extends State<ListTab> {
  /// Null shows all of them.
  static const tabs = [null, ...Phase.values];
  final _pages = PageController(initialPage: 1);

  /// Cards the person opened or closed themselves, and sections where all are open.
  final _open = <int, bool>{};
  final _all = <Phase>{};

  /// The month of listings that is shown. Null is the newest.
  String? _month;

  bool _on(Ipo x) => _open[x.id] ?? _all.contains(x.phase);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int to) => _pages.animateToPage(to, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), ipos = app.ipos.toList();
    final parts = {for (final p in Phase.values) p: part(ipos, p, app.order)};
    final wide = MediaQuery.sizeOf(context).width, side = 20 + (wide > 1160 ? (wide - 1160) / 2 : 0.0);
    // The name and the best IPO roll away, the sections stay on top. Left and right leads to the next section.
    return NestedScrollView(
      controller: widget.scroll,
      headerSliverBuilder: (context, _) => [
        SliverToBoxAdapter(child: _Top(side: side)),
        SliverOverlapAbsorber(
          handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
          sliver: SliverPersistentHeader(
            pinned: true,
            delegate: _Pinned(
              DecoratedBox(
                decoration: BoxDecoration(color: Look.of(context).top, border: Look.of(context).topLine),
                child: Padding(padding: EdgeInsets.symmetric(horizontal: side), child: _Tabs(_pages, {for (final MapEntry(:key, :value) in parts.entries) key: value.length}, _go)),
              ),
            ),
          ),
        ),
      ],
      body: PageView(controller: _pages, children: [for (final p in tabs) _page(p, app, ipos, parts, side)]),
    );
  }

  Widget _page(Phase? tab, AppState app, List<Ipo> ipos, Map<Phase, List<Ipo>> parts, double side) {
    final l = Look.of(context), wide = MediaQuery.sizeOf(context).width, n = ((wide.clamp(0, 1160) - 20) / 350).floor().clamp(1, 3);
    final all = months(parts[Phase.listed]!), month = all.contains(_month) ? _month! : all.firstOrNull;
    final shown = {...parts, Phase.listed: [for (final x in parts[Phase.listed]!) if (x.facts.list.startsWith(month!)) x]};
    final children = [
      const SizedBox(height: 16),
      for (final (i, MapEntry(key: phase, value: list)) in shown.entries.where((e) => e.value.isNotEmpty && (tab == null || tab == e.key)).indexed) ...[
        if (tab == null) Padding(padding: EdgeInsets.fromLTRB(side, i > 0 ? 12 : 0, side, 6), child: _heading(phase, list)),
        if (phase == Phase.listed) Padding(padding: EdgeInsets.fromLTRB(side, tab == null ? 4 : 0, side, 14), child: _Months(all, month!, list, (m) => setState(() => _month = m))),
        for (var at = 0; at < list.length; at += n)
          Padding(
            padding: EdgeInsets.fromLTRB(side, at > 0 ? 12 : 0, side, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var k = 0; k < n; k++) ...[
                if (k > 0) const SizedBox(width: 20),
                Expanded(
                  child: at + k >= list.length
                      ? const SizedBox()
                      : IpoCard(list[at + k], key: ValueKey(list[at + k].id), open: _on(list[at + k]), onTap: () => setState(() => _open[list[at + k].id] = !_on(list[at + k]))),
                ),
              ],
            ]),
          ),
      ],
      if (tab == null ? ipos.isEmpty : parts[tab]!.isEmpty) Padding(padding: EdgeInsets.fromLTRB(side, 24, side, 40), child: Text(_none(app), style: txt(16, 22, color: l.ink))),
      Padding(padding: EdgeInsets.fromLTRB(side, 28, side, 0), child: const _End()),
      const SizedBox(height: Shell.room),
    ];
    return Builder(
      builder: (context) => RefreshIndicator(
        onRefresh: app.pull,
        color: l.own,
        backgroundColor: l.card,
        edgeOffset: _Pinned.high,
        child: CustomScrollView(
          key: PageStorageKey(tab),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverOverlapInjector(handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context)),
            SliverList.list(children: children),
          ],
        ),
      ),
    );
  }

  static String _none(AppState app) => switch (only(app)) {
        'Nothing chosen' => nothing,
        '' => 'No IPOs here right now.',
        final o => 'No ${o.replaceFirst(' only', '')} IPOs here right now.',
      };

  Widget _heading(Phase phase, List<Ipo> list) {
    final l = Look.of(context), ends = list.where((x) => x.last).length, every = list.every(_on);
    return Row(children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text.rich(
            TextSpan(text: phase.word, style: txt(16, 22, w: 500, color: l.ink), children: [
              if (ends > 0) TextSpan(text: '  $ends closing today', style: txt(14, 22, w: 500, color: l.bad)),
            ]),
          ),
        ),
      ),
      Tap(
        radius: 10,
        onTap: () => setState(() {
          every ? _all.remove(phase) : _all.add(phase);
          _open.clear();
        }),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(left: 12),
          child: Text(every ? 'Hide details' : 'Show details', style: txt(14, 20, w: 500, color: l.mid)),
        ),
      ),
    ]);
  }
}

/// The months of the last half year, and how the listings of the chosen one went.
class _Months extends StatelessWidget {
  const _Months(this.all, this.chosen, this.listed, this.onPick);
  final List<String> all;
  final String chosen;
  final List<Ipo> listed;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), n = went(listed), large = MediaQuery.textScalerOf(context).scale(10) > 12;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (all.length > 1) ...[
        Choice({for (final m in all) m: large ? month('$m-01').substring(0, 1) : month('$m-01')}, chosen, onPick, back: l.green ? l.card : l.line, says: (m) => monthOf('$m-01')),
        const SizedBox(height: 10),
      ],
      Text.rich(TextSpan(style: txt(12, 18, color: l.dim), children: [
        TextSpan(text: '${n.up} of ${n.all}', style: txt(12, 18, w: 500, color: l.ink)),
        const TextSpan(text: ' listed above the IPO price. '),
        if (n.said > 0) ...[
          const TextSpan(text: 'GMP was right within 5% for '),
          TextSpan(text: '${n.right} of ${n.said}', style: txt(12, 18, w: 500, color: l.ink)),
          const TextSpan(text: '.'),
        ],
      ])),
    ]);
  }
}

class _End extends StatelessWidget {
  const _End();
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Tap(
      onTap: () => openRules(context),
      child: Text.rich(TextSpan(text: 'GMP is unofficial and can be wrong. Ratings are not financial advice. ', style: txt(12, 18, color: l.dim), children: [
        TextSpan(text: 'How it works', style: txt(12, 18, w: 500, color: l.own)),
      ])),
    );
  }
}

/// Name, freshness, and the best IPO of the moment.
class _Top extends StatelessWidget {
  const _Top({required this.side});
  final double side;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context), wide = MediaQuery.sizeOf(context).width;
    final size = wide <= 350 ? 16.0 : 18.0;
    final (:label, :ipo) = headline(app.ipos, mainboard: app.kinds['Mainboard']!, sme: app.kinds['SME']!);
    return Container(
      padding: EdgeInsets.fromLTRB(side, 14, side, 0),
      color: l.top,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(11), border: l.green ? null : Border.all(color: l.line)),
            child: ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.asset('assets/icon.png', width: 40, height: 40, excludeFromSemantics: true, filterQuality: FilterQuality.medium)),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(text: 'IPO ', style: txt(18, 22, w: 700, color: l.onTop, track: -.03).copyWith(fontFamily: 'Inter Name', fontVariations: []), children: [TextSpan(text: 'Flag', style: TextStyle(color: l.green ? l.onTop : l.own))])),
              Text('Updated ${stamp(app.figures!.at)}', style: txt(12, 16, color: l.onTopDim)),
            ]),
          ),
          const Funnel(sort: true),
          Transform.translate(offset: const Offset(12, 0), child: Turning(on: app.busy, child: SignButton(Sign.again, label: 'Refresh', size: 21, color: l.onTop, onTap: app.pull))),
        ]),
        const SizedBox(height: 10),
        if (ipo == null)
          SizedBox(height: 44, child: Align(alignment: Alignment.centerLeft, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(size, 44, w: 500, color: l.onTop))))
        else
          Tap(
            radius: 8,
            onTap: () => openIpo(context, ipo.id),
            child: Row(children: [
              Text(wide <= 350 ? label.replaceFirst('open ', '') : label, style: txt(14, 44, color: l.onTopDim)),
              const SizedBox(width: 8),
              Flexible(child: Text(ipo.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(size, 44, w: 500, color: l.onTop))),
              const SizedBox(width: 8),
              if (!l.green)
                Text(ipo.pct, style: txt(size, 44, w: 500, color: l.tone(ipo.level)))
              else // On white, because the colour of the rating has to be told apart from the header
                Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: l.card, borderRadius: BorderRadius.circular(10)),
                child: Text(ipo.pct, style: txt(16, 20, w: 500, color: l.tone(ipo.level))),
              ),
            ]),
          ),
        if (app.failed)
          const Padding(padding: EdgeInsets.only(top: 4, bottom: 6), child: Warn('Couldn’t reach the internet. These are the last figures saved here.'))
        else if (app.figures!.old)
          const Padding(padding: EdgeInsets.only(top: 4, bottom: 6), child: Warn('These figures are older than usual. Check your broker app before you apply.')),
      ]),
    );
  }
}

/// Stays on top while the rest scrolls.
class _Pinned extends SliverPersistentHeaderDelegate {
  const _Pinned(this.child);
  final Widget child;
  static const high = 47.0;
  @override
  double get minExtent => high;
  @override
  double get maxExtent => high;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => child;
  @override
  bool shouldRebuild(_Pinned old) => true;
}

/// The sections as words, spread over the width, with a line under the chosen one. The line follows the finger: its front end
/// hurries ahead and its back end comes after, so that it stretches on the way and fits the next word when it is there.
class _Tabs extends StatelessWidget {
  const _Tabs(this.pages, this.count, this.onTab);
  final PageController pages;
  final Map<Phase, int> count;
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), scale = MediaQuery.textScalerOf(context);
    const all = _ListTabState.tabs;
    // [near] is 1 for the chosen one and 0 for those that are at least one page away
    TextSpan words(Phase? p, double near) => TextSpan(text: p?.word ?? 'All', style: txt(16, 20, w: 500, color: Color.lerp(l.onTopDim, l.onTop, near)), children: [
        if (p != null) TextSpan(text: ' ', style: txt(14, 20).copyWith(letterSpacing: 2)),
        if (p != null) TextSpan(text: '${count[p]}', style: txt(14, 20, w: 500, color: Color.lerp(l.onTopDim, l.under, near))),
        ]);

    return LayoutBuilder(builder: (context, box) {
      const least = 12.0;
      final room = box.maxWidth.clamp(0, 560).toDouble(), end = all.length - 1;
      var width = [for (final p in all) (TextPainter(text: words(p, 1), textDirection: TextDirection.ltr, textScaler: scale, maxLines: 1)..layout()).width.ceilToDouble() + 1];
      final sum = width.fold(0.0, (a, b) => a + b), most = room - least * end;
      if (sum > most) width = [for (final w in width) w * most / sum];
      final gap = (room - width.fold(0.0, (a, b) => a + b)) / end, left = [0.0];
      for (final w in width.take(end)) {
        left.add(left.last + w + gap);
      }
      return AnimatedBuilder(
        animation: pages,
        builder: (context, _) {
          final at = (pages.hasClients && pages.position.hasContentDimensions ? pages.page ?? 1.0 : 1.0).clamp(0.0, end.toDouble()), now = at.round(), a = at.floor(), b = at.ceil(), part = at - a;
          final from = left[a] + (left[b] - left[a]) * Curves.easeInSine.transform(part);
          final to = left[a] + width[a] + (left[b] + width[b] - left[a] - width[a]) * Curves.easeOutSine.transform(part);
          return Stack(children: [
            for (final (i, p) in all.indexed)
              Positioned(
                left: left[i] - (i == 0 ? 0 : gap / 2),
                width: width[i] + (i == 0 || i == end ? gap / 2 : gap),
                top: 0,
                bottom: 0,
                child: Semantics(
                  button: true,
                  selected: i == now,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTab(i),
                    child: Padding(
                      padding: EdgeInsets.only(left: i == 0 ? 0 : gap / 2, right: i == end ? 0 : gap / 2),
                      child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text.rich(words(p, (1 - (at - i).abs()).clamp(0.0, 1.0)), maxLines: 1))),
                    ),
                  ),
                ),
              ),
            Positioned(
              key: const Key('line'),
              left: from,
              width: to - from,
              bottom: 0,
              height: 4,
              child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(color: l.under, borderRadius: const BorderRadius.vertical(top: Radius.circular(4))))),
            ),
          ]);
        },
      );
    });
  }
}

/// Turns while something is being fetched.
class Turning extends StatefulWidget {
  const Turning({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;
  @override
  State<Turning> createState() => _TurningState();
}

class _TurningState extends State<Turning> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));

  @override
  void initState() {
    super.initState();
    if (widget.on) _turn.repeat();
  }

  @override
  void didUpdateWidget(Turning old) {
    super.didUpdateWidget(old);
    if (widget.on && !_turn.isAnimating) _turn.repeat();
    // Finishes the round it is in.
    if (!widget.on && _turn.isAnimating) _turn.forward(from: _turn.value).whenComplete(() => mounted ? _turn.value = 0 : null);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(turns: _turn, child: widget.child);
}
