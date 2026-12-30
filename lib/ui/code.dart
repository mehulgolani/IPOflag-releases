import 'package:material_ui/material_ui.dart';

import '../app/state.dart';
import 'details.dart';
import 'pans.dart';
import 'parts.dart';
import 'scope.dart';

void openCode(BuildContext context) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CodePage()));

/// The app's icon in the settings. Seven quick taps on it lead to the page for a code; nothing shows that to others.
class CodeDoor extends StatefulWidget {
  const CodeDoor({super.key, required this.child});
  final Widget child;
  @override
  State<CodeDoor> createState() => _CodeDoorState();
}

class _CodeDoorState extends State<CodeDoor> {
  int _taps = 0;
  DateTime _last = DateTime(0);

  void _tap() {
    final now = DateTime.now();
    _taps = now.difference(_last) < const Duration(seconds: 2) ? _taps + 1 : 1;
    _last = now;
    if (_taps < 7) return;
    _taps = 0;
    openCode(context);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(behavior: HitTestBehavior.opaque, excludeFromSemantics: true, onTap: _tap, child: widget.child);
}

/// Where somebody types the code from the owner, which turns on Ask AI on this phone.
class CodePage extends StatefulWidget {
  const CodePage({super.key});
  @override
  State<CodePage> createState() => _CodePageState();
}

class _CodePageState extends State<CodePage> {
  final _code = TextEditingController();
  String _wrong = '';
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _open(AppState app) async {
    final typed = _code.text.trim();
    if (_busy) return;
    if (typed.isEmpty) return setState(() => _wrong = 'Enter the code.');
    setState(() {
      _busy = true;
      _wrong = '';
    });
    final said = await app.unlock(typed);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _wrong = switch (said) {
        Said.ok => '',
        Said.locked => 'That code is not right.',
        Said.slow => 'Too many tries. Please wait a minute.',
        _ => 'The server can’t be reached right now. Please try again later.',
      };
    });
    if (said == Said.ok) {
      _code.clear();
      FocusScope.of(context).unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), on = app.code != null;
    return CardPage(top: const TopBar('Ask AI'), children: [
      Panel(title: on ? 'Ask AI is on' : 'Do you have a code?', children: [
        Small(on ? 'Open an IPO and tap Ask AI to type your own questions.' : 'With a code you can type your own questions about an IPO, and AI answers them.', top: 10),
        if (!on) ...[
          Field('Code', _code, max: 100, code: true, hint: 'xxxx-xxxx-xxxx', onDone: () => _open(app)),
          Wrong(_wrong),
          Pill(_busy ? 'Checking…' : 'Turn on', good: true, onTap: () => _open(app)),
        ] else ...[
          const SizedBox(height: 14),
          Pill('Turn off on this phone', onTap: app.forget),
        ],
      ]),
    ]);
  }
}
