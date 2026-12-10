import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cats/expert_boards.dart';
import 'package:psygames_flutter/games/cats/grade.dart';
import 'package:psygames_flutter/games/cats/ladder.dart';
import 'package:psygames_flutter/games/cats/rules.dart';
import 'package:psygames_flutter/games/cats/upper_level_seeds.dart';

/// 🔴 ЛЕСТНИЦА «КОШЕК»: СТУПЕНЬ ЗАСЛУЖИВАЕТ СВОЁ ИМЯ (задача a7987915).
///
/// Ступень — окно меры [gradeCats] (нужный приём и цена). Проба мерит раздачу ЗАНОВО, а не
/// верит флагу `inWindow`: иначе испорченная мера и испорченный отбор согласились бы друг
/// с другом. Образец формы — `frontend/src/__tests__/sudoku-tier-is-a-measure.test.ts`.
void main() {
  test('levels 21–50 strictly increase measured cost and rotate unique boards', () {
    expect(catsUpperFirstLevel + catsUpperSeeds.length - 1, 50);
    var previousCost = 64;
    final boards = <String>{};
    for (final (index, (cost, variants)) in catsUpperSeeds.indexed) {
      final level = catsUpperFirstLevel + index;
      expect(cost, greaterThan(previousCost), reason: 'level $level');
      expect(variants.length, greaterThanOrEqualTo(2));
      for (var variant = 0; variant < variants.length; variant++) {
        final deal = dealCatsLevel(level, 'probe', boardVariant: variant)!;
        final board = deal.puzzle.board;
        final measured = gradeCatsWithProof(CatsBoard(
          n: board.n, regions: board.regions, solution: const [],
        ));
        expect(measured.solved, isTrue);
        expect(measured.cost, cost, reason: 'level $level, board $variant');
        expect(measured.tier, 5);
        expect(countCatSolutions(board.regions, board.n), 1);
        final regionSizes = List<int>.filled(board.n, 0);
        for (final region in board.regions.expand((row) => row)) {
          regionSizes[region]++;
        }
        expect(regionSizes, everyElement(greaterThan(1)));
        expect(boards.add(board.regions.map((row) => row.join(',')).join('|')), isTrue);
      }
      previousCost = cost;
    }
  });

  test('levels 51–150 increase cost across both variants and require deeper proofs', () {
    expect(catsExpertFirstLevel + catsExpertBoards.length - 1, 150);
    final oldEnd = dealCatsLevel(50, 'probe')!.grade;
    var previousCost = oldEnd.cost;
    var previousTier = oldEnd.tier;
    final layouts = <String>{};
    final techniques = <CatsStep>{};

    for (final (index, variants) in catsExpertBoards.indexed) {
      final level = catsExpertFirstLevel + index;
      expect(variants, hasLength(2));
      var highestCost = previousCost;
      int? tier;
      for (var variant = 0; variant < variants.length; variant++) {
        final deal = dealCatsLevel(level, 'probe', boardVariant: variant)!;
        final board = deal.puzzle.board;
        final grade = gradeCatsWithProof(CatsBoard(
          n: board.n, regions: board.regions, solution: const [],
        ));
        expect(grade.solved, isTrue, reason: 'level $level, board $variant');
        expect(grade.cost, greaterThan(previousCost), reason: 'level $level');
        expect(grade.tier, greaterThanOrEqualTo(previousTier), reason: 'level $level');
        expect(grade.tier, tier ??= grade.tier);
        if (grade.cost > highestCost) highestCost = grade.cost;
        for (final entry in grade.uses.entries) {
          if (entry.value > 0) techniques.add(entry.key);
        }
        expect(catsSolved(board, board.solutionCells), isTrue);
        expect(countCatSolutions(board.regions, board.n), 1);
        final regionSizes = List<int>.filled(board.n, 0);
        for (final region in board.regions.expand((row) => row)) {
          regionSizes[region]++;
        }
        expect(regionSizes, everyElement(greaterThan(1)));
        for (var region = 0; region < board.n; region++) {
          expect(regionConnected(board.regions, board.n, region), isTrue);
        }
        expect(layouts.add(board.regions.map((row) => row.join()).join('|')), isTrue);
      }
      previousTier = tier!;
      previousCost = highestCost;
    }
    expect(techniques, containsAll([CatsStep.chain, CatsStep.nestedChain]));
    expect(previousTier, CatsStep.nestedChain.index + 1);
    expect(dealCatsLevel(151, 'probe')!.grade.cost, dealCatsLevel(150, 'probe')!.grade.cost);
  });

  test('🔴 окна идут вверх без перекрытий: приём сильнее или при том же — дороже', () {
    expect(catsLevelCount, greaterThanOrEqualTo(10));
    for (var k = 2; k <= catsLevelCount; k++) {
      final a = catsLevel(k - 1), b = catsLevel(k);
      final up = b.tier > a.tier || (b.tier == a.tier && b.minCost > a.maxCost);
      expect(up, isTrue, reason: 'ступень $k (приём ${b.tier}, цена ${b.minCost}…) не выше ступени ${k - 1}');
    }
  });

  test('🔴 каждая раздача — в окне своей ступени по перемеру, и решение единственно', () {
    for (var lv = 1; lv <= catsLevelCount; lv++) {
      final cfg = catsLevel(lv);
      final misses = <String>[];
      for (var i = 0; i < 12; i++) {
        final d = dealCatsLevel(lv, 'гейт|$lv|$i')!;
        final again = gradeCats(d.puzzle.board);
        if (!inCatsWindow(cfg, again)) misses.add('приём ${again.tier} цена ${again.cost}');
        expect(countCatSolutions(d.puzzle.board.regions, cfg.n), 1,
            reason: 'ступень $lv, раздача $i: решение не единственно');
      }
      final top = cfg.maxCost >= 1 << 29 ? '∞' : '${cfg.maxCost}';
      expect(misses, isEmpty,
          reason: 'ступень $lv (приём ${cfg.tier}, цена ${cfg.minCost}…$top): мимо окна ${misses.join(' · ')}');
    }
  });

  test('🔴 размер — не ось: поле на лестнице и растёт, и убывает, а мера только растёт', () {
    var shrinks = 0;
    for (var k = 2; k <= catsLevelCount; k++) {
      if (catsLevel(k).n < catsLevel(k - 1).n) shrinks++;
    }
    expect(shrinks, greaterThan(0), reason: 'лестница снова растит только размер — замер 01.10 показал, что он трудности не даёт');
  });

  test('отбор не зависает: при одной попытке карта всё равно есть', () {
    final d = dealCatsLevel(catsLevelCount, 'одна', attempts: 1);
    expect(d, isNotNull);
    expect(d!.grade.tier, inInclusiveRange(1, 5));
  });

  test('🔴 подсказок с ростом ступени не больше, ноль — никогда: 3 → 2 → 1, как у «Судоку»', () {
    // Отзыв ceaadcc0 (19.10): «3 подсказки сделали её лёгкой». Подсказка ставит кошку — делает
    // тот ход, ради которого ступень существует; три на перебор, нужный 1–2 раза, снимали его.
    expect(catsHintMax(catsLevel(1)), 3);
    expect(catsHintMax(catsLevel(catsLevelCount)), 1);
    for (var k = 2; k <= catsLevelCount; k++) {
      final a = catsHintMax(catsLevel(k - 1)), b = catsHintMax(catsLevel(k));
      expect(b, lessThanOrEqualTo(a), reason: 'ступень $k даёт подсказок больше, чем ${k - 1}');
      expect(b, greaterThanOrEqualTo(1), reason: 'ступень $k без подсказки вовсе');
    }
    // Перебор (приём 5) — верх лестницы: одна подсказка, а не три.
    for (var k = 1; k <= catsLevelCount; k++) {
      if (catsLevel(k).tier == 5) expect(catsHintMax(catsLevel(k)), 1, reason: 'ступень $k');
    }
  });

  test('уровень выше измеренного — последняя ступень, а не падение', () {
    expect(catsLevel(500), catsLevel(catsLevelCount));
    expect(catsLevel(0), catsLevel(1));
  });
}
