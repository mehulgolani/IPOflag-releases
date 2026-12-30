import 'package:material_ui/material_ui.dart';

import 'look.dart';

/// The icons, as the same drawings the website has. They are lines in one colour, so they are painted here and need no files.
enum Sign {
  bell(18, 1.4, 'M9 1.8a5 5 0 0 0-5 5v3.4L2.6 13h12.8L14 10.2V6.8a5 5 0 0 0-5-5zM7.2 15.6a2 2 0 0 0 3.6 0'),
  horn(22, 1.7, 'M3.5 9v4.5h3.2l7.3 4V5l-7.3 4zM17 8.4a4 4 0 0 1 0 5.7M7.2 13.8v4h2.6v-2.6'),
  next(16, 1.6, 'm6 3.5 4.5 4.5L6 12.5'),
  back(20, 1.8, 'M12.5 4L6.5 10l6 6'),
  yes(20, 2, 'm4.5 10.5 3.7 3.7 7.3-8'),
  tick(20, 2, 'M5.5 10.3l3 3 6-6.5'),
  done(18, 1.5, 'M2 9a7 7 0 1 0 14 0a7 7 0 1 0-14 0zM5.9 9.2l2.2 2.2 4-4.5'),
  again(18, 1.5, 'M15.3 7.2A6.6 6.6 0 1 0 15.6 9.7M15.6 3.3v4h-4'),
  filter(22, 1.7, 'M3.5 6h15M6.5 11h9M9.5 16h3'),
  home(22, 1.7, 'M3.5 17.5V13M8.5 17.5V9.5M13.5 17.5V12M18.5 17.5V5.5'),
  cloud(22, 1.7, 'M6.5 17h9a4 4 0 0 0 .8-7.9A5.5 5.5 0 0 0 5.7 9.6A3.75 3.75 0 0 0 6.5 17zM11 14.5v-4M9.2 12l1.8-1.8 1.8 1.8'),
  gear(22, 1.7, 'M3 6.5h9M17 6.5h2M3 15.5h2M10 15.5h9M12 6.5a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0zM5 15.5a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0z'),
  id(22, 1.7, 'M5 4.5h12a2.5 2.5 0 0 1 2.5 2.5v8a2.5 2.5 0 0 1-2.5 2.5h-12a2.5 2.5 0 0 1-2.5-2.5v-8a2.5 2.5 0 0 1 2.5-2.5zM5.7 9.7a1.8 1.8 0 1 0 3.6 0a1.8 1.8 0 1 0-3.6 0zM4.9 14.3c.6-1.5 4.6-1.5 5.2 0M13 9.2h3.5M13 12.8h3.5'),
  info(22, 1.7, 'M2.5 11a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0-17 0zM11 10v5M11 7v.1'),
  down(22, 1.7, 'M11 3.5v10.5M7 10.3l4 4 4-4M4 18.5h14'),
  cal(18, 1.5, 'M4.5 3.2h9a2.5 2.5 0 0 1 2.5 2.5v7.8a2.5 2.5 0 0 1-2.5 2.5h-9a2.5 2.5 0 0 1-2.5-2.5v-7.8a2.5 2.5 0 0 1 2.5-2.5zM2 7.4h14M5.7 1.5v3M12.3 1.5v3'),
  look(20, 1.7, 'M3.5 9a5.5 5.5 0 1 0 11 0a5.5 5.5 0 1 0-11 0zM13.2 13.2l3.8 3.8'),
  clock(22, 1.7, 'M2.5 11a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0-17 0zM11 6.3v5l3.2 1.9'),
  share(20, 1.6, 'M10 12.5V2.5M6.5 5.5L10 2.5l3.5 3M4 9.5v7h12v-7'),
  file(18, 1.5, 'M9 2.5v8.5M5.5 7.8L9 11.2l3.5-3.4M3 15h12'),
  up(20, 1.9, 'M10 16V4.5M5 9.3l5-5 5 5'),
  spark(20, 1.5, 'M8.5 3.5l1.6 4.4 4.4 1.6-4.4 1.6-1.6 4.4-1.6-4.4L2.5 9.5l4.4-1.6zM15.5 12.5v4M13.5 14.5h4'),
  heart(24, 0, 'M12 21.2C5.6 16.6 2 13.2 2 8.7C2 5.5 4.5 3 7.5 3c1.8 0 3.5.9 4.5 2.4C13 3.9 14.7 3 16.5 3C19.5 3 22 5.5 22 8.7c0 4.5-3.6 7.9-10 12.5z');

  const Sign(this.box, this.width, this.drawing);

  /// The size it was drawn at, and how thick its lines are at that size. Without a width it is filled.
  final double box, width;
  final String drawing;

  static final _paths = <Sign, Path>{};
  Path get path => _paths[this] ??= draw(drawing);
}

/// Reads the drawing language of SVG: moves, lines, curves and arcs.
Path draw(String d) {
  final p = Path(), t = [for (final m in RegExp(r'[a-zA-Z]|-?(?:\d+\.?\d*|\.\d+)').allMatches(d)) m[0]!];
  var i = 0, x = 0.0, y = 0.0, startX = 0.0, startY = 0.0, act = '';
  double n() => double.parse(t[i++]);
  while (i < t.length) {
    if (RegExp('[a-zA-Z]').hasMatch(t[i])) act = t[i++];
    final here = act == act.toLowerCase(), dx = here ? x : 0.0, dy = here ? y : 0.0;
    switch (act.toUpperCase()) {
      case 'M':
        p.moveTo(x = dx + n(), y = dy + n());
        startX = x;
        startY = y;
        act = here ? 'l' : 'L';
      case 'L':
        p.lineTo(x = dx + n(), y = dy + n());
      case 'H':
        p.lineTo(x = dx + n(), y);
      case 'V':
        p.lineTo(x, y = dy + n());
      case 'C':
        final a = dx + n(), b = dy + n(), c = dx + n(), e = dy + n();
        p.cubicTo(a, b, c, e, x = dx + n(), y = dy + n());
      case 'A':
        final r = Radius.elliptical(n(), n()), turn = n(), large = n() == 1, clock = n() == 1;
        p.arcToPoint(Offset(x = dx + n(), y = dy + n()), radius: r, rotation: turn, largeArc: large, clockwise: clock);
      case 'Z':
        p.close();
        x = startX;
        y = startY;
      default:
        throw FormatException('unknown: $act');
    }
  }
  return p;
}

class Draw extends StatelessWidget {
  const Draw(this.sign, {super.key, this.size, this.color, this.fill = false});
  final Sign sign;
  final double? size;
  final Color? color;

  /// Lines and what is inside them.
  final bool fill;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size ?? sign.box), painter: _Pen(sign, color ?? Look.of(context).mid, fill));
}

class _Pen extends CustomPainter {
  const _Pen(this.sign, this.color, this.fill);
  final Sign sign;
  final Color color;
  final bool fill;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / sign.box);
    if (fill || sign.width == 0) canvas.drawPath(sign.path, Paint()..color = color);
    if (sign.width > 0) {
      canvas.drawPath(
        sign.path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = sign.width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_Pen old) => old.sign != sign || old.color != color || old.fill != fill;
}

/// A ticked or empty box.
class Tick extends StatelessWidget {
  const Tick(this.on, {super.key});
  final bool on;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Stack(alignment: Alignment.center, children: [
      Container(
        width: 18,
        height: 18,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(color: on ? l.own : l.card, borderRadius: BorderRadius.circular(5), border: on ? null : Border.all(color: l.edge, width: 1.5)),
      ),
      if (on) Draw(Sign.tick, color: l.onOwn),
    ]);
  }
}
