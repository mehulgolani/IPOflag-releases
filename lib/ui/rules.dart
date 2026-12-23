import 'package:material_ui/material_ui.dart';

import '../core/ipo.dart';
import 'details.dart';
import 'look.dart';
import 'parts.dart';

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
            Expanded(child: Text(text, style: txt(13, 18, color: l.mid))),
          ]),
        );
    Widget bold(String t) => Text(t, style: txt(13, 18, w: 600, color: l.ink));
    Widget level(Level v, String text) => row(Row(children: [Bars(v, width: 14), const SizedBox(width: 9), Flexible(child: bold(v.word))]), text);
    final rows = [
      level(Level.must, '$mustAt% GMP or more'),
      level(Level.can, '$canAt% to under $mustAt%'),
      level(Level.risky, '$riskyAt% to under $canAt%, or only one site shows GMP'),
      level(Level.ignore, 'Under $riskyAt% on both sites'),
      row(bold('You pay'), 'The smallest bid you can place, at the top price'),
      row(bold('Earning'), 'The lower GMP on that bid, if you get the shares'),
      row(bold('Retail chance'), 'Estimated from retail subscription. Changes until bidding closes'),
    ];
    return CardPage(top: const TopBar('How ratings work'), children: [
      Panel(children: [
        for (final (i, r) in rows.indexed) ...[if (i > 0) const SizedBox(height: 10), r],
        const Small(
          'When the two sites differ, the lower GMP counts. GMP is unofficial and can change or be wrong. Ratings follow GMP only, not the quality of the company, and are not financial advice. GMP from InvestorGain and Alphave, other figures from InvestorGain, reviews from Chittorgarh.',
          top: 18,
          line: 18,
        ),
      ]),
    ]);
  }
}
