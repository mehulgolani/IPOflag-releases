/// The questions about an IPO that need no AI, and their answers in plain words, made from the figures the app has.
library;

import 'ipo.dart';
import 'when.dart';

/// Income and profit after tax in crore rupees.
typedef Money = ({num? income, num profit});

/// What a company says about itself, from site/about.json. Everything can be missing.
class About {
  About.of(Map<String, dynamic> j)
      : what = j['what'] as String? ?? '',
        strong = _texts(j['strong']),
        risks = _texts(j['risks']),
        many = j['many'] as int? ?? 0,
        years = {for (final y in j['years'] as List? ?? const []) y[0] as int: (income: y[1] as num?, profit: y[2] as num)},
        part = switch (j['part']) { [final String to, final num? income, final num profit] => (to: to, money: (income: income, profit: profit)), _ => null },
        pe = _two(j['pe']),
        held = _two(j['held']),
        cap = j['cap'] as num?,
        use = [for (final u in j['use'] as List? ?? const []) (text: u[0] as String, crore: u[1] as num?)],
        fresh = j['fresh'] as num? ?? 0,
        sold = j['ofs'] as num? ?? 0,
        by = j['by'] as String? ?? '',
        leads = _texts(j['leads']),
        registrar = j['registrar'] as String? ?? '',
        doc = switch (j['doc']) { final String d when d.startsWith('https://') => d, _ => null };

  static List<String> _texts(Object? l) => [for (final t in l as List? ?? const []) t as String];
  static (num?, num?) _two(Object? l) => switch (l) { [final num? a, final num? b] => (a, b), _ => (null, null) };

  /// The business, and what the company calls its strengths and risks. There are [many] risks in the document, and here the first ones.
  final String what;
  final List<String> strong, risks;
  final int many;

  /// By the year in which the business year ends, the oldest first, and the months after the last full year.
  final Map<int, Money> years;
  final ({String to, Money money})? part;

  /// Price to earnings on last year's profit, and on that of the latest months as if they went on for a year.
  final (num?, num?) pe;

  /// The promoters' share before and after the IPO, in percent.
  final (num?, num?) held;

  /// What the whole company costs at this price, and what the IPO brings to the company and to those who sell.
  final num? cap;
  final num fresh, sold;
  final List<({String text, num? crore})> use;
  final String by, registrar;
  final List<String> leads;
  final String? doc;
}

/// A sentence or two, then a list, bars by year, and small print. [link] is where it can be read in full.
typedef Reply = ({String text, List<String> points, bool counted, List<(String, num)> bars, String note, String? link});

Reply _say(String text, {List<String> points = const [], bool counted = false, List<(String, num)> bars = const [], String note = '', String? link}) =>
    (text: text, points: points, counted: counted, bars: bars, note: note, link: link);

String crore(num v) => '${rs(v >= 1000 ? v.round() : v)} crore';
String _number(num v) => inr((v * 100).round() / 100);

/// Every ready question: the short name on its button, and the question itself.
enum Ask {
  risks('Key risks', 'What are the key risks?'),
  strengths('Strengths', 'What are its strengths?'),
  status('Subscription', 'How much is it subscribed?'),
  profit('Profit', 'Is the company making a profit?'),
  business('Business', 'What does the company do?'),
  summary('Summary', 'Summarise this IPO'),
  price('Price and lot', 'What do I pay at least?'),
  dates('Dates', 'What are the important dates?'),
  grey('GMP', 'What is the grey market saying today?'),
  value('Valuation', 'What is the company valued at?'),
  pe('P/E', 'What is the P/E?'),
  use('Use of money', 'What is the money for?'),
  split('Who gets how much', 'How is the issue split?'),
  people('Managers', 'Who are the lead managers and the registrar?'),
  check('Allotment', 'How do I check the allotment?');

  const Ask(this.word, this.question);
  final String word, question;

  /// The one that somebody means by what they typed, if it is clear.
  static Ask? guess(String typed) {
    final t = typed.toLowerCase();
    for (final a in values) {
      if (t.trim().replaceAll(RegExp(r'[?.! ]+$'), '') == a.word.toLowerCase() || t.trim() == a.question.toLowerCase()) return a;
    }
    const words = [
      (risks, r'risk|danger|problem|negative|litigation|court|concern'),
      (strengths, r'strength|strong|positive|advantage|good about'),
      (check, r'allot'),
      (pe, r'\bp ?/? ?e\b|earnings ratio|multiple'),
      (grey, r'gmp|gr[ea]y|premium|listing gain|list at'),
      (status, r'subscri|retail times|how many times|demand|chance'),
      (dates, r'\bdates?\b|\bwhen\b|open|clos|listing day|last day|upi'),
      (price, r'\blots?\b|minimum|price|cost|how much.*(pay|need|invest)|\bpay\b|invest'),
      (profit, r'profit|loss|revenue|income|sales|earn|financ|growth|turnover'),
      (value, r'valu|market cap|worth|expensive|cheap'),
      (use, r'use of|money for|funds|proceeds|objective|object'),
      (split, r'split|fresh|offer for sale|\bofs\b|reserv|quota|issue size|how big'),
      (people, r'manager|registrar|promoter|founder|owner|who runs'),
      (business, r'business|company do|what do they|about|make|product'),
      (summary, r'summar|overview|tell me|should i|apply'),
    ];
    for (final (a, w) in words) {
      if (RegExp(w).hasMatch(t)) return a;
    }
    return null;
  }
}

/// The answer, or null when there are no figures for it.
Reply? answer(Ask q, Ipo x, About a) {
  final f = x.facts, t = today();
  const from = 'Source: Chittorgarh';
  switch (q) {
    case Ask.risks:
      if (a.risks.isEmpty) return null;
      final some = [for (final r in a.risks.take(5)) r.endsWith('…') ? r : '$r.'];
      return _say('The company itself names ${a.many} risks. These are the first ${some.length}:',
          points: some, counted: true, note: 'From its official offer document, where the most important come first. Shortened.', link: a.doc);

    case Ask.strengths:
      if (a.strong.isEmpty) return null;
      return _say('The company says these are its strengths:', points: a.strong, note: 'Its own words, so read the risks too. $from');

    case Ask.status:
      final total = f.bids['total'];
      if (total == null) return _say(x.phase == Phase.upcoming ? 'Not yet. Bidding opens ${near(f.open)}.' : 'There are no subscription figures yet.');
      const who = [('retail', 'Retail'), ('hni', 'HNI'), ('qib', 'QIB'), ('staff', 'Employees'), ('holders', 'Shareholders')];
      final r = f.bids['retail']?.times ?? 0, full = total.times < 1 ? x.over ? 'No, not fully' : 'Not fully yet' : x.over ? 'Yes, fully' : 'Yes, fully so far';
      return _say(
        '$full: ${x.times('total')} in total.${r <= 1 ? '' : ' About 1 in ${r < 10 ? r.toStringAsFixed(1).replaceFirst('.0', '') : r.round()} retail bids can get shares.'}',
        points: [for (final (k, name) in who) if (x.times(k) case final n?) '$name: $n'],
        note: '${x.over ? 'Final figures' : 'Live figures'} of ${stamp(f.subAt!)}. x means times over.',
      );

    case Ask.profit:
      if (a.years.isEmpty) return null;
      final all = a.years.entries.toList(), last = all.last, p = last.value.profit, before = all.length > 1 ? all[all.length - 2].value.profit : null;
      final change = before == null || before <= 0 || p <= 0 ? null : ((p / before - 1) * 100).round();
      final than = change == null
          ? before != null && before <= 0 && p > 0 ? ', after a loss the year before' : ''
          : change == 0 ? ', the same as the year before' : ', ${change.abs()}% ${change < 0 ? 'less' : 'more'} than the year before';
      final part = a.part, since = part == null
          ? ''
          : ' In the ${(at(part.to).month + 8) % 12 + 1} months after that it ${part.money.profit < 0 ? 'lost ${crore(-part.money.profit)}' : 'made ${crore(part.money.profit)}'}.';
      return _say('${p > 0 ? 'Yes. ${crore(p)}' : 'No. It lost ${crore(-p)}'} in the year to March ${last.key}$than.$since',
          bars: [for (final y in all) ('FY${y.key % 100}', y.value.profit)], note: 'In ₹ crore, after tax. $from');

    case Ask.business:
      return a.what.isEmpty ? null : _say(a.what, note: 'The company’s own description. $from');

    case Ask.summary:
      final money = answer(Ask.profit, x, a)?.text.split(' In the ').first, cut = a.what.indexOf(RegExp(r'[a-z)][.] [A-Z]'));
      return _say('${x.name} in short:', points: [
        if (a.what.isNotEmpty) (cut < 0 ? a.what : a.what.substring(0, cut + 2)).replaceFirst(RegExp(r'^Incorporated (on|in) [\w ,]*? ?\d{4}, '), ''),
        '${rs(x.pay)} at least, for ${inr(f.qty)} shares at ${rs(f.price)}.',
        if (money != null) 'Profit: ${money.replaceFirst(RegExp(r'^(Yes|No)\. '), '')}',
        if (x.phase != Phase.listed) x.gmp == null ? 'No GMP known.' : 'GMP ${rs(x.gmp!)}, ${x.pct} of the price. That makes it “${x.level.word}” here.',
        if (x.times('total') case final n?) 'Subscribed $n in total${x.times('retail') == null ? '' : ', retail ${x.times('retail')}'}.',
        '${x.next}${x.last ? ' at 5 pm' : ''}.',
      ], note: 'The rating looks only at the GMP. $from and InvestorGain');

    case Ask.price:
      return _say('${rs(x.pay)} for ${inr(f.qty)} shares, the smallest bid.', points: [
        'Price: ${f.low == f.price ? rs(f.price) : '${rs(f.low)} to ${rs(f.price)}'} a share. Bid at ${rs(f.price)}, the cut-off, or you may get none.',
        if (f.hni > 0) 'HNI: from ${inr(f.hni)} shares, ${rs(f.hni * f.price)}',
        if (f.big > f.hni) 'HNI over ₹10 lakh: from ${inr(f.big)} shares, ${rs(f.big * f.price)}',
      ]);

    case Ask.dates:
      return _say('${x.next}${x.last ? ' at 5 pm' : ''}.', points: [
        '${f.open.compareTo(t) > 0 ? 'Opens' : 'Opened'}: ${weekday(f.open)} ${day(f.open)}',
        '${x.over ? 'Closed' : 'Closes'}: ${weekday(f.close)} ${day(f.close)}${x.over ? '' : ', 5 pm'}',
        'Allotment: ${weekday(f.allot)} ${day(f.allot)}',
        'Listing: ${weekday(f.list)} ${day(f.list)}',
      ], note: x.phase == Phase.listed ? '' : 'Allotment and listing dates can still change.');

    case Ask.grey:
      if (x.phase == Phase.listed) return _say('It is listed, so there is no grey market for it any more.');
      if (x.gmp == null) return _say('There is no GMP for this IPO right now.');
      final more = x.gmp == 0 ? 'Nothing more than' : '${rs(x.gmp!.abs())} ${x.gmp! < 0 ? 'less' : 'more'} than';
      return _say('$more the price of ${rs(f.price)}, or ${x.pct}. At that it would list near ${x.nearly}.', points: [
        if (f.gmp1 != null) 'InvestorGain: ${rs(f.gmp1!)}',
        if (f.gmp2 != null) 'Alphave: ${rs(f.gmp2!)}',
        'On the smallest bid: about ${rs(x.earn)}',
      ], note: 'GMP is unofficial and can change any time. With two sites, the lower one counts.');

    case Ask.value:
      if (a.cap == null) return null;
      final year = a.years.values.lastOrNull?.income;
      return _say('At ${rs(f.price)} a share, the whole company costs ${crore(a.cap!)}.${year == null || year <= 0 ? '' : ' That is ${_number(a.cap! / year)} times its income of last year.'}',
          note: 'Compare it only with similar companies. The P/E says more about the price. $from');

    case Ask.pe:
      final p = a.years.values.lastOrNull?.profit;
      final (last, now) = a.pe;
      if (last == null || last <= 0) return p != null && p <= 0 ? _say('There is none, because the company made a loss last year.', note: from) : null;
      final far = now != null && now > 0 && (now - last).abs() >= .1;
      return _say(
        '${_number(last)}, on last year’s profit. You pay ₹${_number(last)} for each ₹1 the company earned in a year.${!far ? '' : a.part == null ? ' With the new shares of the IPO it is ${_number(now)}.' : ' It would be ${_number(now)} if the latest months went on like that for a year.'}',
        note: 'Lower is cheaper, but compare it only with similar companies.${far && (now > last * 2 || last > now * 2) ? ' These two are far apart, so its profit changes a lot.' : ''} $from',
      );

    case Ask.use:
      if (a.fresh == 0 && a.sold > 0) return _say('None of it goes to the company. All ${crore(a.sold)} go to owners who sell their shares.', note: from);
      if (a.use.isEmpty) return null;
      return _say('The company wants to use it for:', points: [for (final u in a.use) '${u.text}${u.crore == null ? '' : ': ${crore(u.crore!)}'}'],
          note: '${a.sold > 0 ? '${crore(a.sold)} of the IPO go to owners who sell, not to the company. ' : ''}$from');

    case Ask.split:
      const who = [('anchor', 'Anchor investors'), ('qib', 'QIB, big institutions'), ('hni', 'HNI, over ₹2 lakh'), ('retail', 'Retail'), ('staff', 'Employees'), ('holders', 'Shareholders'), ('maker', 'Market maker'), ('other', 'Others')];
      final sum = f.share['total'] ?? 0, both = a.fresh > 0 && a.sold > 0;
      if (sum == 0 && a.fresh + a.sold == 0) return null;
      return _say(
        '${x.size == 'Not known' ? '' : 'The IPO is ${x.size.replaceFirst('Cr', 'crore')}. '}${both ? '${crore(a.fresh)} are new shares, money for the company. ${crore(a.sold)} go to owners who sell.' : a.fresh > 0 ? 'All are new shares, so the money goes to the company.' : a.sold > 0 ? 'All of it goes to owners who sell their shares.' : ''}'.trim(),
        points: [for (final (k, name) in who) if (f.share[k] case final n? when n > 0 && sum > 0) '$name: ${(n / sum * 100).toStringAsFixed(n / sum < .1 ? 1 : 0)}%'],
        note: '${switch (a.held) { (final num b, final num c) => 'The promoters hold ${_number(b)}% before and ${_number(c)}% after the IPO. ', _ => '' }}$from and InvestorGain',
      );

    case Ask.people:
      if (a.registrar.isEmpty && a.leads.isEmpty) return null;
      return _say('', points: [
        if (a.leads.isNotEmpty) 'Lead manager${a.leads.length > 1 ? 's' : ''}: ${a.leads.join(', ')}',
        if (a.registrar.isNotEmpty) 'Registrar, who does the allotment: ${a.registrar}',
        if (a.by.isNotEmpty) 'Promoters: ${a.by}',
      ], note: from);

    case Ask.check:
      return _say(
        x.phase == Phase.listed ? 'The allotment was on ${day(f.allot)}.' : f.out ? 'It is out. You can check it now.' : 'It is expected ${near(f.allot)}, often late in the evening.',
        points: const ['Save your PAN under Settings. It is kept only on this device.', 'Open Allotment at the bottom, once this IPO is there.', 'Tap Check. The result comes from the registrar’s own page.'],
        counted: true,
        note: a.registrar.isEmpty ? '' : 'The registrar is ${a.registrar}',
      );
  }
}
