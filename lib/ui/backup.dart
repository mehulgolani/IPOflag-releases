import 'package:material_ui/material_ui.dart';

import '../app/backup.dart';
import '../core/when.dart';
import 'details.dart';
import 'icons.dart';
import 'look.dart';
import 'pans.dart';
import 'parts.dart';
import 'scope.dart';

void openBackup(BuildContext context) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const BackupPage()));

/// The backup in the person's own Google Drive.
class BackupPage extends StatefulWidget {
  const BackupPage({super.key});
  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  /// What was tapped once and needs a second tap, or a password: replace, drop or pans.
  String _asking = '';

  /// Runs only after a second tap.
  void _twice(String what, VoidCallback run) {
    final sure = _asking == what;
    setState(() => _asking = sure ? '' : what);
    if (sure) run();
  }

  @override
  Widget build(BuildContext context) {
    final b = BackupScope.of(context), l = Look.of(context);
    return CardPage(top: const TopBar('Google backup'), children: [
      if (b.busy != Busy.none) Semantics(liveRegion: true, child: Small('${b.busy.words}…')),
      if (b.note == 'dropped') const Small('Backup deleted from your Google Drive.') else if (Backup.words[b.note] case final t?) Warn(t),
      AbsorbPointer(
        absorbing: b.busy != Busy.none,
        child: Opacity(
          opacity: b.busy == Busy.none ? 1 : .55,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: b.found != null ? _found(b) : b.on ? _on(b, l) : _off(b)),
        ),
      ),
    ]);
  }

  static const _gap = SizedBox(height: 14);

  List<Widget> _off(Backup b) => [
        Panel(title: 'Google backup', children: [
          const Small('Keeps your applied marks, reminders and settings in your own Google Drive, so they come back on a new phone. The app can’t see your Gmail or other Drive files.', top: 10),
          _gap,
          Pill('Sign in with Google', good: true, onTap: b.signIn),
        ]),
      ];

  List<Widget> _found(Backup b) => [
        Panel(title: 'Backup found', children: [
          Small('From ${moment(b.found!.at)}. Restoring replaces the settings and marks on this phone. PANs saved here are kept.', top: 10),
          if (b.found!.pans == null) ...[
            _gap,
            Pill('Restore this backup', good: true, onTap: b.restore),
          ] else ...[
            _Password(
              'It also has saved PANs. Enter your backup password to bring them back.',
              'Restore with PANs',
              wrong: b.note == 'wrong' ? 'That password doesn’t open this backup.' : '',
              onDone: b.restore,
            ),
            _gap,
            Pill('Restore without PANs', onTap: b.restore),
          ],
          _gap,
          Pill(_asking == 'replace' ? 'Tap again to replace it' : 'Use this phone’s data instead', onTap: () => _twice('replace', () => b.save(force: true))),
        ]),
      ];

  List<Widget> _on(Backup b, Look l) => [
        Panel(title: 'Backup is on', children: [
          Small('${b.at == null ? '' : 'Last backup ${moment(b.at!)}. '}Changes are saved by themselves.', top: 10),
          _gap,
          Pill('Back up now', good: true, onTap: b.save),
        ]),
        _gap,
        Panel(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6), children: [
          Option(
            'Include saved PANs',
            sign: Sign.id,
            more: b.lockedBox ? 'Locked, from your last backup' : 'Locked with your password',
            first: true,
            toggled: b.withPans,
            end: Flip(b.withPans),
            onTap: () {
              if (b.withPans) b.leaveOutPans();
              setState(() => _asking = _asking == 'pans' || b.withPans ? '' : 'pans');
            },
          ),
          if (_asking == 'pans' && !b.withPans)
            Container(
              decoration: BoxDecoration(border: Border(top: BorderSide(color: l.line))),
              padding: const EdgeInsets.only(bottom: 16),
              child: _Password(
                'At least 8 characters. Nobody can reset it: if you forget it, you type the PANs again.',
                'Lock and back up',
                twice: true,
                onDone: (word) {
                  setState(() => _asking = '');
                  b.addPans(word);
                },
              ),
            ),
        ]),
        _gap,
        Panel(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6), children: [
          Option('Turn off on this phone', more: 'The backup stays in your Drive', first: true, end: const SizedBox(), onTap: b.off),
          Option(
            _asking == 'drop' ? 'Tap again to delete the backup' : 'Delete backup',
            more: 'Removes it from your Google Drive',
            color: l.bad,
            end: const SizedBox(),
            onTap: () => _twice('drop', b.drop),
          ),
        ]),
      ];
}

/// Asks for the password of the PANs, a new one twice.
class _Password extends StatefulWidget {
  const _Password(this.text, this.button, {required this.onDone, this.twice = false, this.wrong = ''});
  final String text, button, wrong;
  final bool twice;
  final ValueChanged<String> onDone;
  @override
  State<_Password> createState() => _PasswordState();
}

class _PasswordState extends State<_Password> {
  final _word = TextEditingController(), _again = TextEditingController();
  String? _wrong;

  @override
  void dispose() {
    _word.dispose();
    _again.dispose();
    super.dispose();
  }

  void _done() {
    final wrong = !widget.twice
        ? (_word.text.isEmpty ? 'Enter your password.' : null)
        : _word.text.length < 8
            ? 'Use at least 8 characters.'
            : _word.text != _again.text
                ? 'The two passwords don’t match.'
                : null;
    setState(() => _wrong = wrong);
    if (wrong == null) widget.onDone(_word.text);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Small(widget.text, top: 14),
        Field('Password', _word, secret: true, max: 100, next: widget.twice, onDone: _done),
        if (widget.twice) Field('Type it again', _again, secret: true, max: 100, onDone: _done),
        Wrong(_wrong ?? widget.wrong),
        Pill(widget.button, good: true, onTap: _done),
      ]);
}
