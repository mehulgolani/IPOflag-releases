import 'package:flutter/foundation.dart';

import '../core/ipo.dart';
import 'desk.dart';
import 'state.dart';

/// The allotment popup: asks the registrar about every saved PAN, one after the other, and sorts the people by the answer.
class Checker extends ChangeNotifier {
  Checker(this.app, this.desk);
  final AppState app;
  final Desk desk;

  Ipo? ipo;
  final got = <String, Answer>{};

  /// The PAN that is being asked about.
  String? now;

  /// The registrar's list doesn't have this IPO yet.
  bool missing = false;

  /// Clear answers don't change any more, so they are kept until the app is closed.
  final _known = <(int, String), Answer>{};
  int _job = 0;

  bool get reads => !app.phone.browser && readable.contains(Uri.parse(ipo!.facts.check!).host);

  void open(Ipo x) {
    stop();
    ipo = x;
    missing = false;
    got
      ..clear()
      ..addAll({for (final p in app.people) p.pan: ?_known[(x.id, p.pan)]});
    if (reads) _run();
  }

  void again() {
    for (final p in app.people) {
      _known.remove((ipo!.id, p.pan));
    }
    open(ipo!);
  }

  Future<void> _run() async {
    final job = _job, x = ipo!;
    while (job == _job && !missing) {
      final p = app.people.where((p) => !got.containsKey(p.pan)).firstOrNull;
      now = p?.pan;
      notifyListeners();
      if (p == null) return;
      final a = await desk.ask(Uri.parse(x.facts.check!), x.name, p.pan);
      if (job != _job) return;
      if (a.word == 'missing') {
        missing = true;
        now = null;
      } else {
        got[p.pan] = a;
        if (a.word == 'yes' || a.word == 'no') _known[(x.id, p.pan)] = a;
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
