import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../app/checker.dart';
import '../app/desk.dart';
import '../app/state.dart';
import '../core/ipo.dart';
import 'details.dart';
import 'list.dart';
import 'look.dart';
import 'pans.dart';
import 'parts.dart';
import 'scope.dart';

/// The popup with everyone's result. It only asks while it is open.
Future<void> openCheck(BuildContext context, Ipo x) async {
  final checker = CheckerScope.of(context, listen: false)..open(x);
  await showSheet(context, (_) => _Result(x, checker));
}

class _Result extends StatefulWidget {
  const _Result(this.ipo, this.checker);
  final Ipo ipo;
  final Checker checker;
  @override
  State<_Result> createState() => _ResultState();
}

class _ResultState extends State<_Result> {
  Ipo get ipo => widget.ipo;

  @override
  void dispose() {
    widget.checker.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = CheckerScope.of(context), app = AppScope.of(context), l = Look.of(context), people = app.people;
    final page = Uri.parse(ipo.facts.check!), host = page.host;
    Future<void> show(Person? p) async {
      if (app.phone.browser) {
        // The registrar's page opens in a new tab. The PAN is ready to paste there.
        if (p != null) app.phone.copy(p.pan);
        launchUrl(fresh(page), webOnlyWindowName: '_blank');
        return;
      }
      c.stop(); // not two at once
      await Navigator.push(context, MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => RegistrarPage(ipo, p)));
      if (mounted) c.carryOn();
    }

    final rest = c.now == null || c.later;
    final why = switch (c.got[c.unclear.firstOrNull?.pan]?.word) {
      'busy' => 'is too busy to answer',
      'odd' => 'gave an answer the app can’t read',
      _ => 'isn’t responding',
    };
    final next = c.left != null ? 'Checks again by itself in ${c.left} s.' : c.now != null ? 'Checking again now.' : null;

    Widget button(String word, String label, VoidCallback tap) => Tap(
          radius: 10,
          label: label,
          onTap: tap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.only(left: 12),
            child: Text(word, style: txt(14, 20, w: 500, color: l.own)),
          ),
        );
    Widget copy(Person p) => button('Copy and open', 'Copy PAN of ${p.name} and open page', () => show(p));
    Widget recheck(Person p) => button('Recheck', 'Recheck ${p.name}', () => c.recheck(p));

    final List<Widget> body;
    if (people.isEmpty) {
      body = [
        Text('Save a PAN first. Then one tap here shows who got shares.', style: txt(14, 20, color: l.mid)),
        const SizedBox(height: 16),
        Pill('Save a PAN', good: true, onTap: () {
          Navigator.pop(context);
          openPans(context);
        }),
        Lead('Open the registrar’s page', onTap: () => show(null)),
      ];
    } else if (!c.reads) {
      body = [
        _People(people, app.phone.browser ? copy : (p) => _word(c, p, l) ?? button('Check', 'Check ${p.name}', () => show(p))),
        Small(
          app.phone.browser
              ? 'Copies the PAN and opens $host. Choose the IPO there and paste the PAN.'
              : 'This registrar wants ${asks[host] ?? 'more'} from you each time. The app fills in the rest on $host.',
          top: 10,
        ),
      ];
    } else if ((c.missing || ipo.facts.gone) && c.got.isEmpty) {
      final past = ipo.phase == Phase.listed;
      body = [
        Text(past ? 'No longer on the registrar’s page' : ipo.facts.out ? 'Not on the registrar’s page' : 'Result not out yet', style: txt(16, 24, w: 500, color: l.ink)),
        const SizedBox(height: 2),
        Text(
          past
              ? 'Registrars take a result down some time after the listing. Results you check while they are there stay in this app.'
              : ipo.facts.out
                  ? '$host doesn’t show ${ipo.name} right now. ${next ?? 'Try again in a few minutes.'}'
                  : '${ipo.name} isn’t on the registrar’s page. ${next ?? 'Try again later.'}',
          style: txt(14, 20, color: l.mid),
        ),
        if (!past) ...[const SizedBox(height: 16), Pill('Check again', color: l.card, onTap: c.again)],
      ];
    } else {
      final answered = c.won.length + c.lost.length;
      body = [
        _Sum(c),
        if (c.won.isNotEmpty) _Group('Allotted', c.won, (p) => _word(c, p, l)!, dot: l.good, won: true),
        if (c.lost.isNotEmpty) _Group('Not allotted', c.lost, (p) => _word(c, p, l)!, dot: l.bad),
        if (c.none.isNotEmpty) _Group('No application found', c.none, (_) => Text('Not applied', style: txt(14, 20, color: l.dim))),
        if (c.unclear.isNotEmpty) _Group('No answer yet', c.unclear, recheck),
        if (c.waiting.isNotEmpty) _Group(c.now != null || c.left != null ? 'Waiting' : 'Not checked', c.waiting, null),
        if (next != null && (c.unclear.isNotEmpty || c.missing)) Small(c.missing ? '$host doesn’t show ${ipo.name} right now. $next' : '$host $why. $next', top: 8),
        if (rest)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Row(children: [
              if (!ipo.facts.gone) Expanded(child: Pill('Check again', color: l.card, onTap: c.again)),
              if (answered > 0) ...[
                if (!ipo.facts.gone) const SizedBox(width: 10),
                Expanded(child: Pill('Share', color: l.card, onTap: () => share(context, '${c.summary}\n$site'))),
              ],
            ]),
          ),
        // For when it doesn't work again and again. With one person left, the PAN is filled in there.
        if (rest && c.unclear.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Lead('Open the registrar’s page', onTap: () => show(c.unclear.length == 1 ? c.unclear.first : null))),
        Small(ipo.facts.gone || c.missing && ipo.phase == Phase.listed ? 'Saved earlier. $host has taken this result down.' : 'From $host, the official registrar.', top: 10),
      ];
    }
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(ipo.name, under: 'Allotment result', lead: LogoBox(ipo.facts), close: 'Close'),
      ...body,
    ]);
  }
}

/// The final answer about one person.
Widget? _word(Checker c, Person p, Look l) => switch (c.got[p.pan]) {
      (word: 'yes', :final shares) => Text('${inr(shares)} share${shares == 1 ? '' : 's'}', style: txt(14, 20, w: 500, color: l.goodInk)),
      (word: 'no', shares: _) => Text('Not allotted', style: txt(14, 20, w: 500, color: l.bad)),
      _ => null,
    };

/// How many accounts, how many applied, how many got shares.
class _Sum extends StatelessWidget {
  const _Sum(this.c);
  final Checker c;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), all = c.app.people.length, line = BorderSide(color: l.line);
    Widget one(int n, String word, bool first, {bool won = false}) => Expanded(
          child: MergeSemantics(
            child: Container(
              decoration: first ? null : BoxDecoration(border: Border(left: line)),
              child: Column(children: [
                Text('$n', style: txt(18, 28, w: 500, color: won ? l.good : l.ink)),
                Text(word, style: txt(14, 20, color: l.dim)),
              ]),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(color: l.card, borderRadius: BorderRadius.circular(16)),
      foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: l.rim)),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(children: [
            one(all, all == 1 ? 'Account' : 'Accounts', true),
            one(c.won.length + c.lost.length, 'Applied', false),
            one(c.won.length, 'Allotted', false, won: c.won.isNotEmpty),
          ]),
        ),
        Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(border: Border(top: line)),
          child: c.now != null
              ? Semantics(
                  liveRegion: true,
                  child: Row(children: [
                    Turning(on: true, child: SizedBox.square(dimension: 16, child: CircularProgressIndicator(value: .25, strokeWidth: 2, color: l.own, backgroundColor: l.track))),
                    const SizedBox(width: 10),
                    Text(c.waiting.every((p) => p.pan != c.now) ? 'Checking again' : 'Checking ${all - c.waiting.length + 1} of $all', style: txt(14, 20, w: 500, color: l.mid)),
                  ]),
                )
              : Row(children: [
                  Expanded(child: Text('Total shares allotted', style: txt(14, 20, color: l.mid))),
                  Text(inr(c.shares), style: txt(16, 20, w: 500, color: c.shares > 0 ? l.good : l.ink)),
                ]),
        ),
      ]),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.name, this.list, this.end, {this.dot, this.won = false});
  final String name;
  final List<Person> list;
  final Widget Function(Person)? end;
  final Color? dot;
  final bool won;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: dot ?? l.edge)),
          const SizedBox(width: 8),
          Expanded(child: Semantics(header: true, child: Text('$name  ${list.length}', style: txt(14, 20, w: 500, color: l.mid)))),
        ]),
        const SizedBox(height: 8),
        _People(list, end, won: won),
      ]),
    );
  }
}

/// Names with the end of their PANs, never the whole PAN.
class _People extends StatelessWidget {
  const _People(this.list, this.end, {this.won = false});
  final List<Person> list;
  final Widget Function(Person)? end;
  final bool won;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(color: won ? l.goodSoft : l.card, borderRadius: BorderRadius.circular(16), border: won ? Border.all(color: l.good, width: 1.5) : Border.all(color: l.rim)),
      child: Column(children: [
        for (final (i, p) in list.indexed)
          Container(
            constraints: const BoxConstraints(minHeight: 60),
            decoration: i == 0 ? null : BoxDecoration(border: Border(top: BorderSide(color: won ? const Color(0x4D808080) : l.line))),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.name, style: txt(14, 20, w: 500, color: l.ink)),
                  Text(hidden(p.pan), style: txt(12, 18, color: won ? l.goodInk : l.dim)),
                ]),
              ),
              if (end != null) ...[const SizedBox(width: 12), end!(p)],
            ]),
          ),
      ]),
    );
  }
}

/// The registrar's own page on the whole screen, with one PAN filled in where that works.
class RegistrarPage extends StatefulWidget {
  const RegistrarPage(this.ipo, this.person, {super.key});
  final Ipo ipo;
  final Person? person;
  @override
  State<RegistrarPage> createState() => _RegistrarPageState();
}

class _RegistrarPageState extends State<RegistrarPage> {
  WebViewController? _web;
  late final _desk = WebDesk(onPage: (w) {
    if (mounted && w != null) setState(() => _web = w);
  });
  late final _page = Uri.parse(widget.ipo.facts.check!);
  late String _said = widget.person == null ? 'The registrar’s official page' : 'Filling in ${_page.host}';

  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_begun) unawaited(_start());
    _begun = true;
  }

  Future<void> _start() async {
    final p = widget.person, phone = AppScope.of(context, listen: false).phone;
    if (p == null) return _desk.show(_page);
    final a = await _desk.ask(_page, widget.ipo.name, p.pan, fill: true);
    if (!mounted) return;
    if (a.word == 'hand') unawaited(phone.copy(p.pan));
    setState(() => _said = switch (a.word) {
          'done' => 'PAN filled in. The registrar’s answer shows below.',
          'sum' => 'Filled in. Type ${asks[_page.host]}, then tap the button below it.',
          'missing' => widget.ipo.facts.out ? '${widget.ipo.name} isn’t in the list on this page right now.' : '${widget.ipo.name} isn’t on this page yet, so the result is probably not out.',
          'fail' => 'Couldn’t open the page. Check your internet, or try again later.',
          _ => 'PAN copied. Choose the IPO below and paste it.',
        });
    if (a.word == 'sum') _clock = Timer.periodic(const Duration(seconds: 1), (_) => _look(p));
  }

  Timer? _clock;

  /// Keeps the result that shows up after the person has typed the code.
  Future<void> _look(Person p) async {
    final a = await _desk.glance(p.pan);
    if (!mounted || a == null || !_clock!.isActive) return;
    _clock!.cancel();
    if (a.word == 'yes' || a.word == 'no') AppScope.of(context, listen: false).keepResult(widget.ipo.id, p.pan, a.shares);
    if (a.word != 'other') {
      setState(() => _said = switch (a.word) {
            'yes' => '${inr(a.shares)} share${a.shares == 1 ? '' : 's'} allotted. Saved in the app.',
            'no' => 'Not allotted. Saved in the app.',
            _ => 'No application with this PAN.',
          });
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _desk.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), p = widget.person;
    return Scaffold(
      body: Column(children: [
        TopBar(p == null ? widget.ipo.name : '${widget.ipo.name}, ${p.name}'),
        Container(
          width: double.infinity,
          color: l.card,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          child: Semantics(liveRegion: true, child: Text(_said, style: txt(14, 20, color: l.mid))),
        ),
        Expanded(child: SafeArea(top: false, child: _web == null ? const SizedBox() : WebViewWidget(controller: _web!))),
      ]),
    );
  }
}
