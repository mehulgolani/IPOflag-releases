import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/state.dart';
import 'details.dart';
import 'look.dart';
import 'parts.dart';
import 'scope.dart';

void openPans(BuildContext context) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PansPage()));

/// ABCDE1234F becomes ••••••234F
String hidden(String pan) => '••••••${pan.substring(pan.length - 4)}';

/// A field with its name above it.
class Field extends StatelessWidget {
  const Field(this.name, this.text, {super.key, this.hint, this.secret = false, this.pan = false, this.code = false, this.next = false, this.max = 40, this.node, this.onDone});
  final String name;
  final TextEditingController text;
  final String? hint;

  /// A password, shown as dots.
  final bool secret;
  final bool pan;

  /// A code, without capitals.
  final bool code;

  /// Another field follows.
  final bool next;
  final int max;
  final FocusNode? node;
  final VoidCallback? onDone;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    OutlineInputBorder edge(Color c, double w) => OutlineInputBorder(gapPadding: 0, borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c, width: w));
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ExcludeSemantics(child: Text(name, style: txt(14, 20, color: l.dim))),
        const SizedBox(height: 6),
        Semantics(
          label: name,
          child: TextField(
            controller: text,
            focusNode: node,
            obscureText: secret,
            // Nothing typed here ends up in the memory of the keyboard.
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            autofillHints: null,
            textCapitalization: pan ? TextCapitalization.characters : secret || code ? TextCapitalization.none : TextCapitalization.words,
            inputFormatters: [
              if (pan) TextInputFormatter.withFunction((_, now) => now.copyWith(text: now.text.toUpperCase())),
              if (pan) FilteringTextInputFormatter.allow(RegExp('[A-Z0-9]')),
              LengthLimitingTextInputFormatter(max),
            ],
            textInputAction: next ? TextInputAction.next : TextInputAction.done,
            onSubmitted: next ? null : (_) => onDone?.call(),
            style: txt(16, 24, w: 500, color: l.ink),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: txt(16, 24, w: 500, color: l.edge),
              filled: true,
              fillColor: l.card,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              enabledBorder: edge(l.edge, 1),
              focusedBorder: edge(l.own, 2),
            ),
          ),
        ),
      ]),
    );
  }
}

/// What is wrong with what was typed. Keeps its place, so that nothing moves.
class Wrong extends StatelessWidget {
  const Wrong(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(text, style: txt(14, 20, color: Look.of(context).bad))),
      );
}

class PansPage extends StatefulWidget {
  const PansPage({super.key});
  @override
  State<PansPage> createState() => _PansPageState();
}

class _PansPageState extends State<PansPage> {
  final _name = TextEditingController(), _pan = TextEditingController(), _first = FocusNode();
  String _wrong = '', _sure = '';

  @override
  void dispose() {
    _name.dispose();
    _pan.dispose();
    _first.dispose();
    super.dispose();
  }

  void _add(AppState app) {
    final name = _name.text.trim(), pan = _pan.text.trim();
    final wrong = name.isEmpty
        ? 'Enter a name.'
        : !AppState.isPan(pan)
            ? 'A PAN has 5 letters, 4 numbers and 1 letter.'
            : app.people.any((p) => p.pan == pan)
                ? 'This PAN is already saved.'
                : '';
    setState(() {
      _wrong = wrong;
      _sure = '';
    });
    if (wrong.isNotEmpty) return;
    app.people = [...app.people, (name: name, pan: pan)];
    _name.clear();
    _pan.clear();
    _first.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context), all = app.people;
    return CardPage(top: const TopBar('Saved PANs'), children: [
      Panel(title: 'Add a PAN', children: [
        Field('Name', _name, node: _first, next: true),
        Field('PAN', _pan, pan: true, max: 10, hint: 'ABCDE1234F', onDone: () => _add(app)),
        Wrong(_wrong),
        Pill(app.phone.browser ? 'Save in this browser' : 'Save on this phone', good: true, onTap: () => _add(app)),
      ]),
      if (all.isNotEmpty)
        Panel(title: '${all.length} saved', children: [
          const SizedBox(height: 12),
          for (final (i, p) in all.indexed)
            Container(
              constraints: const BoxConstraints(minHeight: 60),
              decoration: i == 0 ? null : BoxDecoration(border: Border(top: BorderSide(color: l.line))),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: txt(14, 20, w: 500, color: l.ink)),
                    Text(hidden(p.pan), style: txt(12, 18, color: l.dim)),
                  ]),
                ),
                const SizedBox(width: 12),
                Tap(
                  radius: 10,
                  onTap: () {
                    if (_sure == p.pan) app.people = [...all]..remove(p);
                    setState(() => _sure = _sure == p.pan ? '' : p.pan);
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    child: Text(_sure == p.pan ? 'Tap again to remove' : 'Remove', style: txt(14, 20, w: 500, color: l.bad)),
                  ),
                ),
              ]),
            ),
        ]),
      Small(
        app.phone.browser
            ? 'Used only to check allotment. PANs are saved only in this browser. They leave it only when you copy one to paste it on the registrar’s page. Anyone who can unlock this device can open them, and they are lost if you clear the browser’s data.'
            : 'Used only to check allotment. PANs are saved only on this phone. A PAN goes to the IPO’s official registrar when you check with it, and nowhere else, unless you add them to your Google backup. Anyone who can unlock your phone can open them, and they are lost if you clear the app’s data.',
      ),
    ]);
  }
}
