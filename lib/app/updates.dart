import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'phone.dart';
import 'state.dart';

enum Stand { newest, waiting, asking, fetching, fetched, installing, stuck }

/// New versions of the app. Android only: an iPhone gets them from the App Store.
class Updates extends ChangeNotifier {
  Updates(this.phone, this.web, this.folder);
  final Phone phone;
  final http.Client web;
  
  /// Null on the website, which has no updates of its own.
  final Directory? folder;

  /// The file itself, for a browser. GitHub hands it over as a download on every phone.
  static final page = Uri.parse('https://github.com/mehulgolani/IPOflag-releases/raw/main/site/IPO-Flag.apk');

  Stand step = Stand.newest;

  /// The version this is, and the newest there is, like 2.0.
  String mine = '', name = '';
  int _size = 0, _code = 0;
  double part = 0;

  /// Why it didn't work, in words for the person.
  String trouble = '';

  /// The person asked for news themselves, and what came of it.
  bool looking = false;
  String said = '';

  /// After a first try there is also a way around the phone's installer.
  bool tried = false;
  bool get there => step != Stand.newest;
  bool get busy => step == Stand.asking || step == Stand.fetching || step == Stand.installing;
  File get _file => File('${folder!.path}/IPO-Flag.apk');

  /// Some phones close the app when the person allows it to install apps. This remembers that an update was going on.
  File get _mark => File('${folder!.path}/going');

  /// Asks the website for the newest version. Quietly: without internet there is just no news.
  Future<bool> look() async {
    if (busy) return true;
    try {
      final now = await phone.version();
      final r = await web.get(Uri.parse('${site}app.json?t=${DateTime.now().millisecondsSinceEpoch ~/ 60000}'), headers: const {'Cache-Control': 'no-cache'}).timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) return false;
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final code = j['code'] as int, size = j['size'] as int, word = j['name'] as String;
      if (busy) return true;
      if (code <= now) {
        step = Stand.newest;
        if (await folder!.exists()) await folder!.delete(recursive: true);
      } else if (step == Stand.newest || code != _code) {
        step = Stand.waiting;
      }
      _code = code;
      _size = size;
      name = word;
      notifyListeners();
      if (step == Stand.waiting && await _going() && await phone.mayInstall()) unawaited(start());
      return true;
    } catch (e) {
      debugPrint('Updates: $e');
      return false;
    }
  }

  /// The same for a person who wants to know now.
  Future<void> check() async {
    if (looking || busy) return;
    looking = true;
    said = '';
    notifyListeners();
    // At least a moment, or the ring would only flicker
    final (ok, _) = await (look(), Future<void>.delayed(const Duration(milliseconds: 600))).wait;
    looking = false;
    said = ok ? 'Checked just now' : 'Couldn’t check. No internet?';
    notifyListeners();
  }

  Future<bool> _going() async {
    if (!await _mark.exists()) return false;
    final fresh = DateTime.now().difference(await _mark.lastModified()) < const Duration(minutes: 10);
    await _mark.delete();
    return fresh;
  }

  /// Gets the person's permission, fetches the new version and has it installed.
  Future<void> start() async {
    if (busy) return;
    tried = true;
    try {
      if (!await phone.mayInstall()) {
        _go(Stand.asking);
        await folder!.create(recursive: true);
        await _mark.writeAsString('$_code');
        final ok = await phone.allowInstall();
        if (await _mark.exists()) await _mark.delete();
        if (!ok) return _stuck('Turn on “Allow from this source” for IPO Flag');
      }
      if (!await _file.exists() || await _file.length() != _size) {
        part = 0;
        _go(Stand.fetching);
        await _fetch();
      }
    } catch (e) {
      debugPrint('Updates: $e');
      return _stuck('Couldn’t download it. Check your internet');
    }
    _go(Stand.installing);
    final word = await phone.install(_file.path).catchError((_) => 'refused');
    switch (word) {
      case 'handed' || 'cancelled':
        _go(Stand.fetched);
      case 'notOurs':
        if (await _file.exists()) await _file.delete();
        _stuck('The download was damaged');
      case 'full':
        _stuck('Not enough space on your phone');
      default:
        _stuck('Your phone refused to install it');
    }
  }

  Future<void> _fetch() async {
    await folder!.create(recursive: true);
    final r = await web.send(http.Request('GET', Uri.parse('${site}IPO-Flag.apk?v=$_code'))).timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw http.ClientException('${r.statusCode}');
    final to = _file.openWrite();
    var got = 0;
    try {
      await for (final some in r.stream.timeout(const Duration(seconds: 30))) {
        to.add(some);
        got += some.length;
        final now = _size == 0 ? 0.0 : (got / _size).clamp(0, 1).toDouble();
        if (now - part >= .01) {
          part = now;
          notifyListeners();
        }
      }
    } finally {
      await to.close();
    }
    if (got != _size) throw const FormatException('not the whole file');
  }

  void _go(Stand to) {
    step = to;
    notifyListeners();
  }

  void _stuck(String why) {
    trouble = why;
    _go(Stand.stuck);
  }
}
