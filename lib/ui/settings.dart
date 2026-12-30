import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/backup.dart';
import '../app/state.dart';
import '../app/updates.dart';
import '../core/when.dart';
import 'admin.dart';
import 'backup.dart';
import 'code.dart';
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
    final app = AppScope.of(context), l = Look.of(context), people = app.people.length, cloud = BackupScope.of(context), web = app.phone.browser;
    return MainPage(scroll: scroll, bar: const MainBar('Settings'), pulls: false, children: [
      Panel(title: 'Theme', children: [
        const SizedBox(height: 16),
        Choice(const {false: 'Light', true: 'Dark'}, app.dark, (v) => app.dark = v),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _look(l, app.dark ? 'Black' : 'White', Look(dark: app.dark), !app.green, () => app.green = false)),
          const SizedBox(width: 10),
          Expanded(child: _look(l, 'Green', Look(dark: app.dark, green: true), app.green, () => app.green = true)),
        ]),
      ]),
      Panel(title: 'Top of home screen', children: [
        const SizedBox(height: 16),
        Choice({for (final h in Head.values) h: h.word}, app.head, (h) => app.head = h),
        const SizedBox(height: 10),
        Text(switch (app.head) { Head.both => 'Search bar and moving GMP ticker', Head.search => 'Search bar only', Head.ticker => 'Moving GMP ticker only', Head.none => 'Only the app name and the buttons' }, style: txt(12, 18, color: l.dim)),
      ]),
      Panel(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6), children: [
        if (!web) Option('Daily reminder', sign: Sign.bell, more: 'Closing, allotment and listing days', first: true, toggled: app.reminds, end: Flip(app.reminds), onTap: () {
          app.reminds = !app.reminds;
          if (app.reminds) app.phone.mayRemind();
        }),
        if (!web && app.reminds)
          Option('Reminder time', sign: Sign.clock, more: 'Monday to Friday', still: true, onTap: () => _pickTime(context), end: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: l.ownSoft, borderRadius: BorderRadius.circular(18)),
            child: Text(oclock(app.remindAt), style: txt(14, 20, w: 500, color: l.ownInk)),
          )),
        if (!web) Option('New IPO and allotment', sign: Sign.horn, more: 'A notification when it is out', toggled: app.news, end: Flip(app.news), onTap: () {
          app.news = !app.news;
          if (app.news) app.phone.mayRemind();
        }),
        if (!web)
          const _Update()
        else if (defaultTargetPlatform == TargetPlatform.android)
          Option('Get the Android app', sign: Sign.down, more: 'Adds reminders and one-tap allotment check', first: true, onTap: () => launchUrl(Updates.page)),
        Option('Saved PANs', sign: Sign.id, first: web && defaultTargetPlatform != TargetPlatform.android, more: people == 0 ? 'For checking allotment' : '$people saved ${web ? 'in this browser' : 'on this phone'}', onTap: () => openPans(context)),
        if (!web) Option(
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
        if (app.owner) Option('Admin panel', sign: Sign.spark, more: 'Codes for Ask AI', onTap: () => openAdmin(context)),
        if (!app.owner && app.code != null) Option('Ask AI', sign: Sign.spark, more: 'On, with your code', onTap: () => openCode(context)),
        Option('How it works', sign: Sign.info, more: 'Ratings, I’ve applied and the bell', onTap: () => openRules(context)),
        Option('Share IPO Flag', sign: Sign.share, onTap: () => share(context, 'IPO Flag\n$site', about: 'IPO Flag')),
      ]),
      Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Column(children: [
          CodeDoor(
            child: Container(
              width: 64,
              height: 64,
              foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: l.line)),
              child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset('assets/icon.png', excludeFromSemantics: true, filterQuality: FilterQuality.medium)),
            ),
          ),
          const SizedBox(height: 10),
          Text('IPO Flag', style: txt(16, 20, w: 500, color: l.ink)),
          const SizedBox(height: 2),
          Text('Figures updated ${stamp(app.figures!.at)}', style: txt(12, 20, color: l.dim)),
        ]),
      ),
    ]);
  }

  /// A clock to pick the time of the reminders on.
  static Future<void> _pickTime(BuildContext context) async {
    final app = AppScope.of(context, listen: false), l = Look.of(context, listen: false), was = app.remindAt.split(':').map(int.parse).toList();
    WidgetStateColor when(Color on, Color off) => WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? on : off);
    final button = ButtonStyle(foregroundColor: WidgetStatePropertyAll(l.own), textStyle: WidgetStatePropertyAll(txt(14, 20, w: 500)));
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: was[0], minute: was[1]),
      initialEntryMode: TimePickerEntryMode.dialOnly,
      helpText: 'Reminder time, up to 4 pm',
      confirmText: 'Set',
      cancelText: 'Cancel',
      barrierColor: const Color(0x73000000),
      builder: (context, child) => MediaQuery(
        // Like all other times in the app, and those of the exchanges
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
        child: Theme(
          data: Theme.of(context).copyWith(
            timePickerTheme: TimePickerThemeData(
              backgroundColor: l.card,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              helpTextStyle: txt(14, 20, w: 500, color: l.mid),
              hourMinuteColor: when(l.ownSoft, l.soft),
              hourMinuteTextColor: when(l.ownInk, l.ink),
              hourMinuteShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              hourMinuteTextStyle: txt(44, 52, w: 500),
              dayPeriodColor: when(l.ownSoft, Colors.transparent),
              dayPeriodTextColor: when(l.ownInk, l.mid),
              dayPeriodTextStyle: txt(14, 20, w: 500),
              dayPeriodBorderSide: BorderSide(color: l.line),
              dayPeriodShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              dialBackgroundColor: l.soft,
              dialHandColor: l.own,
              dialTextColor: when(l.onOwn, l.ink),
              dialTextStyle: txt(16, 24, w: 500),
              cancelButtonStyle: button,
              confirmButtonStyle: button,
            ),
          ),
          child: child!,
        ),
      ),
    );
    if (t == null || !context.mounted) return;
    final at = '${'${t.hour}'.padLeft(2, '0')}:${'${t.minute}'.padLeft(2, '0')}';
    if (at.compareTo(AppState.lastReminder) > 0) return say(context, 'Bidding closes at 5 pm. Choose a time up to 4 pm, so that you can still apply.');
    app.remindAt = at;
    app.phone.mayRemind();
    say(context, 'Reminders now come at ${oclock(at)}, Monday to Friday.');
  }

  /// One of the two looks, with a small picture of the app in it.
  Widget _look(Look l, String name, Look its, bool on, VoidCallback tap) => Semantics(
        button: true,
        checked: on,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          onTap: tap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 9),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? l.own : l.line, width: 2)),
            child: Column(children: [
              Container(
                height: 58,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: its.bg, borderRadius: BorderRadius.circular(9)),
                foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(9), border: Border.all(color: l.line)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    height: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(color: its.top, border: its.topLine),
                    child: Container(width: 30, height: 5, decoration: BoxDecoration(color: its.onTop, borderRadius: BorderRadius.circular(3))),
                  ),
                  for (final part in const [.7, .45])
                    Container(
                      height: 11,
                      margin: const EdgeInsets.fromLTRB(8, 5, 8, 0),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(color: its.card, borderRadius: BorderRadius.circular(4)),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: part,
                        child: Center(child: Container(height: 3, decoration: BoxDecoration(color: its.track, borderRadius: BorderRadius.circular(2)))),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 8),
              Text(name, maxLines: 1, style: txt(14, 20, w: 500, color: on ? l.ink : l.mid)),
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
    final u = UpdateScope.of(context), l = Look.of(context), wait = u.looking || u.busy;
    final tap = u.step == Stand.newest ? u.check : u.busy ? null : u.start;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Option(
        'App update',
        still: true,
        sign: Sign.down,
        more: switch (u.step) {
          Stand.newest => u.said.isEmpty ? 'Version ${u.mine}, the newest' : 'Version ${u.mine}. ${u.said}',
          Stand.waiting => 'Version ${u.name} is ready',
          Stand.asking => 'Turn on “Allow from this source”, then come back',
          Stand.fetching => 'Downloading, ${(u.part * 100).floor()}%',
          Stand.installing => 'Installing. The app closes for a moment',
          Stand.fetched => 'Downloaded. Tap Install to finish',
          Stand.stuck => u.trouble,
        },
        onTap: tap,
        // The button keeps its place while the ring turns, so that nothing in the row moves.
        end: Stack(alignment: Alignment.center, children: [
          Visibility.maintain(
            visible: !wait,
            child: Material(
              color: u.there ? l.own : l.ownSoft,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: wait ? null : tap,
                excludeFromSemantics: true,
                highlightColor: l.press,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 36),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  child: Text(
                    switch (u.step) { Stand.newest => 'Check', Stand.fetched => 'Install', Stand.stuck => 'Try again', _ => 'Update' },
                    style: txt(14, 20, w: 500, color: u.there ? l.onOwn : l.ownInk),
                  ),
                ),
              ),
            ),
          ),
          if (wait) SizedBox.square(dimension: 24, child: CircularProgressIndicator(value: u.step == Stand.fetching ? u.part : null, strokeWidth: 3, color: l.own, backgroundColor: l.line)),
        ]),
      ),
      if (u.there && u.tried && !u.busy)
        Option('Didn’t work?', sign: Sign.down, more: 'Get it in your browser instead', onTap: () => launchUrl(Updates.page, mode: LaunchMode.externalApplication)),
    ]);
  }
}
