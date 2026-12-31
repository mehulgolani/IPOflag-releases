import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ipoflag/app/backup.dart';
import 'package:ipoflag/app/checker.dart';
import 'package:ipoflag/app/desk.dart';
import 'package:ipoflag/app/logos.dart';
import 'package:ipoflag/app/phone.dart';
import 'package:ipoflag/app/state.dart';
import 'package:ipoflag/app/updates.dart';
import 'package:ipoflag/core/when.dart';
import 'package:ipoflag/main.dart';
import 'package:ipoflag/ui/card.dart';
import 'package:ipoflag/ui/lively.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stands in for the phone: remembers what it was asked, and answers what the test wants.
class FakePhone implements Phone {
  final asked = <String>[];
  @override
  bool browser = false;
  String mine = '';
  bool dark = false;
  String? place;
  int code = 8;

  /// What the phone answers about installing.
  bool may = true, allows = true;
  String installs = 'handed';

  /// What lies in the person's Google Drive.
  String? drive;
  String word = 'ok';

  /// The print of the Google account, and what Google answers when a pass is asked for.
  String who = 'print-of-somebody', pass = 'ok';
  int passes = 0;

  @override
  void Function(String place)? onGo;
  @override
  Future<String?> opened() async => place;
  @override
  Future<bool> old() async => false;
  @override
  Future<void> remind(String m) async => mine = m;
  @override
  Future<void> mayRemind() async => asked.add('mayRemind');
  @override
  Future<void> look({required bool dark}) async => this.dark = dark;

  /// What the registrars say: id and time.
  Map<int, String> out = {};
  @override
  Future<String?> announced(String ipos) async {
    final all = jsonDecode(ipos) as List;
    asked.add('announced ${[for (final x in all) x['id']].join(' ')}');
    return jsonEncode([for (final x in all) {...x as Map, if (out[x['id']] case final at?) ...{'out': true, 'outAt': at}}]);
  }

  @override
  Future<void> copy(String pan) async => asked.add('copy $pan');
  @override
  Future<(String, String)> cloud(String act, {String text = '', bool ask = false}) async {
    if (act == 'who') return ('ok', who);
    if (act == 'pass') return pass == 'ok' ? ('ok', 'pass-${++passes}') : (pass, '');
    asked.add('cloud $act${ask ? ' ask' : ''}');
    if (word != 'ok') return (word, '');
    switch (act) {
      case 'load':
        return drive == null ? ('empty', '') : ('ok', drive!);
      case 'save':
        drive = text;
      case 'drop':
        drive = null;
    }
    return ('ok', '');
  }

  // Not a real lock, but only the right password opens it.
  @override
  Future<String> key(String word, String salt) async => '$word/$salt';
  @override
  Future<({String iv, String data})> lock(String key, String text) async => (iv: 'iv', data: base64Encode(utf8.encode('$key|$text')));
  @override
  Future<String> unlock(String key, String iv, String data) async {
    final t = utf8.decode(base64Decode(data));
    if (!t.startsWith('$key|')) throw PlatformException(code: 'wrong');
    return t.substring(key.length + 1);
  }

  @override
  Future<int> version() async => code;
  @override
  Future<bool> mayInstall() async => may;
  @override
  Future<bool> allowInstall() async {
    asked.add('allowInstall');
    return may = allows;
  }

  @override
  Future<String> install(String file) async {
    asked.add('install ${File(file).lengthSync()}');
    return installs;
  }
}

/// Answers for the registrar, by PAN.
class FakeDesk implements Desk {
  final answers = <String, Answer>{};
  final asked = <String>[];
  bool never = false;
  @override
  Future<Answer> ask(Uri page, String ipo, String pan, {bool fill = false}) async {
    asked.add('${page.host} $ipo $pan');
    if (never) await Future<void>.delayed(const Duration(days: 1));
    return answers[pan] ?? (word: 'none', shares: 0);
  }

  @override
  void stop() {}
}

typedef Everything = ({AppState app, FakePhone phone, FakeDesk desk, Updates updates, Backup backup});

/// Real figures of 23 December 2026, or those in the file that FIGURES names.
Map<String, dynamic> figures() {
  final other = Platform.environment['FIGURES'];
  final j = jsonDecode(File(other ?? 'test/same.json').readAsStringSync());
  return (other == null ? j['data']['real'] : j) as Map<String, dynamic>;
}

/// Real figures of 24 December 2026, 11:09 am, with five IPOs listed that morning and some of those listed in the half year
/// before. FIGURES and LISTED can name whole files instead.
({Map<String, dynamic> data, List<Object?> listed}) half() {
  final data = Platform.environment['FIGURES'], listed = Platform.environment['LISTED'];
  final j = jsonDecode(File('test/listed.json').readAsStringSync()) as Map<String, dynamic>;
  return (data: (data == null ? j['data'] : jsonDecode(File(data).readAsStringSync())) as Map<String, dynamic>, listed: (listed == null ? j['listed'] : jsonDecode(File(listed).readAsStringSync())) as List<Object?>);
}

/// Real figures of 30 December 2026 with what the companies say about themselves.
({Map<String, dynamic> data, Map<String, dynamic> about}) companies() {
  final j = jsonDecode(File('test/ask.json').readAsStringSync()) as Map<String, dynamic>;
  return (data: j['data'] as Map<String, dynamic>, about: j['about'] as Map<String, dynamic>);
}

const people = [
  {'name': 'Asha', 'pan': 'ABCDE1234F'},
  {'name': 'Ravi Kumar', 'pan': 'FGHIJ5678K'},
  {'name': 'Meena', 'pan': 'KLMNO9012P'},
];

Future<void> realFont() async {
  for (final (family, file) in [('Schibsted Grotesk', 'SchibstedGrotesk'), ('Inter Name', 'Inter-Name')]) {
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(await File('assets/fonts/$file.ttf').readAsBytes())))).load();
  }
}

/// Starts the whole app on a phone of this size. [saved] is what is on the phone already.
Future<Everything> start(
  WidgetTester t, {
  Size size = const Size(390, 844),
  double pixels = 2,
  EdgeInsets bars = EdgeInsets.zero,
  double text = 1,
  String at = '2026-12-24T05:30:00Z',
  Map<String, Object> saved = const {},
  FakePhone? phone,
  http.Client? web,
  Map<String, dynamic>? data,
  List<Object?>? listed,
  Map<String, dynamic>? about,
  Object Function(Map<String, dynamic> question)? ai,
}) async {
  clock = () => DateTime.parse(at);
  t.view.devicePixelRatio = pixels;
  t.view.physicalSize = size * pixels;
  t.view.padding = t.view.viewPadding = FakeViewPadding(top: bars.top * pixels, bottom: bars.bottom * pixels);
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(() {
    clock = DateTime.now;
    t.view.reset();
    t.platformDispatcher.clearAllTestValues();
  });
  SharedPreferences.setMockInitialValues({for (final MapEntry(:key, :value) in saved.entries) key: value is bool || value is String ? value : jsonEncode(value)});
  final all = data ?? figures();
  web ??= MockClient((r) async => r.url.path.endsWith('data.json')
      ? http.Response.bytes(utf8.encode(jsonEncode(all)), 200)
      : r.url.path.endsWith('listed.json') && listed != null
          ? http.Response.bytes(utf8.encode(jsonEncode(listed)), 200)
      : r.url.path.endsWith('about.json') && about != null
          ? http.Response.bytes(utf8.encode(jsonEncode(about)), 200)
      : r.method == 'POST' && ai != null
          ? http.Response.bytes(utf8.encode(jsonEncode(ai(jsonDecode(r.body) as Map<String, dynamic>))), 200)
      : r.url.path.contains('logos/')
          ? http.Response.bytes(File('site/${r.url.path.split('IPOflag-releases/').last}').readAsBytesSync(), 200)
          : http.Response('', 404));
  final prefs = await SharedPreferences.getInstance(), p = phone ?? FakePhone(), desk = FakeDesk(), app = AppState(prefs, p, web: web);
  final folder = Directory.systemTemp.createTempSync('ipoflag');
  addTearDown(() => folder.deleteSync(recursive: true));
  final updates = Updates(p, web, Directory('${folder.path}/update'))..mine = version, backup = Backup(app);
  await t.runAsync(() async {
    await t.pumpWidget(RepaintBoundary(child: IpoFlag(app: app, checker: Checker(app, desk), backup: backup, updates: updates, logos: Logos(web!, Directory('${folder.path}/logos')))));
    await Future<void>.delayed(const Duration(milliseconds: 30));
  });
  await settle(t);
  addTearDown(() async {
    await t.pumpWidget(const SizedBox());
    app.dispose();
    backup.dispose();
  });
  return (app: app, phone: p, desk: desk, updates: updates, backup: backup);
}

/// Pictures and files need real time, everything else only the clock of the test.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 12)));
    await t.pump(const Duration(milliseconds: 150));
  }
}

/// What the clocks on the closing cards show, like 04:10:58.
List<String> clocks(WidgetTester t) => [
      for (final c in find.byType(Countdown).evaluate())
        [for (final x in t.widgetList<Text>(find.descendant(of: find.byWidget(c.widget), matching: find.byType(Text)))) x.data!].join().substring(0, 8),
    ];

/// A picture of the whole phone, for looking at it.
Future<void> picture(WidgetTester t, String name) async {
  final to = Platform.environment['PICTURES'];
  if (to == null) return;
  await t.runAsync(() async {
    for (final e in find.byType(Flame).evaluate()) {
      await precacheImage(Flame.strip, e);
    }
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  // Tests draw shadows as thick lines, unless they are told not to.
  void again(RenderObject o) {
    o.markNeedsPaint();
    o.visitChildren(again);
  }

  debugDisableShadows = false;
  again(t.firstRenderObject(find.byType(RepaintBoundary)));
  await t.pump();
  debugDisableShadows = true;
  await t.runAsync(() async {
    final box = t.firstRenderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary));
    final img = await box.toImage(pixelRatio: t.view.devicePixelRatio);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$to/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}
