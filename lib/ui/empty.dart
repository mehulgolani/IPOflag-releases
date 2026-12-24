import 'package:material_ui/material_ui.dart';

import 'icons.dart';
import 'look.dart';
import 'parts.dart';

/// A place where nothing is right now: a card that waits for its IPO, why, and what comes next.
class Empty extends StatelessWidget {
  const Empty(this.title, {super.key, this.text, this.sign, this.action, this.onTap});
  final String title;
  final String? text, action;

  /// What stands in the round badge. A clock when there is none.
  final Sign? sign;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(children: [
        ExcludeSemantics(
          child: SizedBox(
            width: 200,
            height: 144,
            child: Stack(children: [
              Positioned.fill(child: CustomPaint(painter: _Card(l, clock: sign == null))),
              if (sign case final s?) Positioned(left: 159, top: 17, width: 34, height: 34, child: Center(child: Draw(s, size: s == Sign.tick ? 24 : 18, color: l.onOwn))),
            ]),
          ),
        ),
        const SizedBox(height: 20),
        Text(title, textAlign: TextAlign.center, style: txt(18, 24, w: 500, color: l.ink)),
        if (text case final t?) Padding(padding: const EdgeInsets.only(top: 6), child: Text(t, textAlign: TextAlign.center, style: txt(14, 20, color: l.dim))),
        if (action case final a?)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Material(
              color: l.ownSoft,
              borderRadius: BorderRadius.circular(22),
              clipBehavior: Clip.antiAlias,
              child: Tap(
                onTap: onTap!,
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12), child: Text(a, textAlign: TextAlign.center, style: txt(14, 20, w: 500, color: l.ownInk))),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Two cards of the list with grey lines in place of words, on a soft circle, and the badge without its sign.
class _Card extends CustomPainter {
  const _Card(this.l, {required this.clock});
  final Look l;
  final bool clock;

  @override
  void paint(Canvas canvas, Size size) {
    final rim = Paint()
      ..color = l.track
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final fill = Paint()..color = l.card, own = Paint()..color = l.own, word = Paint()..color = l.track, pale = Paint()..color = l.dark ? l.track.withValues(alpha: .45) : l.line;
    void box(double x, double y, double w, double h, double r, Paint paint) => canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), paint);

    canvas.drawCircle(const Offset(100, 72), 66, Paint()..color = l.ownSoft);
    box(44, 22, 112, 60, 12, Paint()..color = l.card.withValues(alpha: .6));
    box(44, 22, 112, 60, 12, rim);
    box(26, 38, 148, 82, 14, fill);
    box(26, 38, 148, 82, 14, rim);
    // Logo, name, bar, GMP and profit
    box(38, 50, 26, 30, 7, pale);
    box(72, 53, 46, 7, 3.5, word);
    box(72, 66, 32, 6, 3, pale);
    for (var i = 0; i < 4; i++) {
      box(131, 50 + i * 7.5, 3.5, 5.5, 1.75, i == 3 ? own : word);
    }
    box(141, 55, 21, 6, 3, pale);
    box(141, 68, 15, 6, 3, pale);
    for (final (y, left, right) in const [(92.0, 44.0, 38.0), (104.0, 34.0, 28.0)]) {
      box(38, y, left, 5, 2.5, pale);
      box(162 - right, y, right, 5, 2.5, pale);
    }
    // The badge, cut out of the card
    canvas.drawCircle(const Offset(176, 34), 20, Paint()..color = l.bg);
    canvas.drawCircle(const Offset(176, 34), 17, own);
    if (!clock) return;
    canvas.drawPath(
      Path()
        ..moveTo(176, 25)
        ..lineTo(176, 35)
        ..lineTo(183, 39),
      Paint()
        ..color = l.onOwn
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Card old) => old.l != l || old.clock != clock;
}
