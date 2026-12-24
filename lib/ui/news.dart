import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';
import '../core/notes.dart';
import '../core/when.dart';
import 'allotment.dart';
import 'check.dart';
import 'details.dart';
import 'icons.dart';
import 'look.dart';
import 'parts.dart';
import 'scope.dart';

void openNews(BuildContext context) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const NewsPage()));

/// The bell in the header of the first screen. It has a mark while there is something the person has not read.
class NewsBell extends StatelessWidget {
  const NewsBell({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), n = app.notes.where(app.unread).length;
    return SignButton(Sign.bell, label: n == 0 ? 'Notifications' : 'Notifications, $n new', size: 21, color: Look.of(context).onTop, dot: n > 0, onTap: () => openNews(context));
  }
}

/// The notifications of the last seven days, a card for each.
class NewsPage extends StatefulWidget {
  const NewsPage({super.key});
  @override
  State<NewsPage> createState() => _NewsPageState();
}

class _NewsPageState extends State<NewsPage> {
  /// Those that were new when the page was opened keep their mark until it is left.
  final _fresh = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context), now = app.notes.where(app.unread).toList();
    if (now.isEmpty) return;
    _fresh.addAll([for (final n in now) n.key]);
    WidgetsBinding.instance.addPostFrameCallback((_) => app.mark(now, read: true));
  }

  static String _named(String d) => switch (days(d, today())) { 0 => 'Today', 1 => 'Yesterday', _ => '${weekday(d)} ${day(d)}' };

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context), all = app.notes;
    return CardPage(top: const TopBar('Notifications'), children: [
      if (all.isEmpty)
        Panel(title: 'Nothing new', children: [
          const SizedBox(height: 6),
          Text('New IPOs and allotments show up here by themselves.', style: txt(14, 20, color: l.dim)),
        ]),
      for (final (i, n) in all.indexed)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (i == 0 || all[i - 1].day != n.day)
            Padding(
              padding: EdgeInsets.fromLTRB(4, i == 0 ? 0 : 8, 4, 10),
              child: Semantics(header: true, child: Text(_named(n.day), style: txt(14, 20, w: 500, color: l.mid))),
            ),
          _Card(n, fresh: _fresh.contains(n.key)),
        ]),
      if (all.isNotEmpty) const Small('New IPOs and allotments of the last 7 days.', align: TextAlign.center),
    ]);
  }
}

/// One notification: an allotment with a button to check it, or a new IPO with its price, its smallest bid and its days.
class _Card extends StatelessWidget {
  const _Card(this.note, {required this.fresh});
  final Note note;
  final bool fresh;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), n = note, x = n.ipo, f = x.facts;
    return Material(
      color: l.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: l.rim)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        highlightColor: l.press,
        onTap: () => openIpo(context, x.id),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Stack(clipBehavior: Clip.none, children: [
                LogoBox(f, size: 44),
                if (fresh)
                  Positioned(
                    top: -4,
                    right: -4,
                    child: Semantics(
                      label: 'New',
                      child: Container(width: 13, height: 13, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFD6483F), border: Border.all(color: l.card, width: 2))),
                    ),
                  ),
              ]),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x.name, style: txt(16, 21, w: 500, color: l.ink)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 8, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(color: n.out ? l.goodSoft : l.soft, borderRadius: BorderRadius.circular(8)),
                      child: Text(n.out ? 'Allotment is out' : 'New IPO', style: txt(12, 15, w: 500, color: n.out ? l.goodInk : l.mid)),
                    ),
                    Text([if (n.hour) hour(n.at.toIso8601String()), f.type].join(', '), style: txt(12, 18, color: l.dim)),
                  ]),
                ]),
              ),
              if (n.out) CheckButton(x) else ...[const SizedBox(width: 10), Draw(Sign.next, color: l.dim)],
            ]),
            if (!n.out) ...[
              Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 13), color: l.line),
              Grid(flex: const [20, 20, 20], [Kv('Price', x.band), Kv('Minimum', '${inr(f.qty)} shares'), Kv('Apply', span(f.open, f.close))]),
            ],
          ]),
        ),
      ),
    );
  }
}

class _Words extends StatelessWidget {
  const _Words(this.title, this.text);
  final String title, text;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: txt(14, 20, w: 500, color: l.ink)),
      const SizedBox(height: 1),
      Text(text, style: txt(12, 18, color: l.dim)),
    ]);
  }
}

/// Slides in from the top of the main screens when something has come out in the last day, once for each notification. It leaves
/// by itself, or when it is pushed up.
class NewsBanner extends StatefulWidget {
  const NewsBanner({super.key});
  static const stays = Duration(seconds: 8);
  @override
  State<NewsBanner> createState() => _NewsBannerState();
}

class _NewsBannerState extends State<NewsBanner> with SingleTickerProviderStateMixin {
  late final _slide = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), reverseDuration: const Duration(milliseconds: 200));
  List<Note> _now = const [];
  Timer? _end;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    // The figures of the last time may be old, so it waits for the new ones. Not over another page, where nobody asked for it.
    if (app.busy || !app.news || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final fresh = [for (final n in app.notes) if (n.late && app.untold(n)) n];
    if (fresh.isEmpty) return;
    _now = fresh;
    _slide.forward(from: 0);
    _end?.cancel();
    _end = Timer(NewsBanner.stays, _leave);
    WidgetsBinding.instance.addPostFrameCallback((_) => app.mark(fresh, read: false));
  }

  void _leave() {
    _end?.cancel();
    if (mounted) _slide.reverse();
  }

  @override
  void dispose() {
    _end?.cancel();
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), wide = MediaQuery.sizeOf(context).width, more = _now.length - 1;
    return AnimatedBuilder(
      animation: _slide,
      builder: (context, child) => _slide.isDismissed || _now.isEmpty
          ? const SizedBox()
          : FractionalTranslation(translation: Offset(0, Curves.easeOutCubic.transform(_slide.value) - 1), child: child),
      child: _now.isEmpty
          ? null
          : SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(wide > 560 ? (wide - 528) / 2 : 12, 8, wide > 560 ? (wide - 528) / 2 : 12, 16),
                child: GestureDetector(
                  onVerticalDragEnd: (d) => (d.primaryVelocity ?? 0) < -80 ? _leave() : null,
                  child: Semantics(
                    liveRegion: true,
                    child: DecoratedBox(
                      // Lies over the header with the thin line of a card and hardly any shadow
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: l.dark ? .4 : .1), blurRadius: 18, offset: const Offset(0, 5))]),
                      child: Material(
                        color: l.card,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: l.rim)),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          highlightColor: l.press,
                          onTap: () {
                            final n = _now.first;
                            _leave();
                            if (more > 0) return openNews(context);
                            AppScope.of(context, listen: false).mark([n], read: true);
                            n.out && n.ipo.facts.check != null ? openCheck(context, n.ipo) : openIpo(context, n.ipo.id);
                          },
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                            child: Row(children: [
                              LogoBox(_now.first.ipo.facts),
                              const SizedBox(width: 12),
                              Expanded(child: _Words(_now.first.title, more > 0 ? 'And $more more. Tap to see all.' : _now.first.text)),
                              const SizedBox(width: 10),
                              Draw(Sign.next, color: l.dim),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
