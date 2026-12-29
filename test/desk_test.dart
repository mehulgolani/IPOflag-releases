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

  /// Which servers are down, what the registrar says to a PAN, and the PANs asked, with the server.
  final down = <String>{}, says = <String, String>{}, asked = <String>[];

  /// The answers stay on the page, however often the script tries to clear it.
  var sticks = false;

  @override
  PlatformWebViewController createPlatformWebViewController(PlatformWebViewControllerCreationParams params) => _Page(this, params);
  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(PlatformNavigationDelegateCreationParams params) => _Rules(params);
}

class _Page extends PlatformWebViewController {
  _Page(this.phone, super.params) : super.implementation();
  final _Browser phone;
  Uri? at;
  String shown = '', answer = 'wait', typed = '';
  _Rules? rules;

  @override
  Future<void> setJavaScriptMode(JavaScriptMode mode) async {}
  @override
  Future<void> setPlatformNavigationDelegate(PlatformNavigationDelegate handler) async => rules = handler as _Rules;
  @override
  Future<void> loadRequest(LoadRequestParams params) async {
    phone.opened.add(at = params.uri);
    shown = phone.kept.putIfAbsent('$at', () => phone.list);
    answer = 'wait';
    if (phone.down.contains(at!.host)) rules!.failed!(const WebResourceError(errorCode: -2, description: 'down', isForMainFrame: true));
  }

  @override
  Future<void> loadHtmlString(String html, {String? baseUrl}) async {}
  @override
  Future<String?> currentUrl() async => '$at';
  @override
  Future<Object> runJavaScriptReturningResult(String script) {
    if (phone.frozen) return Completer<Object>().future;
    final call = script.substring(script.lastIndexOf(';') + 1), pan = RegExp('[A-Z]{5}[0-9]{4}[A-Z]').firstMatch(call)?[0];
    if (call.startsWith('nextPerson')) {
      if (!phone.sticks) answer = 'wait';
      return Future.value(answer == 'wait' ? '"ready"' : '"wait"');
    }
    if (call.startsWith('readAnswer')) return Future.value('"$answer"');
    if (call.startsWith('sameAs')) return Future.value(pan == typed ? '"$answer"' : '"other"');
    typed = pan ?? '';
    if (!shown.contains('NEPTUNE')) return Future.value('"missing"');
    if (phone.says[pan] == null) return Future.value('"hand"');
    phone.asked.add('${at!.host} $pan');
    answer = phone.says[pan]!;
    return Future.value('"done"');
  }
}

class _Rules extends PlatformNavigationDelegate {
  _Rules(super.params) : super.implementation();
  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback onNavigationRequest) async {}
  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback onWebResourceError) async => failed = onWebResourceError;
  WebResourceErrorCallback? failed;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final page = Uri.parse('https://ipo.bigshareonline.com/IPO_Status.html');
  const asha = 'AAAPA1234A', ravi = 'BBBPR5678K', meena = 'CCCPM4321C';
  _Browser full() => WebViewPlatform.instance = _Browser()
    ..list = 'NEPTUNE, APAR'
    ..says.addAll({asha: 'yes 1600', ravi: 'none', meena: 'no'});

  testWidgets('everybody is asked on the one open page, and everybody gets the own answer', (t) async {
    final phone = full(), desk = WebDesk();
    await t.runAsync(() async {
      expect(await desk.ask(page, 'Neptune Holidays', asha), (word: 'yes', shares: 1600));
      expect(await desk.ask(page, 'Neptune Holidays', ravi), (word: 'none', shares: 0));
      expect(await desk.ask(page, 'Neptune Holidays', meena), (word: 'no', shares: 0));
      expect(phone.opened, hasLength(1));
      // Another IPO, or a check later on, starts with a new page
      await desk.ask(page, 'Neptune Hotels', asha);
      expect(phone.opened, hasLength(2));
      desk.stop();
      await desk.ask(page, 'Neptune Hotels', ravi);
      expect(phone.opened, hasLength(3));
    });
  });

  testWidgets('when the answer before does not go away, the next person gets a new page', (t) async {
    final phone = full()..sticks = true, desk = WebDesk();
    await t.runAsync(() async {
      expect((await desk.ask(page, 'Neptune Holidays', asha)).word, 'yes');
      expect((await desk.ask(page, 'Neptune Holidays', ravi)).word, 'none');
    });
    expect(phone.opened, hasLength(2));
  });

  testWidgets('another server of Bigshare stands in for one that is down, and is kept for the others', (t) async {
    final phone = full()..down.addAll(['ipo.bigshareonline.com', 'ipo1.bigshareonline.com']), desk = WebDesk();
    await t.runAsync(() async {
      expect((await desk.ask(page, 'Neptune Holidays', asha)).word, 'yes');
      expect((await desk.ask(page, 'Neptune Holidays', ravi)).word, 'none');
      expect([for (final u in phone.opened) u.host], ['ipo.bigshareonline.com', 'ipo1.bigshareonline.com', 'ipo2.bigshareonline.com']);
      phone.down.add('ipo2.bigshareonline.com');
      desk.stop();
      expect((await desk.ask(page, 'Neptune Holidays', meena)).word, 'fail');
    });
    expect(phone.asked, ['ipo2.bigshareonline.com $asha', 'ipo2.bigshareonline.com $ravi']);
    expect(phone.opened.every(allowed), true);
  });

  testWidgets('a busy server has a stand-in, but one that asks to wait is left alone', (t) async {
    final phone = full()..says.addAll({asha: 'slow', ravi: 'busy'}), desk = WebDesk();
    await t.runAsync(() async {
      expect((await desk.ask(page, 'Neptune Holidays', asha)).word, 'busy');
      expect(phone.asked, hasLength(1));
      phone.asked.clear();
      expect((await desk.ask(page, 'Neptune Holidays', ravi)).word, 'busy');
      expect(phone.asked, hasLength(3));
    });
  });

  testWidgets('what a person gets after typing the code is kept for the right one only', (t) async {
    final phone = full()..says[asha] = 'yes 1600', desk = WebDesk();
    await t.runAsync(() async {
      expect(await desk.glance(asha), null); // no page yet
      await desk.ask(page, 'Neptune Holidays', asha, fill: true);
      expect(await desk.glance(asha), (word: 'yes', shares: 1600));
      expect((await desk.glance(ravi))?.word, 'other');
    });
    expect(phone.opened, hasLength(1));
  });

  test('Cameo has three pages with the same list, behind one with links', () {
    final all = servers(Uri.parse('https://ipo.cameoindia.com/'));
    expect([for (final u in all) '$u'], [for (final n in [1, 2, 3]) 'https://ipostatus$n.cameoindia.com/']);
    expect(all.every(allowed), true);
  });

  test('MUFG has no other server, Bigshare has two', () {
    expect(servers(page), hasLength(3));
    expect(servers(Uri.parse('https://in.mpms.mufg.com/Initial_Offer/public-issues.html')), hasLength(1));
  });

  testWidgets('an IPO that came onto the page after the last check is found, not looked for in the old copy', (t) async {
    final phone = WebViewPlatform.instance = _Browser()..says[asha] = 'no';
    await t.runAsync(() async {
      phone.list = 'APAR';
      expect((await WebDesk().ask(page, 'Neptune Holidays', 'AAAPA1234A')).word, 'missing');
      phone.list = 'NEPTUNE, APAR';
      expect((await WebDesk().ask(page, 'Neptune Holidays', 'AAAPA1234A')).word, 'no');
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
    for (var i = 0; i < 90; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(said?.word, 'hand');
  });

  test('a new address each time still leads to the same page', () {
    final u = fresh(Uri.parse('https://www.integratedregistry.in/RegistrarsToSTA.aspx?OD=1'));
    expect('$u', matches(r'^https://www\.integratedregistry\.in/RegistrarsToSTA\.aspx\?OD=1&t=\d{13}$'));
  });
}
