import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/size_ladder.dart';
import 'package:psygames_flutter/games/puzzles/soft_entry.dart';

/// МАТРИЦА МЯГКОГО ВХОДА — 17 режимов второй партии (21.12.2026).
///
/// Одна строка на механику: хаб и маршрут (сверяются с
/// `assets/puzzles/modes.json`), минимальная играбельная раздача движка,
/// реальный учебный формат (фрагмент → тренировка → зачёт), следующая
/// зачётная задача после шага и статус покрытия живыми касаниями. Метка
/// «лёгкая» и решаемость решателем приёмкой не считаются — прохождение
/// проверяет `tatham_soft_entry_phases_test` на настоящих тычках, а эта
/// матрица сторожит, что каталог не разошёлся с маршрутами и минимумами.
typedef MatrixRow = ({
  String hub,
  String practice,
  String scored,
  String format,
  String next,
  String tapStatus,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Матрица второй партии. `practice` — минимальная проверенная раздача,
  /// `scored` — зачётная доска шага, `next` — что движок раздаёт следующим
  /// (вторая ступень того же трека), `tapStatus` — где доказано прохождение:
  /// `widget` — живые касания на экране в `tatham_soft_entry_phases_test`.
  const matrix = <String, MatrixRow>{
    // ── Шахматы (/games/chess-hub) ───────────────────────────────────────
    'Pegs': (
      hub: '/games/chess-hub',
      practice: '4x4random',
      scored: '5x5random',
      format: 'фрагмент 1×3: прыжок через колышек',
      next: '7x7random',
      tapStatus: 'widget',
    ),
    'Signpost': (
      hub: '/games/chess-hub',
      practice: '3x3c',
      scored: '4x4c',
      format: 'фрагмент 2×2: стрелка на следующее число',
      next: '4x4',
      tapStatus: 'widget',
    ),
    'Inertia': (
      hub: '/games/chess-hub',
      practice: '5x4',
      scored: '10x8',
      format: 'фрагмент 1×4: скольжение до стены',
      next: '15x12',
      tapStatus: 'widget',
    ),
    // ── Счёт (/games/counting-hub) ───────────────────────────────────────
    'Mines': (
      hub: '/games/counting-hub',
      practice: '6x6n4',
      scored: '9x9n10',
      format: 'фрагмент 2×2: число считает мины вокруг',
      next: '12x12n25',
      tapStatus: 'widget',
    ),
    'Mosaic': (
      hub: '/games/counting-hub',
      practice: '3x3h0',
      scored: '3x3h0',
      format: 'фрагмент 2×2: подсказка считает себя и соседей',
      next: '5x5',
      tapStatus: 'widget',
    ),
    'Pattern': (
      hub: '/games/counting-hub',
      practice: '5x5',
      scored: '5x5',
      format: 'фрагмент 1×2: число ряда — длина заливки',
      next: '7x7',
      tapStatus: 'widget',
    ),
    'Range': (
      hub: '/games/counting-hub',
      practice: '3x3',
      scored: '4x4',
      format: 'фрагмент 1×2: число — размер белой области',
      next: '6x6',
      tapStatus: 'widget',
    ),
    'Magnets': (
      hub: '/games/counting-hub',
      practice: '4x3de',
      scored: '4x3de',
      format: 'фрагмент 2×1: у «+» есть «−»',
      next: '6x5de',
      tapStatus: 'widget',
    ),
    'Palisade': (
      hub: '/games/counting-hub',
      practice: '4x4n4',
      scored: '5x5n5',
      format: 'фрагмент 2×2: области заданного размера',
      next: '6x5n5',
      tapStatus: 'widget',
    ),
    'Light Up': (
      hub: '/games/counting-hub',
      practice: '3x3b20s0d0',
      scored: '4x4b20s0d0',
      format: 'фрагмент 1×2: лампа и число на стене',
      next: '6x6b20s0d0',
      tapStatus: 'widget',
    ),
    'Tents': (
      hub: '/games/counting-hub',
      practice: '4x4de',
      scored: '4x4de',
      format: 'фрагмент 1×2: у дерева своя палатка',
      next: '6x6de',
      tapStatus: 'widget',
    ),
    'Rectangles': (
      hub: '/games/counting-hub',
      practice: '3x3',
      scored: '4x4',
      format: 'фрагмент 2×2: число — площадь рамки',
      next: '6x6',
      tapStatus: 'widget',
    ),
    'Guess': (
      hub: '/games/counting-hub',
      practice: 'c3p2g6Bm',
      scored: 'c4p3g8Bm',
      format: 'фрагмент 1×4: точки ответа',
      next: 'c5p4g10Bm',
      tapStatus: 'widget',
    ),
    // ── Поиск (/games/search-hub) ────────────────────────────────────────
    'Dominosa': (
      hub: '/games/search-hub',
      practice: '1dt',
      scored: '3dt',
      format: 'фрагмент 1×2: пара чисел — костяшка',
      next: '4dt',
      tapStatus: 'widget',
    ),
    'Map': (
      hub: '/games/search-hub',
      practice: '5x5n5de',
      scored: '10x8n12de',
      format: 'фрагмент 2×2: соседям разные цвета',
      next: '20x15n30dn',
      tapStatus: 'widget',
    ),
    // ── Сортировка (/games/sorting-hub) ──────────────────────────────────
    'Flood': (
      hub: '/games/sorting-hub',
      practice: '8x8c3m5',
      scored: '12x12c3m0',
      format: 'фрагмент 2×2: заливка из угла',
      next: '12x12c4m0',
      tapStatus: 'widget',
    ),
    'Same Game': (
      hub: '/games/sorting-hub',
      practice: '5x5c3s2',
      scored: '5x5c3s2',
      format: 'фрагмент 2×2: группа снимается касанием',
      next: '5x10c3s2',
      tapStatus: 'widget',
    ),
  };

  late Map<String, dynamic> modesJson;
  setUpAll(() async {
    await PuzzleModes.load();
    modesJson = jsonDecode(
      File('assets/puzzles/modes.json').readAsStringSync(),
    ) as Map<String, dynamic>;
  });

  test('matrix covers exactly the 17 modes of the second batch', () {
    expect(matrix, hasLength(17));
    // Пилотная четвёрка остаётся в каталоге и не входит в эту матрицу.
    for (final pilot in ['Towers', 'Keen', 'Unequal', 'Solo']) {
      expect(matrix.containsKey(pilot), isFalse);
      expect(tathamSoftEntry(pilot), isNotNull, reason: pilot);
    }
  });

  test('every row: hub and route match modes.json', () {
    for (final entry in matrix.entries) {
      final mode = modesJson[entry.key] as Map<String, dynamic>;
      expect(mode['hub'], entry.value.hub, reason: entry.key);
      final config = PuzzleModes.all[entry.key]!;
      expect(
        '/games/puzzles?mode=${config.engineName}',
        '/games/puzzles?mode=${entry.key}',
        reason: '${entry.key}: standalone route',
      );
    }
  });

  test(
    'every row: catalog contract — demo, practice, scored, pinned deals',
    () {
      for (final entry in matrix.entries) {
        final mode = entry.key;
        final expected = entry.value;
        final plan = tathamSoftEntry(mode);
        expect(plan, isNotNull, reason: '$mode: no soft entry plan');
        expect(plan!.phases.map((p) => p.kind), [
          SoftEntryPhaseKind.demo,
          SoftEntryPhaseKind.practice,
          SoftEntryPhaseKind.scored,
        ], reason: '$mode: demo → practice → scored');
        final demo = plan.phases[0].demo!;
        expect(demo.rows, isNotEmpty, reason: '$mode: fragment');
        expect(
          demo.rows.every((r) => r.length == demo.rows.first.length),
          isTrue,
          reason: '$mode: fragment rows must be rectangular',
        );
        expect(
          demo.rows.expand((r) => r).where((c) => c.reveal),
          hasLength(1),
          reason: '$mode: exactly one shown move',
        );
        final practice = plan.phases[1];
        final scored = plan.phases[2];
        expect(practice.params, expected.practice, reason: '$mode: practice');
        expect(scored.params, expected.scored, reason: '$mode: scored');
        expect(practice.seed, isNotNull, reason: '$mode: pinned practice');
        expect(scored.seed, isNotNull, reason: '$mode: pinned scored');
        expect(
          practice.seed,
          isNot(scored.seed),
          reason: '$mode: practice and scored are different deals',
        );
        expect(
          practice.ruleKey,
          startsWith('softEntry'),
          reason: '$mode: one new technique key',
        );
        // Зачётная доска — то, что игрок реально получает следующей в своём
        // треке: вторая ступень должна существовать уже сейчас.
        final steps = puzzleSizeLadder(mode);
        if (steps.length > 1) {
          expect(
            steps[1].params,
            expected.next,
            reason: '$mode: next scored task in the size ladder',
          );
        }
      }
    },
  );

  test('all 42 modes have versioned separate practice and scored plans', () {
    expect(PuzzleModes.all, hasLength(42));
    for (final mode in PuzzleModes.all.keys) {
      final plan = tathamSoftEntry(mode)!;
      expect(plan.mode, mode);
      expect(plan.version, greaterThan(0));
      expect(
        plan.phases.map((p) => p.kind),
        SoftEntryPhaseKind.values,
        reason: mode,
      );
      final demo = plan.phases.first.demo!;
      expect(
        demo.rows.expand((r) => r).where((c) => c.reveal),
        hasLength(1),
        reason: mode,
      );
      expect(
        demo.rows.every((row) => row.length == demo.rows[0].length),
        isTrue,
        reason: mode,
      );
      expect(softEntryRuleKeys, contains(demo.ruleKey), reason: mode);
      expect(plan.phases[1].seed, isNotNull, reason: mode);
      expect(plan.scored.seed, isNotNull, reason: mode);
      expect(plan.phases[1].seed, isNot(plan.scored.seed), reason: mode);
      for (final phase in plan.phases.skip(1)) {
        expect(plan.stepOf(phase).title, isNotEmpty, reason: mode);
      }
    }
  });

  test('every row: rule key is bundled in all twelve dictionaries', () {
    const locales = [
      'ru',
      'en',
      'es',
      'de',
      'zh',
      'hi',
      'pt',
      'fr',
      'it',
      'ja',
      'ko',
      'ar',
    ];
    final dicts = {
      for (final code in locales)
        code: jsonDecode(
          File('assets/l10n/$code.json').readAsStringSync(),
        ) as Map<String, dynamic>,
    };
    for (final mode in PuzzleModes.all.keys) {
      final plan = tathamSoftEntry(mode)!;
      for (final phase in plan.phases) {
        for (final code in locales) {
          expect(
            dicts[code]!.containsKey(phase.ruleKey),
            isTrue,
            reason: '$code missing ${phase.ruleKey}',
          );
        }
      }
    }
  });
}
