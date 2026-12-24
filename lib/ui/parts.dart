import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/logos.dart';
import '../core/ipo.dart';
import '../core/when.dart';
import 'icons.dart';
import 'look.dart';
import 'scope.dart';

/// Something to tap, with a quiet mark of the finger.
class Tap extends StatelessWidget {
  const Tap({super.key, required this.onTap, required this.child, this.radius = 0, this.label, this.selected, this.checked, this.expanded, this.heading = false});
  final VoidCallback onTap;
  final Widget child;
  final double radius;

  /// For people who listen to the screen. Without it, the texts inside are read.
  final String? label;
  final bool? selected, checked, expanded;
  final bool heading;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        selected: selected,
        checked: checked,
        expanded: expanded,
        excludeSemantics: label != null,
        onTap: label == null ? null : onTap,
        child: Material(type: MaterialType.transparency, child: Fading(onTap: onTap, radius: radius, child: child)),
      );
}

/// Something without a colour of its own that fades a little while a finger is on it.
class Fading extends StatefulWidget {
  const Fading({super.key, required this.onTap, required this.child, this.radius = 0, this.still = false});
  final VoidCallback? onTap;
  final Widget child;
  final double radius;
  final bool still;
  @override
  State<Fading> createState() => _FadingState();
}

class _FadingState extends State<Fading> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: widget.onTap,
        onHighlightChanged: widget.still ? null : (v) => mounted ? setState(() => _down = v) : null,
        borderRadius: BorderRadius.circular(widget.radius),
        child: AnimatedOpacity(opacity: _down ? .5 : 1, duration: const Duration(milliseconds: 90), child: widget.child),
      );
}

/// A sign alone, in a square that is easy to hit.
class SignButton extends StatelessWidget {
  const SignButton(this.sign, {super.key, required this.label, required this.onTap, this.size, this.color, this.dot = false});
  final Sign sign;
  final String label;
  final VoidCallback onTap;
  final double? size;
  final Color? color;

  /// A small mark: something is set here.
  final bool dot;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Tap(
        label: label,
        radius: 22,
        onTap: onTap,
        child: SizedBox.square(
          dimension: 44,
          child: Stack(alignment: Alignment.center, children: [
            Draw(sign, size: size, color: color ?? l.mid),
            if (dot)
              Positioned(
                top: 9,
                right: 8,
                child: Container(width: 13, height: 13, decoration: BoxDecoration(shape: BoxShape.circle, color: l.green ? const Color(0xFFFFC44D) : l.own, border: Border.all(color: l.top, width: 2))),
              ),
          ]),
        ),
      ),
    );
  }
}

/// A wide round button: quiet, good (the main thing to do) or on.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.onTap, this.good = false, this.on, this.high = 50, this.color});
  final String text;
  final VoidCallback onTap;
  final bool good;

  /// For a button that switches something on and off.
  final bool? on;
  final double high;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final (back, ink) = on == true ? (l.ownSoft, l.ownInk) : good ? (l.own, l.onOwn) : (color ?? l.soft, l.ink);
    return Material(
      color: back,
      borderRadius: BorderRadius.circular(25),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        toggled: on,
        child: InkWell(
          onTap: onTap,
          highlightColor: l.press,
          child: Container(
            constraints: BoxConstraints(minHeight: high),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(text, textAlign: TextAlign.center, style: txt(14, 20, w: 500, color: ink)),
          ),
        ),
      ),
    );
  }
}

/// The bell of an IPO: a reminder on the day it opens or closes.
class Bell extends StatelessWidget {
  const Bell(this.ipo, {super.key, this.wide = false, this.high = 50});
  final Ipo ipo;
  final bool wide;
  final double high;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context), on = app.bell(ipo.id);
    final label = ipo.phase == Phase.upcoming ? 'Remind me when it opens' : 'Remind me on closing day';
    void tap() {
      if (app.phone.browser) {
        launchUrl(calendar(ipo), webOnlyWindowName: '_blank');
        return;
      }
      HapticFeedback.selectionClick();
      app.toggleBell(ipo.id);
      if (app.bell(ipo.id)) app.phone.mayRemind();
      say(context, app.bell(ipo.id) ? 'Reminder on, at ${oclock(app.remindAt)}: ${remindDays(ipo, app.remindAt, bids: !ipo.done)}.' : 'Reminder off.${ipo.good ? ' Must apply and Can apply IPOs still remind you by themselves.' : ''}');
    }

    if (wide) return Pill(on ? 'Reminder on, tap to turn off' : label, on: on, high: high, onTap: tap);
    return Semantics(
      button: true,
      toggled: on,
      label: label,
      excludeSemantics: true,
      onTap: tap,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          color: on ? l.ownSoft : l.soft,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: tap, highlightColor: l.press, child: SizedBox.square(dimension: high, child: Center(child: Draw(Sign.bell, color: on ? l.ownInk : l.ink, fill: on)))),
        ),
      ),
    );
  }
}

/// The website can't remind anyone by itself, so there the bell opens Google Calendar with the reminder filled in.
Uri calendar(Ipo x) {
  final soon = x.phase == Phase.upcoming, d = (soon ? x.facts.open : x.facts.close).replaceAll('-', '');
  return Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': '${x.name} IPO ${soon ? 'opens' : 'closes'} today',
    'dates': '${d}T100000/${d}T103000',
    'ctz': 'Asia/Kolkata',
    'details': soon ? 'Bidding is open from 10 am.' : 'Last day to apply. Approve the UPI request by 5 pm.',
  });
}

/// Hands [text] to the phone's share menu. A browser without one copies it.
Future<void> share(BuildContext context, String text, {String? about}) async {
  try {
    await SharePlus.instance.share(ShareParams(text: text, subject: about, mailToFallbackEnabled: false));
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) say(context, 'Copied. Paste it where you want to share it.');
  }
}

/// A few words about what a tap just did. They go away by themselves.
void say(BuildContext context, String text) {
  final l = Look.of(context, listen: false), wide = MediaQuery.sizeOf(context).width, side = wide > 560 ? (wide - 528) / 2 : 16.0;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: l.dark ? (l.green ? l.ownSoft : l.track) : l.ink,
      elevation: 3,
      duration: const Duration(seconds: 6),
      // Above the buttons at the bottom, so that they can be tapped again at once.
      margin: EdgeInsets.fromLTRB(side, 0, side, 92 + MediaQuery.viewPaddingOf(context).bottom),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Text(text, style: txt(14, 20, w: 500, color: Colors.white)),
    ));
}

/// The coming days on which the phone reminds about this IPO, like "closing 24 Dec, allotment 28 Dec". The reminder comes at
/// that time, so today only counts before that.
String remindDays(Ipo x, String at, {required bool bids}) {
  final f = x.facts, t = today(), from = india().toIso8601String().substring(11, 16).compareTo(at) >= 0 ? plus(t, 1) : t;
  return [
    if (bids) ('opening', f.open),
    if (bids) ('closing', f.close),
    ('allotment', f.allot),
    ('listing', f.list),
  ].where((d) => d.$2.compareTo(from) >= 0).map((d) => '${d.$1} ${day(d.$2)}').join(', ');
}

/// "I’ve applied", and undoing that.
class Applied extends StatelessWidget {
  const Applied(this.ipo, {super.key, this.high = 50});
  final Ipo ipo;
  final double high;
  @override
  Widget build(BuildContext context) => Pill(
        ipo.done ? 'Applied, tap to undo' : 'I’ve applied',
        good: ipo.good,
        on: ipo.done ? true : null,
        high: high,
        onTap: () {
          final app = AppScope.of(context, listen: false), days = remindDays(ipo, app.remindAt, bids: false);
          HapticFeedback.selectionClick();
          app.toggleApplied(ipo.id);
          say(
            context,
            !app.applied(ipo.id)
                ? 'No longer marked as applied.'
                : app.phone.browser
                ? 'Marked as applied.${days.isEmpty ? '' : ' Next: $days.'}'
                : !app.reminds
                    ? 'Marked as applied. Turn on Daily reminder in Settings to hear about allotment and listing.'
                    : 'Marked as applied. You’ll get a reminder at ${oclock(app.remindAt)}: $days.',
          );
        },
      );
}

/// A small name over its value.
class Kv extends StatelessWidget {
  const Kv(this.k, this.v, {super.key, this.size = 14, this.w = 500, this.color});
  final String k, v;
  final double size;
  final int w;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return MergeSemantics(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: txt(12, 16, color: l.dim)),
        const SizedBox(height: 3),
        Text(v, style: txt(size, 18, w: w, color: color ?? l.ink)),
      ]),
    );
  }
}

/// Things side by side in columns of these widths.
class Grid extends StatelessWidget {
  const Grid(this.children, {super.key, this.flex = const [19, 20, 22], this.gap = 8, this.rowGap = 14});
  final List<Widget> children;
  final List<int> flex;
  final double gap, rowGap;
  @override
  Widget build(BuildContext context) {
    final n = flex.length;
    return Column(children: [
      for (var i = 0; i < children.length; i += n) ...[
        if (i > 0) SizedBox(height: rowGap),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var k = 0; k < n; k++) ...[
            if (k > 0 && gap > 0) SizedBox(width: gap),
            Expanded(flex: flex[k], child: i + k < children.length ? children[i + k] : const SizedBox()),
          ],
        ]),
      ],
    ]);
  }
}

/// The sign of an IPO that big investors want, in the top right corner of its card. Two of its corners are round: the one it
/// shares with the card and the one across.
class Fire extends StatelessWidget {
  const Fire({super.key});
  static const size = 30.0;

  /// The free space between it and what stands next to it.
  static const gap = 12.0;

  /// Puts it onto a card.
  static Widget on(Ipo x, {required Widget child}) => !x.hot ? child : Stack(children: [child, const Positioned(top: 0, right: 0, child: IgnorePointer(child: Fire()))]);

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'QIB more than 50 times',
        child: Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(color: Look.of(context).soft, borderRadius: const BorderRadius.only(topRight: Radius.circular(20), bottomLeft: Radius.circular(12))),
          child: Image.asset('assets/fire.png', excludeFromSemantics: true, filterQuality: FilterQuality.medium),
        ),
      );
}

/// The rating as an upright bar in four parts, filled from the bottom, so that it can be read without telling the colours apart.
class Mark extends StatelessWidget {
  const Mark(this.level, {super.key, this.high});
  final Level level;
  final double? high;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return SizedBox(
      width: 4,
      height: high,
      child: Column(spacing: 2, children: [
        for (var k = 3; k >= 0; k--) Expanded(child: DecoratedBox(decoration: BoxDecoration(color: k > level.index ? l.track : l.bar(level), borderRadius: BorderRadius.circular(1.5)), child: const SizedBox.expand())),
      ]),
    );
  }
}

/// GMP and profit at the top right of a card, in the colour of the rating. Like a small table: the words start at one place,
/// the figures at another, all in one size, behind the mark of the rating.
class Tile extends StatelessWidget {
  const Tile(this.ipo, {super.key, this.big = false});
  final Ipo ipo;

  /// On its own page everything is one point larger.
  final bool big;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), more = big ? 1.0 : 0.0;
    final tight = MediaQuery.sizeOf(context).width <= 350 || MediaQuery.textScalerOf(context).scale(10) > 12, gap = SizedBox(width: tight ? 6 : 8);
    // As wide as most amounts, so that it starts at the same place on every card.
    final least = BoxConstraints(minWidth: MediaQuery.textScalerOf(context).scale(tight || big ? 0 : 57));
    // Room for the fire in the corner beside GMP. Profit stands below it, so the figures start at the same place on every card.
    // The card itself keeps 17 free at its edge.
    final end = ipo.hot && !big ? Fire.size + Fire.gap - 17 : 0.0;
    TableRow row(String name, String value, Color word, Color figure, {String? says, double end = 0}) => TableRow(children: [
          Text(name, semanticsLabel: says, style: txt(12 + more, 20, color: word)),
          gap,
          Container(constraints: least, padding: EdgeInsets.only(right: end), child: Text(value, softWrap: false, style: txt(14 + more, 20, w: 500, color: figure))),
        ]);
    Widget table(List<TableRow> rows) => Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          defaultVerticalAlignment: TableCellVerticalAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: rows,
        );
    final c = l.tone(ipo.level), high = MediaQuery.textScalerOf(context).scale(20);
    return MergeSemantics(
      child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Mark(ipo.level, high: high * (ipo.gmp == null ? 1 : 2) - 6)),
        SizedBox(width: tight ? 8 : 10),
        table([
          row('GMP', ipo.pct, c, c, says: '${ipo.level.word}, GMP', end: end),
          if (ipo.gmp != null) row('Profit', rs(ipo.earn), c, c),
        ]),
      ]),
    );
  }
}

/// The company's own logo, or the first letters of its name until there is one.
class LogoBox extends StatefulWidget {
  const LogoBox(this.facts, {super.key, this.size = 44, this.kind = false});
  final Facts facts;
  final double size;

  /// With Main or SME along the lower edge, a little higher for that.
  final bool kind;
  @override
  State<LogoBox> createState() => _LogoBoxState();
}

class _LogoBoxState extends State<LogoBox> {
  Art? _art;
  String? _at;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(LogoBox old) {
    super.didUpdateWidget(old);
    _load();
  }

  Future<void> _load() async {
    final at = widget.facts.logo, logos = LogoScope.of(context);
    if (at == _at && _art != null) return;
    _at = at;
    _art = at == null ? null : logos.now(at);
    if (at == null || _art != null) return;
    final art = await logos.of(at);
    if (mounted && at == _at && art != null) setState(() => _art = art);
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), art = _art, s = widget.size;
    final kind = widget.kind, sme = widget.facts.type == 'SME', shape = BorderRadius.circular(s < 44 ? 11 : 12);
    final logo = art == null
        ? MediaQuery.withNoTextScaling(child: Text([for (final w in widget.facts.name.split(' ').take(2)) if (w.isNotEmpty) w[0]].join(), style: txt(14, 20, w: 500, color: l.onChip)))
        : CustomPaint(size: Size(s - 8, kind ? s - 14 : s - 8), painter: _LogoPen(art));
    // Dark strips on white cards, and lighter ones on dark cards, so that the whole box stands out from the card
    final (bed, word) = switch ((l.dark, sme)) {
      (false, true) => (const Color(0xFF26282B), Colors.white),
      (false, false) => (const Color(0xFF666D75), Colors.white),
      (true, true) => (const Color(0xFF6A727B), Colors.white),
      (true, false) => (const Color(0xFFC6CBD1), const Color(0xFF26282B)),
    };
    final strip = Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 14,
      child: ColoredBox(
        color: bed,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 1),
          child: Center(child: MediaQuery.withNoTextScaling(child: Text(sme ? 'SME' : 'Main', softWrap: false, style: txt(10, 12, w: 500, color: word)))),
        ),
      ),
    );
    return Semantics(
      label: kind ? widget.facts.type : null,
      excludeSemantics: true,
      child: Container(
        width: s,
        height: kind ? s + 6 : s,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: art == null ? l.chip : Colors.white, borderRadius: shape),
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(bottom: kind ? 14 : 0, child: Center(child: logo)),
          // White needs no outline on a dark card: it would only make the box smaller than its strip
          if (!l.dark) Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(borderRadius: shape, border: Border.all(color: l.line)))),
          if (kind) strip, // over the outline
        ]),
      ),
    );
  }
}

class _LogoPen extends CustomPainter {
  const _LogoPen(this.art);
  final Art art;
  @override
  void paint(Canvas canvas, Size size) {
    final fit = applyBoxFit(BoxFit.contain, art.part.size, size);
    canvas.drawImageRect(art.image, art.part, Alignment.center.inscribe(fit.destination, Offset.zero & size), Paint()..filterQuality = ui.FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_LogoPen old) => old.art != art;
}

/// "Two sites differ", or "Only one site shows GMP". Nothing when all is well.
class Differ extends StatelessWidget {
  const Differ(this.ipo, {super.key});
  final Ipo ipo;
  static bool needed(Ipo x) => x.apart != null || x.lone;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: l.soft, borderRadius: BorderRadius.circular(9)),
      child: MergeSemantics(
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(child: Text(ipo.lone ? 'Only one site shows GMP' : 'Two sites differ', style: txt(12, 16, color: l.mid))),
          if (ipo.apart case (final a, final b)) Text('GMP ${rs(a)}–${inr(b)}', style: txt(12, 16, w: 500, color: l.ink)),
        ]),
      ),
    );
  }
}

/// What a share cost on its first trade and what it costs now, side by side, each with its change from the price of the IPO.
class Prices extends StatelessWidget {
  const Prices(this.ipo, {super.key});
  final Ipo ipo;

  /// The space between the two boxes.
  static const gap = 8.0;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), f = ipo.facts;
    Widget box(String name, num? price) => Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 7, 8, 8),
            decoration: BoxDecoration(color: l.soft, borderRadius: BorderRadius.circular(10)),
            child: MergeSemantics(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: txt(12, 16, color: l.mid)),
                const SizedBox(height: 2),
                if (price == null)
                  Text(ipo.blank, style: txt(14, 18, w: 500, color: l.dim))
                else
                  Text.rich(TextSpan(text: rs(price), style: txt(14, 18, w: 500, color: l.ink), children: [
                    const TextSpan(text: '  '),
                    TextSpan(text: percent(ipo.gain(price)), style: txt(12, 18, w: 500, color: l.change(ipo.gain(price)))),
                  ])),
              ]),
            ),
          ),
        );
    return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [box('Listing price', f.listed), const SizedBox(width: gap), box('Current price', f.now)]));
  }
}

/// What the smallest bid makes: by the GMP, at the listing and now.
class Profits extends StatelessWidget {
  const Profits(this.ipo, {super.key});
  final Ipo ipo;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), f = ipo.facts;
    Widget one(String name, num? price, {bool guess = false}) {
      final v = price == null ? null : ipo.made(price);
      return Kv(name, v == null ? '–' : rs(v), color: v == null ? l.dim : guess ? l.mid : l.change(v));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Small('Profit on ${ipo.sme ? '' : '1 lot, '}${inr(f.qty)} shares'),
      const SizedBox(height: 12),
      Grid(flex: const [1, 1, 1], [
        one('By GMP', ipo.gmp == null ? null : f.price + ipo.gmp!, guess: true),
        one('At listing', f.listed),
        one('Now', f.now),
      ]),
    ]);
  }
}

/// Two or more choices side by side, one of them chosen.
class Choice<T> extends StatelessWidget {
  const Choice(this.all, this.chosen, this.onChoose, {super.key, this.back});
  final Map<T, String> all;
  final T chosen;
  final ValueChanged<T> onChoose;
  final Color? back;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: back ?? l.soft, borderRadius: BorderRadius.circular(25)),
      child: Row(children: [
        for (final (i, MapEntry(:key, :value)) in all.entries.indexed) ...[
          if (i > 0) const SizedBox(width: 2),
          Expanded(
            child: Material(
              color: key == chosen ? l.chosen : Colors.transparent,
              borderRadius: BorderRadius.circular(22),
              clipBehavior: Clip.antiAlias,
              child: Semantics(
                button: true,
                selected: key == chosen,
                inMutuallyExclusiveGroup: true,
                child: InkWell(
                  onTap: () => onChoose(key),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    child: Text(value, style: txt(14, 20, w: 500, color: key == chosen ? l.onChosen : l.mid)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// The same for a detail: hardly higher than its words, though a finger finds it as easily.
class SmallChoice<T> extends StatelessWidget {
  const SmallChoice(this.all, this.chosen, this.onChoose, {super.key});
  final Map<T, String> all;
  final T chosen;
  final ValueChanged<T> onChoose;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Stack(children: [
      Positioned.fill(top: 8, bottom: 8, child: DecoratedBox(decoration: BoxDecoration(color: l.soft, borderRadius: BorderRadius.circular(20)))),
      Row(mainAxisSize: MainAxisSize.min, children: [
        for (final (i, MapEntry(:key, :value)) in all.entries.indexed)
          Semantics(
            button: true,
            selected: key == chosen,
            inMutuallyExclusiveGroup: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChoose(key),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                padding: EdgeInsets.fromLTRB(i == 0 ? 2 : 0, 10, i == all.length - 1 ? 2 : 0, 10),
                child: Container(
                  alignment: Alignment.center,
                  constraints: const BoxConstraints(minHeight: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 2),
                  decoration: BoxDecoration(color: key == chosen ? l.chosen : null, borderRadius: BorderRadius.circular(18)),
                  child: Text(value, style: txt(12, 16, w: 500, color: key == chosen ? l.onChosen : l.mid)),
                ),
              ),
            ),
          ),
      ]),
    ]);
  }
}

/// A white card on a page, with its heading.
class Panel extends StatelessWidget {
  const Panel({super.key, this.title, this.side, this.chip, required this.children, this.padding = const EdgeInsets.fromLTRB(24, 20, 24, 22)});
  final String? title, side;

  /// Stands at the end of the title.
  final Widget? chip;
  final List<Widget> children;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), narrow = MediaQuery.sizeOf(context).width < 375;
    return Material(
      color: l.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: l.rim)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: narrow ? padding.copyWith(left: padding.left - 8, right: padding.right - 8) : padding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title != null)
            Row(children: [
              Expanded(child: Semantics(header: true, child: Text(title!, style: txt(16, 22, w: 500, color: l.ink)))),
              if (side != null) Padding(padding: const EdgeInsets.only(left: 12), child: Text(side!, style: txt(12, 16, color: l.dim))),
              if (chip != null) Padding(padding: const EdgeInsets.only(left: 12), child: chip),
            ]),
          ...children,
        ]),
      ),
    );
  }
}

/// Whether one can bid, in a word and its colour.
class PhaseChip extends StatelessWidget {
  const PhaseChip(this.phase, {super.key});
  final Phase phase;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final (word, back, ink) = switch (phase) {
      Phase.upcoming => ('Upcoming', l.warn, l.warnInk),
      Phase.open => ('Open', l.goodSoft, l.goodInk),
      Phase.closed || Phase.listed => ('Closed', l.soft, l.mid),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(11)),
      child: Text(word, style: txt(12, 16, w: 500, color: ink)),
    );
  }
}

/// Small grey words of explanation.
class Small extends StatelessWidget {
  const Small(this.text, {super.key, this.top = 0, this.line = 16, this.align});
  final String text;
  final double top, line;
  final TextAlign? align;
  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.only(top: top), child: Text(text, textAlign: align, style: txt(12, line, color: Look.of(context).dim)));
}

/// A large number with a few words after it.
class Large extends StatelessWidget {
  const Large(this.number, this.words, {super.key});
  final String number, words;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text.rich(
        TextSpan(text: number, style: txt(32, 36, w: 500, color: l.ink), children: [
          if (words.isNotEmpty) TextSpan(text: '  $words', style: txt(14, 20, color: l.dim)),
        ]),
      ),
    );
  }
}

/// Words that lead somewhere.
class Lead extends StatelessWidget {
  const Lead(this.text, {super.key, required this.onTap});
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Tap(
          radius: 10,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [Text(text, style: txt(14, 20, w: 500, color: Look.of(context).own))]),
          ),
        ),
      );
}

/// Numbers in columns. The first cell of a row is its name.
class Sheet extends StatelessWidget {
  const Sheet(this.heads, this.widths, this.rows, {super.key});
  final List<String> heads;
  final List<int> widths;

  /// Rows that are a part of the one above stand in a little, in grey.
  final List<({List<String> cells, bool part})> rows;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), small = MediaQuery.sizeOf(context).width < 375 ? 1.0 : 0.0;
    Widget row(List<Widget> cells, {bool last = false}) => DecoratedBox(
          decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: l.line))),
          child: MergeSemantics(
            child: Row(children: [
              for (final (i, c) in cells.indexed) Expanded(flex: widths[i], child: Align(alignment: i == 0 ? Alignment.centerLeft : Alignment.centerRight, child: c)),
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(children: [
        row([
          for (final h in heads) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(h, textAlign: h == heads.first ? TextAlign.start : TextAlign.end, style: txt(12 - small, 18, color: l.dim))),
        ]),
        for (final r in rows)
          row(last: r == rows.last, [
            for (final (i, c) in r.cells.indexed)
              Padding(
                padding: EdgeInsets.fromLTRB(i == 0 && r.part ? 12 : 0, 11, 0, 11),
                child: Text(
                  c,
                  textAlign: i == 0 ? TextAlign.start : TextAlign.end,
                  style: txt(14 - small, 20, w: c.endsWith('x') ? 500 : i == 0 && !r.part ? 500 : 400, color: r.part ? l.dim : l.ink),
                ),
              ),
          ]),
      ]),
    );
  }
}

/// A row in the settings: a sign, a name, a few words, and what is at its end.
class Option extends StatelessWidget {
  const Option(this.name, {super.key, this.sign, this.more, this.end, this.onTap, this.first = false, this.color, this.toggled, this.still = false});
  final String name;
  final Sign? sign;
  final String? more;
  final Widget? end;
  final VoidCallback? onTap;
  final bool first;
  final Color? color;
  final bool? toggled;

  /// The row stays as it is while it is pressed: the button at its end shows the press instead. A switch does that by moving.
  final bool still;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Semantics(
      button: onTap != null && toggled == null,
      toggled: toggled,
      child: Fading(
        onTap: onTap,
        still: still || toggled != null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 62),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: first ? null : BoxDecoration(border: Border(top: BorderSide(color: l.line))),
          child: Row(children: [
            if (sign != null) ...[
              Container(width: 38, height: 38, alignment: Alignment.center, decoration: BoxDecoration(color: l.chip, borderRadius: BorderRadius.circular(12)), child: Draw(sign!, size: 21, color: l.onChip)),
              const SizedBox(width: 13),
            ],
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: txt(14, 20, color: color ?? l.ink)),
                if (more != null) Text(more!, style: txt(12, 17, color: l.dim)),
              ]),
            ),
            if (end != null) ...[const SizedBox(width: 14), end!] else if (onTap != null && toggled == null) ...[const SizedBox(width: 14), Draw(Sign.next, color: l.dim)],
          ]),
        ),
      ),
    );
  }
}

/// The switch at the end of a row.
class Flip extends StatelessWidget {
  const Flip(this.on, {super.key});
  final bool on;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 48,
      height: 28,
      padding: const EdgeInsets.all(3),
      alignment: on ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(color: on ? l.own : l.edge, borderRadius: BorderRadius.circular(14)),
      child: Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, color: on ? l.onOwn : Colors.white)),
    );
  }
}

/// A yellow box with something to know.
class Warn extends StatelessWidget {
  const Warn(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: l.warn, borderRadius: BorderRadius.circular(14)),
        child: Text(text, style: txt(14, 20, color: l.ink)),
      ),
    );
  }
}

/// Who made this, the same line as in Tosslo.
class Credit extends StatelessWidget {
  const Credit({super.key, this.clear = false});

  /// In the colour of the main text, to be read at a glance.
  final bool clear;
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Created with love by Mehul Golani',
        excludeSemantics: true,
        child: Text.rich(
          const TextSpan(children: [
            TextSpan(text: 'Created with '),
            WidgetSpan(alignment: PlaceholderAlignment.middle, child: Draw(Sign.heart, size: 14, color: Color(0xFFE8304A))),
            TextSpan(text: ' by Mehul Golani'),
          ]),
          textAlign: TextAlign.center,
          style: txt(14, 20, w: clear ? 500 : 400, color: clear ? Look.of(context).ink : Look.of(context).dim),
        ),
      );
}

/// Opens from the bottom, over a darker screen. A [tall] one takes most of the screen, whatever is in it, and scrolls by itself.
Future<void> showSheet(BuildContext context, WidgetBuilder builder, {bool tall = false}) {
  final look = Look.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: look.bg,
    barrierColor: const Color(0x73000000),
    elevation: 0,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    constraints: BoxConstraints(maxWidth: 520, maxHeight: MediaQuery.sizeOf(context).height * (tall ? .92 : .85)),
    builder: (c) => tall ? SizedBox.expand(child: builder(c)) : SafeArea(
      top: false,
      child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 20, 24, 20), child: builder(c)),
    ),
  );
}

/// The heading of a popup, with a button to close it.
class SheetHead extends StatelessWidget {
  const SheetHead(this.title, {super.key, this.under, this.lead, this.close = 'Done'});
  final String title, close;
  final String? under;
  final Widget? lead;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(children: [
        if (lead != null) ...[lead!, const SizedBox(width: 12)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(title, style: txt(18, 22, w: 500, color: l.ink))),
            if (under != null) Text(under!, style: txt(12, 16, color: l.dim)),
          ]),
        ),
        Tap(
          radius: 10,
          onTap: () => Navigator.pop(context),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(left: 8),
            child: Text(close, style: txt(14, 20, w: 500, color: l.green ? l.own : l.mid)),
          ),
        ),
      ]),
    );
  }
}
