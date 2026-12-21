import 'ladder.dart';

part 'soft_entry_remaining.dart';

/// 🔴 ВЕРСИЯ КОНТРАКТА МЯГКОГО ВХОДА. Любая смена состава фаз, параметров или
/// раздач поднимает версию: сохранения фаз живут под этим номером (схема
/// [ResumeStore]), и старая запись НЕ перечитывается новым каталогом — доска,
/// которой не было в старой версии, не подставляется под старую запись.
const tathamSoftEntryVersion = 1;

/// Фаза одного шага тропы. Подготовительные фазы ([demo], [practice]) не дают
/// исхода: лестница, звёзды, отчёт и генератор исходов о них не узнают. Один
/// результат шага даёт только самостоятельная зачётная доска ([scored]).
enum SoftEntryPhaseKind { demo, practice, scored }

/// Чем подписан учебный фрагмент. Пилотная четвёрка: краевые подсказки
/// «Небоскрёбов», рамка-сумма «Клеток с арифметикой», знак «Неравенств»,
/// законченный блок «Судоку Тэтхэма». Вторая партия — по одному приёму на
/// механику: прыжок, стрелка, скольжение, счёт мин, область, пара полюсов,
/// рамка-площадь, точки ответа, заливка, группа.
enum SoftEntryDemoMark {
  fragment,
  // Пилот (21.12.2026, первая партия из четырёх жалоб).
  towersClues,
  keenCage,
  unequalSign,
  soloBlock,
  // Вторая партия — Шахматы.
  pegJump,
  signpostArrow,
  inertiaSlide,
  // Вторая партия — Счёт.
  minesCount,
  mosaicClue,
  patternClue,
  rangeArea,
  magnetPair,
  palisadeRegion,
  lightBeam,
  tentsPair,
  rectangleArea,
  guessFeedback,
  // Вторая партия — Поиск.
  dominoPair,
  mapColours,
  // Вторая партия — Сортировка.
  floodFill,
  sameGroup,
}

/// Клетка учебного фрагмента мягкого входа. Цифровые механики держат [digit],
/// символьные — [glyph] («+», «−», дерево, палатка), цветовые — [tone]
/// (номер цветовой роли, 0 — обычная клетка). Разметку читают по [mark]:
/// круги у «Колышков» и «Ламп», заливки у «Карты» и «Наводнения».
class SoftEntryDemoCell {
  const SoftEntryDemoCell({
    this.digit,
    this.glyph,
    this.beforeGlyph,
    this.afterGlyph,
    this.tone = 0,
    this.reveal = false,
    this.clears = false,
    this.recolours = false,
  });

  final int? digit;
  final String? glyph;
  final String? beforeGlyph;
  final String? afterGlyph;
  final int tone;

  /// Клетка показываемого хода: содержимое скрыто до «Показать ход».
  final bool reveal;

  /// По показу клетка пустеет (прыжок «Колышков», снятие группы «Одинаковых»).
  final bool clears;

  /// По показу клетка принимает тон хода (заливка «Наводнения»).
  final bool recolours;
}

/// Стрелка показываемого хода: от клетки к клетке фрагмента.
typedef SoftEntryDemoArrow = ({int fromRow, int fromCol, int toRow, int toCol});

/// Учебный фрагмент мягкого входа — несколько клеток реальной ситуации и
/// ОДИН показываемый ход. Это не полная доска и не зачётная победа: кнопка
/// «Показать ход» раскрывает ход, «Дальше» открывает самостоятельную доску.
class SoftEntryDemo {
  const SoftEntryDemo._({
    required this.ruleKey,
    required this.rows,
    required this.mark,
    this.arrow,
    this.clue,
    this.outlineOnReveal = false,
  });

  /// Цифровой фрагмент пилота: сетка с числами, ровно одна скрытая клетка —
  /// показываемый ход ([target] ← [answer]).
  factory SoftEntryDemo.digits({
    required String ruleKey,
    required List<List<int?>> cells,
    required ({int row, int col}) target,
    required int answer,
    required SoftEntryDemoMark mark,
  }) =>
      SoftEntryDemo._(
        ruleKey: ruleKey,
        mark: mark,
        rows: [
          for (final (r, row) in cells.indexed)
            [
              for (final (c, digit) in row.indexed)
                SoftEntryDemoCell(
                  digit: r == target.row && c == target.col ? answer : digit,
                  reveal: r == target.row && c == target.col,
                ),
            ],
        ],
      );

  /// Символьно-цветовой фрагмент нечисловых механик: клетки с цифрами,
  /// глифами и цветовыми ролями, стрелка хода, краевая подсказка и рамка
  /// области, появляющаяся по показу.
  const factory SoftEntryDemo.fragment({
    required String ruleKey,
    required List<List<SoftEntryDemoCell>> rows,
    required SoftEntryDemoMark mark,
    SoftEntryDemoArrow? arrow,
    String? clue,
    bool outlineOnReveal,
  }) = SoftEntryDemo._;

  /// Ключ словаря с ОДНИМ новым приёмом, который показывает фрагмент.
  final String ruleKey;

  /// Клетки фрагмента по рядам; ряды одинаковой длины.
  final List<List<SoftEntryDemoCell>> rows;

  final SoftEntryDemoMark mark;

  /// Стрелка показываемого хода (прыжок, направление, скольжение).
  final SoftEntryDemoArrow? arrow;

  /// Краевая подсказка фрагмента (число ряда, счёт палаток).
  final String? clue;

  /// Рамка области (прямоугольник, костяшка) рисуется только после показа.
  final bool outlineOnReveal;

  /// Цифровой вид пилотного фрагмента: числа клеток, `null` — скрытая клетка
  /// показываемого хода ([target]).
  List<List<int?>> get cells => [
        for (final row in rows)
          [for (final cell in row) cell.reveal ? null : cell.digit],
      ];

  /// Клетка, куда ставится показываемый ход.
  ({int row, int col}) get target {
    for (var r = 0; r < rows.length; r++) {
      for (var c = 0; c < rows[r].length; c++) {
        if (rows[r][c].reveal) return (row: r, col: c);
      }
    }
    throw StateError('$ruleKey: no revealed move cell');
  }

  /// Число, которое показывает ход (0 у символьно-цветовых фрагментов).
  int get answer {
    final at = target;
    return rows[at.row][at.col].digit ?? 0;
  }
}

class SoftEntryPhase {
  const SoftEntryPhase._({
    required this.kind,
    required this.params,
    required this.seed,
    this.title,
    this._ruleKey,
    this.demo,
  });
  const SoftEntryPhase.demo(SoftEntryDemo demo)
      : this._(
          kind: SoftEntryPhaseKind.demo,
          params: '',
          seed: null,
          demo: demo,
        );
  const SoftEntryPhase.playable({
    required SoftEntryPhaseKind kind,
    required String params,
    required int? seed,
    required String ruleKey,
    String? title,
  }) : this._(
          kind: kind,
          params: params,
          seed: seed,
          ruleKey: ruleKey,
          title: title,
        );

  final SoftEntryPhaseKind kind;

  /// Параметры движка в грамматике автора. Пусто у учебного фрагмента.
  final String params;

  /// Закреплённое зерно: «лёгкая» — это проверенная заранее раздача, а не
  /// случайная доска от часов.
  final int? seed;

  /// Подпись ступени там, где грамматика не размер поля («n3» у «Доминосек»,
  /// «c4p3» у «Отгадки»). Числа-размеры подписываются из [params].
  final String? title;

  final String? _ruleKey;
  final SoftEntryDemo? demo;

  /// Ключ словаря с приёмом, который фаза вводит или закрепляет.
  String get ruleKey => demo?.ruleKey ?? _ruleKey!;

  bool get playable => kind != SoftEntryPhaseKind.demo;
}

/// Мягкий вход одной механики: версия, фазы одного шага тропы и ключ отметки
/// «механика доказанно пройдена» — по ней повторный урок не навязывается.
class SoftEntryPlan {
  const SoftEntryPlan({required this.mode, required this.phases});

  final String mode;
  final List<SoftEntryPhase> phases;

  int get version => tathamSoftEntryVersion;

  SoftEntryPhase get scored => phases.firstWhere(
        (p) => p.kind == SoftEntryPhaseKind.scored,
      );

  /// Ступень лестницы размеров, которую играет зачётная фаза (1 — первая).
  int get scoredLadderLevel => 1;

  /// ID игры для [ResumeStore] фаз — своё пространство ключей, старые
  /// сохранения `puzzles_native_*` оно не читает и не перепривязывает.
  String get resumeId =>
      'puzzles_soft_${mode.toLowerCase().replaceAll(RegExp(r'\s+'), '_')}';

  /// Отметка освоения этой версии входа: пишется только самостоятельной
  /// зачётной победой. Ключ версионируется вместе с каталогом.
  String doneKey(String profile) =>
      'psygames_puzzles_soft_${mode.toLowerCase()}_done_v${tathamSoftEntryVersion}_$profile';

  /// Ступень каталога как шаг доски: подпись считается из СТОРОНЫ поля
  /// (`2x2db` у «Судоку Тэтхэма» — честные 4×4, а не «2×2»), а там, где
  /// грамматика не размер («1dt», «c3p2g6Bm»), берётся явная подпись фазы.
  PuzzleStep stepOf(SoftEntryPhase phase) {
    final title = phase.title;
    if (title != null) return PuzzleStep(title, phase.params, [StepPart(text: title)], phase.seed);
    final sizePattern = RegExp(r'^(\d+)(?:x(\d+))?');
    final match = sizePattern.firstMatch(phase.params)!;
    final width = int.parse(match[1]!);
    final height = int.tryParse(match[2] ?? '');
    final side = mode == 'Solo' ? width * (height ?? 1) : width;
    final other = mode == 'Solo' ? side : height ?? side;
    final label = '$side×$other';
    return PuzzleStep(label, phase.params, [StepPart(text: label)], phase.seed);
  }
}

/// Каталог по modeId для всех режимов. Незнакомое имя не создаёт новый план.
///
/// Раздачи закреплены зерном и проверяются пробой `tatham_soft_entry_phases_test`:
/// каждая фаза решается настоящими ходами на связанной библиотеке движка.
/// Матрица второй партии (хаб, минимум, формат, следующая зачётная) —
/// `tatham_soft_entry_matrix_test`.
SoftEntryPlan? tathamSoftEntry(String mode) => _catalog[mode];

/// Зерна второй партии: своя сотня, чтобы не пересекаться с пилотными
/// (202612211–202612218) и с зерном лестницы Счёта (20261210+).
const _seedBase = 202612300;

/// Зачётные доски второй партии «Счёта» — первая ступень их действующей
/// лестницы размеров (`sudokuCountingTrailSteps`, зерно 20261210): старые
/// раздачи не переезжают, мягкий вход играет ту же проверенную доску.
final _catalog = <String, SoftEntryPlan>{
  // ── Первая партия (пилот). Записи не меняются. ─────────────────────────
  'Towers': SoftEntryPlan(
    mode: 'Towers',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.digits(
          ruleKey: 'softEntryTowersRule',
          cells: [
            [1, null],
            [2, 1],
          ],
          target: (row: 0, col: 1),
          answer: 2,
          mark: SoftEntryDemoMark.towersClues,
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '3de',
        seed: 202612211,
        ruleKey: 'softEntryTowersRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '4de',
        seed: 202612212,
        ruleKey: 'softEntryTowersRule',
      ),
    ],
  ),
  'Keen': SoftEntryPlan(
    mode: 'Keen',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.digits(
          ruleKey: 'softEntryKeenRule',
          cells: [
            [1, null],
            [2, 1],
          ],
          target: (row: 0, col: 1),
          answer: 2,
          mark: SoftEntryDemoMark.keenCage,
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '3de',
        seed: 202612213,
        ruleKey: 'softEntryKeenRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '4de',
        seed: 202612214,
        ruleKey: 'softEntryKeenRule',
      ),
    ],
  ),
  'Unequal': SoftEntryPlan(
    mode: 'Unequal',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.digits(
          ruleKey: 'softEntryUnequalRule',
          cells: [
            [1, null],
            [2, 1],
          ],
          target: (row: 0, col: 1),
          answer: 2,
          mark: SoftEntryDemoMark.unequalSign,
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '3de',
        seed: 202612215,
        ruleKey: 'softEntryUnequalRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '4de',
        seed: 202612216,
        ruleKey: 'softEntryUnequalRule',
      ),
    ],
  ),
  'Solo': SoftEntryPlan(
    mode: 'Solo',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.digits(
          ruleKey: 'softEntrySoloRule',
          cells: [
            [4, 3],
            [2, null],
          ],
          target: (row: 1, col: 1),
          answer: 1,
          mark: SoftEntryDemoMark.soloBlock,
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '2x2db',
        seed: 202612217,
        ruleKey: 'softEntrySoloRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '2x2db',
        seed: 202612218,
        ruleKey: 'softEntrySoloRule',
      ),
    ],
  ),
  // ── Вторая партия · Шахматы ────────────────────────────────────────────
  'Pegs': SoftEntryPlan(
    mode: 'Pegs',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryPegsRule',
          mark: SoftEntryDemoMark.pegJump,
          arrow: (fromRow: 0, fromCol: 0, toRow: 0, toCol: 2),
          rows: [
            [
              SoftEntryDemoCell(tone: 1, clears: true),
              SoftEntryDemoCell(tone: 1, clears: true),
              SoftEntryDemoCell(tone: 1, reveal: true),
            ],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '4x4random',
        seed: _seedBase + 1,
        ruleKey: 'softEntryPegsRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '5x5random',
        seed: _seedBase + 2,
        ruleKey: 'softEntryPegsRule',
      ),
    ],
  ),
  'Signpost': SoftEntryPlan(
    mode: 'Signpost',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntrySignpostRule',
          mark: SoftEntryDemoMark.signpostArrow,
          arrow: (fromRow: 0, fromCol: 0, toRow: 0, toCol: 1),
          rows: [
            [SoftEntryDemoCell(digit: 1), SoftEntryDemoCell(digit: 2, reveal: true)],
            [SoftEntryDemoCell(digit: 3), SoftEntryDemoCell(digit: 4)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '3x3c',
        seed: _seedBase + 3,
        ruleKey: 'softEntrySignpostRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '4x4c',
        seed: _seedBase + 4,
        ruleKey: 'softEntrySignpostRule',
      ),
    ],
  ),
  'Inertia': SoftEntryPlan(
    mode: 'Inertia',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryInertiaRule',
          mark: SoftEntryDemoMark.inertiaSlide,
          arrow: (fromRow: 0, fromCol: 0, toRow: 0, toCol: 2),
          rows: [
            [
              SoftEntryDemoCell(tone: 1, clears: true),
              SoftEntryDemoCell(glyph: '◆', clears: true),
              SoftEntryDemoCell(tone: 1, reveal: true),
              SoftEntryDemoCell(tone: 9),
            ],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '5x4',
        seed: _seedBase + 5,
        ruleKey: 'softEntryInertiaRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '10x8',
        seed: _seedBase + 6,
        ruleKey: 'softEntryInertiaRule',
      ),
    ],
  ),
  // ── Вторая партия · Счёт ───────────────────────────────────────────────
  'Mines': SoftEntryPlan(
    mode: 'Mines',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryMinesRule',
          mark: SoftEntryDemoMark.minesCount,
          rows: [
            [SoftEntryDemoCell(digit: 1), SoftEntryDemoCell(glyph: '●', tone: 9, reveal: true)],
            [SoftEntryDemoCell(), SoftEntryDemoCell()],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '6x6n4',
        seed: _seedBase + 7,
        ruleKey: 'softEntryMinesRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '9x9n10',
        seed: _seedBase + 8,
        ruleKey: 'softEntryMinesRule',
      ),
    ],
  ),
  'Mosaic': SoftEntryPlan(
    mode: 'Mosaic',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryMosaicRule',
          mark: SoftEntryDemoMark.mosaicClue,
          rows: [
            [SoftEntryDemoCell(digit: 3), SoftEntryDemoCell(tone: 1)],
            [SoftEntryDemoCell(tone: 1), SoftEntryDemoCell(tone: 1, reveal: true)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '3x3h0',
        seed: _seedBase + 9,
        ruleKey: 'softEntryMosaicRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '3x3h0',
        seed: 20261210,
        ruleKey: 'softEntryMosaicRule',
      ),
    ],
  ),
  'Pattern': SoftEntryPlan(
    mode: 'Pattern',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryPatternRule',
          mark: SoftEntryDemoMark.patternClue,
          clue: '2',
          rows: [
            [SoftEntryDemoCell(tone: 1), SoftEntryDemoCell(tone: 1, reveal: true)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '5x5',
        seed: _seedBase + 10,
        ruleKey: 'softEntryPatternRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '5x5',
        seed: 20261210,
        ruleKey: 'softEntryPatternRule',
      ),
    ],
  ),
  'Range': SoftEntryPlan(
    mode: 'Range',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryRangeRule',
          mark: SoftEntryDemoMark.rangeArea,
          rows: [
            [SoftEntryDemoCell(digit: 2), SoftEntryDemoCell(tone: 1, reveal: true)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '3x3',
        seed: _seedBase + 11,
        ruleKey: 'softEntryRangeRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '4x4',
        seed: 20261210,
        ruleKey: 'softEntryRangeRule',
      ),
    ],
  ),
  'Magnets': SoftEntryPlan(
    mode: 'Magnets',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryMagnetsRule',
          mark: SoftEntryDemoMark.magnetPair,
          outlineOnReveal: true,
          rows: [
            [SoftEntryDemoCell(glyph: '+')],
            [SoftEntryDemoCell(glyph: '−', reveal: true)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '4x3de',
        seed: _seedBase + 12,
        ruleKey: 'softEntryMagnetsRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '4x3de',
        seed: 20261210,
        ruleKey: 'softEntryMagnetsRule',
      ),
    ],
  ),
  'Palisade': SoftEntryPlan(
    mode: 'Palisade',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryPalisadeRule',
          mark: SoftEntryDemoMark.palisadeRegion,
          clue: '2',
          rows: [
            [SoftEntryDemoCell(tone: 1), SoftEntryDemoCell(tone: 1, reveal: true)],
            [SoftEntryDemoCell(tone: 2), SoftEntryDemoCell(tone: 2)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '4x4n4',
        seed: _seedBase + 13,
        ruleKey: 'softEntryPalisadeRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '5x5n5',
        seed: 20261210,
        ruleKey: 'softEntryPalisadeRule',
      ),
    ],
  ),
  'Light Up': SoftEntryPlan(
    mode: 'Light Up',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryLightUpRule',
          mark: SoftEntryDemoMark.lightBeam,
          rows: [
            [SoftEntryDemoCell(digit: 1, tone: 9), SoftEntryDemoCell(glyph: '●', tone: 3, reveal: true)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '3x3b20s0d0',
        seed: _seedBase + 14,
        ruleKey: 'softEntryLightUpRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '4x4b20s0d0',
        seed: 20261210,
        ruleKey: 'softEntryLightUpRule',
      ),
    ],
  ),
  'Tents': SoftEntryPlan(
    mode: 'Tents',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryTentsRule',
          mark: SoftEntryDemoMark.tentsPair,
          clue: '1',
          rows: [
            [SoftEntryDemoCell(glyph: '♣'), SoftEntryDemoCell(glyph: '▲', reveal: true)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '4x4de',
        seed: _seedBase + 15,
        ruleKey: 'softEntryTentsRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '4x4de',
        seed: 20261210,
        ruleKey: 'softEntryTentsRule',
      ),
    ],
  ),
  'Rectangles': SoftEntryPlan(
    mode: 'Rectangles',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryRectanglesRule',
          mark: SoftEntryDemoMark.rectangleArea,
          outlineOnReveal: true,
          rows: [
            [SoftEntryDemoCell(digit: 4), SoftEntryDemoCell()],
            [SoftEntryDemoCell(), SoftEntryDemoCell(reveal: true)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '3x3',
        seed: _seedBase,
        ruleKey: 'softEntryRectanglesRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '4x4',
        seed: 20261210,
        ruleKey: 'softEntryRectanglesRule',
      ),
    ],
  ),
  'Guess': SoftEntryPlan(
    mode: 'Guess',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryGuessRule',
          mark: SoftEntryDemoMark.guessFeedback,
          rows: [
            [
              SoftEntryDemoCell(tone: 1),
              SoftEntryDemoCell(tone: 2),
              SoftEntryDemoCell(tone: 1),
              SoftEntryDemoCell(glyph: '●', tone: 9, reveal: true),
            ],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: 'c3p2g6Bm',
        seed: _seedBase + 17,
        ruleKey: 'softEntryGuessRule',
        title: 'c3·p2',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: 'c4p3g8Bm',
        seed: _seedBase + 18,
        ruleKey: 'softEntryGuessRule',
        title: 'c4·p3',
      ),
    ],
  ),
  // ── Вторая партия · Поиск ──────────────────────────────────────────────
  'Dominosa': SoftEntryPlan(
    mode: 'Dominosa',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryDominosaRule',
          mark: SoftEntryDemoMark.dominoPair,
          outlineOnReveal: true,
          rows: [
            [SoftEntryDemoCell(digit: 0), SoftEntryDemoCell(digit: 1, reveal: true)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '1dt',
        seed: _seedBase + 19,
        ruleKey: 'softEntryDominosaRule',
        title: 'n1',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '3dt',
        seed: _seedBase + 20,
        ruleKey: 'softEntryDominosaRule',
        title: 'n3',
      ),
    ],
  ),
  'Map': SoftEntryPlan(
    mode: 'Map',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryMapRule',
          mark: SoftEntryDemoMark.mapColours,
          rows: [
            [SoftEntryDemoCell(tone: 1), SoftEntryDemoCell(tone: 2, reveal: true)],
            [SoftEntryDemoCell(tone: 2), SoftEntryDemoCell(tone: 1)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '5x5n5de',
        seed: _seedBase + 21,
        ruleKey: 'softEntryMapRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '10x8n12de',
        seed: _seedBase + 22,
        ruleKey: 'softEntryMapRule',
      ),
    ],
  ),
  // ── Вторая партия · Сортировка ─────────────────────────────────────────
  'Flood': SoftEntryPlan(
    mode: 'Flood',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntryFloodRule',
          mark: SoftEntryDemoMark.floodFill,
          rows: [
            [SoftEntryDemoCell(tone: 1, recolours: true), SoftEntryDemoCell(tone: 2, reveal: true)],
            [SoftEntryDemoCell(tone: 2), SoftEntryDemoCell(tone: 2)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '8x8c3m5',
        seed: _seedBase,
        ruleKey: 'softEntryFloodRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '12x12c3m0',
        seed: _seedBase + 2,
        ruleKey: 'softEntryFloodRule',
      ),
    ],
  ),
  'Same Game': SoftEntryPlan(
    mode: 'Same Game',
    phases: [
      SoftEntryPhase.demo(
        SoftEntryDemo.fragment(
          ruleKey: 'softEntrySameGameRule',
          mark: SoftEntryDemoMark.sameGroup,
          rows: [
            [SoftEntryDemoCell(tone: 1, clears: true), SoftEntryDemoCell(tone: 1, reveal: true, clears: true)],
            [SoftEntryDemoCell(tone: 2), SoftEntryDemoCell(tone: 2)],
          ],
        ),
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.practice,
        params: '5x5c3s2',
        seed: _seedBase + 1,
        ruleKey: 'softEntrySameGameRule',
      ),
      SoftEntryPhase.playable(
        kind: SoftEntryPhaseKind.scored,
        params: '5x5c3s2',
        seed: _seedBase + 2,
        ruleKey: 'softEntrySameGameRule',
      ),
    ],
  ),
  ..._remainingSoftEntryPlans,
};

/// Ключи приёмов мягкого входа — словарь вырезает их по списку (`embed-l10n`
/// читает объявленные списки `…Keys`, вызова литералом у динамических ключей
/// нет). Любой новый режим каталога обязан попасть сюда, иначе его текст не
/// доедет ни до одного экрана.
const softEntryRuleKeys = <String>[
  'softEntryTowersRule',
  'softEntryKeenRule',
  'softEntryUnequalRule',
  'softEntrySoloRule',
  'softEntryPegsRule',
  'softEntrySignpostRule',
  'softEntryInertiaRule',
  'softEntryMinesRule',
  'softEntryMosaicRule',
  'softEntryPatternRule',
  'softEntryRangeRule',
  'softEntryMagnetsRule',
  'softEntryPalisadeRule',
  'softEntryLightUpRule',
  'softEntryTentsRule',
  'softEntryRectanglesRule',
  'softEntryGuessRule',
  'softEntryDominosaRule',
  'softEntryMapRule',
  'softEntryFloodRule',
  'softEntrySameGameRule',
  'puzzlesSlideDesc',
  'puzzlesSokobanDesc',
  'puzzlesNetDesc',
  'puzzlesNetslideDesc',
  'puzzlesTwiddleDesc',
  'puzzlesCubeDesc',
  'puzzlesFlipDesc',
  'puzzlesSixteenDesc',
  'puzzlesFifteenDesc',
  'puzzlesUntangleDesc',
  'puzzlesLoopyDesc',
  'puzzlesPearlDesc',
  'puzzlesBridgesDesc',
  'puzzlesTracksDesc',
  'puzzlesGalaxiesDesc',
  'puzzlesSlantDesc',
  'puzzlesBlackBoxDesc',
  'puzzlesSinglesDesc',
  'puzzlesFillingDesc',
  'puzzlesUndeadDesc',
  'puzzlesUnrulyDesc',
];
