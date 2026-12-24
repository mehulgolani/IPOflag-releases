import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/state.dart';
import '../core/ipo.dart';
import '../core/lists.dart';
import '../core/when.dart';
import 'card.dart';
import 'details.dart';
import 'empty.dart';
import 'filter.dart';
import 'icons.dart';
import 'look.dart';
import 'news.dart';
import 'parts.dart';
import 'rules.dart';
import 'scope.dart';

/// The first screen: which IPOs to apply for.
class ListTab extends StatefulWidget {
  const ListTab(this.scroll, {super.key});
  final ScrollController scroll;
  @override
  State<ListTab> createState() => _ListTabState();
}

class _ListTabState extends State<ListTab> {
  static const tabs = [Phase.open, Phase.upcoming, Phase.closed];
  final _pages = PageController();

  /// The cards that are unfolded.
  final _open = <int>{};

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int to) => _pages.animateToPage(to, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), ipos = app.ipos.toList();
    final parts = {for (final p in tabs) p: part(ipos, p, app.order)};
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
                child: Padding(padding: EdgeInsets.symmetric(horizontal: side), child: _Tabs(_pages, _go, [for (final p in tabs) parts[p]!.where((x) => x.phase == p).length])),
              ),
            ),
          ),
        ),
      ],
      body: PageView(controller: _pages, children: [for (final p in tabs) _page(p, app, parts, side)]),
    );
  }

  Widget _page(Phase tab, AppState app, Map<Phase, List<Ipo>> parts, double side) {
    final l = Look.of(context), wide = MediaQuery.sizeOf(context).width, n = ((wide.clamp(0, 1160) - 20) / 350).floor().clamp(1, 3);
    final list = parts[tab]!, names = tab == Phase.closed ? headings(list, app.order) : const <int, String>{};
    final children = [
      const SizedBox(height: 16),
      for (final (r, row) in _rows(list, n, names).indexed) ...[
        if (names[row.first.id] case final name?)
          Padding(
            padding: EdgeInsets.fromLTRB(side, r > 0 ? 24 : 0, side, 0),
            child: Semantics(header: true, child: Text(name, style: txt(14, 20, w: 500, color: l.mid))),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(side, r > 0 || names[row.first.id] != null ? 12 : 0, side, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var k = 0; k < n; k++) ...[
              if (k > 0) const SizedBox(width: 20),
              Expanded(
                child: k >= row.length
                    ? const SizedBox()
                    : IpoCard(row[k], key: ValueKey(row[k].id), open: _open.contains(row[k].id), onTap: () => setState(() => _open.remove(row[k].id) || _open.add(row[k].id))),
              ),
            ],
          ]),
        ),
      ],
      if (list.isEmpty) Padding(padding: EdgeInsets.symmetric(horizontal: side), child: _empty(tab, app, parts[Phase.upcoming]!)),
      Padding(padding: EdgeInsets.fromLTRB(side, 28, side, 0), child: const _End()),
      const SizedBox(height: 28),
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

  /// As many cards side by side as fit. What has a heading starts on a new line.
  static List<List<Ipo>> _rows(List<Ipo> list, int n, Map<int, String> names) {
    final rows = <List<Ipo>>[];
    for (final x in list) {
      rows.isEmpty || rows.last.length == n || names.containsKey(x.id) ? rows.add([x]) : rows.last.add(x);
    }
    return rows;
  }

  /// Nothing in this section. When bidding opens again is what people want to know then.
  Widget _empty(Phase tab, AppState app, List<Ipo> soon) {
    if (only(app) == 'Nothing chosen') return Empty('Nothing chosen', text: nothing, sign: Sign.filter, action: 'Open filter', onTap: () => openFilter(context, sort: true));
    final kind = only(app).replaceFirst(' only', ' ');
    if (tab != Phase.open || soon.isEmpty) {
      return Empty(
        switch (tab) { Phase.open => 'No ${kind}IPO open right now', Phase.upcoming => 'No ${kind}IPO coming up yet', _ => 'No closed ${kind}IPO right now' },
        text: tab == Phase.closed ? 'An IPO moves here when its bidding closes.' : 'New IPOs show up here by themselves.',
      );
    }
    final day = soon.map((x) => x.facts.open).reduce((a, b) => a.compareTo(b) < 0 ? a : b), first = soon.where((x) => x.facts.open == day).toList();
    return Empty(
      'No ${kind}IPO open right now',
      text: first.length == 1 ? '${first[0].name} opens ${near(day)}' : '${first.length} IPOs open ${near(day)}',
      action: 'See upcoming IPOs',
      onTap: () => _go(tabs.indexOf(Phase.upcoming)),
    );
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
              FittedBox(fit: BoxFit.scaleDown, child: Text('Updated ${stamp(app.figures!.at)}', maxLines: 1, style: txt(12, 16, color: l.onTopDim))),
            ]),
          ),
          // Together, so that the spaces between them stay equal while the last one ends where the cards end.
          Transform.translate(
            offset: const Offset(12, 0),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Funnel(sort: true),
              const NewsBell(),
              Turning(on: app.busy, child: SignButton(Sign.again, label: 'Refresh', size: 21, color: l.onTop, onTap: app.pull)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        if (ipo == null)
          Container(constraints: const BoxConstraints(minHeight: 44), alignment: Alignment.centerLeft, child: Text(label, style: txt(size, 24, w: 500, color: l.onTop)))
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

/// The sections with their numbers, spread over the width, with a line under the chosen one. The line follows the finger: its front end
/// hurries ahead and its back end comes after, so that it stretches on the way and fits the next word when it is there.
class _Tabs extends StatelessWidget {
  const _Tabs(this.pages, this.onTab, this.counts);
  final PageController pages;
  final ValueChanged<int> onTab;

  /// How many are open, coming up, and closed but not listed yet.
  final List<int> counts;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), scale = MediaQuery.textScalerOf(context);
    const all = _ListTabState.tabs;
    // [near] is 1 for the chosen one and 0 for those that are at least one page away
    TextStyle word(double near) => txt(16, 20, w: 500, color: Color.lerp(l.onTopDim, l.onTop, near));
    final small = txt(12, 16, w: 500), high = scale.scale(16) + 6;
    double wide(String s, TextStyle style) => (TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.ltr, textScaler: scale, maxLines: 1)..layout()).width.ceilToDouble() + 1;
    // A circle around one digit, and longer around more
    final badge = [for (final c in counts) math.max(high, wide('$c', small) + 12)];
    Widget tab(int i, double near) => Row(mainAxisSize: MainAxisSize.min, children: [
          Text(all[i].word, maxLines: 1, style: word(near)),
          const SizedBox(width: 7),
          Container(
            key: Key('count-${all[i].word}'),
            width: badge[i],
            height: high,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Color.lerp(l.countOff, l.countOn, near), borderRadius: BorderRadius.circular(high / 2)),
            child: Text('${counts[i]}', maxLines: 1, style: small.copyWith(color: Color.lerp(l.onCountOff, l.onCountOn, near))),
          ),
        ]);

    return LayoutBuilder(builder: (context, box) {
      const least = 14.0;
      final room = box.maxWidth.clamp(0, 520).toDouble(), end = all.length - 1;
      var width = [for (final (i, p) in all.indexed) wide(p.word, word(1)) + 7 + badge[i]];
      final sum = width.fold(0.0, (a, b) => a + b), most = room - least * end;
      if (sum > most) width = [for (final w in width) w * most / sum];
      final gap = (room - width.fold(0.0, (a, b) => a + b)) / end, left = [0.0];
      for (final w in width.take(end)) {
        left.add(left.last + w + gap);
      }
      return AnimatedBuilder(
        animation: pages,
        builder: (context, _) {
          final at = (pages.hasClients && pages.position.hasContentDimensions ? pages.page ?? 0.0 : 0.0).clamp(0.0, end.toDouble()), now = at.round(), a = at.floor(), b = at.ceil(), part = at - a;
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
                  label: '${p.word}, ${counts[i]}${p == Phase.closed ? ' waiting to list' : ''}',
                  excludeSemantics: true,
                  onTap: () => onTab(i),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTab(i),
                    child: Padding(
                      padding: EdgeInsets.only(left: i == 0 ? 0 : gap / 2, right: i == end ? 0 : gap / 2),
                      child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: tab(i, (1 - (at - i).abs()).clamp(0.0, 1.0)))),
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
