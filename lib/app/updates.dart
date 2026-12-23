import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'phone.dart';
import 'state.dart';

enum Stand { newest, waiting, fetching, fetched, stuck }

/// New versions of the app. Android only: an iPhone gets them from the App Store.
class Updates extends ChangeNotifier {
  Updates(this.phone, this.web, this.folder);
  final Phone phone;
  final http.Client web;
  final Directory folder;

  /// The file itself, for a browser. GitHub hands it over as a download on every phone.
  static final page = Uri.parse('https://github.com/mehulgolani/IPOflag-releases/raw/main/site/IPO-Flag.apk');

  Stand step = Stand.newest;

  /// The version this is, and the newest there is, like 2.0.
  String mine = '', name = '';
  int _size = 0, _code = 0;
  double part = 0;

  /// Why it didn't work, in words for the person.
  String trouble = '';

  /// After a first try there is also a way around the phone's installer.
  bool tried = false;
  bool get there => step != Stand.newest;
  File get _file => File('${folder.path}/IPO-Flag.apk');

  /// Asks the website for the newest version. Quietly: without internet there is just no news.
  Future<void> look() async {
    if (step == Stand.fetching) return;
    try {
      final now = await phone.version();
      final r = await web.get(Uri.parse('${site}app.json?t=${DateTime.now().millisecondsSinceEpoch ~/ 60000}')).timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) return;
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final code = j['code'] as int, size = j['size'] as int;
      if (code <= now) {
        step = Stand.newest;
        if (await _file.exists()) await _file.delete();
      } else if (step == Stand.newest || code != _code) {
        step = Stand.waiting;
      }
      _code = code;
      _size = size;
      name = j['name'] as String;
      notifyListeners();
    } catch (e) {
      debugPrint('Updates: $e');
    }
  }

  /// Fetches the new version and hands it to Android's installer.
  Future<void> start() async {
    if (step == Stand.fetching) return;
    tried = true;
    if (step != Stand.fetched || !await _file.exists() || await _file.length() != _size) {
      step = Stand.fetching;
      part = 0;
      notifyListeners();
      try {
        await _fetch();
      } catch (e) {
        debugPrint('Updates: $e');
        return _stuck('Couldn’t download it. Check your internet');
      }
    }
    try {
      await phone.install(_file.path);
      step = Stand.fetched;
      notifyListeners();
    } on PlatformException catch (e) {
      if (e.code == 'notOurs' && await _file.exists()) await _file.delete();
      _stuck(e.code == 'notOurs' ? 'The download was damaged' : 'Your phone refused to install it');
    }
  }

  Future<void> _fetch() async {
    await folder.create(recursive: true);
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

  void _stuck(String why) {
    trouble = why;
    step = Stand.stuck;
    notifyListeners();
  }
}
