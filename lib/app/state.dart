import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/ipo.dart';
import '../core/lists.dart';
import '../core/when.dart';
import 'phone.dart';

/// Where the figures, logos and new versions come from. Only a test build looks somewhere else.
const site = String.fromEnvironment('IPOFLAG_SITE', defaultValue: 'https://mehulgolani.github.io/IPOflag-releases/');

typedef Person = ({String name, String pan});

/// The figures, and everything the person has saved on this phone.
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState(this.saved, this.phone, {http.Client? web}) : web = web ?? http.Client() {
    final last = saved.getString('figures');
    try {
      if (last != null) figures = Figures.read(jsonDecode(last));
    } catch (_) {/* it will be fetched again */}
  }

  final SharedPreferences saved;
  final Phone phone;
  final http.Client web;

  // --- Saved on this phone. Every part keeps the form the website used, so that a backup fits both. ---

  /// What a Google backup holds. PANs only join when the person asks for it.
  static const kept = ['applied', 'kinds', 'bells', 'order', 'view', 'look', 'remind'];

  /// Called after every change, for the backup.
  void Function(String what)? onSave;
  final _read = <String, Object>{};

  Object _part(String k) => _read[k] ??= () {
        try {
          return jsonDecode(saved.getString(k) ?? '{}') as Object;
        } catch (_) {
          return <String, dynamic>{};
        }
      }();
  Map<String, dynamic> load(String k) => _part(k) is Map<String, dynamic> ? _part(k) as Map<String, dynamic> : {};

  void save(String k, Object v) {
    _read[k] = v;
    saved.setString(k, jsonEncode(v));
    if (k != 'cloud') _tell();
    onSave?.call(k);
    notifyListeners();
  }

  /// What version 1 had saved is still on its way. Until then the phone keeps what it knew for its reminders.
  bool moving = false;

  /// With reminders off, the phone is told that there is nothing to remind about.
  void _tell() {
    if (moving) return;
    phone.remind(jsonEncode(reminds
        ? {'applied': load('applied'), 'kinds': kinds, 'bells': load('bells')}
        : {
            'applied': {},
            'kinds': {'Mainboard': false, 'SME': false},
            'bells': {},
          }));
  }

  Map<String, bool> get kinds => {'Mainboard': load('kinds')['Mainboard'] != false, 'SME': load('kinds')['SME'] != false};
  bool shows(Ipo x) => kinds[x.facts.type] ?? true;
  void toggleKind(String k) => save('kinds', {...kinds, k: !kinds[k]!});

  Order get order => Order.named(load('order')['by']);
  set order(Order o) => save('order', {'by': o.word});

  bool get timeline => load('view')['by'] != 'By day';
  set timeline(bool on) => save('view', {'by': on ? 'Timeline' : 'By day'});

  bool get dark => load('look')['theme'] == 'Dark';
  set dark(bool on) {
    save('look', {...load('look'), 'theme': on ? 'Dark' : 'Light'});
    phone.look(dark: on);
  }

  /// The green look, and not the white one. Older versions and the website kept one of four colours under "color", all of them
  /// with a white header, so those stay white.
  bool get green => load('look')['paint'] == 'Green';
  set green(bool on) => save('look', {...load('look'), 'paint': on ? 'Green' : 'White'});

  bool applied(int id) => load('applied').containsKey('$id');
  void toggleApplied(int id) => save('applied', _flip(load('applied'), id, today()));

  bool get reminds => load('remind')['off'] != true;
  set reminds(bool on) => save('remind', {'off': !on});

  bool bell(int id) => load('bells').containsKey('$id');
  void toggleBell(int id) {
    if (!bell(id) && !reminds) reminds = true;
    save('bells', _flip(load('bells'), id, 1));
  }

  static Map<String, dynamic> _flip(Map<String, dynamic> m, int id, Object v) => m.containsKey('$id') ? ({...m}..remove('$id')) : {...m, '$id': v};

  /// Saved PANs. They leave the phone only when Check types one into the registrar's own page, or locked in a backup.
  List<Person> get people => [
        if (_part('pans') case final List l)
          for (final p in l)
            if (p is Map && p['name'] is String && p['pan'] is String && isPan(p['pan'] as String)) (name: p['name'] as String, pan: p['pan'] as String),
      ];
  set people(List<Person> l) => save('pans', [for (final p in l) {'name': p.name, 'pan': p.pan}]);

  static bool isPan(String s) => RegExp(r'^[A-Z]{5}\d{4}[A-Z]$').hasMatch(s);

  /// Takes over what an earlier version of the app or a backup had saved, and is done when it is really on the phone.
  /// Things that make no sense are left out.
  Future<void> adopt(Map<String, Object?> all) async {
    final writing = <Future<bool>>[];
    for (final MapEntry(:key, :value) in all.entries) {
      final list = key == 'pans';
      if (!list && key != 'cloud' && !kept.contains(key)) continue;
      if (list ? value is List : value is Map<String, dynamic>) {
        _read[key] = value!;
        writing.add(saved.setString(key, jsonEncode(value)));
      }
    }
    await Future.wait(writing);
    _tell();
    phone.look(dark: dark);
    notifyListeners();
  }

  // --- The figures ---

  Figures? figures;

  /// The last try didn't work, so these are the figures of an earlier one.
  bool failed = false;
  bool busy = false;

  /// New figures are in.
  VoidCallback? onFresh;
  Timer? _clock;

  /// Every IPO of the kinds the person wants to see.
  Iterable<Ipo> get ipos => all.where(shows);
  Iterable<Ipo> get all => [for (final f in figures?.all ?? const <Facts>[]) Ipo(f, done: applied(f.id))];
  Ipo? ipo(int id) => all.where((x) => x.id == id).firstOrNull;

  Future<void> pull() async {
    if (busy) return;
    busy = true;
    notifyListeners();
    try {
      final r = await web.get(Uri.parse('${site}data.json?t=${clock().millisecondsSinceEpoch ~/ 60000}'), headers: const {'Cache-Control': 'no-cache'}).timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) throw http.ClientException('${r.statusCode}');
      final text = utf8.decode(r.bodyBytes);
      figures = Figures.read(jsonDecode(text));
      failed = r.headers['x-saved'] == '1'; // without internet, the website's sw.js hands out the last ones
      saved.setString('figures', text);
      onFresh?.call();
    } catch (_) {
      failed = true;
    }
    busy = false;
    notifyListeners();
  }

  /// Fresh figures now, whenever the person comes back, and every 5 minutes while they look.
  void begin() {
    WidgetsBinding.instance.addObserver(this);
    _tell();
    phone.look(dark: dark);
    didChangeAppLifecycleState(AppLifecycleState.resumed);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _clock?.cancel();
    if (state != AppLifecycleState.resumed) return;
    pull();
    _clock = Timer.periodic(const Duration(minutes: 5), (_) => pull());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    super.dispose();
  }
}
