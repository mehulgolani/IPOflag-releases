import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// A PAN is only ever typed into these pages, the official ones of the registrars. The same list as in
/// tools/update.py, and Bigshare's other servers.
const registrars = {
  'in.mpms.mufg.com', 'ipostatus.kfintech.com', 'ipo.bigshareonline.com', 'ipo.cameoindia.com', //
  'www.skylinerta.com', 'www.purvashare.com', 'maashitla.com', 'www.integratedregistry.in',
  ..._bigshare, ..._cameo,
};

/// The other two servers of Bigshare, which its own page leads to. All three have the same list and the same answers. An IPO is
/// with one registrar only, so another registrar can't stand in.
const _bigshare = ['ipo1.bigshareonline.com', 'ipo2.bigshareonline.com'];

/// Where the three links on Cameo's own page lead to.
const _cameo = ['ipostatus1.cameoindia.com', 'ipostatus2.cameoindia.com', 'ipostatus3.cameoindia.com'];

/// The page, and where else the same registrar has it.
List<Uri> servers(Uri page) => switch (page.host) {
      'ipo.bigshareonline.com' => [page, for (final h in _bigshare) page.replace(host: h)],
      'ipo.cameoindia.com' => [for (final h in _cameo) Uri.https(h, '/')],
      _ => [page],
    };

/// Those whose page fill.js can fill in and read by itself.
const readable = {
  'in.mpms.mufg.com', 'ipostatus.kfintech.com', 'ipo.bigshareonline.com', //
  'www.skylinerta.com', 'maashitla.com',
};

/// Those that want to be sure of a person, and what they ask. fill.js fills in the rest, never this.
const asks = {
  'www.integratedregistry.in': 'the answer to a small sum', //
  'www.purvashare.com': 'the code from a picture',
  'ipo.cameoindia.com': 'the code from a picture',
};

bool allowed(Uri u) => u.scheme == 'https' && registrars.contains(u.host) && u.userInfo.isEmpty && !u.hasPort;

/// The page under an address that is new each time. Bigshare tells phones to keep its page for 7 days, and in an old copy a
/// new IPO is missing.
Uri fresh(Uri page) => page.replace(queryParameters: {...page.queryParameters, 't': '${DateTime.now().millisecondsSinceEpoch}'});

/// The answer about one PAN: yes with the number of shares, no (applied, got none), none (no application), missing (this IPO
/// hand (the person has to fill it in), sum (only the sum is left for the person) or fail. (try later), odd (can't tell), hand (the person has to fill it in) or fail.
typedef Answer = ({String word, int shares});

/// Opens a registrar's official page and does on it what a person would: choose the IPO, type the PAN, press the button, read the answer.
/// There is no other official way to ask, so this one part of the app needs a web page behind the scenes.
abstract class Desk {
  /// Only [fill]s in the form when the person wants to look at the page. After a clear answer the page stays open for the next PAN,
  /// until [stop].
  Future<Answer> ask(Uri page, String ipo, String pan, {bool fill = false});
  void stop();
}

class WebDesk implements Desk {
  WebDesk({this.onPage});

  /// The page has to be on the screen to work, if only behind everything else. Null when it is no longer needed.
  final void Function(WebViewController? page)? onPage;
  int _job = 0;

  /// The open page, what it is about, and whether it can take the next PAN.
  WebViewController? _web;
  String? _about;
  Uri? _server;

  static const _every = Duration(milliseconds: 200);
  static const _fill = 210, _read = 360, _frozen = Duration(seconds: 6);

  /// Another server is tried after a third of the time.
  static const _sooner = 3;

  @override
  Future<Answer> ask(Uri page, String ipo, String pan, {bool fill = false}) async {
    const fail = (word: 'fail', shares: 0);
    if (!allowed(page)) return fail;
    final job = ++_job, how = await rootBundle.loadString('assets/fill.js'), about = '$page $ipo';
    if (job != _job) return fail;
    var a = fail;
    final all = servers(page);
    // The one that answered the person before comes first
    if (_about == about && _server != null) all.sort((x, y) => (y == _server ? 1 : 0) - (x == _server ? 1 : 0));
    for (final (i, server) in all.indexed) {
      final open = i == 0 && !fill && _about == about && _web != null && await _next(server, how, job);
      if (job != _job) return fail;
      a = await _ask(server, ipo, pan, how, job, open: open, fill: fill, part: fill || i == all.length - 1 ? 1 : _sooner);
      if (job != _job) return fail;
      final clear = const {'yes', 'no', 'none'}.contains(a.word);
      if (!fill) {
        _about = clear ? about : null;
        _server = clear ? server : null;
        if (!clear) _close();
      }
      // Somewhere else only when this server doesn't work. A page the person looks at stays as soon as it is there.
      if (!const {'fail', 'busy', 'hand'}.contains(a.word) || (fill && a.word != 'fail')) break;
    }
    // A registrar that wants fewer questions gets fewer, not the same ones at another server
    return a.word == 'slow' ? (word: 'busy', shares: 0) : a;
  }

  /// Whether the page that is open is ready for the next person, with nothing left of the one before.
  Future<bool> _next(Uri server, String how, int job) async {
    for (var i = 0; i < 9; i++) {
      final word = await _run(_web!, server.host, '$how;nextPerson()').timeout(_frozen, onTimeout: () => 'again');
      if (job != _job || word == 'again') return false;
      if (word == 'ready') return true;
      await Future<void>.delayed(_every);
      if (job != _job) return false;
    }
    return false;
  }

  Future<Answer> _ask(Uri server, String ipo, String pan, String how, int job, {required bool open, required bool fill, required int part}) async {
    const fail = (word: 'fail', shares: 0);
    var broken = false;
    if (!open) {
      _close();
      final web = await _open(onError: () => broken = true);
      if (job != _job) return fail;
      _web = web;
      onPage?.call(web);
      await web.loadRequest(fresh(server));
    }
    final web = _web;
    if (web == null || job != _job) return fail;
    var script = '$how;fillForm(${jsonEncode(pan)},${jsonEncode(ipo)})', left = _fill ~/ part, reading = false;
    var said = 'hand';
    // Again and again, until the page says something other than "wait".
    while (left-- > 0) {
      await Future<void>.delayed(_every);
      if (job != _job) return fail;
      if (broken) {
        said = 'fail';
        break;
      }
      final word = await _run(web, server.host, script).timeout(_frozen, onTimeout: () {
        left -= _frozen.inMilliseconds ~/ _every.inMilliseconds; // a page that doesn't react doesn't get longer than others
        return 'wait';
      });
      if (job != _job) return fail;
      if (word == 'done' && !fill && !reading) {
        script = '$how;readAnswer()';
        left = _read ~/ part;
        reading = true;
        said = 'fail';
      } else if (word != 'wait') {
        said = word;
        break;
      }
    }
    final [word, ...n] = said.split(' ');
    return (word: word, shares: n.isEmpty ? 0 : int.parse(n.first));
  }

  /// What the page says after the person has gone on with it, or null. "other" when it is about another PAN by now.
  Future<Answer?> glance(String pan) async {
    final web = _web, how = await rootBundle.loadString('assets/fill.js');
    final host = Uri.tryParse(await web?.currentUrl() ?? '')?.host;
    if (web == null || web != _web || !registrars.contains(host)) return null;
    final [word, ...n] = (await _run(web, host!, '$how;sameAs(${jsonEncode(pan)}) ? readAnswer() : "other"')).split(' ');
    return const {'yes', 'no', 'none', 'other'}.contains(word) ? (word: word, shares: n.isEmpty ? 0 : int.parse(n.first)) : null;
  }

  static Future<String> _run(WebViewController web, String host, String script) async {
    try {
      final at = await web.currentUrl();
      if (at == null || Uri.parse(at).host != host) return 'wait';
      var r = '${await web.runJavaScriptReturningResult(script)}';
      if (r.startsWith('"')) r = '${jsonDecode(r)}'; // Android gives the word in quotes, an iPhone without
      return RegExp(r'^[a-z]+( \d{1,12})?$').hasMatch(r) ? r : 'wait';
    } catch (_) {
      return 'wait'; // the page is just changing
    }
  }

  /// Only shows the page.
  Future<void> show(Uri page) async {
    if (!allowed(page)) return;
    _job++;
    final web = await _open(onError: () {});
    _web = web;
    onPage?.call(web);
    await web.loadRequest(fresh(page));
  }

  static Future<WebViewController> _open({required void Function() onError}) async {
    final web = WebViewController();
    await web.setJavaScriptMode(JavaScriptMode.unrestricted);
    // Pages made for a computer are laid out as on one, and shown small.
    if (web.platform case final AndroidWebViewController android) await android.setUseWideViewPort(true);
    await web.setNavigationDelegate(NavigationDelegate(
      onNavigationRequest: (r) => r.isMainFrame && !allowed(Uri.parse(r.url)) ? NavigationDecision.prevent : NavigationDecision.navigate,
      onWebResourceError: (e) {
        if (e.isForMainFrame == true) onError();
      },
    ));
    return web;
  }

  /// No page with a PAN on it stays open.
  void _close() {
    final web = _web;
    _web = null;
    if (web != null) unawaited(web.loadHtmlString('<html></html>'));
    onPage?.call(null);
  }

  @override
  void stop() {
    _job++;
    _about = _server = null;
    _close();
  }
}
