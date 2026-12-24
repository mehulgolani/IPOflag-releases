import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// A PAN is only ever typed into these pages, the official ones of the registrars. The same list as in tools/update.py.
const registrars = {
  'in.mpms.mufg.com', 'ipostatus.kfintech.com', 'ipo.bigshareonline.com', 'ipo.cameoindia.com', //
  'www.skylinerta.com', 'www.purvashare.com', 'maashitla.com', 'www.integratedregistry.in',
};

/// Those whose page fill.js can fill in and read by itself.
const readable = {'in.mpms.mufg.com', 'ipostatus.kfintech.com', 'ipo.bigshareonline.com', 'www.purvashare.com'};

bool allowed(Uri u) => u.scheme == 'https' && registrars.contains(u.host) && u.userInfo.isEmpty && !u.hasPort;

/// The page under an address that is new each time. Bigshare tells phones to keep its page for 7 days, and in an old copy a
/// new IPO is missing.
Uri fresh(Uri page) => page.replace(queryParameters: {...page.queryParameters, 't': '${DateTime.now().millisecondsSinceEpoch}'});

/// The answer about one PAN: yes with the number of shares, no (applied, got none), none (no application), missing (this IPO
/// isn't on the page yet), busy (try later), odd (can't tell), hand (the person has to fill it in) or fail.
typedef Answer = ({String word, int shares});

/// Opens a registrar's official page and does on it what a person would: choose the IPO, type the PAN, press the button, read the answer.
/// There is no other official way to ask, so this one part of the app needs a web page behind the scenes.
abstract class Desk {
  /// Only [fill]s in the form when the person wants to look at the page.
  Future<Answer> ask(Uri page, String ipo, String pan, {bool fill = false});
  void stop();
}

class WebDesk implements Desk {
  WebDesk({this.onPage});

  /// The page has to be on the screen to work, if only behind everything else. Null when it is no longer needed.
  final void Function(WebViewController? page)? onPage;
  int _job = 0;

  static const _every = Duration(milliseconds: 600);
  static const _fill = 70, _read = 120, _frozen = Duration(seconds: 6);

  @override
  Future<Answer> ask(Uri page, String ipo, String pan, {bool fill = false}) async {
    const fail = (word: 'fail', shares: 0);
    if (!allowed(page)) return fail;
    final job = ++_job, how = await rootBundle.loadString('assets/fill.js');
    var broken = false;
    final web = await _open(onError: () => broken = true);
    if (job != _job) return fail;
    onPage?.call(web);
    await web.loadRequest(fresh(page));
    var script = '$how;fillForm(${jsonEncode(pan)},${jsonEncode(ipo)})', left = _fill, reading = false;
    var said = 'hand';
    // Again and again, until the page says something other than "wait".
    while (left-- > 0) {
      await Future<void>.delayed(_every);
      if (job != _job) return fail;
      if (broken) {
        said = 'fail';
        break;
      }
      final word = await _run(web, page.host, script).timeout(_frozen, onTimeout: () {
        left -= _frozen.inMilliseconds ~/ _every.inMilliseconds; // a page that doesn't react doesn't get longer than others
        return 'wait';
      });
      if (job != _job) return fail;
      if (word == 'done' && !fill && !reading) {
        script = '$how;readAnswer()';
        left = _read;
        reading = true;
        said = 'fail';
      } else if (word != 'wait') {
        said = word;
        break;
      }
    }
    if (!fill) {
      unawaited(web.loadHtmlString('<html></html>')); // no page with a PAN on it stays open
      stop();
    }
    final [word, ...n] = said.split(' ');
    return (word: word, shares: n.isEmpty ? 0 : int.parse(n.first));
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

  @override
  void stop() {
    _job++;
    onPage?.call(null);
  }
}
