/// О чём Синапс говорит после игры, после ухода и при встрече: 999 фраз, которые не повторяются.
///
/// © 2026 Denis Onosov (ODV999). All rights reserved. Proprietary.
///
/// Чем это отличается от [Advisor]: тот называет факты партии (рекорд, уровень), а здесь радость,
/// поддержка, мотивация и жизнь самого кота. Факт можно передать в [TalkMoment.fact] — он станет одной
/// из реплик, а не единственной.
///
/// Правила: фраза звучит второй раз, только когда в её теме прозвучали все; тема не идёт дважды подряд,
/// если есть другая; ни одна фраза не утверждает о человеке того, чего приложение не знает.
library;

import 'dart:convert';
import 'dart:math';

import 'src/talk_bank.dart';
import 'synapse_advisor.dart' show synapseLocale;

/// Возраст кота, как его понимает речь. Порядок — порядок взросления.
enum TalkAge { baby, child, teen, adult }

/// Что сейчас происходит. Всё, чего приложение не знает, оставь по умолчанию.
class TalkMoment {
  const TalkMoment({
    required this.now,
    this.age = TalkAge.adult,
    this.need,
    this.content = false,
    this.lossesBefore = 0,
    this.daysAway = 0,
    this.fact,
  });

  final DateTime now;
  final TalkAge age;

  /// Тема нехватки: hungry, sleepy, dirty, bored, lonely, toilet.
  final String? need;

  /// Кот сыт, чист и обласкан.
  final bool content;

  /// Сколько партий подряд до этой не вышло.
  final int lossesBefore;

  /// Сколько полных дней человека не было до этой партии.
  final int daysAway;

  /// Готовая фраза по фактам партии («Новый рекорд: 47»).
  final String? fact;
}

/// Что уже звучало. Храни [toJson] у профиля.
class TalkMemory {
  TalkMemory([Map<String, Set<int>>? said, this._last = '']) : _said = said ?? {};
  final Map<String, Set<int>> _said;
  String _last;

  factory TalkMemory.fromJson(String? text) {
    try {
      final j = jsonDecode(text ?? '') as Map;
      return TalkMemory({
        for (final e in (j['said'] as Map).entries)
          e.key as String: {for (final (i, c) in (e.value as String).split('').indexed) for (var b = 0; b < 4; b++) if (int.parse(c, radix: 16) >> b & 1 == 1) i * 4 + b},
      }, j['last'] as String);
    } catch (_) {
      return TalkMemory(); // испорченная запись не ломает кота
    }
  }

  /// По биту на фразу: вся память о 999 фразах — около 300 знаков.
  String toJson() => jsonEncode({
        'last': _last,
        'said': {
          for (final e in _said.entries)
            if (e.value.isNotEmpty)
              e.key: [
                for (var i = 0; i <= e.value.reduce(max) ~/ 4; i++)
                  [for (var b = 0; b < 4; b++) if (e.value.contains(i * 4 + b)) 1 << b].fold(0, (a, b) => a + b).toRadixString(16),
              ].join(),
        },
      });
}

class SynapseTalk {
  SynapseTalk({required String locale, Random? random, Map<String, List<String>>? bank})
      : _bank = bank ?? talkBank[synapseLocale(locale)] ?? const {},
        _rnd = random ?? Random();

  final Map<String, List<String>> _bank;
  final Random _rnd;

  /// Есть что сказать. Язык, которого нет среди восемнадцати, получает английские фразы.
  bool get ready => _bank.isNotEmpty;

  static const _age = {TalkAge.baby: 'baby', TalkAge.child: 'child', TalkAge.teen: 'teen', TalkAge.adult: 'adult'};

  /// Реплика в окне победы или поражения.
  String? afterGame(TalkMoment m, TalkMemory memory, {required bool won}) {
    final young = m.age == TalkAge.baby || m.age == TalkAge.child;
    final again = m.lossesBefore >= 2;
    return _say(m, memory, {
      // Больше половины реплик — об этой партии, остальное — мысли, характер возраста и жизнь кота.
      if (won) ...{'win': 7, if (again) 'comeback': 10} else ...{'lose': 8, if (again) 'losing': 6},
      'motivate': young ? .8 : 2,
      'affirm': young ? .4 : 1.2,
      if (m.age != TalkAge.baby) 'wisdom': young ? .5 : 1.2,
      'life': won ? .8 : .3,
      _age[m.age]!: switch (m.age) { TalkAge.baby => 4.5, TalkAge.child => 3.5, TalkAge.teen => 2.5, TalkAge.adult => 1.2 },
      if (m.need case final need?) need: won ? 2.5 : 1,
      if (m.content && won) 'content': .8,
      ..._hour(m.now, won ? .8 : .4),
      if (m.daysAway >= 2) 'back': 12,
    }, won);
  }

  /// Отклик на уход: fed, washed, petted, relieved.
  String? afterCare(TalkMoment m, TalkMemory memory, String deed) => _say(m, memory, {deed: 1});

  /// Кот встречает человека: на главном экране или на своём.
  String? hello(TalkMoment m, TalkMemory memory) => _say(m, memory, {
        if (m.daysAway >= 2) 'back': 12,
        if (m.need case final need?) need: 4,
        if (m.content) 'content': 2,
        _age[m.age]!: 2.5,
        'life': 1.5,
        'motivate': 1.5,
        ..._hour(m.now, 2),
      });

  static Map<String, double> _hour(DateTime now, double weight) {
    final h = now.toLocal().hour;
    return {
      if (h >= 5 && h < 11) 'morning': weight else if (h >= 18 && h < 23) 'evening': weight else if (h >= 23 || h < 5) 'night': weight * 2,
    };
  }

  static const _tagged = {'child': TalkAge.child, 'teen': TalkAge.teen, 'adult': TalkAge.adult};

  /// Строка банка без меток; null — не к месту: кот ещё мал (`@teen`) или итог не тот (`@win`, `@lose`).
  static String? _fits(String line, TalkAge age, bool? won) {
    while (line.startsWith('@')) {
      final cut = line.indexOf(' '), tag = line.substring(1, cut);
      if (tag == 'win' ? won != true : tag == 'lose' ? won != false : age.index < _tagged[tag]!.index) return null;
      line = line.substring(cut + 1);
    }
    return line;
  }

  String? _say(TalkMoment m, TalkMemory memory, Map<String, double> topics, [bool? won]) {
    final left = <String, List<int>>{}, weights = <String, double>{};
    for (final MapEntry(key: topic, value: weight) in topics.entries) {
      final lines = _bank[topic] ?? const [];
      final fit = [for (var i = 0; i < lines.length; i++) if (_fits(lines[i], m.age, won) != null) i];
      if (fit.isEmpty) continue;
      final said = memory._said[topic] ?? const <int>{};
      final fresh = [for (final i in fit) if (!said.contains(i)) i];
      left[topic] = fresh.isEmpty ? fit : fresh;
      // Чем меньше нового осталось в теме, тем реже она звучит: повтор приходит как можно позже.
      weights[topic] = weight * (fresh.isEmpty ? .02 : .25 + .75 * fresh.length / fit.length) * (memory._last == topic ? .4 : 1);
    }
    if (m.fact != null) weights['fact'] = memory._last == 'fact' ? 1.5 : 5;
    if (weights.isEmpty) return null;
    var roll = _rnd.nextDouble() * weights.values.reduce((a, b) => a + b);
    var topic = weights.keys.last;
    for (final e in weights.entries) {
      roll -= e.value;
      if (roll < 0) {
        topic = e.key;
        break;
      }
    }
    memory._last = topic;
    if (topic == 'fact') return m.fact;
    final said = memory._said.putIfAbsent(topic, () => {});
    final pool = left[topic]!, i = pool[_rnd.nextInt(pool.length)];
    if (said.contains(i)) said.removeAll(pool); // тема прозвучала вся — начинается новый круг
    said.add(i);
    return _fits(_bank[topic]![i], m.age, won);
  }
}
