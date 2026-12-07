import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/assessment_model.dart';
import 'package:psygames_flutter/shell/assessment_result_screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/screen_ui.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Оценка на Dart против эталона веба (`frontend/src/__tests__/assessment-dart-reference.test.ts`) и
/// повторный замер в родных единицах. Решение Дениса 07.12.2026: пропущенный тест — «не пройден», не среднее.
void main() {
  final rules = AssessmentRules.fromJson((jsonDecode(File('assets/stats_rules.json').readAsStringSync()) as Map).cast());
  final ref = (jsonDecode(File('test/fixtures/assessment_score_reference.json').readAsStringSync()) as Map).cast<String, Object?>();
  final sessions = [for (final s in ref['sessions']! as List) (s as Map).cast<String, Object?>()];
  final webScores = [for (final s in ref['scores']! as List) (s as Map).cast<String, Object?>()];

  test('измеренные домены — те же сырые значения, z и процентили, что у веба', () {
    final dart = scoreRun(sessions, rules);
    expect(dart.length, webScores.length);
    var compared = 0;
    for (final (i, d) in dart.indexed) {
      final w = webScores[i];
      expect(d.domain.id, w['domain']);
      if (d.raw == null) continue;
      compared++;
      expect(d.raw, (w['raw_value']! as num).toDouble(), reason: d.domain.id);
      expect(d.z, (w['z_score']! as num).toDouble(), reason: d.domain.id);
      expect(d.percentile, w['percentile'], reason: d.domain.id);
      expect(d.level.name, w['level'], reason: d.domain.id);
    }
    expect(compared, 10);
  });

  test('не сыгранный тест и тест в чужой настройке — «не пройден», а не среднее', () {
    final dart = {for (final d in scoreRun(sessions, rules)) d.domain.id: d};
    // У веба оба — avg, z = 0 (см. образец); здесь нет значения и нет уровня.
    expect(webScores.firstWhere((s) => s['domain'] == 'risk')['level'], 'avg');
    for (final id in ['risk', 'wm_verbal']) {
      expect(dart[id]!.raw, isNull, reason: id);
      expect(dart[id]!.level, DomainLevel.missing, reason: id);
    }
  });

  test('повторный замер: было → стало в родных единицах, направление по «меньше — лучше»', () {
    Map<String, Object?> later(Map<String, Object?> s) {
      final details = Map<String, Object?>.from(s['details']! as Map);
      if (s['game_type'] == 'corsi') details['span'] = 7;
      if (s['game_type'] == 'posner') details['validity_effect_ms'] = 60;
      return {...s, 'warmup_id': 'run-2', 'timestamp': '2027-03-01T10:00:00.000Z', 'details': details};
    }

    final all = [...sessions, for (final s in sessions) if (s['game_type'] != 'sdmt') later(s)];
    final runs = assessmentRuns(all, rules);
    expect([for (final r in runs) r.warmupId], ['run-1', 'run-2']);
    final ch = {for (final c in compareRuns(runs[0], runs[1])) c.domain.id: c};
    expect((ch['wm_spatial']!.before, ch['wm_spatial']!.after, ch['wm_spatial']!.shift), (6.0, 7.0, Shift.better));
    // Задержка внимания выросла 35 → 60 мс — это хуже: у метрики «меньше — лучше».
    expect(ch['attention_orient']!.shift, Shift.worse);
    expect(ch['flexibility']!.shift, Shift.same);
    // sdmt во втором заходе не сыгран — нет пары, а не «так же».
    expect((ch['processing_speed']!.before, ch['processing_speed']!.after, ch['processing_speed']!.shift), (58.0, null, Shift.none));
    expect(formatMetric('hit_rate', 0.6), '60');
    expect(formatMetric('d_prime', 1.9), '1.90');
    expect(formatMetric('angle_response_slope', 6.5), '6.5');
  });

  test('партии не из батареи в заходы не попадают', () {
    final manual = [for (final s in sessions) {...s, 'session_tag': 'manual'}];
    expect(assessmentRuns(manual, rules), isEmpty);
  });

  testWidgets('экран: домены и повтор из партий, «не пройден» вместо «средне»', (tester) async {
    L.useForTest('ru', const {
      'assessRepeatTitle': 'Повторный замер: было → стало',
      'assessMissingBadge': 'НЕ ПРОЙДЕН',
      'assessNotTaken': 'не пройден — в счёт не идёт',
      'assessShiftBetter': 'ЛУЧШЕ',
      'assessUnit_span': 'кубиков в ряду',
    });
    Map<String, Object?> later(Map<String, Object?> s) => {...s, 'warmup_id': 'run-2', 'timestamp': '2027-03-01T10:00:00.000Z'};
    final corsi2 = {
      ...later(sessions.firstWhere((s) => s['game_type'] == 'corsi')),
      'details': {'span': 7},
    };
    SharedPreferences.setMockInitialValues({
      'psygames_sessions': jsonEncode([...sessions, corsi2]),
    });
    final state = await SharedState.open();
    ScreenUi.model(AssessmentResultScreen.route).value = {'v': 1, 'loading': null, 'domainsTitle': 'По доменам', 'domains': const []};
    await tester.pumpWidget(
      MaterialApp(
        home: AssessmentResultScreen(state: state, rules: (assessment: rules, legacy: const {})),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('assessment-domain-wm_verbal')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('assessment-domain-wm_verbal')), matching: find.text('НЕ ПРОЙДЕН')), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('assessment-retest-wm_spatial')), 200, scrollable: find.byType(Scrollable).first);
    final row = find.byKey(const ValueKey('assessment-retest-wm_spatial'));
    expect(find.descendant(of: row, matching: find.text('6 → 7 кубиков в ряду')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('ЛУЧШЕ')), findsOneWidget);
  });
}
