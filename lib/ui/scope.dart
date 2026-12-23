import 'package:flutter/widgets.dart';

import '../app/backup.dart';
import '../app/checker.dart';
import '../app/logos.dart';
import '../app/state.dart';
import '../app/updates.dart';

/// Hands the state of the app down to every screen. A screen that asks for it is drawn again when it changes.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState app, required super.child}) : super(notifier: app);
  static AppState of(BuildContext c, {bool listen = true}) =>
      (listen ? c.dependOnInheritedWidgetOfExactType<AppScope>() : c.getInheritedWidgetOfExactType<AppScope>())!.notifier!;
}

class LogoScope extends InheritedWidget {
  const LogoScope({super.key, required this.logos, required super.child});
  final Logos logos;
  static Logos of(BuildContext c) => c.getInheritedWidgetOfExactType<LogoScope>()!.logos;
  @override
  bool updateShouldNotify(LogoScope old) => false;
}

class CheckerScope extends InheritedNotifier<Checker> {
  const CheckerScope({super.key, required Checker checker, required super.child}) : super(notifier: checker);
  static Checker of(BuildContext c, {bool listen = true}) =>
      (listen ? c.dependOnInheritedWidgetOfExactType<CheckerScope>() : c.getInheritedWidgetOfExactType<CheckerScope>())!.notifier!;
}

class BackupScope extends InheritedNotifier<Backup> {
  const BackupScope({super.key, required Backup backup, required super.child}) : super(notifier: backup);
  static Backup of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<BackupScope>()!.notifier!;
}

class UpdateScope extends InheritedNotifier<Updates> {
  const UpdateScope({super.key, required Updates updates, required super.child}) : super(notifier: updates);
  static Updates of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<UpdateScope>()!.notifier!;
}
