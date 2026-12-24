import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'app/backup.dart';
import 'app/carry.dart';
import 'app/checker.dart';
import 'app/desk.dart';
import 'app/logos.dart';
import 'app/phone.dart';
import 'app/state.dart';
import 'app/updates.dart';
import 'ui/details.dart';
import 'ui/look.dart';
import 'ui/scope.dart';
import 'ui/shell.dart';

/// The version of this app, the same as in pubspec.yaml.
const version = '2.3';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const ['Schibsted Grotesk'], await rootBundle.loadString('assets/fonts/SchibstedGrotesk-OFL.txt'));
    yield LicenseEntryWithLineBreaks(const ['Inter'], await rootBundle.loadString('assets/fonts/Inter-OFL.txt'));
    yield LicenseEntryWithLineBreaks(const ['Noto Color Emoji'], await rootBundle.loadString('assets/fonts/NotoEmoji-OFL.txt'));
  });
  final saved = await SharedPreferences.getInstance(), cache = kIsWeb ? null : await getApplicationCacheDirectory();
  final web = http.Client(), phone = kIsWeb ? Browser() : Phone(), app = AppState(saved, phone, web: web);
  final page = ValueNotifier<WebViewController?>(null);
  // Version 1 showed the website and kept everything in there. That comes over while the first screen is already up.
  if (saved.getBool('moved') != true) {
    app.moving = await phone.old();
    if (!app.moving) unawaited(saved.setBool('moved', true));
  }
  runApp(IpoFlag(
    app: app,
    checker: Checker(app, WebDesk(onPage: (w) => page.value = w)),
    backup: Backup(app),
    updates: Updates(phone, web, cache == null ? null : Directory('${cache.path}/update'))..mine = version,
    logos: Logos(web, cache == null ? null : Directory('${cache.path}/logos')),
    behind: page,
  ));
  if (app.moving) unawaited(WidgetsBinding.instance.endOfFrame.then((_) => Carry.over(app)));
}

class IpoFlag extends StatefulWidget {
  const IpoFlag({super.key, required this.app, required this.checker, required this.backup, required this.updates, required this.logos, this.behind});
  final AppState app;
  final Checker checker;
  final Backup backup;
  final Updates updates;
  final Logos logos;

  /// A registrar's page that is being asked. It has to be on the screen to work, so it lies behind everything else.
  final ValueNotifier<WebViewController?>? behind;
  @override
  State<IpoFlag> createState() => _IpoFlagState();
}

class _IpoFlagState extends State<IpoFlag> with WidgetsBindingObserver {
  final _pages = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    widget.app.onFresh = () => widget.logos.tidy([for (final x in widget.app.all) ?x.facts.logo]);
    widget.app.begin();
    _look();
    WidgetsBinding.instance.addObserver(this);
    widget.app.phone.onGo = _go;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (await widget.app.phone.opened() case final to?) _go(to);
      if (widget.app.reminds) unawaited(widget.app.phone.mayRemind());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _look();
  }

  /// The website is always the newest version.
  void _look() {
    if (!widget.app.phone.browser) widget.updates.look();
  }

  /// On the website, another address was put in the browser's address bar.
  @override
  Future<bool> didPushRouteInformation(RouteInformation to) async {
    if (!widget.app.phone.browser) return super.didPushRouteInformation(to);
    _go('#${to.uri.path}');
    return true;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static Route<void> get _home => MaterialPageRoute(settings: const RouteSettings(name: '/'), builder: (_) => const Shell());
  static int? _ipo(String place) => int.tryParse(RegExp(r'^#/ipo/(\d+)$').firstMatch(place)?[1] ?? '');

  /// A reminder leads to its IPO.
  void _go(String place) {
    final id = _ipo(place), pages = _pages.currentState;
    if (pages == null || id == null) return;
    pages.popUntil((r) => r.isFirst);
    pages.push(detailsRoute(id));
  }

  @override
  Widget build(BuildContext context) => AppScope(
        app: widget.app,
        child: CheckerScope(
          checker: widget.checker,
          child: BackupScope(
            backup: widget.backup,
            child: UpdateScope(
              updates: widget.updates,
              child: LogoScope(
                logos: widget.logos,
                child: Builder(builder: (context) {
                  final app = AppScope.of(context), look = Look(dark: app.dark, green: app.green);
                  return LookScope(
                    look: look,
                    child: MaterialApp(
                      title: 'IPO Flag',
                      navigatorKey: _pages,
                      debugShowCheckedModeBanner: false,
                      theme: look.theme,
                      color: kIsWeb ? look.top : null, // of the browser's own bar
                      builder: (context, child) => AnnotatedRegion(
                        value: look.bars,
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.6,
                          child: Stack(children: [
                            if (widget.behind case final behind?)
                              Positioned.fill(
                                child: ExcludeSemantics(
                                  child: ExcludeFocus(
                                    child: IgnorePointer(
                                      child: ValueListenableBuilder(valueListenable: behind, builder: (_, page, _) => page == null ? const SizedBox() : WebViewWidget(controller: page)),
                                    ),
                                  ),
                                ),
                              ),
                            ColoredBox(color: look.bg, child: child),
                          ]),
                        ),
                      ),
                      // The website can be opened at an IPO, from a shared link.
                      onGenerateInitialRoutes: (place) => [
                        _home,
                        if (_ipo('#$place') case final id?) detailsRoute(id),
                      ],
                      onGenerateRoute: (_) => _home,
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      );
}
