import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/backup.dart';
import '../app/state.dart';
import '../core/when.dart';
import 'details.dart';
import 'look.dart';
import 'pans.dart';
import 'parts.dart';
import 'scope.dart';

void openAdmin(BuildContext context) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AdminPage()));

/// Only for the owner of the app: codes with which others can use Ask AI.
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final _name = TextEditingController();

  /// Null until the server has answered once.
  List<Guest>? _all;
  ({String name, String code})? _made;
  String _wrong = '', _trouble = '', _sure = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _do('list'));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _do(String what, [Map<String, Object?> more = const {}]) async {
    if (_busy || !mounted) return;
    final app = AppScope.of(context, listen: false);
    setState(() {
      _busy = true;
      _wrong = _trouble = '';
    });
    final r = await app.manage(what, more);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _sure = '';
      if (r.said == Said.ok) _all = r.all;
      if (r.many) _wrong = 'There can be 50 codes. Delete one first.';
      if (r.code case final code?) {
        _made = (name: '${more['name']}', code: code);
        _name.clear();
      }
      _trouble = switch (r.said) {
        Said.ok => '',
        Said.login => Backup.words[app.trouble] ?? Backup.words['login']!,
        Said.slow => 'That was quick. Please wait a minute.',
        Said.locked => 'The server didn’t accept this Google account.',
        _ => 'The server can’t be reached right now. Please try again later.',
      };
    });
  }

  void _add() {
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _wrong = 'Enter a name.');
    FocusScope.of(context).unfocus();
    _do('add', {'name': name});
  }

  static String _questions(int n) => n == 1 ? '1 question' : '$n questions';

  /// Whether and when somebody used the code.
  static String _use(Guest g) {
    final use = switch (g.last) {
      null => 'Not used yet, made ${day(g.made)}',
      _ when g.today > 0 => 'Used today: ${_questions(g.today)}, ${g.total} in all',
      final last => 'Last used ${day(last)}, ${_questions(g.total)} in all',
    };
    return g.on ? use : 'Switched off. $use';
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), all = _all;
    return CardPage(top: const TopBar('Admin panel'), children: [
      if (_trouble.isNotEmpty) Warn(_trouble),
      if (all == null)
        Panel(children: [_busy ? const Small('Opening…') : Pill('Try again', good: true, onTap: () => _do('list'))])
      else ...[
        if (_made case final m?)
          Panel(title: 'Code for ${m.name}', children: [
            const SizedBox(height: 12),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: SelectableText(m.code, style: txt(24, 32, w: 500, color: l.own))),
            const Small('Share it now. For safety it is shown only this once.', top: 6),
            const SizedBox(height: 14),
            Pill('Share', good: true, onTap: () => share(context, 'Your code for Ask AI in IPO Flag: ${m.code}\n\nOpen Settings, tap the IPO Flag icon at the bottom 7 times and enter the code.\n$site', about: 'IPO Flag')),
            const SizedBox(height: 8),
            Pill('Copy the code', onTap: () async {
              await Clipboard.setData(ClipboardData(text: m.code));
              if (context.mounted) say(context, 'Copied.');
            }),
          ]),
        Panel(title: 'New code', children: [
          const Small('Lets somebody type questions to the AI. You don’t need one yourself.', top: 10),
          Field('For whom', _name, max: 30, onDone: _add),
          Wrong(_wrong),
          Pill(_busy ? 'One moment…' : 'Generate code', good: _made == null, onTap: _add),
        ]),
        Panel(title: all.isEmpty ? 'No codes yet' : all.length == 1 ? '1 code' : '${all.length} codes', padding: EdgeInsets.fromLTRB(24, 20, 24, all.isEmpty ? 22 : 8), children: [
          if (all.isEmpty) const Small('Only you can use Ask AI.', top: 10),
          for (final (i, g) in all.reversed.indexed) ...[
            Option(
              g.name,
              more: _use(g),
              first: i == 0,
              toggled: g.on,
              end: Flip(g.on),
              onTap: () => _do('switch', {'id': g.id, 'on': !g.on}),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Tap(
                radius: 10,
                onTap: () => _sure == g.id ? _do('drop', {'id': g.id}) : setState(() => _sure = g.id),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [Text(_sure == g.id ? 'Tap again to delete' : 'Delete', style: txt(14, 20, w: 500, color: l.bad))]),
                ),
              ),
            ),
          ],
        ]),
      ],
    ]);
  }
}
