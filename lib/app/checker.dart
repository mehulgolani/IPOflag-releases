import 'package:flutter/foundation.dart';

import '../core/ipo.dart';
import 'desk.dart';
import 'state.dart';

/// The allotment popup: asks the registrar about every saved PAN, one after the other on the same page, and sorts the people by the answer.
class Checker extends ChangeNotifier {
  Checker(this.app, this.desk);
  final AppState app;
  final Desk desk;

  Ipo? ipo;
  final got = <String, Answer>{};

  /// The PAN that is being asked about.
  String? now;

  /// The registrar's list doesn't have this IPO: not yet, or not any more.
  bool missing = false;
  int _job = 0;

  /// Those without an application, by IPO. They are not asked about each time the popup opens, only on a tap, or after a new start of the app.
  final _none = <int, Set<String>>{};

  bool get reads => !app.phone.browser && readable.contains(Uri.parse(ipo!.facts.check!).host);

  /// Clear answers don't change any more, so they are kept on the phone.
  Map<String, Answer> _known() => {
        for (final p in app.people)
          if (app.result(ipo!.id, p.pan) case final n?) p.pan: (word: n > 0 ? 'yes' : 'no', shares: n)
          else if (_none[ipo!.id]?.contains(p.pan) ?? false) p.pan: (word: 'none', shares: 0),
      };

  void open(Ipo x) {
    stop();
    ipo = x;
    missing = false;
    got
      ..clear()
      ..addAll(_known());
    if (reads && !x.facts.gone) _run();
  }

  /// Asks again about those without a clear result. Only when everyone has one, about everyone.
  void again() {
    final open = [for (final p in app.people) if (!const {'yes', 'no'}.contains(got[p.pan]?.word)) p.pan];
    stop();
    missing = false;
    open.isEmpty ? got.clear() : open.forEach(got.remove);
    _run();
  }

  /// Asks again about one person, right away or after those who are waiting already.
  void recheck(Person p) {
    got.remove(p.pan);
    if (now != null) return notifyListeners();
    stop();
    missing = false;
    _run();
  }

  Future<void> _run() async {
    final job = _job, x = ipo!;
    while (job == _job && !missing) {
      final p = app.people.where((p) => !got.containsKey(p.pan)).firstOrNull;
      now = p?.pan;
      notifyListeners();
      if (p == null) return desk.stop(); // the page is not needed any more
      final a = await desk.ask(Uri.parse(x.facts.check!), x.name, p.pan);
      if (job != _job) return;
      if (a.word == 'missing') {
        got.addAll(_known());
        missing = true;
        now = null;
        desk.stop();
      } else {
        got[p.pan] = a;
        final none = _none[x.id] ??= {};
        a.word == 'none' ? none.add(p.pan) : none.remove(p.pan);
        if (a.word == 'yes' || a.word == 'no') app.keepResult(x.id, p.pan, a.shares);
      }
    }
    notifyListeners();
  }

  void stop() {
    _job++;
    if (now != null) desk.stop();
    now = null;
  }

  Iterable<Person> _with(Set<String> words) => app.people.where((p) => words.contains(got[p.pan]?.word));
  List<Person> get won => _with({'yes'}).toList();
  List<Person> get lost => _with({'no'}).toList();
  List<Person> get none => _with({'none'}).toList();
  List<Person> get unclear => _with({'odd', 'busy', 'fail', 'hand'}).toList();
  List<Person> get waiting => app.people.where((p) => !got.containsKey(p.pan)).toList();
  int get shares => won.fold(0, (n, p) => n + got[p.pan]!.shares);

  /// Counts only: no names and no PANs.
  String get summary => '${ipo!.name} IPO: ${won.length} of ${won.length + lost.length} applications allotted, $shares shares';
}
