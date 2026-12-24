import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:http/http.dart' as http;

import 'state.dart';

/// A logo, and the part of it to show.
typedef Art = ({ui.Image image, ui.Rect part});

/// The logos of the companies. Each is fetched once and kept in the phone's cache, so that it is there without internet too.
class Logos {
  Logos(this.web, this.folder);
  final http.Client web;

  /// Null on the website, where the browser keeps them.
  final Directory? folder;
  final _had = <String, Future<Art?>>{}, _now = <String, Art>{};

  /// The logo if it is already in memory, so that a list never flickers.
  Art? now(String at) => _now[at];
  Future<Art?> of(String at) => _had[at] ??= _get(at);

  Future<Art?> _get(String at) async {
    try {
      final image = (await (await ui.instantiateImageCodec(await _file(at))).getNextFrame()).image;
      return _now[at] = (image: image, part: await symbol(image));
    } catch (_) {
      _had.remove(at); // try again the next time it is on screen
      return null;
    }
  }

  Future<Uint8List> _file(String at) async {
    Future<Uint8List> fetch() async {
      final r = await web.get(Uri.parse('$site$at')).timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) throw http.ClientException('${r.statusCode}');
      return r.bodyBytes;
    }

    final here = folder;
    if (here == null) return fetch();
    final f = File('${here.path}/${at.replaceAll('/', '_')}');
    if (await f.exists() && DateTime.now().difference(await f.lastModified()).inDays < 14) return f.readAsBytes();
    try {
      final all = await fetch();
      await here.create(recursive: true);
      await f.writeAsBytes(all);
      return all;
    } catch (_) {
      if (!await f.exists()) rethrow;
      return f.readAsBytes(); // an old one is better than none
    }
  }

  /// Logos of IPOs that are gone don't stay on the phone.
  Future<void> tidy(Iterable<String> wanted) async {
    final names = {for (final w in wanted) w.replaceAll('/', '_')};
    final here = folder;
    if (here == null) return;
    try {
      await for (final f in here.list()) {
        if (f is File && !names.contains(f.uri.pathSegments.last)) await f.delete();
      }
    } on FileSystemException {/* no folder yet */}
  }
}

/// Wide logos are unreadable in a small square, so of those only the symbol at the left end is shown.
Future<ui.Rect> symbol(ui.Image img) async {
  final w = img.width, h = img.height, whole = ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
  if (w < h * 1.5) return whole;
  final px = (await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!.buffer.asUint8List();
  bool ink(int i, int j) {
    final k = (j * w + i) * 4;
    return px[k + 3] > 40 && (px[k] < 225 || px[k + 1] < 225 || px[k + 2] < 225);
  }

  bool column(int i) {
    for (var j = 0; j < h; j++) {
      if (ink(i, j)) return true;
    }
    return false;
  }

  var a = 0;
  while (a < w && !column(a)) {
    a++;
  }
  // The symbol ends at the first gap that is wide enough.
  var b = a, gap = 0;
  final wide = h * .04 < 2 ? 2 : h * .04;
  for (var i = a; i < w && gap < wide; i++) {
    if (column(i)) {
      b = i;
      gap = 0;
    } else {
      gap++;
    }
  }
  var t = h, u = 0;
  for (var j = 0; j < h; j++) {
    for (var i = a; i <= b; i++) {
      if (i < w && ink(i, j)) {
        if (j < t) t = j;
        u = j;
        break;
      }
    }
  }
  final cw = b - a + 1, ch = u - t + 1;
  return cw > ch * .6 && cw < ch * 1.8 && ch > h * .35 ? ui.Rect.fromLTWH(a.toDouble(), t.toDouble(), cw.toDouble(), ch.toDouble()) : whole;
}
