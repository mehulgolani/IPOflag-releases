import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';

/// Every colour on screen comes from here. There are two looks: white, where only what can be tapped is green, and green,
/// where the header, the tabs and the background are green too. The colours of the ratings are the same in both.
class Look {
  const Look._({
    required this.dark,
    required this.green,
    required this.bg,
    required this.card,
    required this.ink,
    required this.mid,
    required this.dim,
    required this.line,
    required this.soft,
    required this.track,
    required this.edge,
    required this.good,
    required this.goodSoft,
    required this.goodInk,
    required this.bad,
    required this.badSoft,
    required this.warn,
    required this.warnInk,
    required this.must,
    required this.can,
    required this.own,
    required this.onOwn,
    required this.ownSoft,
    required this.ownInk,
    required this.top,
    required this.onTop,
    required this.onTopDim,
    required this.topSoft,
    required this.pick,
    required this.onPick,
  });

  final bool dark, green;

  /// Behind everything, cards, and three strengths of text.
  final Color bg, card, ink, mid, dim;

  /// Thin lines, soft buttons, the empty part of a bar, and the edge of a field.
  final Color line, soft, track, edge;
  final Color good, goodSoft, goodInk, bad, badSoft, warn, warnInk, must, can;

  /// The green of the app: buttons and links, what stands on them, and the soft one with its text.
  final Color own, onOwn, ownSoft, ownInk;

  /// The header: strong and quiet text on it, the bed of its tabs, and the chosen tab with its text.
  final Color top, onTop, onTopDim, topSoft, pick, onPick;

  /// Green in the green look and grey in the white one: the bed of a sign with the sign, the chosen one of two or three with its
  /// text, and the days an IPO has passed.
  Color get chip => green ? ownSoft : soft;
  Color get onChip => green ? ownInk : mid;
  Color get chosen => green ? own : card;
  Color get onChosen => green ? onOwn : ink;
  Color get mark => green ? own : mid;

  /// Below a header that is as white as the cards.
  Border? get topLine => green ? null : Border(bottom: BorderSide(color: line));

  factory Look({bool dark = false, bool green = false}) {
    const white = Color(0xFFFFFFFF);
    // In the green look the greys have a touch of green, so that lines and quiet buttons belong to it too.
    Color grey(int plain, int touched) => Color(green ? touched : plain);
    if (dark) {
      const own = Color(0xFF4FC793), on = Color(0xFF0B1F16), ink = Color(0xFFECEEF0), dim = Color(0xFFA6ABB2), green1 = Color(0xFF10402D);
      final card = grey(0xFF1C1F22, 0xFF1E2627), soft = grey(0xFF2A2E32, 0xFF2C3A39);
      return Look._(
        dark: true, green: green, //
        bg: grey(0xFF121416, 0xFF0D1613), card: card, ink: ink, mid: const Color(0xFFC0C4CA), dim: dim,
        line: grey(0xFF2E3236, 0xFF303F3E), soft: soft, track: grey(0xFF4F555C, 0xFF4B5E5E), edge: const Color(0xFF8B9097),
        good: own, goodSoft: const Color(0xFF173A2B), goodInk: const Color(0xFF8FDCB8), bad: const Color(0xFFFF9B91), badSoft: const Color(0xFF43201D),
        warn: const Color(0xFF4A3510), warnInk: const Color(0xFFFFC75C), must: const Color(0xFF35E09A), can: const Color(0xFF9BD3B8),
        own: own, onOwn: on, ownSoft: const Color(0xFF173A2B), ownInk: const Color(0xFF8FDCB8),
        top: green ? green1 : card, onTop: green ? white : ink, onTopDim: green ? const Color(0xFFCFD9D5) : dim,
        topSoft: green ? const Color(0xFF2D5746) : soft, pick: green ? own : const Color(0xFF3D4349), onPick: green ? on : ink,
      );
    }
    const own = Color(0xFF0A7A4E), ink = Color(0xFF1C1E21), dim = Color(0xFF5B5F66), soft = Color(0xFF086540);
    final grey1 = grey(0xFFF0F1F2, 0xFFE2EAE8);
    return Look._(
      dark: false, green: green, //
      bg: grey(0xFFF4F5F6, 0xFFEDF6F1), card: white, ink: ink, mid: const Color(0xFF4A4E55), dim: dim,
      line: grey(0xFFE6E7E9, 0xFFD2DDDB), soft: grey1, track: grey(0xFFC9CCD0, 0xFFAEC0BE), edge: const Color(0xFF767B82),
      good: own, goodSoft: const Color(0xFFDCF3E8), goodInk: soft, bad: const Color(0xFFB8231B), badSoft: const Color(0xFFFDECEB),
      warn: const Color(0xFFFFE8BD), warnInk: const Color(0xFF8A5200), must: const Color(0xFF04432A), can: const Color(0xFF0B8052),
      own: own, onOwn: white, ownSoft: green ? const Color(0xFFD8F1E5) : const Color(0xFFDCF3E8), ownInk: soft,
      top: green ? own : white, onTop: green ? white : ink, onTopDim: green ? const Color(0xFFE6F2EC) : dim,
      topSoft: green ? const Color(0xFF08623E) : grey1, pick: white, onPick: green ? soft : ink,
    );
  }

  /// The colour of a rating as text.
  Color tone(Level v) => switch (v) { Level.must => must, Level.can => can, Level.risky => warnInk, Level.ignore => bad };

  /// The line around an IPO card. On the green background a white card needs none.
  BorderSide rim(Level v) => green ? BorderSide.none : BorderSide(color: tone(v).withValues(alpha: .35));

  /// The colour of a rating as a filled bar on the timeline.
  static Color bar(Level v) => switch (v) {
        Level.must => const Color(0xFF0A7A4E),
        Level.can => const Color(0xFF7FD0AB),
        Level.risky => const Color(0xFFE5A130),
        Level.ignore => const Color(0xFFD6483F),
      };

  /// The phone's own signs are light on a green or dark header, and dark on a white one.
  SystemUiOverlayStyle get bars => (dark || green ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: card,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      );

  ThemeData get theme => ThemeData(
        brightness: dark ? Brightness.dark : Brightness.light,
        colorScheme: ColorScheme.fromSeed(seedColor: own, brightness: dark ? Brightness.dark : Brightness.light).copyWith(primary: own, onPrimary: onOwn, surface: bg, onSurface: ink, error: bad),
        scaffoldBackgroundColor: bg,
        fontFamily: 'Inter',
        splashColor: ink.withValues(alpha: .05),
        highlightColor: ink.withValues(alpha: .03),
        textSelectionTheme: TextSelectionThemeData(cursorColor: own, selectionColor: own.withValues(alpha: .25), selectionHandleColor: own),
      );

  static Look of(BuildContext c, {bool listen = true}) => (listen ? c.dependOnInheritedWidgetOfExactType<LookScope>() : c.getInheritedWidgetOfExactType<LookScope>())!.look;
}

class LookScope extends InheritedWidget {
  const LookScope({super.key, required this.look, required super.child});
  final Look look;
  @override
  bool updateShouldNotify(LookScope old) => old.look != look;
}

/// All text. [size] and [line] in points, [w] the weight, [track] how much closer the letters stand, in parts of the size.
TextStyle txt(double size, double line, {int w = 400, Color? color, double track = 0}) => TextStyle(
      fontFamily: 'Inter',
      fontSize: size,
      height: line / size,
      leadingDistribution: TextLeadingDistribution.even,
      letterSpacing: track * size,
      color: color,
      fontWeight: FontWeight.values[w ~/ 100 - 1],
      // Inter draws large letters a little differently from small ones.
      fontVariations: [FontVariation('wght', w.toDouble()), FontVariation('opsz', size.clamp(14, 32).toDouble())],
      fontFeatures: const [FontFeature.tabularFigures()],
    );
