import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/ask.dart';
import '../core/ipo.dart';
import '../core/lists.dart';
import '../core/notes.dart' as told;
import '../core/when.dart';
import 'phone.dart';

/// Where the figures, logos and new versions come from. Only a test build looks somewhere else.
const site = String.fromEnvironment('IPOFLAG_SITE', defaultValue: 'https://mehulgolani.github.io/IPOflag-releases/');

typedef Person = ({String name, String pan});

/// How the server took a question: it answered, today's free answers are used up, this person asks too fast, the code is not
/// right, Google's sign-in is missing, or it can't be reached.
enum Said { ok, full, slow, locked, login, failed }

/// Somebody the owner gave a code to: how many questions they asked today and in all, and the last day they did.
typedef Guest = ({String id, String name, bool on, String made, int today, int total, String? last});

/// One question of a chat: a ready one, or a typed one with the answer of the server.
class Turn {
  Turn(this.question, {this.ask, this.typed = false});
  final String question;

  /// The ready question it is, or the one closest to it when the server had no answer.
  Ask? ask;
  final bool typed;

  /// Null while the answer is on its way.
  Said? said;
  String text = '';
}

/// The figures, and everything the person has saved on this phone.
enum Head {
  both('Both'),
  search('Search'),
  ticker('Ticker'),
  none('None');

  const Head(this.word);
  final String word;
  bool get searches => this == both || this == search;
  bool get moves => this == both || this == ticker;
}

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState(this.saved, this.phone, {http.Client? web}) : web = web ?? http.Client() {
    final last = saved.getString('figures');
    try {
      if (last != null) _latest = jsonDecode(last);
      if (saved.getString('past') case final p?) {
        final j = jsonDecode(p) as Map<String, dynamic>;
        _past = (v: j['v'] as String, all: j['all'] as List);
      }
      if (saved.getString('about') case final a?) {
        final j = jsonDecode(a) as Map<String, dynamic>;
        _about = (v: j['v'] as String, all: j['all'] as Map<String, dynamic>);
      }
    } catch (_) {/* it will be fetched again */}
    try {
      if (_latest != null) figures = Figures.read(_known(_latest), _past.all);
    } catch (_) {/* the same */}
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
    phone.remind(jsonEncode({
      'at': remindAt,
      if (reminds) ...{'applied': load('applied'), 'kinds': kinds, 'bells': load('bells')} else ...{
        'applied': {},
        'kinds': {'Mainboard': false, 'SME': false},
        'bells': {},
      },
      // New IPOs and allotments, which the phone looks for by itself, but not those that this app has shown already
      if (news) ...{'news': kinds, 'told': load('read').keys.toList()},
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

  /// What stands on top of the first screen: the search, the moving GMP line, both or none.
  Head get head => Head.values.firstWhere((h) => h.word == load('look')['head'], orElse: () => Head.both);
  set head(Head h) => save('look', {...load('look'), 'head': h.word});

  bool applied(int id) => load('applied').containsKey('$id');
  void toggleApplied(int id) => save('applied', _flip(load('applied'), id, today()));

  bool get reminds => load('remind')['off'] != true;
  set reminds(bool on) => save('remind', {...load('remind'), 'off': !on});

  /// The phone says when an IPO is new or an allotment is out.
  bool get news => load('remind')['news'] != false;
  set news(bool on) => save('remind', {...load('remind'), 'news': on});

  /// When the reminders of a day come, in India time, like 10:00. Bidding closes at 5 pm, so later than 4 pm would be too late.
  static const lastReminder = '16:00';
  String get remindAt => switch (load('remind')['at']) {
        final String t when RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(t) && t.compareTo(lastReminder) <= 0 => t,
        _ => '10:00',
      };
  set remindAt(String t) => save('remind', {...load('remind'), 'at': t});

  bool bell(int id) => load('bells').containsKey('$id');
  void toggleBell(int id) {
    if (!bell(id) && !reminds) reminds = true;
    save('bells', _flip(load('bells'), id, 1));
  }

  // --- Notifications inside the app ---

  /// Those of the last seven days, the newest first.
  List<told.Note> get notes => told.notes(ipos);

  /// Not read yet. The ones that only slid in from the top are not read by that.
  bool unread(told.Note n) => load('read')[n.key] != 1;

  /// Has never been on the screen.
  bool untold(told.Note n) => !load('read').containsKey(n.key);

  /// Remembers what the person has [read], or only seen for a moment. What is older than the list is forgotten.
  void mark(Iterable<told.Note> some, {required bool read}) {
    final was = load('read'), now = {for (final n in notes) if (was.containsKey(n.key)) n.key: was[n.key], for (final n in some) n.key: read || was[n.key] == 1 ? 1 : 0};
    if (now.length != was.length || now.entries.any((e) => was[e.key] != e.value)) save('read', now);
  }

  static Map<String, dynamic> _flip(Map<String, dynamic> m, int id, Object v) => m.containsKey('$id') ? ({...m}..remove('$id')) : {...m, '$id': v};

  /// Saved PANs. They leave the phone only when Check types one into the registrar's own page, or locked in a backup.
  List<Person> get people => [
        if (_part('pans') case final List l)
          for (final p in l)
            if (p is Map && p['name'] is String && p['pan'] is String && isPan(p['pan'] as String)) (name: p['name'] as String, pan: p['pan'] as String),
      ];
  set people(List<Person> l) {
    save('pans', [for (final p in l) {'name': p.name, 'pan': p.pan}]);
    // What is known about a removed PAN goes with it.
    final left = {for (final p in l) p.pan};
    if (_results.values.any((r) => r.keys.any((k) => !left.contains(k)))) {
      save('results', {
        for (final MapEntry(:key, :value) in _results.entries)
          if ({for (final e in value.entries) if (left.contains(e.key)) e.key: e.value} case final r when r.isNotEmpty) key: r,
      });
    }
  }

  /// Allotment results by IPO and PAN, 0 for no shares. Registrars take their pages down after some time, so the answers stay
  /// here. Like the PANs they don't leave the phone, and they are not in the backup.
  Map<String, Map<String, dynamic>> get _results => {for (final MapEntry(:key, :value) in load('results').entries) if (value is Map<String, dynamic>) key: value};
  int? result(int id, String pan) => _results['$id']?[pan] as int?;
  void keepResult(int id, String pan, int shares) => save('results', {..._results, '$id': {...?_results['$id'], pan: shares}});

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

  /// data.json and listed.json as they came.
  Object? _latest;
  ({String v, List<Object?> all}) _past = (v: '', all: const []);

  /// The last try didn't work, so these are the figures of an earlier one.
  bool failed = false;
  bool busy = false;

  /// New figures are in.
  VoidCallback? onFresh;
  Timer? _clock;

  /// Every IPO of the kinds the person wants to see.
  Iterable<Ipo> get ipos => all.where(shows);
  Iterable<Ipo> get all => [for (final f in figures?.all ?? const <Facts>[]) Ipo(f, done: applied(f.id))];
  Ipo? ipo(int id) => switch (figures?.all.where((f) => f.id == id).firstOrNull) { final f? => Ipo(f, done: applied(id)), _ => null };

  Future<void> pull() async {
    if (busy) return;
    busy = true;
    notifyListeners();
    try {
      final r = await web.get(Uri.parse('${site}data.json?t=${clock().millisecondsSinceEpoch ~/ 60000}'), headers: const {'Cache-Control': 'no-cache'}).timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) throw http.ClientException('${r.statusCode}');
      final text = utf8.decode(r.bodyBytes);
      final j = jsonDecode(text) as Object?;
      figures = Figures.read(_known(j), _past.all);
      _latest = j;
      failed = r.headers['x-saved'] == '1'; // without internet, the website's sw.js hands out the last ones
      saved.setString('figures', text);
      await Future.wait([_older(Figures.version(j)), _companies(j is Map ? j['about'] as String? : null)]);
      onFresh?.call();
    } catch (_) {
      failed = true;
    }
    busy = false;
    notifyListeners();
    if (!failed) unawaited(_ask());
  }

  /// Some registrars don't answer the server that collects the figures. They do answer a phone, so allotments that are due are
  /// looked up from here as well, and stay out even while the figures don't know it yet. No PAN is needed for that.
  Future<void> _ask() async {
    if (phone.browser || _latest is! Map) return;
    final ipos = (_latest! as Map)['ipos'] as List, own = load('own'), now = today();
    final due = {
      for (final x in ipos)
        if (x case {'id': final int id, 'close': final String close, 'check': final String _} when x['out'] != true && !own.containsKey('$id') && close.compareTo(now) < 0) id,
    };
    if (due.isEmpty) return;
    try {
      final said = jsonDecode(await phone.announced(jsonEncode(ipos)) ?? '[]') as List;
      final found = {for (final x in said) if (x case {'id': final int id, 'out': true, 'outAt': final String at} when due.contains(id)) '$id': at};
      if (found.isEmpty) return;
      final here = {for (final x in ipos) if (x is Map) '${x['id']}'};
      _read['own'] = {for (final e in own.entries) if (here.contains(e.key)) e.key: e.value, ...found};
      saved.setString('own', jsonEncode(_read['own']));
      figures = Figures.read(_known(_latest), _past.all);
      notifyListeners();
    } catch (_) {/* the figures say it later */}
  }

  /// The figures with what this phone has found out by itself.
  Object? _known(Object? j) {
    final own = load('own');
    if (own.isEmpty || j is! Map<String, dynamic> || j['ipos'] is! List) return j;
    return {
      ...j,
      'ipos': [
        for (final x in j['ipos'] as List)
          if ((x, x is Map ? own['${x['id']}'] : null) case (final Map<String, dynamic> x, final String at))
            {...x, 'out': true, 'outAt': at, if ('${x['allot']}'.compareTo(at.substring(0, 10)) > 0) 'allot': at.substring(0, 10)}
          else
            x,
      ],
    };
  }

  /// The IPOs of the last six months are fetched only when that list has changed, about once a day.
  Future<void> _older(String? v) async {
    if (v == null || v == _past.v) return;
    try {
      final r = await web.get(Uri.parse('${site}listed.json?v=$v')).timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) return;
      final all = jsonDecode(utf8.decode(r.bodyBytes)) as List<Object?>;
      figures = Figures.read(_known(_latest), all);
      _past = (v: v, all: all);
      saved.setString('past', jsonEncode({'v': v, 'all': all}));
    } catch (_) {/* the next time */}
  }

  // --- Questions about an IPO ---

  /// about.json as it came: what the companies say about themselves, by the number of the IPO.
  ({String v, Map<String, dynamic> all}) _about = (v: '', all: const {});

  About? about(int id) {
    try {
      return switch (_about.all['$id']) { final Map<String, dynamic> j => About.of(j), _ => null };
    } catch (_) {
      return null; // a new kind of record
    }
  }

  /// Fetched only when a company is new or says something else.
  Future<void> _companies(String? v) async {
    if (v == null || v == _about.v) return;
    try {
      final r = await web.get(Uri.parse('${site}about.json?v=$v')).timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) return;
      final all = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      _about = (v: v, all: all);
      saved.setString('about', jsonEncode({'v': v, 'all': all}));
    } catch (_) {/* the next time */}
  }

  /// The server that answers typed questions. The figures name it, so it can be turned on and off without a new app.
  Uri? get _server => switch (_latest) {
        {'own': {'ai': final String a}} when a.startsWith('https://') => Uri.tryParse(a),
        _ => null,
      };

  /// It answers only the owner and those who have a code. Everyone else has no AI, and nothing in the app speaks of one.
  Uri? get ai => owner || code != null ? _server : null;

  /// The owner is signed in with Google on this phone. The figures have the print of the owner's address to compare with.
  bool get owner => switch (_latest) { {'own': {'who': final String w}} => w == saved.getString('who') && _server != null, _ => false };

  /// The pass that shows our server who the owner is. It is not kept.
  String? _pass;

  /// What Google answered when there was no pass.
  String trouble = '';

  /// Sees whose Google account the backup is in. The address stays in the phone's part of the app.
  Future<void> meet() async {
    if (phone.browser || load('cloud')['on'] != true) return;
    try {
      final (word, print) = await phone.cloud('who');
      if (word != 'ok' || print == saved.getString('who')) return;
      await saved.setString('who', print);
      notifyListeners();
    } catch (_) {/* the next time */}
  }

  Future<void> part() async {
    _pass = null;
    await saved.remove('who');
    notifyListeners();
  }

  /// A code that the owner gave to this person. It stays on this phone and is not in the backup.
  String? get code => saved.getString('code');

  /// Keeps the code if the server takes it.
  Future<Said> unlock(String typed) async {
    final (said, _) = await _send({'key': typed, 'open': true});
    if (said == Said.ok) {
      await saved.setString('code', typed);
      notifyListeners();
    }
    return said;
  }

  Future<void> forget() async {
    await saved.remove('code');
    talks.clear();
    notifyListeners();
  }

  /// The owner's work with the codes: list, add (name), switch (id, on) or drop (id). A new code comes only once.
  Future<({Said said, List<Guest> all, String? code, bool many})> manage(String what, [Map<String, Object?> more = const {}]) async {
    final (said, j) = await _post({'admin': what, ...more});
    return (
      said: said,
      all: [
        if (j['codes'] case final List<Object?> all)
          for (final c in all)
            if (c case {'id': final String id, 'name': final String name, 'on': final bool on, 'made': final String made, 'today': final int today, 'total': final int total, 'last': final String? last})
              (id: id, name: name, on: on, made: made, today: today, total: total, last: last),
      ],
      code: j['code'] as String?,
      many: j['no'] == 'many',
    );
  }

  /// What was asked about each IPO since the app started.
  final talks = <int, List<Turn>>{};

  /// Asks the server. It gets the code or the owner's pass, the question, the last two before it, and which IPO is meant.
  Future<(Said, String)> askAi(int id, String question, List<Turn> before) async {
    final (said, j) = await _post({
      'id': id,
      'question': question,
      'before': [for (final b in before.where((b) => b.said == Said.ok).toList().reversed.take(2).toList().reversed) {'q': b.question, 'a': b.text}],
    });
    final text = '${j['answer'] ?? ''}'.trim();
    return said == Said.ok && text.isEmpty ? (Said.failed, '') : (said, text);
  }

  /// Sends it as the owner, or with the code. A pass of Google is good for an hour, so an old one is changed for a new one.
  Future<(Said, Map<String, dynamic>)> _post(Map<String, Object?> what) async {
    if (!owner) return _send({'key': code, ...what});
    for (var old = ''; ; old = _pass!) {
      if (old.isNotEmpty) _pass = null;
      if (_pass == null) {
        try {
          final (word, pass) = await phone.cloud('pass', text: old, ask: true);
          trouble = word == 'ok' ? '' : word;
          if (word == 'ok') _pass = pass;
        } catch (_) {
          trouble = 'fail';
        }
      }
      if (_pass == null) return (trouble == 'offline' ? Said.failed : Said.login, const <String, dynamic>{});
      final a = await _send({'pass': _pass, ...what});
      if (a.$1 != Said.locked || old.isNotEmpty) return a;
    }
  }

  Future<(Said, Map<String, dynamic>)> _send(Map<String, Object?> what) async {
    try {
      final r = await web.post(_server!, headers: const {'Content-Type': 'text/plain'}, body: jsonEncode(what)).timeout(const Duration(seconds: 45));
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      return (
        switch (j) { {'full': true} => Said.full, {'slow': true} => Said.slow, {'error': 'Private'} => Said.locked, {'error': _} => Said.failed, _ => Said.ok },
        j,
      );
    } catch (_) {
      return (Said.failed, const <String, dynamic>{});
    }
  }

  /// A clock on the screen has run out, so every status is looked at again.
  void ranOut() => notifyListeners();

  /// The day and the hour. When it changes, a day may have begun or bidding may have closed, and every status is looked at again.
  String _hour() => dayOf(india()) + india().hour.toString();

  /// Fresh figures now, whenever the person comes back, and every 5 minutes while they look.
  void begin() {
    WidgetsBinding.instance.addObserver(this);
    _tell();
    phone.look(dark: dark);
    didChangeAppLifecycleState(AppLifecycleState.resumed);
    meet();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _clock?.cancel();
    if (state != AppLifecycleState.resumed) return;
    pull();
    var last = _hour(), minutes = 0;
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (++minutes % 5 == 0) pull();
      if (last != (last = _hour())) notifyListeners();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    super.dispose();
  }
}
