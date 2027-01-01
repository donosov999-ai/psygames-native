import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'plan.dart';

/// Уведомление, готовое к показу. [open] — куда ведёт нажатие, понимает приложение.
typedef PhoneReminder = ({
  int id,
  DateTime at,
  String title,
  String body,
  String open,
});

/// Телефон. В пробах подменяется.
abstract class ReminderPhone {
  /// Системный вопрос; `true` — человек разрешил.
  Future<bool> ask();
  Future<bool> allowed();

  /// Чтобы в телефоне остались ровно эти уведомления.
  Future<void> replace(List<PhoneReminder> all);

  /// Что открыть, если приложение запустили нажатием на уведомление.
  Future<String?> launchedWith();

  /// Нажали на уведомление, пока приложение живо.
  set onOpen(void Function(String open) open);
}

/// Уведомления iPhone и Android. Без звука и без точных будильников: минута здесь не важна,
/// а лишнее разрешение пугает.
class SystemReminderPhone implements ReminderPhone {
  SystemReminderPhone({required this.androidIcon, required this.channelName});

  static bool get supported =>
      !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  /// Одноцветный рисунок из `res/drawable`: цветную иконку Android покажет белым квадратом.
  final String androidIcon;

  /// Имя канала в настройках Android — на языке приложения.
  final String Function() channelName;

  final _plugin = FlutterLocalNotificationsPlugin();
  void Function(String open)? _open;
  Future<void>? _ready;

  @override
  set onOpen(void Function(String open) open) => _open = open;

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();
  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> _init() => _ready ??= () async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: InitializationSettings(
        android: AndroidInitializationSettings(androidIcon),
        iOS: const DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (tap) {
        if (reminderOpen(tap.payload) case final open?) _open?.call(open);
      },
    );
  }();

  @override
  Future<bool> ask() async {
    await _init();
    return await (_ios?.requestPermissions(alert: true) ??
            _android?.requestNotificationsPermission()) ??
        false;
  }

  @override
  Future<bool> allowed() async {
    await _init();
    if (_ios case final ios?) {
      return (await ios.checkPermissions())?.isEnabled ?? false;
    }
    return await _android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<String?> launchedWith() async {
    await _init();
    final launch = await _plugin.getNotificationAppLaunchDetails();
    return launch?.didNotificationLaunchApp == true
        ? reminderOpen(launch!.notificationResponse?.payload)
        : null;
  }

  @override
  Future<void> replace(List<PhoneReminder> all) async {
    await _init();
    // Пояс берём каждый раз: после перелёта 09:00 остаётся местным.
    final name = (await FlutterTimezone.getLocalTimezone()).identifier;
    final zone = tz.getLocation(name);
    final want = [for (final item in all) plannedOf(item, name)];
    final diff = planDiff([
      for (final item in await _plugin.pendingNotificationRequests())
        (
          id: item.id,
          title: item.title ?? '',
          body: item.body ?? '',
          mark: item.payload ?? '',
        ),
    ], want);
    // Сначала поставить ближайшее, потом снимать лишнее: экран могут погасить в любой миг.
    for (final index in diff.add) {
      final (item, mark) = (all[index], want[index].mark);
      await _plugin.zonedSchedule(
        id: item.id,
        title: item.title,
        body: item.body,
        payload: mark,
        scheduledDate: tz.TZDateTime(
          zone,
          item.at.year,
          item.at.month,
          item.at.day,
          item.at.hour,
          item.at.minute,
        ),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'reminders',
            channelName(),
            playSound: false,
            enableVibration: false,
          ),
          iOS: const DarwinNotificationDetails(presentSound: false),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
    for (final id in diff.cancel) {
      await _plugin.cancel(id: id);
    }
    // Приложение открыто — показанные напоминания больше не нужны.
    final keep = {for (final item in all) item.id};
    for (final item in await _plugin.getActiveNotifications()) {
      if (item.id case final id? when !keep.contains(id)) {
        await _plugin.cancel(id: id);
      }
    }
  }
}

Planned plannedOf(PhoneReminder item, String zone) => (
  id: item.id,
  title: item.title,
  body: item.body,
  mark: jsonEncode({
    'open': item.open,
    'at': item.at.toIso8601String(),
    'zone': zone,
  }),
);

/// Адрес из нажатого уведомления.
String? reminderOpen(String? mark) {
  try {
    final open = (jsonDecode(mark ?? '') as Map)['open'];
    return open is String && open.isNotEmpty ? open : null;
  } catch (_) {
    return null;
  }
}
