import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';

/// Every colour on screen comes from here. The colours of the ratings never change with the person's own colour.
class Look {
  const Look._({
    required this.dark,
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
  });

  final bool dark;

  /// Behind everything, cards, and three strengths of text.
  final Color bg, card, ink, mid, dim;

  /// Thin lines, soft buttons, the empty part of a bar, and the edge of a field.
  final Color line, soft, track, edge;
  final Color good, goodSoft, goodInk, bad, badSoft, warn, warnInk, must, can;

  /// The person's own colour: buttons and links, what stands on them, and the soft one with its text.
  final Color own, onOwn, ownSoft, ownInk;

  static const _light = Look._(
    dark: false, //
    bg: Color(0xFFF4F5F6), card: Color(0xFFFFFFFF), ink: Color(0xFF1C1E21), mid: Color(0xFF4A4E55), dim: Color(0xFF5F636A),
    line: Color(0xFFE6E7E9), soft: Color(0xFFF0F1F2), track: Color(0xFFC9CCD0), edge: Color(0xFF767B82),
    good: Color(0xFF0A7A4E), goodSoft: Color(0xFFDCF3E8), goodInk: Color(0xFF086540), bad: Color(0xFFB8231B), badSoft: Color(0xFFFDECEB),
    warn: Color(0xFFFFE8BD), warnInk: Color(0xFF8A5200), must: Color(0xFF04432A), can: Color(0xFF0B8052),
    own: Color(0xFF0A7A4E), onOwn: Color(0xFFFFFFFF), ownSoft: Color(0xFFDCF3E8), ownInk: Color(0xFF086540),
  );
  static const _dark = Look._(
    dark: true, //
    bg: Color(0xFF121416), card: Color(0xFF1C1F22), ink: Color(0xFFECEEF0), mid: Color(0xFFC0C4CA), dim: Color(0xFFA0A5AC),
    line: Color(0xFF2E3236), soft: Color(0xFF2A2E32), track: Color(0xFF4F555C), edge: Color(0xFF8B9097),
    good: Color(0xFF4FC793), goodSoft: Color(0xFF173A2B), goodInk: Color(0xFF8FDCB8), bad: Color(0xFFFF9B91), badSoft: Color(0xFF43201D),
    warn: Color(0xFF4A3510), warnInk: Color(0xFFFFC75C), must: Color(0xFF35E09A), can: Color(0xFF9BD3B8),
    own: Color(0xFF4FC793), onOwn: Color(0xFF0B1F16), ownSoft: Color(0xFF173A2B), ownInk: Color(0xFF8FDCB8),
  );

  /// The four colours a person can choose from: the button, what stands on it, the soft one and its text. Light, then dark.
  static const colors = {
    'Green': [(0xFF0A7A4E, 0xFFFFFFFF, 0xFFDCF3E8, 0xFF086540), (0xFF4FC793, 0xFF0B1F16, 0xFF173A2B, 0xFF8FDCB8)],
    'Blue': [(0xFF1F5FC4, 0xFFFFFFFF, 0xFFE1EBFC, 0xFF1A4A9B), (0xFF8AB4FF, 0xFF0A1A33, 0xFF1B2F52, 0xFFB3CDFF)],
    'Purple': [(0xFF6B3FC0, 0xFFFFFFFF, 0xFFEBE3FB, 0xFF54309A), (0xFFC0A3FF, 0xFF1C0F38, 0xFF322352, 0xFFD6C2FF)],
    'Orange': [(0xFFA84A0A, 0xFFFFFFFF, 0xFFFDE8DA, 0xFF8A3A05), (0xFFFFAB70, 0xFF331500, 0xFF472811, 0xFFFFCAA3)],
  };

  factory Look({bool dark = false, String color = 'Green'}) {
    final l = dark ? _dark : _light;
    final (own, on, soft, ink) = (colors[color] ?? colors['Green']!)[dark ? 1 : 0];
    return Look._(
      dark: l.dark, bg: l.bg, card: l.card, ink: l.ink, mid: l.mid, dim: l.dim, line: l.line, soft: l.soft, track: l.track, edge: l.edge, //
      good: l.good, goodSoft: l.goodSoft, goodInk: l.goodInk, bad: l.bad, badSoft: l.badSoft, warn: l.warn, warnInk: l.warnInk, must: l.must, can: l.can,
      own: Color(own), onOwn: Color(on), ownSoft: Color(soft), ownInk: Color(ink),
    );
  }

  /// The colour of a rating as text.
  Color tone(Level v) => switch (v) { Level.must => must, Level.can => can, Level.risky => warnInk, Level.ignore => bad };

  /// The colour of a rating as a filled bar on the timeline.
  static Color bar(Level v) => switch (v) {
        Level.must => const Color(0xFF0A7A4E),
        Level.can => const Color(0xFF7FD0AB),
        Level.risky => const Color(0xFFE5A130),
        Level.ignore => const Color(0xFFD6483F),
      };

  /// Dark signs in the phone's own bars on the light theme, light ones on the dark theme.
  SystemUiOverlayStyle get bars => (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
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

  static Look of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<LookScope>()!.look;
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
