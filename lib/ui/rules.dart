import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';
import '../core/when.dart';
import 'details.dart';
import 'icons.dart';
import 'look.dart';
import 'parts.dart';
import 'scope.dart';

void openRules(BuildContext context) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const RulesPage()));

class RulesPage extends StatelessWidget {
  const RulesPage({super.key});
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), left = MediaQuery.textScalerOf(context).scale(110);
    Widget row(Widget name, String text) => MergeSemantics(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: left, child: name),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: txt(14, 20, color: l.mid))),
          ]),
        );
    Widget bold(String t) => Text(t, style: txt(14, 20, w: 500, color: l.ink));
    Widget level(Level v, String text) => row(Row(children: [Mark(v, high: 20), const SizedBox(width: 9), Flexible(child: bold(v.word))]), text);
    final app = AppScope.of(context), web = app.phone.browser, bell = Row(children: [Draw(Sign.bell, size: 16, color: l.own, fill: true), const SizedBox(width: 9), Flexible(child: bold('Bell'))]);
    final rows = [
      level(Level.must, '$mustAt% GMP or more'),
      level(Level.can, '$canAt% to under $mustAt%'),
      level(Level.risky, '$riskyAt% to under $canAt%, or only one site shows GMP'),
      level(Level.ignore, 'Under $riskyAt% on both sites'),
      row(bold('Minimum amount'), 'The smallest bid you can place, at the top price'),
      row(bold('Profit'), 'The lower GMP on that bid, if you get the shares'),
      row(bold('QIB'), 'How many times over big investors like mutual funds and banks asked for their part. Most of them bid on the last day'),
      row(const Align(alignment: Alignment.centerLeft, child: Fire()), 'In the corner of a card: QIB is more than 50 times subscribed'),
      row(bold('Retail chance'), 'Estimated from retail subscription. Changes until bidding closes'),
    ];
    return CardPage(top: const TopBar('How it works'), children: [
      Panel(title: 'Ratings', children: [
        const SizedBox(height: 14),
        for (final (i, r) in rows.indexed) ...[if (i > 0) const SizedBox(height: 10), r],
        const Small(
          'When the two sites differ, the lower GMP counts. GMP is unofficial and can change or be wrong. Ratings follow GMP only, not the quality of the company, and are not financial advice. GMP from InvestorGain and Alphave, other figures from InvestorGain, reviews from Chittorgarh.',
          top: 18,
          line: 18,
        ),
      ]),
      Panel(title: 'After the listing', children: [
        const SizedBox(height: 14),
        for (final (i, r) in [
          row(bold('Listed'), 'The IPOs of the last six months stay under Closed. Older ones leave by themselves'),
          row(bold('Listing price'), 'The price of the first trade, with its change from the IPO price'),
          row(bold('Current price'), 'The last trade, from the trading day after the listing. It can be 15 minutes old, so don’t trade by it'),
          row(bold('GMP was right'), 'The listing was within 5% of what the lower GMP said'),
        ].indexed) ...[if (i > 0) const SizedBox(height: 10), r],
        const Small('Listing prices from InvestorGain, current prices from Alphave.', top: 18, line: 18),
      ]),
      Panel(title: 'I’ve applied and the bell', children: [
        const SizedBox(height: 14),
        for (final (i, r) in (web ? <Widget>[
          row(bold('I’ve applied'), 'Tap it after you apply in your broker app. It only marks the IPO here and does not place a bid'),
          row(bell, 'Opens Google Calendar with a reminder for this IPO, for the day it opens or closes'),
          row(bold('Notifications'), 'The bell on top of the first screen shows new IPOs and allotments of the last 7 days'),
          row(bold('Android app'), 'Reminds you by itself at the time you choose, and checks allotment for all saved PANs with one tap'),
        ] : <Widget>[
          row(bold('I’ve applied'), 'Tap it after you apply in your broker app. It only marks the IPO here and does not place a bid. The closing reminder stops, and you get one on allotment day and on listing day instead'),
          row(bell, 'Reminds you about this IPO whatever its rating: on the day it opens, closes, is allotted and lists'),
          row(bold('No bell'), 'Must apply and Can apply IPOs still remind you when they open and close'),
          row(bold('When'), 'At ${oclock(app.remindAt)} on that day. You can change the time in Settings'),
          row(bold('Notifications'), 'New IPOs and allotments, mostly within the hour. The bell on top of the first screen keeps those of the last 7 days'),
        ]).indexed) ...[if (i > 0) const SizedBox(height: 10), r],
      ]),
    ]);
  }
}
