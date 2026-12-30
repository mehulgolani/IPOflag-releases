import 'package:flutter/services.dart';

/// What only the phone itself can do. On Android that is MainActivity.java, an iPhone gets its own later.
class Phone {
  Phone() {
    _line.setMethodCallHandler((c) async {
      if (c.method == 'go') onGo?.call(c.arguments as String);
    });
  }
  static const _line = MethodChannel('app.ipoflag/phone');

  /// The app runs as a website. There it has no reminders, no Google backup, no updates of its own, and can't look into a
  /// registrar's page.
  bool get browser => false;

  /// A reminder was tapped while the app was open already.
  void Function(String place)? onGo;

  /// The place in the reminder that opened the app, like '#/ipo/2374'.
  Future<String?> opened() => _line.invokeMethod('opened');

  /// An earlier version of the app was used on this phone, the one that showed the website.
  Future<bool> old() async => await _line.invokeMethod<bool>('old') ?? false;

  /// Hands over what the 10 am reminder needs to know. It comes from the phone, also when the app is closed.
  Future<void> remind(String mine) => _line.invokeMethod('remind', mine);

  /// Asks once if the app may show reminders.
  Future<void> mayRemind() => _line.invokeMethod('mayRemind');

  /// So that the start of the app has the right colour too.
  Future<void> look({required bool dark}) => _line.invokeMethod('look', dark);

  /// Asks the registrars which of these IPOs, all those in data.json, have their allotment out by now, and marks them. A website
  /// may not read another one's page, so only the app can do this.
  Future<String?> announced(String ipos) => _line.invokeMethod('announced', ipos);

  /// Copies a PAN so that Android neither shows it nor keeps it in the history of its keyboard.
  Future<void> copy(String pan) => _line.invokeMethod('copy', pan);

  /// The backup in the person's own Google Drive: load, save or drop. Only with [ask] may Google show its sign-in screen.
  /// Answers ok, empty, login, cancel, setup, offline or fail, and the text of the backup.
  /// With who it answers with the print of the account's address, and with pass with what shows the address to our server, only for the owner.
  Future<(String, String)> cloud(String act, {String text = '', bool ask = false}) async {
    final a = await _line.invokeListMethod<String>('cloud', {'act': act, 'text': text, 'ask': ask});
    return (a![0], a[1]);
  }

  /// The password lock for PANs in a backup. The phone does this many times faster than Dart.
  Future<String> key(String word, String salt) async => (await _line.invokeMethod<String>('key', {'word': word, 'salt': salt}))!;
  Future<({String iv, String data})> lock(String key, String text) async {
    final a = (await _line.invokeListMethod<String>('lock', {'key': key, 'text': text}))!;
    return (iv: a[0], data: a[1]);
  }

  Future<String> unlock(String key, String iv, String data) async => (await _line.invokeMethod<String>('unlock', {'key': key, 'iv': iv, 'data': data}))!;

  /// The number of this version of the app. Every newer version has a higher one.
  Future<int> version() async => (await _line.invokeMethod<int>('version'))!;

  /// The person has allowed this app to install apps.
  Future<bool> mayInstall() async => await _line.invokeMethod<bool>('mayInstall') ?? false;

  /// Opens the phone's switch for that, and answers once the person is back.
  Future<bool> allowInstall() async => await _line.invokeMethod<bool>('allowInstall') ?? false;

  /// Installs a downloaded version. The app is closed when that works, so an answer comes only when it doesn't:
  /// cancelled, full, refused, or notOurs when the file is not a newer IPO Flag from the same maker. With handed, another
  /// installer of the phone took it over.
  Future<String> install(String file) async => await _line.invokeMethod<String>('install', file) ?? 'refused';
}

/// The website: a browser does none of that, except copy.
class Browser extends Phone {
  @override
  bool get browser => true;
  @override
  Future<String?> opened() async => null;
  @override
  Future<bool> old() async => false;
  @override
  Future<void> remind(String mine) async {}
  @override
  Future<void> mayRemind() async {}
  @override
  Future<void> look({required bool dark}) async {}
  @override
  Future<String?> announced(String ipos) async => null;
  @override
  Future<void> copy(String pan) => Clipboard.setData(ClipboardData(text: pan));
}
