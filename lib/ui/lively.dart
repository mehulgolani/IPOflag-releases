import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'icons.dart';

/// The beat for the small moving pictures, 25 steps a second. They share one, so a list full of them costs no more than one.
/// It rests when nobody looks: without a picture on the screen, and while the app is in the background.
class Beat extends ChangeNotifier with WidgetsBindingObserver {
  Beat._();
  static final it = Beat._();
  static const step = Duration(milliseconds: 40);
  int now = 0;
  Timer? _timer;

  bool get beats => _timer != null;

  void _run({AppLifecycleState? state}) {
    final go = hasListeners && const [null, AppLifecycleState.resumed, AppLifecycleState.inactive].contains(state ?? WidgetsBinding.instance.lifecycleState);
    if (go == beats) return;
    _timer?.cancel();
    _timer = go
        ? Timer.periodic(step, (_) {
            now++;
            notifyListeners();
          })
        : null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _run(state: state);

  @override
  void addListener(VoidCallback listener) {
    if (!hasListeners) WidgetsBinding.instance.addObserver(this);
    super.addListener(listener);
    _run();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (hasListeners) return;
    WidgetsBinding.instance.removeObserver(this);
    _run();
  }
}

/// A picture that moves in a circle of so many steps. It stands still at its first step where the phone is set to show no
/// animations, and while another main screen is open.
class Lively extends StatefulWidget {
  const Lively({super.key, required this.steps, required this.size, required this.paint});
  final int steps;
  final double size;

  /// Paints a step. The same number means the same picture.
  final CustomPainter Function(ValueListenable<int> at) paint;
  @override
  State<Lively> createState() => _LivelyState();
}

class _LivelyState extends State<Lively> {
  final _at = ValueNotifier(0);
  bool _on = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = Visibility.of(context) && !MediaQuery.disableAnimationsOf(context);
    if (on == _on) return;
    _on = on;
    on ? Beat.it.addListener(_next) : Beat.it.removeListener(_next);
    if (!on) _at.value = 0;
  }

  void _next() => _at.value = Beat.it.now % widget.steps;

  @override
  void dispose() {
    if (_on) Beat.it.removeListener(_next);
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: Size.square(widget.size), painter: widget.paint(_at)));
}

/// The sparkle of Ask AI. The star turns and breathes, then the small one beside it, and then both rest for a while.
class Spark extends StatelessWidget {
  const Spark({super.key, required this.size, required this.color});
  final double size;
  final Color color;
  static const steps = 65;

  @override
  Widget build(BuildContext context) => Lively(steps: steps, size: size, paint: (at) => _SparkPen(at, color));
}

class _SparkPen extends CustomPainter {
  _SparkPen(this.at, this.color) : super(repaint: at);
  final ValueListenable<int> at;
  final Color color;
  static final _star = draw('M0-6l1.6 4.4L6 0L1.6 1.6L0 6L-1.6 1.6L-6 0L-1.6-1.6z'), _small = draw('M0-2v4M-2 0h4');

  /// How far a move is that lasts from one step to another, eased.
  double _part(int from, int to) => Curves.easeInOutCubic.transform(((at.value - from) / (to - from)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / Sign.spark.box);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = Sign.spark.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // A quarter turn brings each of them back to where it was, so nobody sees where the circle ends
    final a = _part(0, 26), b = _part(12, 34), dip = math.sin(a * math.pi), gone = math.sin(b * math.pi);
    canvas.save();
    canvas.translate(8.5, 9.5);
    canvas.rotate(a * math.pi / 2);
    canvas.scale(1 - .3 * dip);
    if (dip > .01) canvas.drawPath(_star, Paint()..color = color.withValues(alpha: color.a * dip));
    canvas.drawPath(_star, line);
    canvas.restore();
    canvas.translate(15.5, 14.5);
    canvas.rotate(b * math.pi / 2);
    canvas.scale(1 + .45 * gone);
    canvas.drawPath(_small, line);
  }

  @override
  bool shouldRepaint(_SparkPen old) => old.color != color || old.at != at;
}

/// The burning fire emoji. All its steps stand side by side in one picture.
class Flame extends StatefulWidget {
  const Flame({super.key, required this.size});
  final double size;
  static const steps = 33;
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
  Widget build(BuildContext context) => _strip == null ? SizedBox.square(dimension: widget.size) : Lively(steps: Flame.steps, size: widget.size, paint: (at) => _FlamePen(at, _strip!));
}

class _FlamePen extends CustomPainter {
  _FlamePen(this.at, this.strip) : super(repaint: at);
  final ValueListenable<int> at;
  final ImageInfo strip;

  @override
  void paint(Canvas canvas, Size size) {
    final side = strip.image.height.toDouble();
    canvas.drawImageRect(strip.image, Rect.fromLTWH(at.value * side, 0, side, side), Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_FlamePen old) => old.strip != strip || old.at != at;
}
