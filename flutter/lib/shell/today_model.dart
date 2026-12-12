import 'sessions.dart';

/// «СЕГОДНЯ» — ТРИ ЗАДАЧИ ДНЯ, ИТОГ И «ЧТО ЗАВТРА» (чек-лист тренажёров 07.12.2026, пункт 3).
///
/// Состав — по навыкам, как ежедневная подборка у тренажёров рынка: внимание (Шульте ↔ Викиум),
/// память (N-back, Корси ↔ Lumosity, BrainHQ), счёт («Счётный спринт» ↔ Brain Training), пространство
/// (вращение ↔ NeuroNation), торможение (Струп ↔ Left vs Right), гибкость (переключение ↔ Peak).
///
/// Правила:
///  * три задачи дня — из ТРЁХ РАЗНЫХ навыков;
///  * соседние дни не повторяют навык: день i берёт навыки i, i+2, i+4 по кругу из шести, так что
///    чётные и нечётные дни делят шесть навыков пополам;
///  * игра внутри навыка сменяется раз в два дня — подборка не застывает;
///  * состав зависит ТОЛЬКО от календарной даты устройства: тот же день — те же три игры при любом
///    числе открытий, а завтрашние известны сегодня («что завтра»).
///
/// Отметка «сделано» — партия этой игры с сегодняшней датой в журнале `psygames_sessions`. Своего
/// хранилища у экрана нет: правда одна, и партия, сыгранная мимо «Сегодня», тоже засчитывается.

/// `skillKey` — подпись навыка из `assets/catalog.json` той же игры (проба сверяет), группа круга — строка списка.
typedef TodayGame = ({String id, String route, String nameKey, String skillKey});

/// Навыки по порядку круга; внутри — игры навыка. `id` = `game_type` партии и id каталога.
const List<List<TodayGame>> todaySkills = [
  [
    (id: 'schulte_table', route: '/games/schulte', nameKey: 'schulteTable', skillKey: 'skillAttention'),
    (id: 'visual_search', route: '/games/visual-search', nameKey: 'visualSearch', skillKey: 'skillFocus'),
  ],
  [
    (id: 'n_back', route: '/games/n-back', nameKey: 'nBack', skillKey: 'skillWorkingMemory'),
    (id: 'corsi', route: '/games/corsi', nameKey: 'corsi', skillKey: 'skillVisualMemory'),
    (id: 'memory_matrix', route: '/games/memory-matrix', nameKey: 'memoryMatrix', skillKey: 'skillVisualMemory'),
  ],
  [
    (id: 'math_sprint', route: '/games/math-sprint', nameKey: 'mathSprint', skillKey: 'skillMath'),
    (id: 'quick_count', route: '/games/quick-count', nameKey: 'quickCount', skillKey: 'skillVisualMemory'),
  ],
  [
    (id: 'mental_rotation', route: '/games/mental-rotation', nameKey: 'mentalRotation', skillKey: 'skillSpatial'),
  ],
  [
    (id: 'stroop', route: '/games/stroop', nameKey: 'stroop', skillKey: 'skillInhibition'),
    (id: 'flanker', route: '/games/flanker', nameKey: 'flanker', skillKey: 'skillInhibition'),
  ],
  [
    (id: 'switching_task', route: '/games/switching-task', nameKey: 'switchingTask', skillKey: 'skillSwitching'),
  ],
];

/// Номер календарного дня устройства (не UTC: «сегодня» человека кончается в его полночь).
int dayIndex(DateTime local) => DateTime.utc(local.year, local.month, local.day).millisecondsSinceEpoch ~/ 86400000;

/// Три игры дня `day`.
List<TodayGame> todayGames(int day) {
  final n = todaySkills.length;
  return [
    for (final k in [0, 2, 4]) _pick(todaySkills[(day + k) % n], day),
  ];
}

TodayGame _pick(List<TodayGame> skill, int day) => skill[(day ~/ 2) % skill.length];

String _dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Задача дня с результатом: сыграна ли сегодня и очки — сегодняшние лучшие против последней прежней партии.
typedef TodayTask = ({TodayGame game, bool done, double? before, double? today});

List<TodayTask> todayTasks(List<Session> sessions, DateTime now) {
  final key = _dayKey(now);
  return [
    for (final g in todayGames(dayIndex(now))) _task(g, sessions, key),
  ];
}

TodayTask _task(TodayGame g, List<Session> sessions, String todayKey) {
  var done = false;
  double? today, before;
  var beforeAt = double.negativeInfinity;
  for (final s in sessions) {
    if (s['game_type'] != g.id) continue;
    final t = jsDateParse(s['timestamp']);
    if (!t.isFinite) continue;
    final key = _dayKey(DateTime.fromMillisecondsSinceEpoch(t.toInt()));
    final score = s['score'] is num ? (s['score']! as num).toDouble() : null;
    if (key == todayKey) {
      done = true;
      if (score != null && (today == null || score > today)) today = score;
    } else if (key.compareTo(todayKey) < 0 && t > beforeAt) {
      beforeAt = t;
      before = score;
    }
  }
  return (game: g, done: done, before: before, today: today);
}
