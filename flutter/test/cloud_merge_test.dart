import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/cloud_merge.dart';

const level = 'psygames_hanoi_level___shared__';
const stars = 'psygames_hanoi_stars___shared__';
const sessions = 'psygames_sessions';
const tokens = 'psygames_tokens_v1';
const credit = 'psygames_trail_credit_v1_x';

Map<String, Object?> obj(Map<String, String> m, String k) =>
    jsonDecode(m[k]!) as Map<String, Object?>;

void main() {
  final phone = {
    level: '12',
    stars: '{"1":3,"2":1}',
    'psygames.bestStreak.memory_matrix': '42',
    sessions: '[{"id":"a","timestamp":"2026-12-01T10:00:00Z"},{"id":"b","timestamp":"2026-12-03T10:00:00Z"}]',
    tokens: '{"nzt48":100}',
    credit: '{"stars":{"t1":3},"delivered":{"t1":3},"pending":{}}',
    'psygames_achievements_unlocked': '[{"id":"first","at":"2026-12-01"}]',
    'psygames_cosmetics_unlocked_nzt48': '["hat"]',
  };

  test('🔴 пустое устройство ничего не обнуляет — ни первым входом, ни после синхронизации', () {
    for (final base in [null, <String, String>{}, phone]) {
      for (final (a, b) in [
        (phone, <String, String>{}),
        (<String, String>{}, phone),
      ]) {
        expect(
          mergeProgress(local: a, remote: b, base: base),
          phone,
          reason: 'база $base',
        );
      }
    }
  });

  test('уровень, звёзды и рекорд — большее с любой стороны', () {
    final tablet = {
      level: '7',
      stars: '{"2":3,"3":2}',
      'psygames.bestStreak.memory_matrix': '50',
    };
    for (final m in [
      mergeProgress(local: phone, remote: tablet),
      mergeProgress(local: tablet, remote: phone),
      mergeProgress(local: phone, remote: tablet, base: phone),
    ]) {
      expect(m[level], '12');
      expect(obj(m, stars), {'1': 3, '2': 3, '3': 2});
      expect(m['psygames.bestStreak.memory_matrix'], '50');
    }
  });

  test('уровень 9 против 10 сравнивается числом, а не текстом', () {
    expect(
      mergeProgress(local: {level: '9'}, remote: {level: '10'})[level],
      '10',
    );
  });

  test('партии: каждая один раз, по времени', () {
    final tablet = {
      sessions: '[{"id":"b","timestamp":"2026-12-03T10:00:00Z"},{"id":"c","timestamp":"2026-12-02T10:00:00Z"}]',
    };
    final m = mergeProgress(local: phone, remote: tablet);
    expect(
      [for (final s in jsonDecode(m[sessions]!) as List) (s as Map)['id']],
      ['a', 'c', 'b'],
    );
  });

  test('тропа: зачёт обоих устройств, недоставленное сохраняется', () {
    final tablet = {
      credit: '{"stars":{"t1":1,"t2":2},"delivered":{},"pending":{"t2":["g","m","1","v","k",2]}}',
    };
    final c = obj(mergeProgress(local: phone, remote: tablet), credit);
    expect(c['stars'], {'t1': 3, 't2': 2});
    expect(c['delivered'], {'t1': 3});
    expect((c['pending']! as Map).keys, ['t2']);
  });

  test('монеты: первый вход берёт большее, дальше складываются изменения', () {
    final tablet = {tokens: '{"nzt48":130}'};
    expect(obj(mergeProgress(local: phone, remote: tablet), tokens), {
      'nzt48': 130,
    });
    // Было 90: телефон заработал 10, планшет 40.
    expect(
      obj(
        mergeProgress(
          local: phone,
          remote: tablet,
          base: {tokens: '{"nzt48":90}'},
        ),
        tokens,
      ),
      {'nzt48': 140},
    );
    // Потрачено на обоих больше, чем было: ниже нуля не уходит.
    expect(
      obj(
        mergeProgress(
          local: {tokens: '{"p":10}'},
          remote: {tokens: '{"p":0}'},
          base: {tokens: '{"p":50}'},
        ),
        tokens,
      ),
      {'p': 0},
    );
  });

  test('достижения и покупки — объединение', () {
    final m = mergeProgress(
      local: phone,
      remote: {
        'psygames_achievements_unlocked': '[{"id":"first","at":"2026-12-05"},{"id":"week","at":"2026-12-06"}]',
        'psygames_cosmetics_unlocked_nzt48': '["hat","bow"]',
      },
    );
    final got = jsonDecode(m['psygames_achievements_unlocked']!) as List;
    expect(
      [for (final a in got) (a as Map)['at']],
      ['2026-12-01', '2026-12-06'],
    );
    expect(jsonDecode(m['psygames_cosmetics_unlocked_nzt48']!), ['hat', 'bow']);
  });

  test('настройка: побеждает та сторона, что её меняла', () {
    const k = 'psygames_theme_override';
    expect(
      mergeProgress(local: {k: 'a'}, remote: {k: 'b'}, base: {k: 'a'})[k],
      'b',
    );
    expect(
      mergeProgress(local: {k: 'b'}, remote: {k: 'a'}, base: {k: 'a'})[k],
      'b',
    );
    expect(
      mergeProgress(local: {k: 'b'}, remote: {k: 'c'}, base: {k: 'a'})[k],
      'b',
    );
  });

  test('удаление переносится у настройки и партии, но никогда у прогресса', () {
    const setting = 'psygames_theme_override';
    final was = {
      setting: 'a',
      level: '12',
      stars: '{"1":3}',
      tokens: '{"p":5}',
    };
    expect(
      mergeProgress(local: const {}, remote: was, base: was),
      {...was}..remove(setting),
    );
  });

  test('незаконченная партия — самая свежая', () {
    const k = 'psygames_resume_hanoi___shared__';
    final m = mergeProgress(
      local: {k: '{"savedAt":5}'},
      remote: {k: '{"savedAt":9}'},
    );
    expect(m[k], '{"savedAt":9}');
  });

  test(
    'серия дней: поздний день, при равном — большая серия; дни не складываются',
    () {
      const k = 'psygames_streak_v1';
      String s(String last, int n) => jsonEncode({
        'p': {'last': last, 'streak': n},
      });
      for (final (a, b, want) in [
        (s('2026-12-25', 3), s('2026-12-25', 8), s('2026-12-25', 8)),
        (s('2026-12-25', 8), s('2026-12-25', 3), s('2026-12-25', 8)),
        (s('2026-12-20', 30), s('2026-12-25', 2), s('2026-12-25', 2)),
      ]) {
        expect(mergeProgress(local: {k: a}, remote: {k: b})[k], want);
      }
    },
  );

  test('битая запись не вытесняет целую', () {
    for (final k in [level, stars, sessions, tokens, credit]) {
      expect(
        mergeProgress(local: phone, remote: {k: '{битое'})[k],
        phone[k],
        reason: k,
      );
      expect(
        mergeProgress(local: {k: '{битое'}, remote: phone)[k],
        phone[k],
        reason: k,
      );
    }
  });

  test('500 случайных пар: ничего не убывает, порядок сторон не важен, повтор ничего не меняет', () {
    final r = Random(7);
    Map<String, String> side() => {
      for (var g = 0; g < 4; g++)
        if (r.nextBool()) 'psygames_g${g}_level___shared__': '${r.nextInt(60)}',
      for (var g = 0; g < 4; g++)
        if (r.nextBool())
          'psygames_g${g}_stars___shared__': jsonEncode({
            for (var l = 1; l < 6; l++)
              if (r.nextBool()) '$l': r.nextInt(4),
          }),
    };
    for (var i = 0; i < 500; i++) {
      final a = side(), b = side(), base = r.nextBool() ? side() : null;
      final m = mergeProgress(local: a, remote: b, base: base);
      for (final s in [a, b]) {
        for (final e in s.entries) {
          if (e.key.contains('_level_')) {
            expect(
              int.parse(m[e.key]!),
              greaterThanOrEqualTo(int.parse(e.value)),
            );
          } else {
            final got = obj(m, e.key);
            for (final x in obj(s, e.key).entries) {
              expect(got[x.key]! as int, greaterThanOrEqualTo(x.value! as int));
            }
          }
        }
      }
      final back = mergeProgress(local: b, remote: a, base: base);
      expect(
        {for (final e in back.entries) e.key: jsonDecode(e.value)},
        {for (final e in m.entries) e.key: jsonDecode(e.value)},
      );
      expect(mergeProgress(local: m, remote: b, base: base), m);
    }
  });
}
