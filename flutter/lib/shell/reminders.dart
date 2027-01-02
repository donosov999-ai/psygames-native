import 'dart:convert';

import 'package:reminders_kit/reminders_kit.dart';

import 'catalog.dart';
import 'home_inputs.dart' show slotForHour;
import 'l10n.dart';
import 'recent_plays.dart';
import 'shared_state.dart';

export 'package:reminders_kit/reminders_kit.dart';

/// Вкладка зарядки — куда ведёт её напоминание.
const remindersWorkoutRoute = '/warmup-picker';

/// Напоминания PsyGames: зарядка в свой час и «Продолжим?» после суток без игр.
/// Правила («не больше одного в день» и другие) — в общем модуле `packages/reminders_kit`.
class PsyGamesReminders implements ReminderSource {
  PsyGamesReminders(this.state);

  /// Есть только на телефоне; `null` — в настройках раздела нет.
  static Reminders? instance;

  static Reminders open(
    SharedState state, {
    ReminderPhone? phone,
    DateTime Function() clock = DateTime.now,
  }) => Reminders(
    PsyGamesReminders(state),
    phone ??
        SystemReminderPhone(
          androidIcon: 'ic_reminder',
          channelName: () => L.t('label_reminders'),
        ),
    clock: clock,
    keyPrefix: SharedState.prefix,
  );

  final SharedState state;

  /// Человек вернулся из игры и ему уже есть что продолжить: спросить разрешение телефона.
  /// Один раз за всё время — дальше [Reminders.asked] молчит.
  static Future<void> askAfterGame() async {
    final reminders = instance;
    if (reminders == null || reminders.asked || !reminders.prefs.on) return;
    if (await reminders.source.comeback() == null) return;
    await reminders.askOnce();
  }

  @override
  String? read(String key) => state.get(key);

  @override
  Future<void> write(String key, String value) => state.set(key, value);

  /// Зарядка за этот день — по той же истории, что и серия на Главной.
  @override
  bool doneOn(DateTime day) {
    try {
      final history =
          jsonDecode(state.get('psygames_warmup_history') ?? '[]') as List;
      return history.any((row) {
        if (row is! Map || row['completed'] != true) return false;
        final date = '${row['date']}'.split('-').map(int.tryParse).toList();
        return date.length == 3 &&
            date[0] == day.year &&
            date[1] == day.month &&
            date[2] == day.day;
      });
    } catch (_) {
      return false;
    }
  }

  @override
  ReminderText daily(DateTime at) {
    final slot = slotForHour(at.hour);
    final name = '${slot[0].toUpperCase()}${slot.substring(1)}';
    return (
      title: L.t('workoutHero$name'),
      body: L.t('slot${name}Desc'),
      open: remindersWorkoutRoute,
    );
  }

  @override
  Future<({DateTime last, ReminderText text})?> comeback() async {
    final back = RecentPlays.read(state, await Catalog.load()).comeback;
    if (back == null) return null;
    return (
      last: back.last,
      text: (
        title: back.entry.name,
        body: L.t('remindBackBody'),
        open: back.entry.route,
      ),
    );
  }
}
