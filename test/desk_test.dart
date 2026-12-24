import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipoflag/app/desk.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

/// The one-tap check opens a registrar's page as a phone's browser does: it keeps a copy of every address it has opened.
class _Browser extends WebViewPlatform {
  /// What the registrar's list says now, and the copies the phone keeps.
  var list = '', frozen = false;
  final kept = <String, String>{}, opened = <Uri>[];

  @override
  PlatformWebViewController createPlatformWebViewController(PlatformWebViewControllerCreationParams params) => _Page(this, params);
  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(PlatformNavigationDelegateCreationParams params) => _Rules(params);
}

class _Page extends PlatformWebViewController {
  _Page(this.phone, super.params) : super.implementation();
  final _Browser phone;
  Uri? at;
  String shown = '';

  @override
  Future<void> setJavaScriptMode(JavaScriptMode mode) async {}
  @override
  Future<void> setPlatformNavigationDelegate(PlatformNavigationDelegate handler) async {}
  @override
  Future<void> loadRequest(LoadRequestParams params) async {
    phone.opened.add(at = params.uri);
    shown = phone.kept.putIfAbsent('$at', () => phone.list);
  }

  @override
  Future<void> loadHtmlString(String html, {String? baseUrl}) async {}
  @override
  Future<String?> currentUrl() async => '$at';
  @override
  Future<Object> runJavaScriptReturningResult(String script) =>
      phone.frozen ? Completer<Object>().future : Future.value(shown.contains('NEPTUNE') ? '"hand"' : '"missing"');
}

class _Rules extends PlatformNavigationDelegate {
  _Rules(super.params) : super.implementation();
  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback onNavigationRequest) async {}
  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback onWebResourceError) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final page = Uri.parse('https://ipo.bigshareonline.com/IPO_Status.html');

  testWidgets('an IPO that came onto the page after the last check is found, not looked for in the old copy', (t) async {
    final phone = WebViewPlatform.instance = _Browser();
    await t.runAsync(() async {
      phone.list = 'APAR';
      expect((await WebDesk().ask(page, 'Neptune Holidays', 'AAAPA1234A')).word, 'missing');
      phone.list = 'NEPTUNE, APAR';
      expect((await WebDesk().ask(page, 'Neptune Holidays', 'AAAPA1234A')).word, 'hand');
    });
    expect(phone.opened, hasLength(2));
    for (final u in phone.opened) {
      expect(allowed(u), true);
      expect(u.path, page.path);
      expect('$u', isNot(contains('AAAPA1234A')));
    }
  });

  testWidgets('a page that freezes ends the check instead of keeping people waiting', (t) async {
    WebViewPlatform.instance = _Browser()..frozen = true;
    await t.runAsync(() => rootBundle.loadString('assets/fill.js')); // so that only the page is waited for
    Answer? said;
    unawaited(WebDesk().ask(page, 'Neptune Holidays', 'AAAPA1234A').then((a) => said = a));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pump();
    await t.pump(const Duration(seconds: 20));
    expect(said, null);
    for (var i = 0; i < 50; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(said?.word, 'hand');
  });

  test('a new address each time still leads to the same page', () {
    final u = fresh(Uri.parse('https://www.integratedregistry.in/RegistrarsToSTA.aspx?OD=1'));
    expect('$u', matches(r'^https://www\.integratedregistry\.in/RegistrarsToSTA\.aspx\?OD=1&t=\d{13}$'));
  });
}
