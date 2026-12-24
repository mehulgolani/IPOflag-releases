import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../app/updates.dart';
import 'allotment.dart';
import 'calendar.dart';
import 'icons.dart';
import 'list.dart';
import 'look.dart';
import 'news.dart';
import 'parts.dart';
import 'scope.dart';
import 'settings.dart';

/// The four main screens and the bar at the bottom to switch between them. Back always leads to the IPO list first.
class Shell extends StatefulWidget {
  const Shell({super.key});

  /// Empty space at the end of each screen but the first, so that its last line can be scrolled out from under the credit.
  static double get room => website ? 20 : 64;

  /// The website names its maker on every screen in one way, on a line of its own above the menu. The app has a faded line, and none on
  /// its first screen.
  static bool website = kIsWeb;
  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> {
  int _at = 0;
  final _seen = {0};
  final _scroll = List.generate(4, (_) => ScrollController());

  void go(int to) {
    if (to == _at) {
      if (_scroll[to].hasClients) _scroll[to].animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      return;
    }
    setState(() => _seen.add(_at = to));
  }

  @override
  void dispose() {
    for (final s in _scroll) {
      s.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), app = AppScope.of(context), top = Container(height: MediaQuery.paddingOf(context).top, color: l.top);
    if (app.figures == null) return Scaffold(body: Column(children: [top, const Expanded(child: _Wait())]));
    return PopScope(
      canPop: _at == 0,
      onPopInvokedWithResult: (gone, _) {
        if (!gone) go(0);
      },
      child: Scaffold(
        body: Stack(children: [
          Column(children: [
            top,
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                removeBottom: true,
                child: Stack(children: [
                  IndexedStack(index: _at, sizing: StackFit.expand, children: [
                    for (var i = 0; i < 4; i++)
                      if (!_seen.contains(i)) const SizedBox() else [ListTab(_scroll[0]), CalendarTab(_scroll[1]), AllotmentTab(_scroll[2]), SettingsTab(_scroll[3])][i],
                  ]),
                  if (_at > 0 && !Shell.website) const Positioned(left: 0, right: 0, bottom: 0, child: _Faded()),
                ]),
              ),
            ),
            if (Shell.website)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 16),
                decoration: BoxDecoration(color: l.card, border: Border(top: BorderSide(color: l.line))),
                child: const Credit(clear: true),
              ),
            _Dock(at: _at, onGo: go, dot: UpdateScope.of(context).step != Stand.newest),
          ]),
          const Positioned(top: 0, left: 0, right: 0, child: NewsBanner()),
        ]),
      ),
    );
  }
}

/// The credit on all but the first screen, on a background that fades in, so that it never runs into what scrolls behind it.
class _Faded extends StatelessWidget {
  const _Faded();
  @override
  Widget build(BuildContext context) {
    final bg = Look.of(context).bg;
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.only(top: 26, bottom: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [bg.withValues(alpha: 0), bg.withValues(alpha: .94), bg], stops: const [0, .5, 1]),
        ),
        child: const Credit(),
      ),
    );
  }
}

class _Dock extends StatelessWidget {
  const _Dock({required this.at, required this.onGo, required this.dot});
  final int at;
  final ValueChanged<int> onGo;
  final bool dot;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: l.card, border: Border(top: BorderSide(color: l.line))),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Row(children: [
              for (final (i, (name, sign)) in const [('IPOs', Sign.home), ('Calendar', Sign.cal), ('Allotment', Sign.done), ('Settings', Sign.gear)].indexed)
                Expanded(
                  child: Tap(
                    selected: i == at,
                    label: i == 3 && dot ? 'Settings, update ready' : name,
                    onTap: () => onGo(i),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 7, bottom: 7),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Stack(clipBehavior: Clip.none, children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 56,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: l.ownSoft.withValues(alpha: i == at && l.green ? 1 : 0), borderRadius: BorderRadius.circular(15)),
                            child: Draw(sign, size: 22, color: i != at ? l.dim : l.green ? l.ownInk : l.own),
                          ),
                          if (i == 3 && dot)
                            Positioned(
                              top: 1,
                              right: 9,
                              child: Container(width: 13, height: 13, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFD6483F), border: Border.all(color: l.card, width: 2))),
                            ),
                        ]),
                        const SizedBox(height: 3),
                        // Four words have to fit side by side, so they grow with the letters of the phone only up to here
                        MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: Text(name, maxLines: 1, style: txt(12, 16, w: 500, color: i != at ? l.dim : l.green ? l.ownInk : l.own))),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The header of the other three main screens.
class MainBar extends StatelessWidget {
  const MainBar(this.title, {super.key, this.end});
  final String title;
  final Widget? end;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), wide = MediaQuery.sizeOf(context).width, side = wide > 560 ? (wide - 560) / 2 : 0.0;
    return Container(
      constraints: const BoxConstraints(minHeight: 55),
      padding: EdgeInsets.fromLTRB(20 + side, 6, 16 + side, 4),
      decoration: BoxDecoration(color: l.top, border: l.topLine),
      child: Row(children: [
        Expanded(child: Semantics(header: true, child: Text(title, style: txt(18, 32, w: 500, color: l.onTop)))),
        ?end,
      ]),
    );
  }
}

/// The cards of a main screen below each other, under its header.
class MainPage extends StatelessWidget {
  const MainPage({super.key, required this.bar, required this.scroll, required this.children, this.pulls = true});
  final Widget bar;
  final ScrollController scroll;
  final List<Widget> children;

  /// Pulling down fetches fresh figures.
  final bool pulls;
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width, side = (wide < 375 ? 12.0 : 20.0) + (wide > 560 ? (wide - 560) / 2 : 0);
    final list = ListView(
      controller: scroll,
      padding: EdgeInsets.only(bottom: Shell.room),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        bar,
        for (final (i, c) in children.indexed) Padding(padding: EdgeInsets.fromLTRB(side, i == 0 ? 20 : 14, side, 0), child: c),
      ],
    );
    return pulls ? RefreshIndicator(onRefresh: AppScope.of(context, listen: false).pull, color: Look.of(context).own, backgroundColor: Look.of(context).card, child: list) : list;
  }
}

/// Before the very first figures are there.
class _Wait extends StatelessWidget {
  const _Wait();
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ClipRRect(borderRadius: BorderRadius.circular(20), child: Image.asset('assets/icon.png', width: 80, height: 80, excludeFromSemantics: true, filterQuality: FilterQuality.medium)),
          const SizedBox(height: 16),
          Text(app.failed && !app.busy ? 'Couldn’t load the IPOs. Check your internet, then try again.' : 'Loading IPOs…', textAlign: TextAlign.center, style: txt(14, 20, color: l.dim)),
          const SizedBox(height: 20),
          Visibility.maintain(visible: app.failed && !app.busy, child: SizedBox(width: 200, child: Pill('Try again', good: true, onTap: app.pull))),
        ]),
      ),
    );
  }
}
