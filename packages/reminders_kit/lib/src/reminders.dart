import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

import 'phone.dart';
import 'plan.dart';

/// Слова и адрес одного напоминания. Личного здесь быть не должно: это видно на
/// заблокированном экране.
typedef ReminderText = ({String title, String body, String open});

/// Что модулю нужно знать о приложении.
abstract class ReminderSource {
  /// Ежедневное занятие сегодня уже сделано.
  bool doneOn(DateTime day);

  /// Слова ежедневного напоминания для этого времени.
  ReminderText daily(DateTime at);

  /// Последнее занятие и куда позвать после перерыва; `null` — звать некуда.
  Future<({DateTime last, ReminderText text})?> comeback();

  /// Память приложения.
  String? read(String key);
  Future<void> write(String key, String value);
}

class Reminders {
  Reminders(
    this.source,
    this.phone, {
    this.clock = DateTime.now,
    this.keyPrefix = '',
    this.ahead = remindersAhead,
    this.defaults = const ReminderPrefs(comeback: true),
  }) {
    phone.onOpen = (open) => opened.value = open;
  }

  final ReminderSource source;
  final ReminderPhone phone;
  final DateTime Function() clock;
  final String keyPrefix;

  /// Запас напоминаний на дни вперёд, см. [planReminders].
  final int ahead;

  /// Что включено, пока человек сам не выбрал (Денис 02.01.2027: напоминания возвращают в игру,
  /// поэтому включены у всех). Выключил сам — его выбор сохранён и главнее.
  final ReminderPrefs defaults;

  String get _prefsKey => '${keyPrefix}reminders_v1';
  String get _askedKey => '${keyPrefix}reminders_asked_v1';

  /// Что уже поставлено: по нему видно, было ли уведомление сегодня.
  String get _planKey => '${keyPrefix}reminders_plan_v1';

  /// Адрес из нажатого уведомления; приложение открывает его и ставит `null`.
  final opened = ValueNotifier<String?>(null);

  AppLifecycleListener? _life;
  bool _again = false;
  Future<void>? _running;

  ReminderPrefs get prefs {
    final saved = _json(_prefsKey);
    return saved is Map ? ReminderPrefs.fromJson(saved) : defaults;
  }

  /// Телефон уже спрашивал разрешение: второй раз сами не просим.
  bool get asked => source.read(_askedKey) == '1';

  /// Один раз при запуске. Разрешения здесь не просим: человек ещё не знает, зачем оно.
  Future<void> start() async {
    _life ??= AppLifecycleListener(
      onResume: () => unawaited(refresh()),
      onHide: () => unawaited(refresh()),
    );
    if (!prefs.on) return;
    try {
      opened.value = await phone.launchedWith() ?? opened.value;
    } catch (_) {
      // Без уведомлений приложение работает как прежде.
    }
    await refresh();
  }

  /// Спросить разрешение самим — один раз за всё время. Зовёт приложение, когда человек вернулся
  /// из первой игры или урока, и раздел настроек. Возвращает, разрешены ли уведомления.
  /// Человек выключил всё сам — не спрашиваем и не отмечаем: включит, тогда и спросим.
  Future<bool> askOnce() async {
    final ok = await allowed();
    if (!prefs.on) return ok;
    if (ok) {
      if (!asked) await source.write(_askedKey, '1');
      return true;
    }
    if (asked || !await _ask()) return false;
    await refresh();
    return true;
  }

  /// Сохранить выбор. Включил — система спросит разрешение; отказ ничего не включает.
  /// Выключить можно всегда. Возвращает, разрешены ли уведомления.
  Future<bool> save(ReminderPrefs next) async {
    final now = prefs;
    final more = next.daily && !now.daily || next.comeback && !now.comeback;
    final less = now.daily && !next.daily || now.comeback && !next.comeback;
    var ok = await allowed();
    if (!ok && next.on) ok = await _ask();
    if (!ok && next.on && (more || !less)) return false;
    await source.write(_prefsKey, jsonEncode(next.toJson()));
    await refresh();
    return ok || !next.on;
  }

  /// Разрешение могли отобрать в настройках телефона.
  Future<bool> allowed() async {
    try {
      return await phone.allowed();
    } catch (_) {
      return false;
    }
  }

  Future<bool> _ask() async {
    await source.write(_askedKey, '1');
    try {
      return await phone.ask();
    } catch (_) {
      return false;
    }
  }

  /// Пересчитать план: вызовы подряд схлопываются в один лишний проход.
  Future<void> refresh() {
    _again = true;
    return _running ??= () async {
      try {
        while (_again) {
          _again = false;
          await _replan();
        }
      } catch (_) {
        // Сбой уведомлений не мешает приложению; следующий вход попробует снова.
      } finally {
        _running = null;
      }
    }();
  }

  Future<void> _replan() async {
    final now = clock();
    final saved = prefs;
    final before = _planned();
    if (!saved.on && before.isEmpty) return;
    // Без разрешения ставить нечего, а записанный план занял бы эти дни зря.
    if (saved.on && !await allowed()) return;
    final back = saved.comeback ? await source.comeback() : null;
    final plan = planReminders(
      now: now,
      prefs: saved,
      doneToday: source.doneOn(now),
      planned: before,
      lastActive: back?.last,
      ahead: ahead,
    );
    await phone.replace([
      for (final item in plan)
        _phone(item, item.comeback ? back!.text : source.daily(item.at)),
    ]);
    final month = now.subtract(const Duration(days: 30));
    await source.write(
      _planKey,
      jsonEncode([
        for (final item in [
          ...before.where(
            (item) => !item.at.isAfter(now) && item.at.isAfter(month),
          ),
          ...plan,
        ])
          [item.at.millisecondsSinceEpoch, item.comeback],
      ]),
    );
  }

  /// Номер — это день: второе уведомление на тот же день заменит первое, а не добавится.
  PhoneReminder _phone(Reminder item, ReminderText text) => (
    id: item.at.year % 100 * 10000 + item.at.month * 100 + item.at.day,
    at: item.at,
    title: text.title,
    body: text.body,
    open: text.open,
  );

  List<Reminder> _planned() {
    final saved = _json(_planKey);
    return [
      if (saved is List)
        for (final row in saved)
          if (row is List && row.length == 2 && row[0] is int)
            (
              at: DateTime.fromMillisecondsSinceEpoch(row[0] as int),
              comeback: row[1] == true,
            ),
    ];
  }

  Object? _json(String key) {
    try {
      return jsonDecode(source.read(key) ?? 'null');
    } catch (_) {
      return null;
    }
  }
}
