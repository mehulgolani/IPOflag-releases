import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/backup.dart';
import '../app/state.dart';
import '../app/updates.dart';
import '../core/when.dart';
import 'backup.dart';
import 'icons.dart';
import 'look.dart';
import 'pans.dart';
import 'parts.dart';
import 'rules.dart';
import 'scope.dart';
import 'shell.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab(this.scroll, {super.key});
  final ScrollController scroll;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = Look.of(context), people = app.people.length, cloud = BackupScope.of(context);
    return MainPage(scroll: scroll, bar: const MainBar('Settings'), pulls: false, children: [
      Panel(title: 'Theme', children: [
        const SizedBox(height: 16),
        Choice(const {false: 'Light', true: 'Dark'}, app.dark, (v) => app.dark = v),
        const SizedBox(height: 14),
        Row(children: [
          for (final (i, MapEntry(key: name, value: tones)) in Look.colors.entries.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _color(l, name, Color(tones.first.$1), name == app.color, () => app.color = name)),
          ],
        ]),
      ]),
      Panel(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6), children: [
        Option('Daily reminder', sign: Sign.bell, more: 'About 10 am on weekdays', first: true, toggled: app.reminds, end: Flip(app.reminds), onTap: () {
          app.reminds = !app.reminds;
          if (app.reminds) app.phone.mayRemind();
        }),
        const _Update(),
        Option('Saved PANs', sign: Sign.id, more: people == 0 ? 'For checking allotment' : '$people saved on this phone', onTap: () => openPans(context)),
        Option(
          'Google backup',
          sign: Sign.cloud,
          more: cloud.found != null
              ? 'Needs your choice'
              : !cloud.on
                  ? 'Sign in to save your data'
                  : Backup.words.containsKey(cloud.note)
                      ? 'Last backup didn’t work'
                      : cloud.at == null
                          ? 'On'
                          : 'Saved ${moment(cloud.at!)}',
          onTap: () => openBackup(context),
        ),
        Option('How ratings work', sign: Sign.info, onTap: () => openRules(context)),
        Option('Share IPO Flag', sign: Sign.share, onTap: () => SharePlus.instance.share(ShareParams(text: 'IPO Flag\n$site', subject: 'IPO Flag'))),
      ]),
      Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Column(children: [
          Container(
            width: 64,
            height: 64,
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: l.line)),
            child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset('assets/icon.png', excludeFromSemantics: true, filterQuality: FilterQuality.medium)),
          ),
          const SizedBox(height: 10),
          Text('IPO Flag', style: txt(15, 20, w: 700, color: l.ink)),
          const SizedBox(height: 2),
          Text('Figures updated ${stamp(app.figures!.at)}', style: txt(12, 20, color: l.dim)),
        ]),
      ),
    ]);
  }

  Widget _color(Look l, String name, Color c, bool on, VoidCallback tap) => Semantics(
        button: true,
        checked: on,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          onTap: tap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? l.own : Colors.transparent, width: 2)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, color: c)),
              const SizedBox(height: 6),
              FittedBox(fit: BoxFit.scaleDown, child: Text(name, style: txt(13, 16, w: on ? 600 : 500, color: on ? l.ink : l.mid))),
            ]),
          ),
        ),
      );
}

/// The newest version, how far its download is, and a way around it when the phone blocks the installation.
class _Update extends StatelessWidget {
  const _Update();
  @override
  Widget build(BuildContext context) {
    final u = UpdateScope.of(context), l = Look.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Option(
        'App update',
        sign: Sign.down,
        more: switch (u.step) {
          Stand.newest => 'Version ${u.mine}, you have the newest',
          Stand.waiting => 'Version ${u.name} is ready',
          Stand.fetching => 'Downloading, ${(u.part * 100).floor()}%',
          Stand.fetched => 'Downloaded. Tap Install when Android asks',
          Stand.stuck => u.trouble,
        },
        onTap: u.step == Stand.newest || u.step == Stand.fetching ? null : u.start,
        end: switch (u.step) {
          Stand.newest => null,
          Stand.fetching => SizedBox.square(dimension: 24, child: CircularProgressIndicator(value: u.part, strokeWidth: 3, color: l.own, backgroundColor: l.line)),
          _ => Container(
              constraints: const BoxConstraints(minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: l.own, borderRadius: BorderRadius.circular(18)),
              child: Text(switch (u.step) { Stand.fetched => 'Install', Stand.stuck => 'Try again', _ => 'Update' }, style: txt(14, 20, w: 600, color: l.onOwn)),
            ),
        },
      ),
      if (u.there && u.tried && u.step != Stand.fetching)
        Option('Didn’t work?', sign: Sign.down, more: 'Get it in your browser instead', onTap: () => launchUrl(Updates.page, mode: LaunchMode.externalApplication)),
    ]);
  }
}
