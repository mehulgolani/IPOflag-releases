import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ipoflag/core/ipo.dart';
import 'package:ipoflag/core/lists.dart';
import 'package:ipoflag/core/when.dart';

/// Since 2.3 the app says "Listing today" and, in the evening of the last day, "Closed today". The website of 1.x keeps its words,
/// and SME under the name, which the app no longer has.
String old(Ipo x) =>
    (x.phase != Phase.closed
    ? x.when
    : x.when.replaceFirst('Listing today', 'Lists today').replaceFirst('Closed today', x.facts.out && x.due ? 'Allotment out' : 'Allotment ${near(x.facts.allot)}'))
    + (x.sme && !x.done ? ', SME' : '');

/// Every rating, date, chance and order must be the same as in site/app.js. test/same.json holds what that said.
void main() {
  final file = File(Platform.environment['SAME'] ?? 'test/same.json');
  final j = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  tearDown(() => clock = DateTime.now);

  test('the figures mean the same as on the website', () {
    for (final c in j['cases'] as List) {
      clock = () => DateTime.parse(c['at'] as String);
      final where = '${c['d']} ${c['at']} ${c['order']} ${c['kinds']} ${(c['applied'] as Map).length}';
      final figures = Figures.read(j['data'][c['d']]);
      expect(figures.old, c['stale'], reason: where);
      expect(stamp(figures.at), c['stamp'], reason: where);
      final every = [for (final f in figures.all) Ipo(f, done: (c['applied'] as Map).containsKey('${f.id}'))];
      expect(
        [
          for (final x in every)
            [
              x.id, x.phase.word, x.level.name, old(x), x.pct, x.earn, x.chance, if (x.apart case (final a, final b)) [a, b] else null, x.lone, x.last, //
              x.band, x.size, rs(x.pay), x.nearly, '${x.facts.type}, ${old(x)[0].toLowerCase()}${old(x).substring(1).replaceFirst(RegExp(r', SME$'), '')}',
            ],
        ],
        c['ipos'],
        reason: where,
      );
      final all = every.where((x) => c['kinds'][x.facts.type] == true);
      List<int> ids(Iterable<Ipo> l) => [for (final x in l) x.id];
      final order = Order.named(c['order']);
      // Since 2.5 those that list today stand first among the closed ones. The rest keeps its order.
      final due = {for (final x in all) if (x.listing) x.id}, tabs = {...c['tabs'] as Map};
      if (tabs['Closed'] case final List l) tabs['Closed'] = [...l.where(due.contains), ...l.where((id) => !due.contains(id))];
      expect({for (final p in Phase.values) if (part(all, p, order) case final l when l.isNotEmpty) p.word: ids(l)}, tabs, reason: where);
      expect(ids(lanes(all)), c['lanes'], reason: where);
      const words = {Happens.closes: 'Closes', Happens.opens: 'Opens', Happens.allotment: 'Allotment', Happens.lists: 'Lists'};
      expect(
        [
          for (final MapEntry(key: d, value: what) in diary(all).entries)
            [
              '${d == today() ? 'Today' : ''}${at(d).day}${month(d)}, ${weekday(d)}',
              [
                for (final MapEntry(:key, :value) in what.entries)
                  [
                    key == Happens.closes && d == today() && tooLate() ? 'Closed' : words[key],
                    key == Happens.closes && d == today() && !tooLate() ? 'hot' : '',
                    ids(value),
                  ],
              ],
            ],
        ],
        c['day'],
        reason: where,
      );
      final a = allotments(all);
      expect(
        [
          for (final (name, l) in [('Out', a.out), ('Due, can be out any time', a.due), ('Coming up', a.coming)])
            if (l.isNotEmpty) [name, ids(l), l.where((x) => x.due && x.facts.check != null).length],
        ],
        c['al'],
        reason: where,
      );
    }
  });

  test('numbers are written the Indian way', () {
    expect([for (final v in [0, 7, 999, 1000, 14910, 100000, 28169013, 3.5, 1234567.256, -5]) inr(v)],
        ['0', '7', '999', '1,000', '14,910', '1,00,000', '2,81,69,013', '3.50', '12,34,567.26', '-5']);
    expect([rs(-5), rs(142.5)], ['−₹5', '₹142.50']);
  });

  test('a broken record does not hide the others, nonsense is refused', () {
    final good = (j['data']['real']['ipos'] as List).first as Map<String, dynamic>;
    final f = Figures.read({'at': '2026-12-23T20:56+05:30', 'ipos': [good, {...good, 'id': 2, 'price': null}, {...good, 'id': 3, 'size': null, 'low': null, 'sub': null, 'reviews': null, 'share': null}, 7]});
    expect([for (final x in f.all) x.id], [good['id'], 3]);
    expect(Ipo(f.all.last).size, 'Not known');
    for (final bad in <Object?>[null, 'x', {}, {'at': 'soon', 'ipos': []}, {'at': '2026-12-23T20:56', 'ipos': [7]}]) {
      expect(() => Figures.read(bad), throwsA(anything), reason: '$bad');
    }
  });
}
