import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/feedback_personal.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/whats_new_model.dart';

void main() {
  setUpAll(() {
    L.useForTest(
      'ru',
      (jsonDecode(File('assets/l10n/ru.json').readAsStringSync()) as Map)
          .cast<String, String>(),
    );
  });

  test('no personal history means no personal card', () {
    expect(personalFeedbackModel(const PersonalFeedback.empty()), isNull);
  });

  test('an unanswered report still produces gratitude', () {
    final model = personalFeedbackModel(
      const PersonalFeedback(
        dialog: [
          {'id': 'r1', 'message': 'Моё обращение', 'dev_reply': null},
        ],
        fixed: [],
      ),
    );
    expect(model, isNotNull);
    expect(model!['thanks'], L.t('thanksForReports'));
    expect(model['dialog'], [
      {'id': 'r1', 'message': 'Моё обращение', 'reply': null},
    ]);
    expect(model['fixed'], isEmpty);
  });

  test('team reply and an available fix are explicit', () {
    final model = personalFeedbackModel(
      const PersonalFeedback(
        dialog: [
          {
            'id': 'r1',
            'message': 'Моё обращение',
            'dev_reply': 'Ответ команды',
          },
        ],
        fixed: [
          {
            'id': 'r2',
            'message': 'Второе обращение',
            'fixed_in_version': '2.75.7',
            'fix_note': 'Исправили переход',
          },
        ],
      ),
    );
    expect(model!['title'], L.t('fixedByYourReport'));
    expect(model['fixedLabel'], L.t('fixedInThisUpdate'));
    expect(model['dialog'], [
      {'id': 'r1', 'message': 'Моё обращение', 'reply': 'Ответ команды'},
    ]);
    expect(model['fixed'], [
      {
        'id': 'r2',
        'message': 'Второе обращение',
        'version': '2.75.7',
        'note': 'Исправили переход',
      },
    ]);
  });
}
