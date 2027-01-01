import 'package:flutter_test/flutter_test.dart';
import 'package:reminders_kit/reminders_kit.dart';

/// Каждое «не надоедать» — отдельной пробой.
void main() {
  const both = ReminderPrefs(daily: true, hour: 9, comeback: true);
  final noon = DateTime(2027, 1, 5, 12);

  group('план', () {
    test('ничего не включено — ничего не приходит', () {
      expect(
        planReminders(now: noon, prefs: const ReminderPrefs(), doneToday: false, lastActive: noon),
        isEmpty,
      );
    });

    test('не больше одного в день, что бы ни было включено', () {
      // Год случайных занятий, настроек и входов: считаем показанное по дням.
      for (var seed = 0; seed < 60; seed++) {
        var prefs = ReminderPrefs(
          daily: seed % 3 != 0,
          hour: 6 + seed % 18,
          comeback: seed % 4 != 1,
        );
        final on = prefs.on;
        var now = DateTime(2027, 1, 1, 8);
        var plan = <Reminder>[];
        var last = now;
        final byDay = <String, int>{};
        for (var visit = 0; visit < 60; visit++) {
          final away = Duration(minutes: 37 + (visit * 97 + seed * 311) % 4300);
          final next = now.add(away);
          for (final item in plan) {
            if (item.at.isAfter(now) && !item.at.isAfter(next)) {
              byDay.update('${item.at.year}-${item.at.month}-${item.at.day}', (n) => n + 1, ifAbsent: () => 1);
            }
          }
          now = next;
          if ((visit + seed) % 3 == 0) last = now;
          // Передвинул час на попозже в тот же день — второго всё равно быть не должно.
          if (on && visit % 4 == 0) prefs = prefs.copyWith(hour: (now.hour + 1).clamp(6, 23));
          final shown = plan.where((item) => !item.at.isAfter(now)).toList();
          plan = [
            ...shown,
            ...planReminders(
              now: now, prefs: prefs, planned: shown, lastActive: last,
              doneToday: (visit + seed) % 5 == 0,
            ),
          ];
        }
        expect(byDay.values.every((n) => n == 1), isTrue, reason: 'настройки $seed: $byDay');
        expect(byDay.isNotEmpty, on, reason: 'настройки $seed: за всё время ничего не пришло');
      }
    });

    test('три подряд не открыл — дальше тишина', () {
      final plan = planReminders(now: noon, prefs: both, doneToday: false, lastActive: noon);
      expect(plan, hasLength(3));
    });

    test('приложение может поставить запас больше, но всё равно по одному в день', () {
      final plan = planReminders(
        now: noon, prefs: both, doneToday: false, lastActive: noon, ahead: 30,
      );
      expect(plan, hasLength(30));
      expect({for (final item in plan) (item.at.month, item.at.day)}, hasLength(30));
    });

    test('занятие сегодня сделано — сегодня о нём не напоминаем', () {
      const evening = ReminderPrefs(daily: true, hour: 19);
      DateTime first(bool done) =>
          planReminders(now: noon, prefs: evening, doneToday: done).first.at;
      expect(first(false), DateTime(2027, 1, 5, 19));
      expect(first(true), DateTime(2027, 1, 6, 19));
    });

    test('«Продолжим?» — через сутки тишины и один раз за перерыв', () {
      const prefs = ReminderPrefs(comeback: true);
      final plan = planReminders(now: noon, prefs: prefs, doneToday: false, lastActive: noon);
      expect(plan, [(at: noon.add(const Duration(hours: 24)), comeback: true)]);
      final later = planReminders(
        now: noon.add(const Duration(days: 2)), prefs: prefs, doneToday: false,
        planned: plan, lastActive: noon,
      );
      expect(later, isEmpty, reason: 'уже звали');
      // Сменил настройки в том же перерыве — второй раз всё равно не зовём.
      final changed = planReminders(
        now: noon.add(const Duration(hours: 25)), prefs: both, doneToday: false,
        planned: plan, lastActive: noon,
      );
      expect(changed.any((item) => item.comeback), isFalse);
      // Зашёл на следующий день и не сыграл: сутки тишины идут от этого захода.
      final visit = noon.add(const Duration(hours: 20));
      final moved = planReminders(
        now: visit, prefs: prefs, doneToday: false, planned: plan, lastActive: noon,
      );
      expect(moved.single.at, DateTime(2027, 1, 7, 10), reason: 'не раньше суток и не ночью');
      // Сыграл снова — новый перерыв.
      final played = noon.add(const Duration(days: 3));
      final next = planReminders(
        now: played, prefs: prefs, doneToday: false, planned: plan, lastActive: played,
      );
      expect(next.single.at, played.add(const Duration(hours: 24)));
    });

    test('ночью не зовём', () {
      for (var hour = 0; hour < 24; hour++) {
        final last = DateTime(2027, 1, 5, hour, 40);
        final at = comebackAt(last, const ReminderPrefs(comeback: true));
        expect(at.hour, inInclusiveRange(10, 20), reason: 'играл в $hour:40');
        expect(at.difference(last), greaterThanOrEqualTo(const Duration(hours: 24)));
      }
    });

    test('обе включены: зов приходит в выбранный час и вместо ежедневного', () {
      final plan = planReminders(
        now: noon, prefs: both, doneToday: false, lastActive: noon,
      );
      expect(plan.map((item) => (item.at.day, item.at.hour, item.comeback)), [
        (6, 9, false),
        (7, 9, true),
        (8, 9, false),
      ]);
    });
  });

  group('разница', () {
    Planned at(int id, [String body = 'a', String mark = 'm']) =>
        (id: id, title: 't', body: body, mark: mark);

    test('то же самое — телефон не трогаем', () {
      final diff = planDiff([at(1), at(2)], [at(1), at(2)]);
      expect(diff.cancel, isEmpty);
      expect(diff.add, isEmpty);
    });

    test('снимаем лишнее, меняем слова и время, ближайшее первым', () {
      final diff = planDiff(
        [at(1), at(2), at(3)],
        [at(2, 'другой язык'), at(3, 'a', 'другой пояс'), at(4)],
      );
      expect(diff.cancel, [1]);
      expect(diff.add, [0, 1, 2]);
    });

    test('адрес переживает дорогу через телефон', () {
      final sent = plannedOf((
        id: 1, at: noon, title: 't', body: 'b', open: '/games/sudoku?mode=junior',
      ), 'Asia/Yekaterinburg');
      expect(reminderOpen(sent.mark), '/games/sudoku?mode=junior');
      expect(reminderOpen('мусор'), isNull);
      expect(reminderOpen(null), isNull);
    });
  });
}
