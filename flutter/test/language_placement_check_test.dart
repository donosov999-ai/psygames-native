import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/learning_course.dart';
import 'package:psygames_flutter/games/languages/placement_check.dart';
import 'package:psygames_flutter/shell/l10n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LearningCourse course;
  late List<Map<String, String>> vocabulary;
  setUpAll(() async {
    course = await LearningCourse.load();
    vocabulary = await loadLearningVocabulary();
  });

  PlacementCheck? check(String target, String anchor, int seed) =>
      PlacementCheck.build(
        course: course,
        vocabulary: vocabulary,
        language: target,
        anchor: anchor,
        random: Random(seed),
      );

  test('all 132 target and translation pairs have four playable levels', () {
    for (final target in L.locales) {
      for (final anchor in L.locales) {
        if (target == anchor) {
          expect(check(target, anchor, 7), isNull);
          continue;
        }
        final attempt = check(target, anchor, 7);
        expect(attempt, isNotNull, reason: '$target via $anchor');
        final quiz = attempt!;
        final shown = <String>{};
        for (var round = 0; round < 32; round++) {
          final question = quiz.question;
          expect(course.bands[target]![quiz.band], contains(question.id));
          expect(shown.add(question.word.toLowerCase()), isTrue);
          expect(question.options.toSet(), hasLength(4));
          expect(question.options, contains(question.answer));
          expect(quiz.answer(question.answer), round == 31);
        }
        expect(quiz.rightPerBand, [8, 8, 8, 8]);
        expect(quiz.recommendation, 3);
      }
    }
  });

  test('beginner stops, intermediate proceeds, and threshold is stable', () {
    final beginner = check('es', 'ru', 17)!;
    for (var i = 0; i < 8; i++) {
      expect(beginner.answer(null), i == 7);
    }
    expect(beginner.rightPerBand, [0]);
    expect(beginner.recommendation, 0);

    final intermediate = check('ru', 'es', 17)!;
    for (var i = 0; i < 16; i++) {
      final right = i < 6 || (8 <= i && i < 13);
      expect(
        intermediate.answer(right ? intermediate.question.answer : null),
        i == 15,
      );
    }
    expect(intermediate.rightPerBand, [6, 5]);
    expect(intermediate.recommendation, 1);
  });

  test(
    'adapted OpenVLT form samples real IDs and requires typed recall',
    () async {
      final quiz = await PlacementCheck.fromOpenVlt(random: Random(3));
      final seen = <String>{};
      for (var i = 0; i < 32; i++) {
        final q = quiz.question;
        expect(q.id, startsWith('openvlt:'));
        expect(seen.add(q.id), isTrue);
        expect(q.options, isEmpty);
        expect(q.word, contains('___'));
        expect(q.hint, isNotEmpty);
        expect(quiz.answer('  ${q.answer.toUpperCase()}  '), i == 31);
      }
      expect(quiz.rightPerBand, [8, 8, 8, 8]);
      expect(quiz.recommendation, 3);
    },
  );
}
