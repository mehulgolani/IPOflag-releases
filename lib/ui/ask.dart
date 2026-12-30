import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/state.dart';
import '../core/ask.dart';
import '../core/ipo.dart';
import 'icons.dart';
import 'lively.dart';
import 'look.dart';
import 'parts.dart';
import 'scope.dart';

/// Opens the questions about an IPO.
void openAsk(BuildContext context, int id) => showSheet(context, tall: true, (_) => AskSheet(id));

/// Leads to the questions, in a list of details or in an open card. It is there only when the company's facts are.
class AskButton extends StatelessWidget {
  const AskButton(this.id, {super.key, this.wide = false});
  final int id;

  /// A button over the whole width, or only the words.
  final bool wide;

  static bool has(AppState app, int id) => app.about(id) != null;
  static String name(AppState app) => app.ai == null ? 'Ask about it' : 'Ask AI';

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), color = wide ? l.ownInk : l.own;
    final words = Row(mainAxisSize: MainAxisSize.min, children: [
      Spark(size: 18, color: color),
      const SizedBox(width: 6),
      Text(name(AppScope.of(context)), style: txt(14, 20, w: 500, color: color)),
    ]);
    return wide
        ? Material(
            color: l.ownSoft,
            borderRadius: BorderRadius.circular(23),
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              button: true,
              child: InkWell(onTap: () => openAsk(context, id), child: Container(constraints: const BoxConstraints(minHeight: 46), alignment: Alignment.center, child: words)),
            ),
          )
        : Tap(radius: 10, onTap: () => openAsk(context, id), child: Container(constraints: const BoxConstraints(minHeight: 44), padding: const EdgeInsets.only(left: 16), child: words));
  }
}

/// A chat about one IPO: ready questions to tap, and a field for others when the server for them is there.
class AskSheet extends StatefulWidget {
  const AskSheet(this.id, {super.key});
  final int id;
  @override
  State<AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends State<AskSheet> {
  final _text = TextEditingController(), _last = GlobalKey();
  bool _all = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _add(AppState app, Turn turn) {
    HapticFeedback.selectionClick();
    setState(() {
      (app.talks[widget.id] ??= []).add(turn);
      _all = false;
    });
    _show();
  }

  /// The question moves to the top, so that a long answer is read from its beginning.
  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _last.currentContext;
        if (c != null && c.mounted) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
      });

  Future<void> _send(AppState app) async {
    final q = _text.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (q.length < 2 || (app.talks[widget.id]?.lastOrNull?.said == null && app.talks[widget.id]?.lastOrNull?.typed == true)) return;
    _text.clear();
    final ready = Ask.values.where((a) => a.question.toLowerCase() == q.toLowerCase() || a.word.toLowerCase() == q.toLowerCase()).firstOrNull;
    if (ready != null) return _add(app, Turn(q, ask: ready));
    final turn = Turn(q, typed: true), before = [...?app.talks[widget.id]];
    // A PAN has no place in a question, and never leaves the phone with one.
    if (RegExp(r'[A-Za-z]{5}\s?\d{4}\s?[A-Za-z]\b').hasMatch(q)) {
      turn
        ..said = Said.ok
        ..text = 'Please don’t type a PAN here. It was not sent. To see an allotment, use the Allotment page.';
      return _add(app, turn);
    }
    _add(app, turn);
    final (said, text) = await app.askAi(widget.id, q, before);
    turn
      ..said = said
      ..text = text
      ..ask = said == Said.ok ? null : Ask.guess(q);
    if (mounted) {
      setState(() {});
      _show();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context), x = app.ipo(widget.id), a = app.about(widget.id), wide = MediaQuery.sizeOf(context), side = wide.width < 375 ? 12.0 : 20.0;
    if (x == null || a == null) return const Center(child: Small('There is nothing known about this company any more.'));
    final talk = app.talks[widget.id] ?? const <Turn>[], keys = MediaQuery.viewInsetsOf(context).bottom, asked = {for (final t in talk) if (!t.typed) t.ask};
    final ready = [for (final q in Ask.values) if (answer(q, x, a) != null) q], fresh = [...ready.where((q) => !asked.contains(q)), ...ready.where(asked.contains)];
    final all = _all || talk.isEmpty, chips = all ? ready : fresh.take(4).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: keys),
      child: Column(children: [
        // On the smallest phones there is no room for the heading above a keyboard
        if (keys > 0 && wide.height * .92 - keys < 330) const SizedBox(height: 12) else Padding(
          padding: EdgeInsets.fromLTRB(side + 4, 16, side + 4, 0),
          child: SheetHead(AskButton.name(app), under: app.ai == null ? x.name : 'About ${x.name}', lead: LogoBox(x.facts, size: 38), close: 'Close'),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(side, 4, side, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _Bubble(child: Text(app.ai == null ? 'What would you like to know? Tap a question below.' : 'What would you like to know? Tap a question below, or type your own.', style: txt(14, 21, color: l.ink))),
              for (final (i, t) in talk.indexed) ...[
                SizedBox(key: i == talk.length - 1 ? _last : null, height: 18),
                _Mine(t.question),
                const SizedBox(height: 10),
                _Answer(t, x, a),
              ],
            ]),
          ),
        ),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(color: l.card, border: Border(top: BorderSide(color: l.line))),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // While typing, the room is for the chat. They make way as the keyboard slides up
              if (keys < 120)
                ClipRect(child: Align(alignment: Alignment.topCenter, heightFactor: 1 - keys / 120, child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: wide.height * .42 / math.max(1, MediaQuery.textScalerOf(context).scale(1))), // large text needs the height elsewhere
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(side, 14, side, 0),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final q in chips) _Chip(q.word, () => _add(app, Turn(q.question, ask: q))),
                      if (!all && ready.length > chips.length) _Chip('${ready.length - chips.length} more', () => setState(() => _all = true), quiet: true),
                    ]),
                  ),
                ))),
              // With its key it stays the same field when what is above it goes. A new one would lose the keyboard at once
              if (app.ai != null) Padding(key: const ValueKey('field'), padding: EdgeInsets.fromLTRB(side, 14, side, 0), child: _field(app, l)),
              if (keys > 0) const SizedBox(height: 10) else Padding(
                padding: EdgeInsets.fromLTRB(side, 10, side, 12),
                child: Small(app.ai == null ? 'Not investment advice.' : 'AI can make mistakes. Not investment advice.', align: TextAlign.center),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _field(AppState app, Look l) {
    OutlineInputBorder edge(Color c, double w) => OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: c, width: w));
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(
        child: Semantics(
          label: 'Your question',
          child: TextField(
            controller: _text,
            minLines: 1,
            maxLines: 3,
            textInputAction: TextInputAction.send,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [LengthLimitingTextInputFormatter(200)],
            onSubmitted: (_) => _send(app),
            style: txt(16, 22, color: l.ink),
            decoration: InputDecoration(
              hintText: 'Type your question',
              hintStyle: txt(14, 22, color: l.dim),
              filled: true,
              fillColor: l.bg,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              enabledBorder: edge(l.rim, 1),
              focusedBorder: edge(l.own, 2),
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      Semantics(
        button: true,
        label: 'Send',
        child: Material(
          color: l.own,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: () => _send(app), child: SizedBox.square(dimension: 48, child: Center(child: Draw(Sign.up, size: 22, color: l.onOwn)))),
        ),
      ),
    ]);
  }
}

/// A ready question.
class _Chip extends StatelessWidget {
  const _Chip(this.text, this.onTap, {this.quiet = false});
  final String text;
  final VoidCallback onTap;
  final bool quiet;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Material(
      color: quiet ? l.card : l.chip,
      shape: StadiumBorder(side: quiet ? BorderSide(color: l.rim) : BorderSide.none),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), child: Text(text, style: txt(14, 20, w: 500, color: quiet ? l.mid : l.green ? l.ownInk : l.ink))),
        ),
      ),
    );
  }
}

class _Mine extends StatelessWidget {
  const _Mine(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(left: 60),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(color: l.ownSoft, borderRadius: const BorderRadius.all(Radius.circular(18)).copyWith(bottomRight: const Radius.circular(5))),
        child: Text(text, style: txt(14, 20, w: 500, color: l.ownInk)),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(right: 28),
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
        decoration: BoxDecoration(color: l.card, border: Border.all(color: l.rim), borderRadius: const BorderRadius.all(Radius.circular(18)).copyWith(bottomLeft: const Radius.circular(5))),
        child: child,
      ),
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer(this.turn, this.ipo, this.about);
  final Turn turn;
  final Ipo ipo;
  final About about;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), t = turn, ready = t.ask == null ? null : answer(t.ask!, ipo, about);
    if (t.typed && t.said == null) return const _Bubble(child: _Waiting());
    if (t.typed && t.said == Said.ok) {
      return _Bubble(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.text, style: txt(14, 21, color: l.ink)),
          const Small('Written by AI from the figures in this app. Check what matters to you.', top: 8),
        ]),
      );
    }
    final sorry = switch (t.said) {
      Said.full => 'Today’s free AI answers are used up. Typed questions work again from 5:30 am.',
      Said.slow => 'That was quick. Please wait a minute before the next question.',
      Said.locked => 'This code for Ask AI no longer works.',
      Said.login => 'Please sign in with Google to use Ask AI.',
      Said.failed => 'The AI can’t be reached right now. Please try again later.',
      _ => null,
    };
    return _Bubble(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (sorry != null) Text(ready == null ? sorry : '$sorry This may help:', style: txt(14, 21, color: l.mid)),
        if (sorry != null && ready != null) const SizedBox(height: 12),
        if (ready != null) ..._reply(l, ready),
        if (ready == null && sorry == null) Text('That is not known for this IPO.', style: txt(14, 21, color: l.ink)),
      ]),
    );
  }

  List<Widget> _reply(Look l, Reply r) => [
        if (r.text.isNotEmpty) Text(r.text, style: txt(14, 21, color: l.ink)),
        for (final (i, p) in r.points.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 && r.text.isEmpty ? 0 : 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (r.counted)
                SizedBox(width: 22, child: Text('${i + 1}', style: txt(14, 21, w: 500, color: l.own)))
              else
                Padding(padding: const EdgeInsets.only(top: 8, right: 11), child: Container(width: 5, height: 5, decoration: BoxDecoration(color: l.own, shape: BoxShape.circle))),
              Expanded(child: Text(p, style: txt(14, 21, color: l.ink))),
            ]),
          ),
        if (r.bars.length > 1) Padding(padding: const EdgeInsets.only(top: 14), child: _Bars(r.bars)),
        if (r.note.isNotEmpty) Small(r.note, top: 10),
        if (r.link case final u?) ...[const SizedBox(height: 2), Lead('Open the document', onTap: () => launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication))],
      ];
}

/// Profits by year. A loss is red and has no bar.
class _Bars extends StatelessWidget {
  const _Bars(this.all);
  final List<(String, num)> all;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), most = all.fold<num>(0, (m, e) => e.$2 > m ? e.$2 : m);
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final (i, (y, v)) in all.indexed) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
          child: MergeSemantics(
            child: Column(children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(v < 0 ? '−${inr(-v)}' : inr(v), style: txt(12, 16, w: 500, color: v < 0 ? l.bad : i == all.length - 1 ? l.ink : l.dim))),
              const SizedBox(height: 4),
              Container(
                height: v > 0 ? (56 * v / most).clamp(3, 56).toDouble() : 2,
                decoration: BoxDecoration(color: v < 0 ? l.bad.withValues(alpha: .5) : i == all.length - 1 ? l.own.withValues(alpha: .72) : l.track, borderRadius: BorderRadius.vertical(top: Radius.circular(v > 0 ? 6 : 0))),
              ),
              const SizedBox(height: 5),
              Text(y, style: txt(12, 16, color: l.dim)),
            ]),
          ),
        ),
      ],
    ]);
  }
}

/// Three dots that breathe while the server thinks.
class _Waiting extends StatefulWidget {
  const _Waiting();
  @override
  State<_Waiting> createState() => _WaitingState();
}

class _WaitingState extends State<_Waiting> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Semantics(
      label: 'The answer is on its way',
      child: AnimatedBuilder(
        animation: _turn,
        builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 6, top: 5, bottom: 5),
              child: Opacity(
                opacity: .3 + .7 * (1 - ((_turn.value * 3 - i) % 3 / 1.5 - 1).abs().clamp(0.0, 1.0)),
                child: Container(width: 7, height: 7, decoration: BoxDecoration(color: l.own, shape: BoxShape.circle)),
              ),
            ),
        ]),
      ),
    );
  }
}
