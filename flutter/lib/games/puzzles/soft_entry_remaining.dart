part of 'soft_entry.dart';

// Small, mode-specific demonstrations plus two independently playable deals.
// These seeds are fenced from the pilot and counting catalog. Source tasks in
// existing trails are immutable; the screen can use their exact scored deal.
final _remainingSoftEntryPlans = Map<String, SoftEntryPlan>.fromEntries([
  _entry(
    'Slide',
    'puzzlesSlideDesc',
    0,
    '6x5m25',
    '7x6m25',
    [
      ['▣', '·'],
      ['■', '■'],
    ],
    '▣',
    arrow: true,
    scoredSeed: 1109544090,
  ),
  _entry(
    'Sokoban',
    'puzzlesSokobanDesc',
    1,
    '6x6',
    '8x8',
    [
      ['●', '▣', '◎'],
    ],
    '▣',
    from: 1,
    targetCol: 2,
  ),
  _entry('Net', 'puzzlesNetDesc', 2, '2x2', '3x3', [
    ['╺', '╵'],
    ['·', '·'],
  ], '╸'),
  _entry(
    'Netslide',
    'puzzlesNetslideDesc',
    3,
    '2x2m1',
    '3x3b1',
    [
      ['╺', '┐'],
      ['╷', '└'],
    ],
    '╺',
    arrow: true,
    shifted: true,
  ),
  _entry(
    'Twiddle',
    'puzzlesTwiddleDesc',
    4,
    '2x2n2',
    '3x3n2',
    [
      ['3', '1'],
      ['4', '2'],
    ],
    '2',
    rotated: true,
  ),
  _entry(
    'Cube',
    'puzzlesCubeDesc',
    5,
    'c4x4',
    'c4x4',
    [
      ['□', '◆'],
    ],
    '■',
    arrow: true,
    practiceTitle: '4×4',
    scoredTitle: '4×4',
  ),
  _entry(
    'Flip',
    'puzzlesFlipDesc',
    6,
    '2x2c',
    '3x3c',
    [
      ['●', '○'],
      ['·', '·'],
    ],
    '●',
    crossFlip: true,
  ),
  _entry(
    'Sixteen',
    'puzzlesSixteenDesc',
    7,
    '2x2',
    '3x3',
    [
      ['2', '1'],
      ['3', '4'],
    ],
    '2',
    shifted: true,
  ),
  _entry(
    'Fifteen',
    'puzzlesFifteenDesc',
    8,
    '2x2',
    '3x3',
    [
      ['1', '2'],
      ['3', '·'],
    ],
    '3',
    from: 0,
    targetRow: 1,
  ),
  _entry(
    'Untangle',
    'puzzlesUntangleDesc',
    9,
    '4',
    '5',
    [
      ['●', '╳'],
      ['·', '●'],
    ],
    '●',
    arrow: true,
  ),
  _entry('Loopy', 'puzzlesLoopyDesc', 10, '3x3t0de', '4x4t0de', [
    ['●', '·', '●'],
    ['│', '3', '│'],
  ], '─'),
  _entry(
    'Pearl',
    'puzzlesPearlDesc',
    11,
    '5x5de',
    '6x6de',
    [
      ['─', '○', '·'],
    ],
    '─',
    targetCol: 2,
  ),
  _entry(
    'Bridges',
    'puzzlesBridgesDesc',
    12,
    '3x3i30e10m2d0',
    '4x4i30e10m2d0',
    [
      ['①', '·', '①'],
    ],
    '─',
  ),
  _entry('Train Tracks', 'puzzlesTracksDesc', 13, '4x4de', '5x5de', [
    ['═', '·'],
    ['·', '║'],
  ], '╗'),
  _entry(
    'Galaxies',
    'puzzlesGalaxiesDesc',
    14,
    '3x3dn',
    '4x4dn',
    [
      ['·', '✦', '·'],
      ['·', '·', '·'],
    ],
    '│',
    targetCol: 2,
  ),
  _entry('Slant', 'puzzlesSlantDesc', 15, '2x2de', '3x3de', [
    ['①', '·'],
    ['·', '·'],
  ], '╲'),
  _entry(
    'Black Box',
    'puzzlesBlackBoxDesc',
    16,
    'w2h2m1M1',
    'w3h3m1M1',
    [
      ['→', '·', '·'],
    ],
    '●',
    practiceTitle: '2×2',
    scoredTitle: '3×3',
  ),
  _entry('Singles', 'puzzlesSinglesDesc', 17, '3x3de', '4x4de', [
    ['2', '2'],
    ['1', '3'],
  ], '×'),
  _entry('Filling', 'puzzlesFillingDesc', 18, '2x2', '4x4', [
    ['2', '·'],
    ['3', '·'],
  ], '2'),
  _entry('Undead', 'puzzlesUndeadDesc', 19, '3x3de', '4x4de', [
    ['🪞', '·'],
    ['·', '1'],
  ], '👻'),
  _entry(
    'Unruly',
    'puzzlesUnrulyDesc',
    20,
    '6x6',
    '6x6',
    [
      ['●', '●', '·'],
    ],
    '○',
    targetCol: 2,
  ),
]);

MapEntry<String, SoftEntryPlan> _entry(
  String mode,
  String ruleKey,
  int index,
  String practice,
  String scored,
  List<List<String>> cells,
  String answer, {
  int targetRow = 0,
  int targetCol = 1,
  bool arrow = false,
  int? from,
  bool rotated = false,
  bool shifted = false,
  bool crossFlip = false,
  int? practiceSeed,
  int? scoredSeed,
  String? practiceTitle,
  String? scoredTitle,
}) {
  final firstSeed = 202612400 + 2 * index;
  List<List<String?>>? after;
  if (rotated) {
    after = [
      [cells[0][1], cells[1][1]],
      [cells[0][0], cells[1][0]],
    ];
  } else if (shifted) {
    after = [
      [cells[0][1], cells[0][0]],
      cells[1],
    ];
  } else if (crossFlip) {
    after = [
      ['○', '●'],
      ['·', '●'],
    ];
  }
  return MapEntry(
    mode,
    SoftEntryPlan(
      mode: mode,
      phases: [
        SoftEntryPhase.demo(
          SoftEntryDemo.fragment(
            ruleKey: ruleKey,
            mark: SoftEntryDemoMark.fragment,
            rows: [
              for (final (r, row) in cells.indexed)
                [
                  for (final (c, symbol) in row.indexed)
                    SoftEntryDemoCell(
                      glyph: r == targetRow && c == targetCol ? answer : symbol,
                      beforeGlyph: symbol,
                      afterGlyph: after?[r][c],
                      reveal: r == targetRow && c == targetCol,
                      clears: from != null && r == targetRow && c == from,
                    ),
                ],
            ],
            arrow: arrow || from != null
                ? (
                    fromRow: targetRow,
                    fromCol: from ?? 0,
                    toRow: targetRow,
                    toCol: targetCol,
                  )
                : null,
          ),
        ),
        SoftEntryPhase.playable(
          kind: SoftEntryPhaseKind.practice,
          params: practice,
          seed: practiceSeed ?? firstSeed,
          ruleKey: ruleKey,
          title: practiceTitle,
        ),
        SoftEntryPhase.playable(
          kind: SoftEntryPhaseKind.scored,
          params: scored,
          seed: scoredSeed ?? firstSeed + 1,
          ruleKey: ruleKey,
          title: scoredTitle,
        ),
      ],
    ),
  );
}
