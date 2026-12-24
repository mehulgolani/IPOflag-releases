import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';
import '../core/lists.dart';
import 'details.dart';
import 'look.dart';
import 'scope.dart';

/// All current IPOs with their GMP on one line that glides by, like on a stock market channel. A finger stops it and can pull it
/// either way, and a tap leads to the IPO. It rests while nobody can see it, and for people who switched movement off.
class GmpTicker extends StatelessWidget {
  const GmpTicker({super.key, required this.side});
  final double side;

  static const high = 32.0;

  /// What stands on the line, one after the other, with the space behind it.
  static List<Ipo> of(Iterable<Ipo> all) => [for (final p in const [Phase.open, Phase.upcoming, Phase.closed]) ...part(all.where((x) => x.phase == p && x.gmp != null), p, Order.gmp)];

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), all = of(AppScope.of(context).ipos), scale = MediaQuery.textScalerOf(context);
    if (all.isEmpty) return const SizedBox();
    final bed = Color.alphaBlend(l.tapeBed, l.top); // solid, so that the names can fade into it at both edges
    final name = txt(13, 18, color: l.onTape), rate = txt(13, 18, w: 500);
    double wide(String s, TextStyle style) => (TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.ltr, textScaler: scale, maxLines: 1)..layout()).width;
    final widths = [for (final x in all) wide(x.name, name) + 6 + wide(x.pct, rate) + 26];
    Widget item(int i) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openIpo(context, all[i].id),
          child: Center(
            child: SizedBox(
              width: widths[i],
              child: Text.rich(maxLines: 1, softWrap: false, TextSpan(text: '${all[i].name}  ', style: name, children: [TextSpan(text: all[i].pct, style: rate.copyWith(color: l.tape(all[i].level)))])),
            ),
          ),
        );
    return ExcludeSemantics(
      // The cards below say the same, and something that moves can't be read out
      child: Container(
        height: scale.scale(18) + high - 18,
        color: bed,
        child: LayoutBuilder(
          builder: (context, box) => widths.fold(side, (a, b) => a + b) - 26 <= box.maxWidth
              ? Padding(padding: EdgeInsets.only(left: side), child: Row(children: [for (var i = 0; i < all.length; i++) item(i)]))
              : Stack(fit: StackFit.expand, children: [
                  _Moving(side: side, count: all.length, item: item),
                  for (final left in const [true, false])
                    Positioned(top: 0, bottom: 0, left: left ? 0 : null, right: left ? null : 0, width: 44, child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: left ? Alignment.centerLeft : Alignment.centerRight, end: left ? Alignment.centerRight : Alignment.centerLeft, colors: [bed, bed.withValues(alpha: 0)]))))),
                ]),
        ),
      ),
    );
  }
}

class _Moving extends StatefulWidget {
  const _Moving({required this.side, required this.count, required this.item});
  final double side;
  final int count;
  final Widget Function(int) item;
  @override
  State<_Moving> createState() => _MovingState();
}

class _MovingState extends State<_Moving> with SingleTickerProviderStateMixin {
  /// Points in a second: slow enough to read.
  static const _speed = 26.0;
  final _line = ScrollController();
  late final Ticker _clock = createTicker(_move);
  Duration _last = Duration.zero;
  Timer? _again;
  ScrollPosition? _page;
  bool _held = false, _here = true, _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _here = Visibility.of(context); // another main screen is open
    _page?.removeListener(_run);
    _page = Scrollable.maybeOf(context)?.position?..addListener(_run);
    _run();
  }

  /// Runs or rests.
  void _run() {
    final page = _page, up = page != null && page.hasContentDimensions && page.maxScrollExtent > 0 && page.pixels > page.maxScrollExtent - 2; // rolled away
    final go = _here && !_still && !_held && !up;
    if (go == _clock.isActive) return;
    _last = Duration.zero;
    go ? _clock.start() : _clock.stop();
  }

  void _move(Duration at) {
    final gone = at - _last;
    _last = at;
    // After a pause of the whole app it goes on from where it was
    if (_line.hasClients && gone < const Duration(milliseconds: 500)) _line.jumpTo(_line.offset + _speed * gone.inMicroseconds / 1e6);
  }

  void _hold() {
    _again?.cancel();
    _held = true;
    _run();
  }

  void _free() {
    _again?.cancel();
    _again = Timer(const Duration(seconds: 2), () {
      _held = false;
      _run();
    });
  }

  @override
  void dispose() {
    _again?.cancel();
    _page?.removeListener(_run);
    _clock.dispose();
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => _hold(),
        onExit: (_) => _free(),
        child: Listener(
          onPointerDown: (_) => _hold(),
          onPointerUp: (_) => _free(),
          onPointerCancel: (_) => _free(),
          child: CustomScrollView(controller: _line, primary: false, scrollDirection: Axis.horizontal, slivers: [
            SliverPadding(padding: EdgeInsets.only(left: widget.side), sliver: SliverList.builder(itemBuilder: (_, i) => widget.item(i % widget.count))),
          ]),
        ),
      );
}
