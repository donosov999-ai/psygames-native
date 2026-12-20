import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/guess/model.dart';

const x = LetterMark.exact, p = LetterMark.present, o = LetterMark.absent;

Map<String, dynamic> _pack(String lang) =>
    jsonDecode(File('assets/guess/$lang.json').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  group('раскраска попытки', () {
    // 🔴 Таблица — гейт повторных букв. Мутация «один проход» (засчитывать «есть» без
    // остатка) красит лишние буквы и роняет строки 2–5.
    final table = <(String, String, List<LetterMark>)>[
      ('КОШКА', 'КОШКА', [x, x, x, x, x]),
      ('КАША', 'АААА', [o, x, o, x]),
      ('ПАПКА', 'АППАП', [p, p, x, p, o]),
      ('АБВГД', 'ББББА', [o, x, o, o, p]),
      ('ЛАПАЛ', 'ААЛЛЛ', [p, x, p, o, x]),
      ('СТОЛБ', 'ЖУКИН', [o, o, o, o, o]),
    ];
    for (final (answer, guess, want) in table) {
      test('$answer ← $guess', () => expect(markGuess(answer, guess), want));
    }
  });

  test('клавиатура: «на месте» не понижается до «есть»', () {
    final k = keyboardMarks('КАША', ['АШКА', 'ПАПА']);
    expect(k['А'], LetterMark.exact);
    expect(k['П'], LetterMark.absent);
    expect(k['Ш'], LetterMark.present);
  });

  group('слово дня', () {
    final list = [for (var i = 0; i < 417; i++) 'W$i'];

    test('один и тот же день — одно слово, у всех', () {
      final d = guessDayIndex(DateTime(2026, 12, 19, 23, 59));
      expect(guessDayIndex(DateTime(2026, 12, 19, 0, 1)), d);
      expect(guessWordOfDay(list, d), guessWordOfDay(list, d));
    });

    test('за круг каждое слово выпадает ровно раз', () {
      final seen = {
        for (var d = 0; d < list.length; d++) guessWordOfDay(list, d),
      };
      expect(seen.length, list.length);
    });

    test('соседние дни не идут по алфавиту подряд', () {
      final a = list.indexOf(guessWordOfDay(list, 100));
      final b = list.indexOf(guessWordOfDay(list, 101));
      expect((a - b).abs(), greaterThan(1));
    });
  });

  group('партия', () {
    test('незнакомое слово не тратит попытку', () {
      final r = GuessRound(answer: 'КОШКА', accept: {'КОШКА', 'МЫШКА'});
      expect(r.submit('ЪЪЪЪЪ'), GuessReject.unknown);
      expect(r.submit('МЫШ'), GuessReject.short);
      expect(r.guesses, isEmpty);
      expect(r.submit('МЫШКА'), isNull);
      expect(r.guesses.length, 1);
    });

    test('шесть промахов — поражение, дальше ходов нет', () {
      final r = GuessRound(answer: 'КОШКА', accept: {'МЫШКА'});
      for (var i = 0; i < 6; i++) {
        r.submit('МЫШКА');
      }
      expect(r.lost, isTrue);
      expect(r.submit('КОШКА'), GuessReject.over);
    });
  });

  test('серия дней', () {
    expect(nextStreak(lastDay: null, streak: 0, today: 10).streak, 1);
    expect(nextStreak(lastDay: 9, streak: 4, today: 10).streak, 5);
    expect(nextStreak(lastDay: 10, streak: 5, today: 10).streak, 5);
    expect(nextStreak(lastDay: 7, streak: 5, today: 10).streak, 1);
  });

  group('наборы слов', () {
    for (final lang in GuessPack.locales) {
      test(
        '$lang: загадки — из 5 букв, входят в приёмник, буквы есть на клавиатуре',
        () {
          final pack = GuessPack.fromJson(_pack(lang));
          expect(
            pack.answers.length,
            greaterThan(365),
            reason: 'меньше года загадок',
          );
          final keys = pack.keyboardRows.join().split('').toSet();
          for (final w in pack.answers) {
            expect(w.length, 5, reason: w);
            expect(
              pack.accept.contains(w),
              isTrue,
              reason: '$w не принимается попыткой',
            );
            expect(
              w.split('').every(keys.contains),
              isTrue,
              reason: '$w: буквы нет на клавиатуре',
            );
          }
        },
      );
    }

    test('ни одной грубой загадки из разобранных списков', () {
      const bad = {
        'ru': {
          'СУКА',
          'ЖОПА',
          'ШЛЮХА',
          'СПЕРМА',
          'ДЕБИЛ',
          'ТВАРЬ',
          'МРАЗЬ',
          'ЗАДНИЦА',
        },
        'en': {
          'BITCH',
          'WHORE',
          'SLUTS',
          'DILDO',
          'PENIS',
          'FATSO',
          'IDIOT',
          'MORON',
        },
        'fr': {'MERDE', 'GARCE', 'CONNE'},
        'es': {'MIERDA', 'PUTAS', 'COÑO'},
        'it': {'MERDA', 'TROIA', 'CAZZO'},
        'pt': {'MERDA', 'PORRA', 'FODER'},
      };
      for (final e in bad.entries) {
        final answers = GuessPack.fromJson(_pack(e.key)).answers.toSet();
        expect(answers.intersection(e.value), isEmpty, reason: e.key);
      }
    });
  });

  group('учебка', () {
    for (final lang in GuessPack.locales) {
      test(
        '$lang: решатель отгадывает учебное слово за 2–6 попыток, не подсказывая слово дня',
        () {
          final answers = GuessPack.fromJson(_pack(lang)).answers;
          for (var day = 0; day < 40; day++) {
            final target = guessLessonTarget(answers, day);
            expect(
              target,
              isNot(guessWordOfDay(answers, day)),
              reason: '$lang день $day',
            );
            final steps = guessLesson(answers, target);
            expect(
              steps.length,
              inInclusiveRange(2, 6),
              reason: '$lang $target',
            );
            expect(steps.first.guess, isNot(target));
            expect(steps.last.guess, target);
            expect(steps.last.left, 1);
            final guesses = <String>[];
            final marks = <List<LetterMark>>[];
            for (final s in steps) {
              // Каждая попытка не противоречит прежним раскраскам — так учит приём.
              expect(
                guessFits(s.guess, guesses, marks),
                isTrue,
                reason: '$lang ${s.guess}',
              );
              guesses.add(s.guess);
              marks.add(s.marks);
              expect(s.marks, markGuess(target, s.guess));
            }
            // Каждая попытка до ответа сужает круг; последняя — сам ответ, когда он остался один.
            for (var i = 1; i < steps.length - 1; i++) {
              expect(
                steps[i].left,
                lessThan(steps[i - 1].left),
                reason: 'круг сужается: $lang $target',
              );
            }
          }
        },
      );
    }
  });
}
