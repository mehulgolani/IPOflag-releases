import 'package:flutter/foundation.dart';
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
    required this.rim,
    required this.soft,
    required this.track,
    required this.edge,
    required this.good,
    required this.goodSoft,
    required this.goodInk,
    required this.bad,
    required this.badSoft,
    required this.warn,
    required this.own,
    required this.onOwn,
    required this.ownSoft,
    required this.ownInk,
    required this.top,
    required this.onTop,
    required this.onTopDim,
    required this.under,
  });

  final bool dark, green;

  /// Behind everything, cards, and three strengths of text.
  final Color bg, card, ink, mid, dim;

  /// Thin lines, the outline of cards (slightly darker than the page), soft buttons, the empty part of a bar, and the edge of a field.
  final Color line, rim, soft, track, edge;
  final Color good, goodSoft, goodInk, bad, badSoft, warn;

  /// The time is running out. White stands on it.
  static const alarm = Color(0xFFB8231B);

  /// Words on [warn].
  Color get warnInk => Color(dark ? 0xFFFFCB7D : 0xFF8A4300);

  /// The green of the app: buttons and links, what stands on them, and the soft one with its text.
  final Color own, onOwn, ownSoft, ownInk;

  /// The purple of Ask AI, and the soft one below it on a wide button. Nothing else has this colour.
  Color get ai => Color(dark ? 0xFFBFA6FF : 0xFF6B38D9);
  Color get aiSoft => Color(dark ? 0xFF30264D : 0xFFEFE8FD);

  /// The header: strong and quiet text on it, and the line under the chosen section.
  final Color top, onTop, onTopDim, under;

  /// Green in the green look and grey in the white one: the bed of a sign with the sign, the chosen one of two or three with its
  /// text, and the days an IPO has passed.
  Color get chip => green ? ownSoft : soft;
  Color get onChip => green ? ownInk : mid;
  Color get chosen => green ? own : card;
  Color get onChosen => green ? onOwn : ink;
  Color get mark => green ? own : mid;

  /// The number at a section of the header, and the one at the chosen section: the bed and the figure.
  Color get countOff => green ? Colors.white.withValues(alpha: .14) : soft;
  Color get onCountOff => green ? Colors.white : mid;
  Color get countOn => under;
  Color get onCountOn => green && !dark ? own : onOwn;

  /// The line with the GMP of all IPOs: its bed, the names, and the ratings, which are the bright ones on a green bed.
  Color get tapeBed => green ? Colors.black.withValues(alpha: dark ? .2 : .36) : bg;
  Color get onTape => green ? Colors.white : mid;
  Color tape(Level v) => green && !dark ? Look(dark: true, green: true).tone(v) : tone(v);

  /// Below a header that is as white as the cards.
  Border? get topLine => green ? null : Border(bottom: BorderSide(color: line));

  factory Look({bool dark = false, bool green = false}) {
    const white = Color(0xFFFFFFFF);
    // In the green look the greys have a touch of green, so that lines and quiet buttons belong to it too.
    Color grey(int plain, int touched) => Color(green ? touched : plain);
    if (dark) {
      const own = Color(0xFF4FC793), on = Color(0xFF0B1F16), ink = Color(0xFFECEEF0), dim = Color(0xFF9CA1A7), green1 = Color(0xFF10402D);
      final card = grey(0xFF1C1F22, 0xFF1E2627), soft = grey(0xFF2A2E32, 0xFF2C3A39);
      return Look._(
        dark: true, green: green, //
        bg: grey(0xFF121416, 0xFF0D1613), card: card, ink: ink, mid: const Color(0xFFC0C4CA), dim: dim,
        line: grey(0xFF2E3236, 0xFF303F3E), rim: grey(0xFF2B2F33, 0xFF2B3937), soft: soft, track: grey(0xFF4F555C, 0xFF4B5E5E), edge: const Color(0xFF8B9097),
        good: own, goodSoft: const Color(0xFF173A2B), goodInk: const Color(0xFF8FDCB8), bad: const Color(0xFFFF9B91), badSoft: const Color(0xFF43201D),
        warn: const Color(0xFF4A3510),
        own: own, onOwn: on, ownSoft: const Color(0xFF173A2B), ownInk: const Color(0xFF8FDCB8),
        top: green ? green1 : card, onTop: green ? white : ink, onTopDim: green ? const Color(0xFFCFD9D5) : dim,
        under: own,
      );
    }
    const own = Color(0xFF0A7A4E), ink = Color(0xFF262829), dim = Color(0xFF6B6E72), soft = Color(0xFF086540);
    final grey1 = grey(0xFFF0F1F2, 0xFFE2EAE8);
    return Look._(
      dark: false, green: green, //
      bg: grey(0xFFF4F5F6, 0xFFEDF6F1), card: white, ink: ink, mid: const Color(0xFF4A4E55), dim: dim,
      line: grey(0xFFE6E7E9, 0xFFD2DDDB), rim: grey(0xFFE1E3E6, 0xFFD3E1D9), soft: grey1, track: grey(0xFFC9CCD0, 0xFFAEC0BE), edge: const Color(0xFF767B82),
      good: own, goodSoft: const Color(0xFFDCF3E8), goodInk: soft, bad: const Color(0xFFB8231B), badSoft: const Color(0xFFFDECEB),
      warn: const Color(0xFFFFE8BD),
      own: own, onOwn: white, ownSoft: green ? const Color(0xFFD8F1E5) : const Color(0xFFDCF3E8), ownInk: soft,
      top: green ? own : white, onTop: green ? white : ink, onTopDim: green ? const Color(0xFFE6F2EC) : dim,
      under: green ? white : own,
    );
  }

  /// The colour of a rating as text.
  Color tone(Level v) => Color(switch (v) {
        Level.must => dark ? 0xFF3DDC84 : 0xFF00823B,
        Level.can => dark ? 0xFF4FD1DE : 0xFF0A7A86,
        Level.risky => dark ? 0xFFFFB454 : 0xFFB85000,
        Level.ignore => dark ? 0xFFFF8F85 : 0xFFD42A20,
      });

  /// What went up is green and what went down is red, in the same tones as the best and the worst rating.
  Color change(num v) => v == 0 ? mid : tone(v > 0 ? Level.must : Level.ignore);

  /// The colour of a rating as a bar, brighter than its text: thin things look darker than they are.
  Color bar(Level v) => dark
      ? tone(v)
      : Color(switch (v) { Level.must => 0xFF00B050, Level.can => 0xFF19B3C2, Level.risky => 0xFFF59A1B, Level.ignore => 0xFFEF4438 });

  /// Over a filled button while a finger is on it.
  Color get press => ink.withValues(alpha: .08);

  /// The phone's own signs are light on a green or dark header, and dark on a white one.
  SystemUiOverlayStyle get bars => (dark || green ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: kIsWeb ? top : Colors.transparent, // a browser colours its own bar with it
        systemNavigationBarColor: card,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      );

  ThemeData get theme => ThemeData(
        brightness: dark ? Brightness.dark : Brightness.light,
        colorScheme: ColorScheme.fromSeed(seedColor: own, brightness: dark ? Brightness.dark : Brightness.light).copyWith(primary: own, onPrimary: onOwn, surface: bg, onSurface: ink, error: bad),
        scaffoldBackgroundColor: bg,
        fontFamily: 'Schibsted Grotesk',
        // No grey blocks under a finger: on a white card they look like holes. Buttons darken, and links and rows fade.
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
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
/// All text of the app. Sizes: 18 for titles, 16 for sections and choices, 14 for rows and buttons, 12 for labels.
/// Weights: 500 for names and figures, 400 for the rest; what is chosen differs in colour, not in weight.
TextStyle txt(double size, double line, {int w = 400, Color? color, double track = 0}) => TextStyle(
      fontFamily: 'Schibsted Grotesk',
      fontSize: size,
      height: line / size,
      leadingDistribution: TextLeadingDistribution.even,
      letterSpacing: track * size,
      color: color,
      fontWeight: FontWeight.values[w ~/ 100 - 1],
      // Medium a touch stronger than the font's own, to stand apart from regular in small sizes.
      fontVariations: [FontVariation('wght', w == 500 ? 590 : w.toDouble())],
    );
