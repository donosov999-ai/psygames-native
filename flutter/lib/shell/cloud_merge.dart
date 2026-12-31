import 'dart:convert';
import 'dart:math' as math;

import 'shared_state.dart';

/// ОБЪЕДИНЕНИЕ ПРОГРЕССА ДВУХ УСТРОЙСТВ БЕЗ ПОТЕРЬ (решение Дениса 25.12.2026).
///
/// [CloudSnapshot] копирует прогресс, [CloudRestore] заменяет его целиком. Здесь третье:
/// телефон и планшет играли порознь, и ничто сыгранное не должно пропасть.
///
/// Главное правило: достигнутое только растёт. Уровни, звёзды, рекорды, зачёт троп, партии,
/// достижения и покупки не уменьшаются ни от пустого, ни от старого, ни от битого снимка.
///
/// [base] — снимок последней удачной синхронизации этого устройства. Он нужен там, где
/// максимума мало: монеты и настройки. Нет базы (первый вход) — монеты берутся большие,
/// а не суммой: иначе перенесённый кодом прогресс удвоил бы кошелёк.
///
/// Чистая функция: ничего не читает и не пишет.
///
/// ⚠️ К облаку НЕ подключена. Пока без своих правил, то есть при споре остаётся своя сторона:
/// `language_trail_v1`, `language_learning_v1`, `spatial_trail`, `vocab_srs_*`, `abilities_v1`,
/// `anagram_guess_*`, `warmup_history`, `assessment_history`, `picture_pairs_map_*`,
/// `daily_challenge_streak_*`, `breathing_streak_*`, `trail_schedule_v1_*`. Подключать до них нельзя.
Map<String, String> mergeProgress({
  required Map<String, String> local,
  required Map<String, String> remote,
  Map<String, String>? base,
}) {
  final out = <String, String>{};
  for (final key in {...local.keys, ...remote.keys}) {
    final merged = _mergeKey(
      key,
      local[key],
      remote[key],
      base?[key],
      base != null,
    );
    if (merged != null) out[key] = merged;
  }
  return out;
}

const _p = SharedState.prefix;

enum _Rule {
  max,
  mapMax,
  credit,
  sessions,
  unlocked,
  wallet,
  resume,
  streak,
  other,
}

_Rule _ruleOf(String key) {
  if (key == '${_p}sessions') return _Rule.sessions;
  if (key == '${_p}tokens_v1' || key == '${_p}earned_total_v1') {
    return _Rule.wallet;
  }
  if (key == '${_p}achievements_unlocked' ||
      key.startsWith('${_p}cosmetics_unlocked_')) {
    return _Rule.unlocked;
  }
  if (key == '${_p}streak_v1') return _Rule.streak;
  if (key.startsWith('${_p}trail_credit_v1_')) return _Rule.credit;
  if (key.startsWith('${_p}trail_source_credit_v1_')) return _Rule.mapMax;
  if (key.startsWith('${_p}resume_')) return _Rule.resume;
  if (key.contains('_stars_')) return _Rule.mapMax;
  if (key.contains('_level_') ||
      key.contains('_best_') ||
      key.startsWith('psygames.best')) {
    return _Rule.max;
  }
  return _Rule.other;
}

String? _mergeKey(
  String key,
  String? a,
  String? b,
  String? base,
  bool hasBase,
) {
  final rule = _ruleOf(key);
  if (a == null || b == null) {
    final only = a ?? b;
    // Удаление переносится только для настроек и незаконченных партий, и только если
    // на втором устройстве запись с прошлой синхронизации не менялась.
    final deletable = rule == _Rule.other || rule == _Rule.resume;
    return deletable && hasBase && base != null && base == only ? null : only;
  }
  if (a == b) return a;
  return switch (rule) {
    _Rule.max => _max(a, b),
    _Rule.mapMax => _json(a, b, (x, y) => _maxMap(x, y)),
    _Rule.credit => _json(a, b, _credit),
    _Rule.sessions => _list(a, b, _sessions),
    _Rule.unlocked => _list(a, b, _union),
    _Rule.wallet => _json(a, b, (x, y) => _wallet(x, y, _tryMap(base))),
    _Rule.resume => _newer(a, b, base, hasBase),
    _Rule.streak => _json(a, b, _streak),
    _Rule.other => _changed(a, b, base, hasBase),
  };
}

/// Настройка: берётся та сторона, что её меняла; меняли обе — остаётся своя.
String _changed(String a, String b, String? base, bool hasBase) =>
    hasBase && a == base ? b : a;

String _max(String a, String b) {
  final x = num.tryParse(a.trim()), y = num.tryParse(b.trim());
  if (x == null && y == null) return _json(a, b, (m, n) => _maxMap(m, n));
  if (x == null) return b;
  if (y == null) return a;
  return y > x ? b : a;
}

Object? _try(String? raw) {
  if (raw == null) return null;
  try {
    return jsonDecode(raw);
  } on FormatException {
    return null;
  }
}

Map<String, Object?>? _tryMap(String? raw) {
  final v = _try(raw);
  return v is Map<String, Object?> ? v : null;
}

/// Битая сторона уступает целой; битые обе — остаётся своя.
String _json(
  String a,
  String b,
  Map<String, Object?> Function(Map<String, Object?>, Map<String, Object?>)
  merge,
) {
  final x = _tryMap(a), y = _tryMap(b);
  if (y == null) return a;
  if (x == null) return b;
  return jsonEncode(merge(x, y));
}

String _list(
  String a,
  String b,
  List<Object?> Function(List<Object?>, List<Object?>) merge,
) {
  final x = _try(a), y = _try(b);
  if (y is! List) return a;
  if (x is! List) return b;
  return jsonEncode(merge(x, y));
}

Map<String, Object?> _maxMap(Map<String, Object?> a, Map<String, Object?> b) =>
    {
      ...a,
      for (final e in b.entries)
        e.key: switch ((a[e.key], e.value)) {
          (final num x, final num y) => math.max(x, y),
          (null, final y) => y,
          (final num x, _) => x,
          (_, final num y) => y,
          (final x, _) => x,
        },
    };

Map<String, Object?> _sub(Object? v) =>
    v is Map<String, Object?> ? v : const {};

/// `TrailCreditLedger`: звёзды и доставленное — большее; недоставленное с обеих сторон
/// сохраняется (повторное зачисление у него безвредно: это максимум, а не прибавка).
Map<String, Object?> _credit(Map<String, Object?> a, Map<String, Object?> b) {
  final pending = {..._sub(a['pending'])};
  for (final e in _sub(b['pending']).entries) {
    final mine = pending[e.key];
    final stronger =
        mine is! List ||
        (e.value is List &&
            mine.length == 6 &&
            (e.value as List).length == 6 &&
            ((e.value as List)[5] as num) > (mine[5] as num));
    if (stronger) pending[e.key] = e.value;
  }
  return {
    ...b,
    ...a,
    'stars': _maxMap(_sub(a['stars']), _sub(b['stars'])),
    'delivered': _maxMap(_sub(a['delivered']), _sub(b['delivered'])),
    'pending': pending,
  };
}

String _identity(Object? v) =>
    v is Map && v['id'] != null ? 'id:${v['id']}' : jsonEncode(v);

List<Object?> _union(List<Object?> a, List<Object?> b) {
  final seen = <String>{};
  return [
    for (final v in [...a, ...b])
      if (seen.add(_identity(v))) v,
  ];
}

/// Журнал партий: каждая партия один раз, по времени. Партии без метки остаются в начале.
List<Object?> _sessions(List<Object?> a, List<Object?> b) {
  String at(Object? v) => v is Map ? '${v['timestamp'] ?? ''}' : '';
  final all = _union(a, b).indexed.toList()
    ..sort((x, y) {
      final byTime = at(x.$2).compareTo(at(y.$2));
      return byTime != 0 ? byTime : x.$1.compareTo(y.$1);
    });
  return [for (final e in all) e.$2];
}

/// Монеты по профилям. С базой складываются изменения обеих сторон (заработал тут, потратил
/// там); без базы — большее. Ниже нуля не уходит.
Map<String, Object?> _wallet(
  Map<String, Object?> a,
  Map<String, Object?> b,
  Map<String, Object?>? base,
) {
  if (base == null) return _maxMap(a, b);
  return {
    for (final id in {...a.keys, ...b.keys})
      id: switch ((a[id], b[id], base[id])) {
        (final num x, final num y, final num z) => math.max(0, x + y - z),
        (final num x, final num y, _) => math.max(x, y),
        (final num x, _, _) => x,
        (_, final y, _) => y,
      },
  };
}

/// Серия дней: запись с более поздним днём, при равном дне — с большей серией.
/// Дни не складываются: серию, которой не было, рисовать нельзя.
Map<String, Object?> _streak(Map<String, Object?> a, Map<String, Object?> b) {
  Object? pick(Object? x, Object? y) {
    if (y is! Map) return x;
    if (x is! Map) return y;
    final byDay = '${x['last'] ?? ''}'.compareTo('${y['last'] ?? ''}');
    if (byDay != 0) return byDay > 0 ? x : y;
    num n(Map v) => v['streak'] is num ? v['streak'] as num : 0;
    return n(y) > n(x) ? y : x;
  }

  return {
    for (final id in {...a.keys, ...b.keys}) id: pick(a[id], b[id]),
  };
}

/// Незаконченная партия: самая свежая по `savedAt`.
String _newer(String a, String b, String? base, bool hasBase) {
  final x = _tryMap(a)?['savedAt'], y = _tryMap(b)?['savedAt'];
  if (x is num && y is num) return y > x ? b : a;
  if (y is num) return b;
  if (x is num) return a;
  return _changed(a, b, base, hasBase);
}
