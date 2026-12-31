import 'contact_packing.dart';
import 'course.dart';
import 'model.dart';
import 'sight_packing.dart';

const placementTitleKeys = <String>[
  'wwBlokus',
  'wwKissingPolyominoes',
  'wwPentasight',
  'wwTetrasight',
  'wwShapeFiller',
];
const placementRuleKeys = <String>[
  'wwBlokusRule',
  'wwKissingPolyominoesRule',
  'wwSightRule',
  'wwSightRule',
  'wwShapeFillerRule',
];

enum PlacementVariant {
  blokus('blokus'),
  kissing('kissing-polyominoes'),
  pentasight('pentasight'),
  tetrasight('tetrasight'),
  shapeFiller('shape-filler');

  const PlacementVariant(this.slug);
  final String slug;

  String get titleKey => placementTitleKeys[index];
  String get ruleKey => placementRuleKeys[index];
  String get route => '/games/pentomino?mode=$slug';
  String get gameId => 'pentomino_${slug.replaceAll('-', '_')}';
  List<PlacementLevel> get levels => _courses[this]!;
}

const _corner = [Cell(0, 0), Cell(1, 0), Cell(0, 1)];
const _bar = [Cell(0, 0), Cell(1, 0), Cell(2, 0)];
const _zig = [Cell(0, 0), Cell(1, 0), Cell(1, 1), Cell(2, 1)];
const _tee = [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(1, 1)];
const _hook = [Cell(0, 0), Cell(0, 1), Cell(0, 2), Cell(0, 3), Cell(1, 3)];

PlacementMove _at(int x, int y, [int turns = 0, bool mirror = false]) =>
    (cell: Cell(x, y), turns: turns, mirror: mirror);

PlacementLevel _level(
  PlacementVariant mode,
  int width,
  int height,
  List<Piece> pieces,
  List<PlacementMove> solution, {
  Set<Cell> dots = const {},
  Set<GridEdge> borders = const {},
  List<Cell> blocked = const [],
}) => PlacementLevel(
  PlacementPuzzle(
    width,
    height,
    pieces,
    PlacementGoal.packing,
    blocked: blocked,
    contact: ContactPuzzle(
      width: width,
      height: height,
      contact: mode == PlacementVariant.blokus
          ? PieceContact.corners
          : PieceContact.edges,
      blocked: blocked.toSet(),
      dots: dots,
      borders: borders,
    ),
  ),
  solution,
);

GridEdge _edge(int x, int y, {bool horizontal = false}) =>
    (vertex: Cell(x, y), horizontal: horizontal);

const _tetraBar = [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(3, 0)];
const _square = [Cell(0, 0), Cell(1, 0), Cell(0, 1), Cell(1, 1)];
const _tetraHook = [Cell(0, 0), Cell(0, 1), Cell(0, 2), Cell(1, 2)];
const _pentaBar = [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(3, 0), Cell(4, 0)];
const _pentaP = [Cell(0, 0), Cell(1, 0), Cell(0, 1), Cell(1, 1), Cell(0, 2)];
const _pentaT = [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(1, 1), Cell(1, 2)];
const _pentaU = [Cell(0, 0), Cell(1, 0), Cell(0, 1), Cell(0, 2), Cell(1, 2)];

PlacementLevel _sight(
  int width,
  int height,
  List<Piece> pieces,
  List<PlacementMove> solution,
  Map<Cell, int> clues,
) => PlacementLevel(
  PlacementPuzzle(
    width,
    height,
    pieces,
    PlacementGoal.packing,
    sight: SightPuzzle(width, height, Map.unmodifiable(clues)),
  ),
  solution,
);

const _cHex = [
  Cell(0, 0),
  Cell(1, 0),
  Cell(2, 0),
  Cell(0, 1),
  Cell(0, 2),
  Cell(1, 2),
];

PlacementLevel _filler(
  int width,
  int height,
  List<Piece> pieces,
  List<PlacementMove> solution,
  List<Cell> holes,
) => PlacementLevel(
  PlacementPuzzle(
    width,
    height,
    pieces,
    PlacementGoal.packing,
    blocked: holes,
    encloseMarkedCells: true,
  ),
  solution,
);

// Original fields, generated from small inventories and independently checked
// by enumerating unique geometric placements of every piece.
final _courses = <PlacementVariant, List<PlacementLevel>>{
  PlacementVariant.shapeFiller: List.unmodifiable([
    _filler(4, 3, [_cHex, _zig], [_at(0, 0), _at(2, 0, 1)], [const Cell(1, 1)]),
    _filler(
      4,
      4,
      [_pentaU, _tetraHook, _tee],
      [_at(0, 0), _at(2, 0, 2), _at(1, 2, 2)],
      [const Cell(1, 1), const Cell(2, 1)],
    ),
    _filler(
      5,
      4,
      [_pentaBar, _pentaP, _tetraHook],
      [_at(0, 0), _at(2, 1, 2), _at(0, 1)],
      [const Cell(1, 1), const Cell(1, 2), const Cell(2, 1)],
    ),
  ]),
  PlacementVariant.tetrasight: List.unmodifiable([
    _sight(3, 4, [_tetraHook], [_at(0, 0, 3, true)], {
      const Cell(1, 2): 5,
      const Cell(0, 1): 4,
    }),
    _sight(5, 4, [_tetraHook, _square], [_at(1, 0, 2, true), _at(3, 2)], {
      const Cell(2, 2): 3,
      const Cell(0, 0): 4,
    }),
    _sight(
      6,
      5,
      [_zig, _tee, _tetraBar],
      [_at(0, 3), _at(0, 0), _at(4, 0, 1)],
      {const Cell(5, 4): 7, const Cell(0, 4): 1, const Cell(0, 1): 2},
    ),
  ]),
  PlacementVariant.pentasight: List.unmodifiable([
    _sight(4, 4, [_pentaT], [_at(1, 0, 1)], {const Cell(0, 2): 6}),
    _sight(5, 5, [_pentaU, _hook], [_at(3, 2, 0, true), _at(1, 0, 1)], {
      const Cell(0, 3): 8,
      const Cell(0, 2): 7,
    }),
    _sight(
      6,
      5,
      [_hook, _pentaP, _pentaBar],
      [_at(4, 0, 2), _at(2, 2, 2, true), _at(0, 0, 1)],
      {const Cell(5, 4): 2, const Cell(3, 1): 6},
    ),
  ]),
  PlacementVariant.blokus: List.unmodifiable([
    _level(
      PlacementVariant.blokus,
      4,
      3,
      [_tee, _corner],
      [_at(1, 1, 2), _at(0, 0)],
      dots: {const Cell(1, 2), const Cell(2, 1)},
    ),
    _level(
      PlacementVariant.blokus,
      3,
      5,
      [_zig, _corner],
      [_at(1, 1, 1), _at(0, 0)],
      dots: {const Cell(1, 2), const Cell(2, 1)},
    ),
    _level(
      PlacementVariant.blokus,
      5,
      3,
      [_hook, _bar],
      [_at(0, 1, 3), _at(0, 0)],
      dots: {const Cell(3, 1)},
    ),
  ]),
  PlacementVariant.kissing: List.unmodifiable([
    _level(
      PlacementVariant.kissing,
      3,
      3,
      [_corner, _bar],
      [_at(1, 0, 0, true), _at(0, 0, 1)],
      blocked: [const Cell(1, 1), const Cell(1, 2)],
      borders: {_edge(1, 0)},
    ),
    _level(
      PlacementVariant.kissing,
      4,
      3,
      [_hook, _bar],
      [_at(0, 1, 3), _at(0, 1)],
      blocked: [const Cell(2, 0), const Cell(3, 0)],
      borders: {
        _edge(0, 2, horizontal: true),
        _edge(1, 2, horizontal: true),
        _edge(2, 2, horizontal: true),
        _edge(3, 1),
      },
    ),
    _level(
      PlacementVariant.kissing,
      4,
      4,
      [_corner, _bar, _hook],
      [_at(2, 2, 1, true), _at(1, 1), _at(0, 0, 1)],
      blocked: [const Cell(1, 2)],
      borders: {
        _edge(1, 1),
        _edge(1, 1, horizontal: true),
        _edge(2, 1, horizontal: true),
        _edge(3, 1, horizontal: true),
        _edge(3, 2, horizontal: true),
      },
    ),
  ]),
};
