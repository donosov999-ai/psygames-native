import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'look.dart';

/// Единые правила ухода за Синапсом для всех приложений. Менять числа — только здесь.
abstract final class SynapseCareRules {
  /// Вес меняется медленно: до шарика и до худобы — три недели (Денис 30.12.2026). У остального свои сроки.
  static const foodDays = 21;

  /// Столько кормлений за календарный день — норма. Следующее делает день «лишним» и прибавляет вес;
  /// ещё чаще в тот же день — уже ничего не меняет: закормить за один вечер нельзя.
  static const mealsPerDay = 2;

  /// Лишний вес сам уходит: столько в день.
  static const slimPerDay = 1 / foodDays;

  /// Прибавка за «лишний» день: с учётом [slimPerDay] шарик — ровно на 21-й такой день подряд.
  static const extraDay = (1 + (foodDays - 1) * slimPerDay) / foodDays;

  /// Столько без еды кот ещё обычный: кормить раз в день можно в любое время. Дальше худеет.
  static const hungerAfter = Duration(hours: 36);
  static const starvePerDay = 1 / (foodDays - 1.5);

  /// Еда возвращает худому столько веса за раз.
  static const recoverPerMeal = .1;

  /// Два дня чистый, потом пачкается ровно и на 14-й день весь в грязи.
  static const cleanFor = Duration(days: 2);
  static const filthyAfter = Duration(days: 14);

  /// Скучает быстрее: день весёлый, на 7-й день совсем грустный.
  static const cheerfulFor = Duration(days: 1);
  static const saddestAfter = Duration(days: 7);

  /// Поел столько раз — идёт в лоток. Счёт хранит приложение, между днями он не сбрасывается.
  static const mealsPerToilet = 5;
}

/// Что приложение помнит об уходе. Хранит приложение ([toJson] / [fromJson]), считает пакет.
@immutable
class SynapseCare {
  const SynapseCare._(this._weight, this._weightAt, this.lastFed, this.lastWashed, this.lastPlayed, this._mealDay, this._meals);

  /// Новый кот: сытый, чистый, весёлый.
  factory SynapseCare.fresh(DateTime now) => SynapseCare._(0, now, now, now, now, _day(now), 0);

  /// null — записи нет или она испорчена: тогда бери [SynapseCare.fresh].
  static SynapseCare? fromJson(Object? json) {
    if (json is! Map) return null;
    final w = json['weight'], day = json['mealDay'], meals = json['meals'];
    DateTime? at(String k) {
      final v = json[k];
      return v is int && v.abs() <= 8640000000000000 ? DateTime.fromMillisecondsSinceEpoch(v) : null;
    }

    final a = at('weightAt'), f = at('fed'), c = at('washed'), p = at('played');
    if (w is! num || !w.isFinite || day is! String || meals is! int || a == null || f == null || c == null || p == null) return null;
    return SynapseCare._(w.toDouble().clamp(-1, 1), a, f, c, p, day, math.max(0, meals));
  }

  final double _weight;
  final DateTime _weightAt;
  final DateTime lastFed, lastWashed, lastPlayed;
  final String _mealDay;
  final int _meals;

  Map<String, Object> toJson() => {
        'weight': _weight,
        'weightAt': _weightAt.millisecondsSinceEpoch,
        'fed': lastFed.millisecondsSinceEpoch,
        'washed': lastWashed.millisecondsSinceEpoch,
        'played': lastPlayed.millisecondsSinceEpoch,
        'mealDay': _mealDay,
        'meals': _meals,
      };

  /// Сколько раз кормили сегодня.
  int mealsOn(DateTime now) => _mealDay == _day(now) ? _meals : 0;

  SynapseCare fed(DateTime now) {
    final w = weightAt(now), n = mealsOn(now) + 1;
    final next = w < 0
        ? math.min(0.0, w + SynapseCareRules.recoverPerMeal)
        : n == SynapseCareRules.mealsPerDay + 1
            ? math.min(1.0, w + SynapseCareRules.extraDay)
            : w;
    return SynapseCare._(next, now, now, _past(lastWashed, now), _past(lastPlayed, now), _day(now), n);
  }

  SynapseCare washed(DateTime now) =>
      SynapseCare._(weightAt(now), now, _past(lastFed, now), now, _past(lastPlayed, now), _mealDay, _meals);

  SynapseCare played(DateTime now) =>
      SynapseCare._(weightAt(now), now, _past(lastFed, now), _past(lastWashed, now), now, _mealDay, _meals);

  double weightAt(DateTime now) {
    final from = _past(_weightAt, now), hungry = _past(lastFed, now).add(SynapseCareRules.hungerAfter);
    final starve = math.max(0.0, _days(from.isAfter(hungry) ? from : hungry, now));
    final calm = math.max(0.0, _days(from, now) - starve);
    final w = _weight > 0 ? math.max(0.0, _weight - calm * SynapseCareRules.slimPerDay) : _weight;
    return math.max(-1.0, w - starve * SynapseCareRules.starvePerDay);
  }

  /// Как кот выглядит сейчас. Цвет шерсти уход не меняет.
  SynapseLook look(DateTime now, {SynapseLook base = SynapseLook.neutral}) =>
      base.copyWith(weight: weightAt(now), dirt: _neglect(lastWashed, now, SynapseCareRules.cleanFor, SynapseCareRules.filthyAfter),
          sad: _neglect(lastPlayed, now, SynapseCareRules.cheerfulFor, SynapseCareRules.saddestAfter));

  static double _neglect(DateTime last, DateTime now, Duration from, Duration to) =>
      ((now.difference(last) - from).inSeconds / (to - from).inSeconds).clamp(0.0, 1.0);

  // Часы перевели назад: отметка «из будущего» считается сделанной сейчас, иначе уход замер бы.
  static DateTime _past(DateTime t, DateTime now) => t.isAfter(now) ? now : t;
  static double _days(DateTime a, DateTime b) => b.difference(a).inSeconds / Duration.secondsPerDay;
  static String _day(DateTime t) {
    final l = t.toLocal();
    return '${l.year}-${l.month}-${l.day}';
  }
}
