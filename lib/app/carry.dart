import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'state.dart';

/// Up to version 1.5 the app showed the website, and that kept everything in the storage of its web view. Takes it over, once.
/// Answers what was found, or null when it can't be read this time.
class Carry {
  Carry._(this._web);
  final WebViewController _web;
  var _done = Completer<bool>();

  static Future<Carry> open() async {
    final web = WebViewController(), c = Carry._(web);
    await web.setJavaScriptMode(JavaScriptMode.unrestricted);
    await web.setNavigationDelegate(NavigationDelegate(
      onPageFinished: (_) => c._finish(true),
      onWebResourceError: (e) {
        if (e.isForMainFrame == true) c._finish(false);
      },
    ));
    return c;
  }

  void _finish(bool ok) {
    if (!_done.isCompleted) _done.complete(ok);
  }

  Future<Map<String, Object?>?> _read(Future<void> Function() load) async {
    try {
      _done = Completer<bool>();
      await load();
      if (!await _done.future.timeout(const Duration(seconds: 15))) return null;
      return understood('${await _web.runJavaScriptReturningResult('JSON.stringify(Object.assign({}, localStorage))')}');
    } catch (e) {
      debugPrint('Old things: $e');
      return null;
    }
  }

  /// An empty page that belongs to the website may read what the website saved, also without internet. If that finds nothing,
  /// one real page of the website is tried as well.
  Future<Map<String, Object?>?> things() async {
    final here = await _read(() => _web.loadHtmlString('<!doctype html><title>IPO Flag</title>', baseUrl: site));
    if (here != null && here.isNotEmpty) return here;
    return await _read(() => _web.loadRequest(Uri.parse('${site}privacy.html'))) ?? here;
  }

  /// Takes everything over. When that can't be done this time, the next start tries again.
  static Future<void> over(AppState app) async {
    final c = await open(), things = await c.things();
    app.moving = false;
    if (things == null) return;
    await app.adopt(joined(things, app));
    await app.saved.setBool('moved', true);
    await c.clear();
  }

  /// The old things, with what the person has changed in this version on top.
  @visibleForTesting
  static Map<String, Object?> joined(Map<String, Object?> old, AppState app) => {
        for (final MapEntry(:key, :value) in old.entries)
          if (key == 'pans' && value is List)
            key: [...value, for (final p in app.people) if (!value.any((x) => x is Map && x['pan'] == p.pan)) {'name': p.name, 'pan': p.pan}]
          else if ((key == 'applied' || key == 'bells') && value is Map<String, dynamic>)
            key: {...value, ...app.load(key)}
          else if (!app.saved.containsKey(key))
            key: value,
      };

  /// PANs must not stay behind in the old place, where Remove can't reach them. The website's own files can go too.
  Future<void> clear() async {
    await _web.runJavaScript('localStorage.clear();'
        'if (window.caches) caches.keys().then((all) => all.forEach((k) => caches.delete(k)));'
        'if (navigator.serviceWorker) navigator.serviceWorker.getRegistrations().then((all) => all.forEach((r) => r.unregister()));');
    await _web.clearLocalStorage();
    await _web.clearCache();
  }

  /// The storage holds text that is JSON itself.
  @visibleForTesting
  static Map<String, Object?> understood(String said) {
    Object? all = jsonDecode(said);
    if (all is String) all = jsonDecode(all); // Android gives the text in quotes, an iPhone without
    final found = <String, Object?>{};
    for (final MapEntry(:key, :value) in (all as Map<String, dynamic>).entries) {
      try {
        found[key] = jsonDecode(value as String);
      } catch (_) {/* not one of ours */}
    }
    return found;
  }
}
