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
  Phase? _tab = Phase.open;

  /// Cards the person opened or closed themselves, and sections where all are open.
  final _open = <int, bool>{};
  final _all = <Phase>{};

  bool _on(Ipo x) => _open[x.id] ?? _all.contains(x.phase);

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), ipos = app.ipos.toList();
    final parts = {for (final p in Phase.values) p: part(ipos, p, app.order)};
    final wide = MediaQuery.sizeOf(context).width, side = 20 + (wide > 1160 ? (wide - 1160) / 2 : 0.0);
    final n = ((wide.clamp(0, 1160) - 20) / 350).floor().clamp(1, 3);
    return RefreshIndicator(
      onRefresh: app.pull,
      color: Look.of(context).own,
      backgroundColor: Look.of(context).card,
      child: ListView(
        controller: widget.scroll,
        padding: const EdgeInsets.only(bottom: Shell.room),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _Top(tab: _tab, parts: parts, side: side, onTab: (p) => setState(() {
                _tab = p;
                _open.clear();
                _all.clear();
              })),
          if (Picked.needed(app, sort: true)) Padding(padding: EdgeInsets.fromLTRB(side, 6, side, 0), child: const Picked(sort: true)) else const SizedBox(height: 16),
          for (final (i, MapEntry(key: phase, value: list)) in parts.entries.where((e) => e.value.isNotEmpty && (_tab == null || _tab == e.key)).indexed) ...[
            if (_tab == null) Padding(padding: EdgeInsets.fromLTRB(side, i > 0 ? 12 : 0, side, 6), child: _heading(phase, list)),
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
          if (_tab == null ? ipos.isEmpty : parts[_tab]!.isEmpty) Padding(padding: EdgeInsets.fromLTRB(side, 24, side, 40), child: Text(_none(app), style: txt(16, 22, color: Look.of(context).ink))),
          Padding(padding: EdgeInsets.fromLTRB(side, 28, side, 0), child: const _End()),
        ],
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
            TextSpan(text: phase.word, style: txt(16, 22, w: 600, color: l.ink, track: -.01), children: [
              if (ends > 0) TextSpan(text: '  $ends closing today', style: txt(13, 22, w: 500, color: l.bad)),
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
          child: Text(every ? 'Hide details' : 'Show details', style: txt(13, 20, w: 500, color: l.mid)),
        ),
      ),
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
        TextSpan(text: 'How ratings work', style: txt(12, 18, w: 600, color: l.own)),
      ])),
    );
  }
}

/// Name, freshness, the best IPO of the moment, and the sections.
class _Top extends StatelessWidget {
  const _Top({required this.tab, required this.parts, required this.side, required this.onTab});
  final Phase? tab;
  final Map<Phase, List<Ipo>> parts;
  final double side;
  final ValueChanged<Phase?> onTab;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context), wide = MediaQuery.sizeOf(context).width;
    final size = (wide * .05).clamp(17, 20).toDouble();
    final (:label, :ipo) = headline(app.ipos, mainboard: app.kinds['Mainboard']!, sme: app.kinds['SME']!);
    return Container(
      padding: EdgeInsets.fromLTRB(side, 14, side, 10),
      decoration: BoxDecoration(color: l.card, border: Border(bottom: BorderSide(color: l.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 40,
            height: 40,
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(11), border: Border.all(color: l.line)),
            child: ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.asset('assets/icon.png', excludeFromSemantics: true, filterQuality: FilterQuality.medium)),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(text: 'IPO ', style: txt(18, 22, w: 700, color: l.ink, track: -.03), children: [TextSpan(text: 'Flag', style: TextStyle(color: l.own))])),
              Text('Updated ${stamp(app.figures!.at)}', style: txt(12, 16, color: l.dim)),
            ]),
          ),
          const Funnel(sort: true),
          Transform.translate(offset: const Offset(12, 0), child: Turning(on: app.busy, child: SignButton(Sign.again, label: 'Refresh', size: 21, onTap: app.pull))),
        ]),
        const SizedBox(height: 10),
        if (ipo == null)
          SizedBox(height: 44, child: Align(alignment: Alignment.centerLeft, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(size, 44, w: 600, color: l.ink, track: -.025))))
        else
          Tap(
            radius: 8,
            onTap: () => openIpo(context, ipo.id),
            child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text(wide <= 350 ? label.replaceFirst('open ', '') : label, style: txt(13, 44, color: l.dim)),
              const SizedBox(width: 8),
              Flexible(child: Text(ipo.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(size, 44, w: 600, color: l.ink, track: -.025))),
              const SizedBox(width: 8),
              Text(ipo.pct, style: txt(size, 44, w: 600, color: l.tone(ipo.level), track: -.025)),
            ]),
          ),
        if (app.failed)
          const Padding(padding: EdgeInsets.only(top: 4, bottom: 10), child: Warn('Couldn’t reach the internet. These are the last figures saved on your phone.'))
        else if (app.figures!.old)
          const Padding(padding: EdgeInsets.only(top: 4, bottom: 10), child: Warn('These figures are older than usual. Check your broker app before you apply.')),
        if (!app.failed && !app.figures!.old) const SizedBox(height: 4),
        _Tabs(tab, {for (final MapEntry(:key, :value) in parts.entries) key: value.length}, onTab),
      ]),
    );
  }
}

/// Each section is as wide as its own words need, and they share what is left over.
class _Tabs extends StatelessWidget {
  const _Tabs(this.tab, this.count, this.onTab);
  final Phase? tab;
  final Map<Phase, int> count;
  final ValueChanged<Phase?> onTab;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), scale = MediaQuery.textScalerOf(context), narrow = MediaQuery.sizeOf(context).width < 375;
    final all = [null, Phase.open, Phase.upcoming, Phase.closed];
    TextSpan words(Phase? p) {
      final on = p == tab;
      return TextSpan(text: p?.word ?? 'All', style: txt(13, 20, w: on ? 600 : 500, color: on ? l.ink : l.dim), children: [
        if (p != null) TextSpan(text: ' ', style: txt(13, 20).copyWith(letterSpacing: 1.5)),
        if (p != null) TextSpan(text: '${count[p]}', style: txt(13, 20, w: on ? 600 : 500, color: on ? l.own : l.dim)),
      ]);
    }

    return LayoutBuilder(builder: (context, box) {
      final need = [
        for (final p in all) (TextPainter(text: words(p), textDirection: TextDirection.ltr, textScaler: scale, maxLines: 1)..layout()).width + (narrow ? 4 : 12),
      ];
      final sum = need.fold(0.0, (a, b) => a + b), extra = (box.maxWidth - 4 - sum) / 4;
      return Stack(alignment: Alignment.center, children: [
        Positioned.fill(child: Container(margin: const EdgeInsets.symmetric(vertical: 4), decoration: BoxDecoration(color: l.soft, borderRadius: BorderRadius.circular(11)))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(children: [
            for (final (i, p) in all.indexed)
              Expanded(
                flex: ((need[i] + (extra > 0 ? extra : 0)) * 10).round(),
                child: Semantics(
                  button: true,
                  selected: p == tab,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTab(p),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 32),
                        alignment: Alignment.center,
                        decoration: p == tab
                            ? BoxDecoration(color: l.card, borderRadius: BorderRadius.circular(9), boxShadow: const [BoxShadow(color: Color(0x1A000000), offset: Offset(0, 1), blurRadius: 2)])
                            : null,
                        child: FittedBox(fit: BoxFit.scaleDown, child: Text.rich(words(p), maxLines: 1)),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ]);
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
