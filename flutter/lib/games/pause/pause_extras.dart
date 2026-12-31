// Что вернулось «Дыханию» и «Гимнастике для глаз» после переезда с веба (аудит потерь
// 05.11.2026, раздел «Зарядки и серии», ~/Documents/TeamOps/psygames-design/loss-audit-20261105/warmup.md):
//
//   · [PauseAbout] — блок «Об игре»: описание и три пользы (веб `GameAbout`, задача 26165a85);
//   · [PauseResult] — итог подхода: звёзды, уровень, время, серия дней (веб `LevelCleared`,
//     задача b9517e77). Обе темы рисует [LevelResult].
//
// Тексты — ключи общего словаря, которые уже переведены на 12 языков веб-стороной.
library;

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../shell/game_about.dart';
import '../../shell/home_inputs.dart' show streakFromDayMarks;
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_state.dart';

/// Польза упражнения строкой: значок и ключ словаря.
typedef PauseBenefit = (IconData, String);

/// «День n из m» — прогресс цели-серии под итогом практики (веб `goalProgress` + `pickPraise` в
/// `LevelCleared`, задача b9517e77). Цель — `psygames_streak_goal_<профиль>` (`days`: 7, 14 или 30), серия —
/// дни подряд по меткам `psygames_earn_v1[<профиль>].days` до сегодняшнего. Строка только пока цель
/// не достигнута (`0 < n < m`): достигнутую праздновать должно окно цели, а не итог практики.
/// ⚠️ Считает метки, уже сохранённые приёмником партий: пока сегодняшняя ещё не легла, серия — по вчера.
String? streakGoalLine(SharedState state, DateTime now) {
  try {
    final pid = state.activeProfile;
    final goal = jsonDecode(state.get('${SharedState.prefix}streak_goal_$pid') ?? 'null');
    final days = goal is Map ? goal['days'] : null;
    if (days is! num || days <= 0) return null;
    final log = jsonDecode(state.get('${SharedState.prefix}earn_v1') ?? 'null');
    final mine = log is Map ? log[pid] : null;
    final marks = mine is Map && mine['days'] is List ? (mine['days'] as List).cast<Object?>() : const <Object?>[];
    final streak = streakFromDayMarks(marks, now);
    final done = streak < days ? streak : days.toInt();
    if (done <= 0 || done >= days) return null;
    return L.f('goalDayOf', {'n': '$done', 'm': '${days.toInt()}'});
  } catch (_) {
    return null; // битая запись цели или журнала — молчим, а не ломаем итог
  }
}

/// «Передышка для глаз»: на каждой десятой подряд завершённой практике — совет посмотреть вдаль
/// (веб `eyeRestTracker.tickLevelStreak`, `LevelCleared`). Счётчик один на процесс, как в вебе;
/// считает практики «Паузы» (дыхание и гимнастика), а не все игры. Отсчёта на 20 с нет: на итоге
/// «Паузы» нет автоперехода, человек сам решает, когда нажать дальше.
class EyeRestTracker {
  EyeRestTracker._();

  static const every = 10;
  static int _streak = 0;

  /// Завершена ещё одна практика; `true` — эта десятая подряд, показать передышку.
  static bool tick() {
    _streak += 1;
    return _streak % every == 0;
  }

  static void reset() => _streak = 0;
}

/// Польза дыхания — те же три пункта, что у веба (`BREATH_BENEFITS`).
const breathBenefits = <PauseBenefit>[
  (Icons.favorite_border, 'benefitBreath1'),
  (Icons.nightlight_outlined, 'benefitBreath2'),
  (Icons.monitor_heart_outlined, 'benefitBreath3'),
];

/// Польза гимнастики для глаз (`EYE_BENEFITS`).
const eyeBenefits = <PauseBenefit>[
  (Icons.visibility_outlined, 'benefitEye1'),
  (Icons.wb_sunny_outlined, 'benefitEye2'),
  (Icons.sentiment_satisfied_outlined, 'benefitEye3'),
];

/// Ключи, которые зовутся не литералом `L.t('…')`, а из списков выше, — чтобы
/// `flutter/tools/embed-l10n.mjs` положил их в словарь сборки (он видит `*Keys`).
const pauseExtrasKeys = [
  'title_about_game',
  'breathingIntroDesc',
  'eyeGymIntroDesc',
  'benefitBreath1',
  'benefitBreath2',
  'benefitBreath3',
  'benefitEye1',
  'benefitEye2',
  'benefitEye3',
];

/// «Об игре» «Дыхания» и «Гимнастики для глаз» — общий блок каркаса [GameAbout] (задача 3a365b5d)
/// с ключами проб `pause-about-*`: у практик по одному блоку на каждую, данные — списки выше.
class PauseAbout extends StatelessWidget {
  const PauseAbout({super.key, required this.descriptionKey, required this.benefits});

  final String descriptionKey;
  final List<PauseBenefit> benefits;

  @override
  Widget build(BuildContext context) => GameAbout(
    descriptionKey: descriptionKey,
    benefits: [for (final (icon, key) in benefits) GameBenefit(key, icon: icon)],
    keyPrefix: 'pause-about',
  );
}

/// Строка показателя итога.
class PauseResultStat {
  const PauseResultStat(this.icon, this.label, this.value, {this.key});

  final IconData icon;
  final String label;
  final String value;
  final Key? key;
}

/// Итог подхода «Дыхания» / «Гимнастики» / практики «Паузы».
///
/// ⚠️ ТРИ ЗВЕЗДЫ ЗА ЗАВЕРШЁННЫЙ ПОДХОД — как у веба (`stars={3}`): дыхание и гимнастику
/// нельзя сделать «хуже», их либо довели до конца, либо прекратили.
class PauseResult extends StatelessWidget {
  const PauseResult({
    super.key,
    required this.title,
    this.subtitle,
    this.stats = const [],
    this.lines = const [],
    required this.onAgain,
    required this.onHome,
    required this.onNext,
    this.rankedLadder,
    this.playedLevel,
    this.earnedStars,
  });

  final String title;
  final String? subtitle;
  final List<PauseResultStat> stats;

  /// Дополнительные строки под показателями (выполненные наборы «Паузы», приватность).
  final List<String> lines;
  final VoidCallback onAgain;
  final VoidCallback onHome;
  final VoidCallback onNext;
  final LevelLadder? rankedLadder;
  final int? playedLevel;
  final int? earnedStars;

  @override
  Widget build(BuildContext context) {
    final details = lines.isEmpty ? null : Column(mainAxisSize: MainAxisSize.min, children: [
      for (final line in lines)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(line, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        ),
    ]);
    final ladder = rankedLadder;
    final level = playedLevel;
    final stars = earnedStars;
    if (ladder != null && level != null && stars != null) {
      return LevelResult.adapt(
        LevelOutcomeAdapter(
          passed: true,
          playedLevel: level,
          earnedStars: stars,
          advanceLadder: ladder,
          auto: false,
          score: subtitle,
          details: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final s in stats)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text('${s.label}: ${s.value}', key: s.key, textAlign: TextAlign.center),
              ),
            ?details,
          ]),
          playNext: onNext,
          nextLabel: ladder.lastUnlock == null ? L.t('retry') : null,
          settings: onAgain,
        ),
        key: const Key('pause-done'),
      );
    }
    return LevelResult.adapt(
      ReportOutcomeAdapter(
        title: title,
        titleKey: const Key('game-result-title'),
        score: subtitle,
        icon: Icons.check_circle_outline_rounded,
        stats: [
          for (final s in stats) GameResultStat(icon: s.icon, label: s.label, value: s.value, key: s.key),
        ],
        details: details,
        action: GameResultAction(key: const Key('pause-again'), label: L.t('retry'), icon: Icons.replay, onTap: onAgain),
        exit: GameResultAction(key: const Key('pause-home'), label: L.t('goHome'), icon: Icons.home_outlined, onTap: onHome),
      ),
      key: const Key('pause-done'),
    );
  }
}
