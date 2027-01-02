import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/object_tracker/circle.dart';
import 'package:psygames_flutter/games/object_tracker/model.dart';
import 'package:psygames_flutter/shell/level_rules.dart';

/// Уровень «Трекера» из трёх кругов: нагрузка, помехи и шанс угадать.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TrackerCircle deal(int level, int k) => TrackerCircle.deal('object-tracker-$level', level, k);

  test('🔴 уровень не проходится наугад', () {
    final r = Random(1);
    for (final level in [1, 3, 8, 12, 20, 26, 41]) {
      final circles = [for (var k = 0; k < trackerCircles; k++) deal(level, k)];
      var passed = 0;
      const games = 1500;
      for (var g = 0; g < games; g++) {
        var wins = 0;
        for (final c in circles) {
          final ids = [for (final o in c.round.initialWorld.objects) o.id]..shuffle(r);
          final m = scoreObjectTrackerCompletion(
            c.answer, ids.sublist(0, c.answer.targetCount), durationMs: 1, closeApproaches: 0,
          );
          if (isPassed(m)) wins++;
        }
        if (wins >= trackerCirclesToWin) passed++;
      }
      // Прежний единственный круг первых уровней брался наугад в каждой четвёртой попытке.
      expect(passed / games, lessThan(level < 3 ? .14 : .05), reason: 'L$level');
    }
  });

  test('🔴 каждый следующий круг быстрее, нагрузка с уровнем не убывает', () {
    for (var level = 1; level <= 80; level++) {
      expect(trackerCircleSpeed(level, 1), greaterThan(trackerCircleSpeed(level, 0)));
      expect(trackerCircleSpeed(level, 2), greaterThan(trackerCircleSpeed(level, 1)));
      expect(trackerCircleSpeed(level + 1, 0), greaterThan(trackerCircleSpeed(level, 0)));
      expect(trackerBalls(level + 1), greaterThanOrEqualTo(trackerBalls(level)));
      expect(trackerTargets(level + 1), greaterThanOrEqualTo(trackerTargets(level)));
      expect(trackerTargets(level), lessThanOrEqualTo(trackerBalls(level) ~/ 2));
    }
    expect((trackerBalls(60), trackerTargets(60)), (16, 7));
  });

  test('🔴 первый круг несёт ту помеху, о которой говорит карточка уровня', () async {
    await LevelRules.load();
    for (var level = 1; level <= 90; level++) {
      final told = LevelRules.activeKey('object_tracker', level);
      final c = deal(level, 0);
      final real = {
        if (c.flashes.isNotEmpty) 'flash',
        if (c.shutter) 'shutter',
        if (c.swap != null) 'swap',
      };
      told == null ? expect(real, isEmpty, reason: 'L$level') : expect(real, contains(told), reason: 'L$level');
    }
  });

  test('🔴 смена цели меняет ровно одну, вспыхивают только чужие, к ответу поле открыто', () {
    for (var level = 12; level <= 70; level++) {
      for (var k = 0; k < trackerCircles; k++) {
        final c = deal(level, k);
        final before = c.round.targetIds.toSet(), after = c.answer.targetIds.toSet();
        expect(after, hasLength(before.length));
        expect(before.difference(after), hasLength(c.swap == null ? 0 : 1), reason: 'L$level/$k');
        for (final f in c.flashes) {
          expect(before.union(after), isNot(contains(f.id)), reason: 'L$level/$k вспыхнула цель');
        }
        expect(c.shutterAt(c.round.durationMs.toDouble()), 0);
        if (c.swap case final s?) expect(s.at + TrackerCircle.swapMs, lessThan(c.round.durationMs));
      }
    }
  });

  test('🔴 шарики не слипаются и не выходят за поле на самых плотных и быстрых кругах', () {
    for (final level in [1, 12, 34, 41, 60, 90]) {
      final c = deal(level, 2);
      var w = c.round.initialWorld;
      while (w.timeMs < c.round.durationMs) {
        w = advanceTrackerWorld(c.round, w, 64);
        final v = validateTrackerWorld(c.round, w);
        expect(v.insideField && v.finite, isTrue, reason: 'L$level');
        expect(v.minimumGap, greaterThan(-1e-4), reason: 'L$level: сотая доля точки на экране');
      }
    }
  });

  test('🔴 сетка: один шар в клетке, цели двигаются, соседи не слипаются, скорость растёт', () {
    TrackerGrid? before;
    for (final level in [1, 5, 9, 12, 20, 30, 41, 60, 100]) {
      for (var k = 0; k < trackerCircles; k++) {
        final c = TrackerCircle.deal('object-tracker-grid-$level', level, k, layout: TrackerLayout.grid);
        final grid = c.grid!;
        for (final row in grid.cells) {
          expect(row.toSet(), hasLength(row.length), reason: 'L$level: двое в одной клетке');
        }
        for (final id in c.round.targetIds) {
          final i = c.round.initialWorld.objects.indexWhere((o) => o.id == id);
          expect({for (final row in grid.cells) row[i]}.length, greaterThan(1), reason: 'L$level: цель $id стояла');
        }
        for (var ms = 0.0; ms <= c.round.durationMs; ms += 16) {
          final o = grid.worldAt(c.round, ms).objects;
          for (var i = 0; i < o.length; i++) {
            expect(o[i].x >= 0 && o[i].x <= 1 && o[i].y >= 0 && o[i].y <= 1, isTrue);
            for (var j = i + 1; j < o.length; j++) {
              final dx = (o[i].x - o[j].x) * grid.cols, dy = (o[i].y - o[j].y) * grid.rows;
              expect(dx * dx + dy * dy, greaterThan(.3), reason: 'L$level $ms: $i и $j слились');
            }
          }
        }
        if (k == 0) {
          if (before != null) expect(grid.hopMs, lessThanOrEqualTo(before.hopMs));
          before = grid;
        }
      }
    }
  });
}
