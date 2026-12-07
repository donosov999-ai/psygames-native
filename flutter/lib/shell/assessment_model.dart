import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;

import 'sessions.dart';

/// ОЦЕНКА НА DART: ДОМЕНЫ И ПОВТОРНЫЙ ЗАМЕР (задача d6a60b02, вариант Б; чек-лист тренажёров 07.12.2026).
///
/// Перенос `scoreSessions` из `frontend/src/services/assessment.ts`. Нормы и настройки шагов не
/// копируются руками — их вырезает `tools/embed-stats.mjs` в `assets/stats_rules.json`
/// (`assessmentDomains`, `assessmentSteps`).
///
/// Источник — журнал партий `psygames_sessions`. Партии батареи помечены `session_tag: 'assessment'`,
/// все игры одного захода делят `warmup_id`.
///
/// 🔴 ДВА ОТЛИЧИЯ ОТ ВЕБА — НАРОЧНО (решение Дениса 07.12.2026, пункт 2 чек-листа).
///  1. Пропущенный тест НЕ становится средним. Веб писал `raw = norm_mean, z = 0, level: avg`, и человек,
///     не сыгравший половину батареи, видел «средне» по шести доменам, которых мы не мерили. Здесь
///     у такого домена `raw == null`, он не входит ни в слабые, ни в сильные.
///  2. Повтор показывается в РОДНЫХ единицах игры («6 → 7 цифр»), а не в z-оценке: z — сравнение с
///     чужой нормой, а человеку нужен его собственный сдвиг.

class AssessmentDomain {
  const AssessmentDomain({
    required this.id,
    required this.labelRu,
    required this.labelEn,
    required this.gameId,
    required this.metric,
    required this.normMean,
    required this.normStd,
    required this.higherIsBetter,
  });

  final String id;
  final String labelRu;
  final String labelEn;
  final String gameId;
  final String metric;
  final double normMean;
  final double normStd;
  final bool higherIsBetter;

  String label(String locale) => locale == 'ru' ? labelRu : labelEn;

  factory AssessmentDomain.fromJson(Map<String, Object?> j) => AssessmentDomain(
    id: j['id']! as String,
    labelRu: j['label_ru']! as String,
    labelEn: j['label_en']! as String,
    gameId: j['game_id']! as String,
    metric: j['metric']! as String,
    normMean: (j['norm_mean']! as num).toDouble(),
    normStd: (j['norm_std']! as num).toDouble(),
    higherIsBetter: j['higher_is_better']! as bool,
  );
}

typedef AssessmentStep = ({String gameId, String? difficulty, String? mode});

class AssessmentRules {
  const AssessmentRules({required this.domains, required this.steps});

  final List<AssessmentDomain> domains;
  final List<AssessmentStep> steps;

  factory AssessmentRules.fromJson(Map<String, Object?> j) => AssessmentRules(
    domains: [
      for (final d in j['assessmentDomains']! as List) AssessmentDomain.fromJson((d as Map).cast<String, Object?>()),
    ],
    steps: [
      for (final s in j['assessmentSteps']! as List)
        (gameId: (s as Map)['game_id'] as String, difficulty: s['difficulty'] as String?, mode: s['mode'] as String?),
    ],
  );

  static Future<AssessmentRules> load() async =>
      AssessmentRules.fromJson((jsonDecode(await rootBundle.loadString('assets/stats_rules.json')) as Map).cast());

  AssessmentStep? stepOf(String gameId) {
    for (final s in steps) {
      if (s.gameId == gameId) return s;
    }
    return null;
  }
}

enum DomainLevel { weak, avg, strong, missing }

class DomainScore {
  const DomainScore({
    required this.domain,
    required this.raw,
    required this.z,
    required this.percentile,
    required this.level,
  });

  final AssessmentDomain domain;

  /// Сырое значение метрики; `null` — тест не пройден или метрики нет в партии.
  final double? raw;
  final double? z;
  final int? percentile;
  final DomainLevel level;
}

class AssessmentRun {
  const AssessmentRun({required this.warmupId, required this.at, required this.scores});

  final String warmupId;

  /// Миг последней партии захода (мс от эпохи).
  final double at;
  final List<DomainScore> scores;

  int get measured => scores.where((s) => s.raw != null).length;
}

/// `sessionFitsStep` веба: партия подходит шагу, только если сыграна в предписанных настройках.
bool sessionFitsStep(Session s, AssessmentStep? step) {
  if (step == null) return true;
  if (step.difficulty != null && s['difficulty'] != step.difficulty) return false;
  if (step.mode != null && s['mode'] != step.mode) return false;
  return true;
}

/// `extractMetric` веба: число из `details`, запасные `score`/`errors` верхнего уровня.
double? extractMetric(Session s, String key) {
  final details = s['details'];
  if (details is Map && details.containsKey(key)) {
    final v = details[key];
    return v is num && v.isFinite ? v.toDouble() : null;
  }
  if (key == 'score' && s['score'] is num) return (s['score']! as num).toDouble();
  if (key == 'errors' && s['errors'] is num) return (s['errors']! as num).toDouble();
  return null;
}

/// Стандартная нормальная функция распределения (Абрамовиц–Стиган 26.2.17), как у веба.
double normalCdf(double z) {
  final t = 1 / (1 + 0.2316419 * z.abs());
  final d = 0.3989423 * math.exp(-z * z / 2);
  final p = d * t * (0.3193815 + t * (-0.3565638 + t * (1.781478 + t * (-1.821256 + t * 1.330274))));
  return z >= 0 ? 1 - p : p;
}

/// Домены одного захода. Партия игры — первая подходящая по настройкам, как `sessions.find` у веба.
List<DomainScore> scoreRun(List<Session> sessions, AssessmentRules rules) => [
  for (final dom in rules.domains) _score(dom, sessions, rules),
];

DomainScore _score(AssessmentDomain dom, List<Session> sessions, AssessmentRules rules) {
  final step = rules.stepOf(dom.gameId);
  Session? hit;
  for (final s in sessions) {
    if (s['game_type'] == dom.gameId && sessionFitsStep(s, step)) {
      hit = s;
      break;
    }
  }
  final raw = hit == null ? null : extractMetric(hit, dom.metric);
  if (raw == null) return DomainScore(domain: dom, raw: null, z: null, percentile: null, level: DomainLevel.missing);
  var z = (raw - dom.normMean) / dom.normStd;
  if (!dom.higherIsBetter) z = -z;
  z = z.clamp(-3.0, 3.0);
  final level = z < -0.5 ? DomainLevel.weak : (z > 1.0 ? DomainLevel.strong : DomainLevel.avg);
  return DomainScore(
    domain: dom,
    raw: raw,
    z: double.parse(z.toStringAsFixed(2)),
    percentile: (normalCdf(z) * 100).round(),
    level: level,
  );
}

/// Заходы батареи из журнала партий, от старого к новому. Заход без единой измеренной игры не считается.
List<AssessmentRun> assessmentRuns(List<Session> all, AssessmentRules rules) {
  final byRun = <String, List<Session>>{};
  for (final s in all) {
    final id = s['warmup_id'];
    if (s['session_tag'] != 'assessment' || id is! String || id.isEmpty) continue;
    (byRun[id] ??= []).add(s);
  }
  final runs = <AssessmentRun>[];
  byRun.forEach((id, ss) {
    var at = double.negativeInfinity;
    for (final s in ss) {
      final t = jsDateParse(s['timestamp']);
      if (t.isFinite && t > at) at = t;
    }
    final run = AssessmentRun(warmupId: id, at: at, scores: scoreRun(ss, rules));
    if (run.measured > 0) runs.add(run);
  });
  runs.sort((a, b) => a.at.compareTo(b.at));
  return runs;
}

enum Shift { better, same, worse, none }

typedef DomainChange = ({AssessmentDomain domain, double? before, double? after, Shift shift});

/// Повторный замер: было → стало по каждому домену в родных единицах. Домен, не измеренный в одном из
/// заходов, — `Shift.none` с пустой стороной, а не «без изменений».
List<DomainChange> compareRuns(AssessmentRun before, AssessmentRun after) => [
  for (final (i, a) in after.scores.indexed) _change(before.scores[i], a),
];

DomainChange _change(DomainScore b, DomainScore a) {
  final d = a.domain;
  if (b.raw == null || a.raw == null) return (domain: d, before: b.raw, after: a.raw, shift: Shift.none);
  final diff = a.raw! - b.raw!;
  // «Так же» — разница меньше одной десятой разброса нормы: шум одной партии, а не сдвиг.
  if (diff.abs() < d.normStd * 0.1) return (domain: d, before: b.raw, after: a.raw, shift: Shift.same);
  final up = diff > 0;
  return (domain: d, before: b.raw, after: a.raw, shift: up == d.higherIsBetter ? Shift.better : Shift.worse);
}

/// Значение метрики числом для подписи: доли — в проценты, d′ — два знака, остальное — целым.
String formatMetric(String metric, double v) => switch (metric) {
  'hit_rate' || 'rt_variability' => '${(v * 100).round()}',
  'd_prime' => v.toStringAsFixed(2),
  // Наклон «мс на градус» живёт в единицах: 6,5 и 7,5 целыми дали бы «7 → 7 · хуже» (кадр 07.12.2026).
  'angle_response_slope' => v.toStringAsFixed(1),
  _ => '${v.round()}',
};

/// Единицы метрик в словаре. Список, а не сборка ключа на лету: `tools/embed-l10n.mjs` видит ключи
/// только литералами (`const …Keys = [...]`), и собранный ключ не попал бы в сборку.
const assessUnitKeys = <String>[
  'assessUnit_maxSpan',
  'assessUnit_span',
  'assessUnit_d_prime',
  'assessUnit_validity_effect_ms',
  'assessUnit_rt_variability',
  'assessUnit_rate_per_min',
  'assessUnit_flanker_effect_ms',
  'assessUnit_switch_cost_ms',
  'assessUnit_hit_rate',
  'assessUnit_angle_response_slope',
  'assessUnit_word_count',
  'assessUnit_adj_avg_pumps',
];

/// Ключ единицы метрики; метрики без ключа — пустая строка (число без подписи лучше ключа на экране).
String unitKey(String metric) {
  final k = 'assessUnit_$metric';
  return assessUnitKeys.contains(k) ? k : '';
}
