import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// A small picture that moves in a circle, as smoothly as the screen can show. It stands still where the phone is set to show
/// no animations, and while another main screen is open. In the background nothing is drawn at all.
class Lively extends StatefulWidget {
  const Lively({super.key, required this.time, required this.size, required this.paint});

  /// How long the circle takes.
  final Duration time;
  final double size;

  /// Paints it at a place in the circle, from 0 to 1. Both ends are the same picture, and the one that stands still.
  final CustomPainter Function(ValueListenable<double> at) paint;
  @override
  State<Lively> createState() => _LivelyState();
}

class _LivelyState extends State<Lively> with SingleTickerProviderStateMixin {
  late final _at = AnimationController(vsync: this, duration: widget.time, animationBehavior: AnimationBehavior.preserve);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = Visibility.of(context) && !MediaQuery.disableAnimationsOf(context);
    if (on == _at.isAnimating) return;
    on ? _at.repeat() : _at.value = 0;
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: Size.square(widget.size), painter: widget.paint(_at)));
}

/// The sparkle of Ask AI: a star that turns and breathes, two small ones that twinkle, and a light that passes over them.
class Spark extends StatelessWidget {
  const Spark({super.key, required this.size, required this.color});
  final double size;
  final Color color;
  static const time = Duration(milliseconds: 3200);

  @override
  Widget build(BuildContext context) => Lively(time: time, size: size, paint: (at) => _SparkPen(at, color));
}

class _SparkPen extends CustomPainter {
  _SparkPen(this.at, this.color) : super(repaint: at);
  final ValueListenable<double> at;
  final Color color;

  /// It is drawn in a square of 20. A star with four points and hollow sides, as far as 1 from its middle.
  static final _star = () {
    const k = .13;
    return Path()
      ..moveTo(0, -1)
      ..quadraticBezierTo(k, -k, 1, 0)
      ..quadraticBezierTo(k, k, 0, 1)
      ..quadraticBezierTo(-k, k, -1, 0)
      ..quadraticBezierTo(-k, -k, 0, -1)
      ..close();
  }();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 20);
    final p = at.value, round = p * 2 * math.pi;
    // The light comes from the top left and is gone long before the circle ends
    final light = 46 * p, pen = Paint()
      ..shader = ui.Gradient.linear(Offset(light - 6, light - 6), Offset(light, light), [color, Color.lerp(color, const Color(0xFFFFFFFF), .62)!, color], const [0, .5, 1]);
    // A quarter turn brings the star back to where it was, so nobody sees where the circle ends
    final turn = Curves.easeInOutCubic.transform((p / .55).clamp(0.0, 1.0));
    // The stars move and the light stays, so it is one drawing in one colour
    final all = Path();
    void star(double x, double y, double far, double angle) =>
        all.addPath(_star, Offset.zero, matrix4: (Matrix4.translationValues(x, y, 0)..rotateZ(angle)..scaleByDouble(far, far, 1, 1)).storage);
    star(8, 11, 7.8 * (.9 + .1 * math.cos(round)), turn * math.pi / 2);
    star(16, 4.4, 3.8 * (.66 + .34 * math.cos(round)), 0);
    star(16.8, 16.2, 2.6 * (.7 + .3 * math.cos(2 * round)), 0);
    canvas.drawPath(all, pen);
  }

  @override
  bool shouldRepaint(_SparkPen old) => old.color != color || old.at != at;
}

/// The burning fire emoji. All its steps stand in one picture, in rows. Two of them are blended, so it never jumps.
class Flame extends StatefulWidget {
  const Flame({super.key, required this.size});
  final double size;
  static const steps = 65, row = 13, time = Duration(milliseconds: 1600);
  static const strip = AssetImage('assets/fire.webp');
  @override
  State<Flame> createState() => _FlameState();
}

class _FlameState extends State<Flame> {
  ImageStream? _stream;
  ImageInfo? _strip;
  late final _hears = ImageStreamListener((i, _) => setState(() {
        _strip?.dispose();
        _strip = i;
      }), onError: (_, _) {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = Flame.strip.resolve(createLocalImageConfiguration(context));
    if (s.key == _stream?.key) return;
    _stream?.removeListener(_hears);
    _stream = s..addListener(_hears);
  }

  @override
  void dispose() {
    _stream?.removeListener(_hears);
    _strip?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _strip == null ? SizedBox.square(dimension: widget.size) : Lively(time: Flame.time, size: widget.size, paint: (at) => _FlamePen(at, _strip!));
}

class _FlamePen extends CustomPainter {
  _FlamePen(this.at, this.strip) : super(repaint: at);
  final ValueListenable<double> at;
  final ImageInfo strip;

  @override
  void paint(Canvas canvas, Size size) {
    final side = strip.image.width / Flame.row, now = at.value * Flame.steps, i = now.floor();
    void step(int i, double seen) => canvas.drawImageRect(strip.image, Rect.fromLTWH(i % Flame.row * side, i ~/ Flame.row * side, side, side), Offset.zero & size, Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(0, 0, 0, seen));
    step(i % Flame.steps, 1);
    if (now > i) step((i + 1) % Flame.steps, now - i);
  }

  @override
  bool shouldRepaint(_FlamePen old) => old.strip != strip || old.at != at;
}
