import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/when.dart';
import 'state.dart';

/// A backup as it lies in the person's Google Drive.
class Copy {
  Copy(this.at, this.all, this.pans);
  static Copy? read(String text) {
    try {
      final j = jsonDecode(text);
      return j['v'] == 1 ? Copy(j['at'] as String, j['all'] as Map<String, dynamic>, j['pans'] as Map<String, dynamic>?) : null;
    } catch (_) {
      return null;
    }
  }

  final String at;
  final Map<String, dynamic> all;

  /// The saved PANs, locked: salt, iv and data.
  final Map<String, dynamic>? pans;
  String get text => jsonEncode({'v': 1, 'at': at, 'all': all, 'pans': pans});
}

/// What is going on, in the words for it.
enum Busy {
  none(''),
  entering('Signing in'),
  saving('Backing up'),
  opening('Opening'),
  dropping('Deleting');

  const Busy(this.words);
  final String words;
}

/// The backup in the person's own Google Drive. PANs are left out unless the person turns them on, and then they are locked
/// with a password before they leave the phone. The website made the same backups, so both can read each other's.
class Backup extends ChangeNotifier {
  Backup(this.app) {
    app.onSave = _changed;
  }
  final AppState app;

  /// on, at (the last backup), print (what it held), and for the PANs key and salt, or the still locked box of an old backup.
  Map<String, dynamic> get _have => app.load('cloud');
  bool get on => _have['on'] == true;
  String? get at => _have['at'] as String?;
  bool get lockedBox => _have['box'] != null;
  bool get withPans => _have['key'] != null || lockedBox;

  Busy busy = Busy.none;

  /// login, cancel, setup, offline, fail, wrong (password) or dropped. Empty when all is well.
  String note = '';

  /// A backup that isn't from this phone, for the person to choose.
  Copy? found;
  Timer? _due;

  static const words = {
    'login': 'Please sign in with Google again.',
    'cancel': 'Sign-in was cancelled.',
    'setup': 'Google sign-in isn’t set up for this app yet.',
    'offline': 'Couldn’t reach Google. Check your internet and try again.',
    'fail': 'Something went wrong. Try again later.',
  };

  void _set(Busy b, [String n = '']) {
    busy = b;
    note = n;
    notifyListeners();
  }

  Future<(String, String)> _ask(String act, {String text = '', bool ask = false}) async {
    try {
      return await app.phone.cloud(act, text: text, ask: ask);
    } catch (_) {
      return ('fail', '');
    }
  }

  /// What the backup would hold, without the time, so that nothing is sent when nothing changed.
  String _print() => jsonEncode([for (final k in AppState.kept) app.load(k), if (_have['key'] != null) for (final p in app.people) [p.name, p.pan] else lockedBox]);

  Future<Copy> _pack() async {
    Object? pans = _have['box'];
    if (_have['key'] case final String key) {
      final box = await app.phone.lock(key, jsonEncode([for (final p in app.people) {'name': p.name, 'pan': p.pan}]));
      pans = {'salt': _have['salt'], 'iv': box.iv, 'data': box.data};
    }
    return Copy(clock().toUtc().toIso8601String(), {for (final k in AppState.kept) k: app.load(k)}, pans as Map<String, dynamic>?);
  }

  /// Saves now. If another phone saved in between, the person chooses first, unless [force].
  Future<void> save({bool force = false}) async {
    if (busy != Busy.none || !on) return;
    _set(Busy.saving);
    final print = _print();
    if (!force) {
      final (word, text) = await _ask('load');
      if (word == 'ok') {
        final there = Copy.read(text);
        if (there != null && there.at != at) {
          found = there;
          return _set(Busy.none);
        }
      } else if (word != 'empty') {
        return _set(Busy.none, word);
      }
    }
    try {
      final c = await _pack();
      final (word, _) = await _ask('save', text: c.text, ask: force);
      if (word == 'ok') {
        found = null;
        app.save('cloud', {..._have, 'at': c.at, 'print': print});
      }
      _set(Busy.none, word == 'ok' ? '' : word);
    } catch (_) {
      _set(Busy.none, 'fail');
    }
  }

  /// After every change on this phone; waits until the person has stopped tapping.
  void _changed(String what) {
    if (what == 'cloud' || !on || found != null) return;
    _due?.cancel();
    _due = Timer(const Duration(seconds: 4), () {
      if (_print() != _have['print']) save();
    });
  }

  Future<void> signIn() async {
    if (busy != Busy.none) return;
    _set(Busy.entering);
    final (word, text) = await _ask('load', ask: true);
    final there = word == 'ok' ? Copy.read(text) : null;
    if (word != 'ok' && word != 'empty') return _set(Busy.none, word);
    app.save('cloud', {..._have, 'on': true});
    unawaited(app.meet());
    found = there;
    _set(Busy.none);
    if (there == null) await save(force: true);
  }

  /// Brings the found backup back. PANs join when the [word] opens them; without it they stay locked in the backup.
  Future<void> restore([String? word]) async {
    final c = found!, next = <String, dynamic>{'on': true, 'at': c.at};
    List<Object?>? list;
    if (c.pans case final box?) {
      if (word == null) {
        next['box'] = box;
      } else {
        _set(Busy.opening);
        try {
          final key = await app.phone.key(word, box['salt'] as String);
          list = jsonDecode(await app.phone.unlock(key, box['iv'] as String, box['data'] as String)) as List;
          next.addAll({'key': key, 'salt': box['salt']});
        } catch (_) {
          return _set(Busy.none, 'wrong');
        }
      }
    }
    final own = app.people;
    await app.adopt({for (final k in AppState.kept) k: c.all[k] ?? <String, dynamic>{}, 'cloud': next});
    if (list != null) {
      final back = [for (final p in list) if (p is Map) (name: '${p['name']}', pan: '${p['pan']}')];
      app.people = [...own.where((p) => !back.any((x) => x.pan == p.pan)), ...back];
    }
    found = null;
    _set(Busy.none);
  }

  Future<void> addPans(String word) async {
    if (busy != Busy.none) return;
    _set(Busy.opening);
    final r = Random.secure(), salt = base64Encode([for (var i = 0; i < 16; i++) r.nextInt(256)]);
    try {
      app.save('cloud', {..._have, 'salt': salt, 'key': await app.phone.key(word, salt)});
    } catch (_) {
      return _set(Busy.none, 'fail');
    }
    _set(Busy.none);
    await save();
  }

  Future<void> leaveOutPans() async {
    app.save('cloud', {..._have}..removeWhere((k, _) => const {'key', 'salt', 'box'}.contains(k)));
    await save();
  }

  /// Stops on this phone. The backup itself stays.
  void off() {
    app.save('cloud', <String, dynamic>{});
    app.part();
    found = null;
    _set(Busy.none);
  }

  Future<void> drop() async {
    if (busy != Busy.none) return;
    _set(Busy.dropping);
    final (word, _) = await _ask('drop', ask: true);
    if (word == 'ok') {
      app.save('cloud', <String, dynamic>{});
      app.part();
      found = null;
    }
    _set(Busy.none, word == 'ok' ? 'dropped' : word);
  }

  @override
  void dispose() {
    _due?.cancel();
    super.dispose();
  }
}
