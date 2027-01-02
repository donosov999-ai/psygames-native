/// Сколько ближайших напоминаний ставим, если приложение не просит иначе. Не открыл его
/// три раза подряд — дальше тишина до следующего входа, отдельный счётчик не нужен.
const remindersAhead = 3;

/// Столько тишины до «Продолжим?».
const comebackSilence = Duration(hours: 24);

/// Выбор человека. Что включено до его выбора, говорит приложение: `Reminders.defaults`.
class ReminderPrefs {
  const ReminderPrefs({this.daily = false, this.hour = 9, this.comeback = false});

  /// Часы на выбор: ночью не напоминаем.
  static const firstHour = 6;
  static const lastHour = 23;

  factory ReminderPrefs.fromJson(Object? raw) {
    final saved = raw is Map ? raw : const {};
    final hour = saved['hour'];
    return ReminderPrefs(
      daily: saved['daily'] == true,
      hour: hour is int ? hour.clamp(firstHour, lastHour) : 9,
      comeback: saved['comeback'] == true,
    );
  }

  /// Ежедневное занятие в выбранный час.
  final bool daily;
  final int hour;

  /// Позвать один раз после перерыва.
  final bool comeback;

  bool get on => daily || comeback;

  Map<String, Object> toJson() => {
    'daily': daily,
    'hour': hour,
    'comeback': comeback,
  };

  ReminderPrefs copyWith({bool? daily, int? hour, bool? comeback}) =>
      ReminderPrefs(
        daily: daily ?? this.daily,
        hour: hour ?? this.hour,
        comeback: comeback ?? this.comeback,
      );
}

typedef Reminder = ({DateTime at, bool comeback});

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Когда позвать после перерыва: не раньше суток тишины и не ночью. Включено ежедневное —
/// в его час: человек сам его выбрал.
DateTime comebackAt(DateTime left, ReminderPrefs prefs) {
  final earliest = left.add(comebackSilence);
  DateTime at(int days, int hour) =>
      DateTime(earliest.year, earliest.month, earliest.day + days, hour);
  if (prefs.daily) {
    final today = at(0, prefs.hour);
    return today.isBefore(earliest) ? at(1, prefs.hour) : today;
  }
  if (earliest.hour < 10) return at(0, 10);
  return earliest.hour < 20 ? earliest : at(1, 10);
}

/// План на ближайшие дни: не больше одного напоминания в день на всё приложение.
///
/// [planned] — поставленное раньше: сработавшее сегодня занимает этот день, сработавшее
/// «Продолжим?» — весь перерыв. [doneToday] — ежедневное сегодня уже сделано.
/// [lastActive] — последнее занятие; `null` — звать некуда.
///
/// План считается, когда приложение открыто или закрывается, поэтому сутки тишины идут
/// от [now]: зашёл посмотреть и не сыграл — сегодня уже не зовём.
///
/// [ahead] — запас. Больше трёх нужно там, где человек сам поставил час приёма и пропуск
/// важнее назойливости; iPhone хранит не больше 64 уведомлений.
List<Reminder> planReminders({
  required DateTime now,
  required ReminderPrefs prefs,
  required bool doneToday,
  Iterable<Reminder> planned = const [],
  DateTime? lastActive,
  int ahead = remindersAhead,
}) {
  assert(ahead > 0 && ahead <= 64);
  final shown = [
    for (final item in planned)
      if (!item.at.isAfter(now)) item,
  ];
  final called =
      lastActive != null &&
      shown.any((item) => item.comeback && item.at.isAfter(lastActive));
  final back = !prefs.comeback || lastActive == null || called
      ? null
      : comebackAt(now, prefs);
  final out = <Reminder>[];
  for (var n = 0; n < ahead + 14 && out.length < ahead; n++) {
    final day = DateTime(now.year, now.month, now.day + n);
    if (n == 0 && shown.any((item) => _sameDay(item.at, now))) continue;
    if (back != null && _sameDay(back, day) && back.isAfter(now)) {
      out.add((at: back, comeback: true));
      continue;
    }
    final at = DateTime(day.year, day.month, day.day, prefs.hour);
    if (prefs.daily && at.isAfter(now) && !(n == 0 && doneToday)) {
      out.add((at: at, comeback: false));
    }
  }
  return out;
}

/// Одно уведомление в телефоне. [mark] — время, пояс и адрес: по нему видно, что
/// поставленное раньше уже не то.
typedef Planned = ({int id, String title, String body, String mark});

/// Что снять и что поставить, чтобы из [have] получилось [want]; [want] — ближайшие впереди.
///
/// Полную перестановку телефон не успевает, если сразу заблокировать экран: из полусотни
/// напоминаний вставала дюжина. Поэтому меняется только разница.
({List<int> cancel, List<int> add}) planDiff(
  List<Planned> have,
  List<Planned> want,
) {
  final now = {for (final item in have) item.id: item};
  final ids = {for (final item in want) item.id};
  return (
    cancel: [
      for (final item in have)
        if (!ids.contains(item.id)) item.id,
    ],
    add: [
      for (final (index, item) in want.indexed)
        if (now[item.id] != item) index,
    ],
  );
}
