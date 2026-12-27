import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/logic_game.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/games/diogen/logic_pieces.dart';
import 'package:psygames_flutter/games/diogen/logic_shapes.dart';
import 'package:psygames_flutter/games/diogen/logic_view.dart';
import 'package:psygames_flutter/games/unified_trail/playlist.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('hex edge clues fit compact boards with large text', (
    tester,
  ) async {
    final boards = diogenLogicGames
        .map((game) => game.puzzle)
        .where(
          (puzzle) =>
              puzzle.layout.hex &&
              puzzle.clues.any((clue) => clue.kind == LogicClueKind.edge),
        );
    expect(boards, isNotEmpty);
    for (final board in boards) {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 250,
                  height: 205,
                  child: LogicBoardView(
                    puzzle: board,
                    values: board.givens,
                    selected: -1,
                    marks: const [],
                    onTap: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });

  test('all twenty positions have a native catalog entry, rules and stable saved ID', () async {
    final catalog = await HubCardRoster.loadCatalog();
    final all = (catalog['hubs'] as Map)['/games/sudoku-hub'] as List;
    final cards = {
      for (final raw in all) (raw as Map)['route']: raw,
      ...catalog['extra'] as Map,
    };
    final owners = catalog['nestedGameOwners'] as Map;
    final playlist = buildUnifiedPlaylist(catalog).map((e) => e.route).toSet();
    expect(diogenLogicGames.map((g) => g.gameId).toSet(), hasLength(20));
    expect(
      diogenLogicGames.where((g) => g.parent == null).map((g) => g.id),
      unorderedEquals(['001', '004', '016']),
    );
    for (final lang in ['ru', 'en']) {
      final data = jsonDecode(
        await rootBundle.loadString('assets/l10n/$lang.json'),
      ) as Map;
      for (final game in diogenLogicGames) {
        expect(cards[game.route]?['nameKey'], game.nameKey);
        expect(cards[game.route]?['descKey'], game.ruleKey);
        expect(owners[game.route], game.parent);
        expect(playlist, isNot(contains(game.route)));
        expect(data[game.nameKey], isNotEmpty);
        expect(data[game.ruleKey], isNotEmpty);
      }
    }
  });

  for (final game in diogenLogicGames) {
    test(
      '${game.id} ${game.slug}: valid unique board and bad positions rejected',
      () {
        final board = game.puzzle;
        expect(
          board.givens.where((v) => v == unentered).length,
          greaterThanOrEqualTo(5),
        );
        expect(board.countSolutions(board.givens), 1);
        expect(board.won(board.givens), isFalse);
        expect(board.won(board.solution), isTrue);
        final cell = board.givens.indexOf(unentered);
        final impossible = [...board.solution];
        impossible[cell] = board.domain.firstWhere(
          (v) => v != board.solution[cell],
        );
        expect(board.won(impossible), isFalse);
        impossible[cell] = 9999;
        expect(board.canRestore(impossible), isFalse);
        expect(board.canRestore(board.solution.sublist(1)), isFalse);
      },
    );
  }

  test('ribbons accept a band with two clues and reject partial, unlabeled or overlapping bands', () {
    final puzzle = ribbonPuzzle;
    final start = puzzle.givens;
    expect(puzzle.place(start, 1, 8), isNull);
    final painted = puzzle.place(start, 2, 0)!;
    expect(painted.take(3).toSet(), hasLength(1));
    expect(painted.first, isNot(unentered));
    expect(puzzle.place(start, 1, 1), isNull);
    expect(puzzle.place(start, 0, 1), isNull);
    expect(puzzle.place(start, 2, 12), isNotNull);
    expect(puzzle.place(painted, 2, 12), isNull);
    expect(puzzle.canRestore(painted), isTrue);
    expect(puzzle.canRestore([...start]..[2] = painted.first), isFalse);
    expect(puzzle.remove(painted, 1), start);
  });

  test('003 product and 012 cross sum reject changed arithmetic', () {
    final product = _board('003');
    final edge = product.clues.first;
    final productRule = _scope(product, edge.cells);
    final changed = [...product.solution]..[0] = 4;
    expect(changed.where((v) => v > 0).length, 12);
    expect(productRule.accepts(product.solution), isTrue);
    expect(productRule.accepts(changed), isFalse);

    final sums = _board('012');
    final cross = _scope(sums, [0, ...sums.layout.neighbors(0)]);
    expect(cross.accepts(sums.solution), isTrue);
    expect(cross.accepts([...sums.solution]..[0] = 2), isFalse);
  });

  test('015, 029 and 113 check the specified visible positions', () {
    final locator = _board('015');
    _rejectSwapped(locator, locator.clues.first, 1, 5);
    final magic = _board('029');
    _rejectSwapped(magic, magic.clues.last, 0, 8);
    final addition = _board('113');
    _rejectSwapped(addition, addition.clues.first, 1, 2);
  });

  test(
    '004, 027 and 083 enforce their chosen visible index and extra axes',
    () {
      final second = _board('004');
      _rejectSwapped(second, second.clues.first, 2, 3);
      final diagonal = _board('027');
      _rejectSwapped(diagonal, diagonal.clues.first, 1, 2);
      final diagonalCells = [for (var i = 0; i < 7; i++) i * 8];
      final diagonalRule = _scope(diagonal, diagonalCells);
      expect(diagonalRule.accepts(diagonal.solution), isTrue);
      expect(
        diagonalRule.accepts(
          [...diagonal.solution]..[0] = diagonal.solution[8],
        ),
        isFalse,
      );
      final hex = _board('083');
      _rejectSwapped(hex, hex.clues.first, 1, 2);
      final axial = hex.layout.diagonals.first;
      final axialRule = hex.rules.firstWhere(
        (rule) => _matches(rule.cells, axial),
      );
      expect(axialRule.accepts(hex.solution), isTrue);
      final nonzero = axial.where((i) => hex.solution[i] > 0).take(2).toList();
      expect(
        axialRule.accepts(
          [...hex.solution]..[nonzero[0]] = hex.solution[nonzero[1]],
        ),
        isFalse,
      );
    },
  );

  test(
    '001 and 058 check shared edges and 046 also checks diagonal contacts',
    () {
      for (final id in ['001', '046', '058']) {
        final board = _board(id);
        final a = 0, b = id == '046' ? 5 : board.layout.neighbors(0).first;
        final edge = _scope(board, [a, b]);
        expect(
          edge.accepts(
            [...board.solution]
              ..[a] = 2
              ..[b] = 5,
          ),
          isTrue,
        );
        expect(
          edge.accepts(
            [...board.solution]
              ..[a] = 2
              ..[b] = 4,
          ),
          isFalse,
        );
      }
    },
  );

  test('050 enforces signed start ordering and each exact difference', () {
    final board = _board('050');
    final first = board.rules.firstWhere(
      (rule) => _matches(rule.cells, [0, 1]),
    );
    final delta = _scope(board, [0, 1]);
    final swapped = [...board.solution]
      ..[0] = board.solution[1]
      ..[1] = board.solution[0];
    expect(first.accepts(board.solution), isTrue);
    expect(first.accepts(swapped), isFalse);
    expect(delta.accepts(swapped), isTrue);
    expect(delta.accepts([...board.solution]..[0] = 3), isFalse);
  });

  test('060 rejects repeated values inside an irregular region', () {
    final board = _board('060');
    final region = board.regions[2];
    final rule = _scope(board, region);
    expect(rule.accepts(board.solution), isTrue);
    expect(
      rule.accepts(
        [...board.solution]..[region.first] = board.solution[region.last],
      ),
      isFalse,
    );
  });

  test('081 street network, 016 islands and 105 cloud contacts are independent checks', () {
    final street = _board('081');
    expect(street.rules.first.accepts(street.solution), isTrue);
    expect(
      street.rules.first.accepts(List.generate(25, (i) => i % 5 == 2 ? 0 : 1)),
      isFalse,
    );
    final number = street.rules[1];
    expect(number.accepts(street.solution), isTrue);
    expect(number.accepts([...street.solution]..[1] = 1), isFalse);

    final island = _board('016');
    expect(island.rules.last.accepts(island.solution), isTrue);
    expect(island.rules.last.accepts([...island.solution]..[2] = 1), isFalse);
    expect(island.rules.first.accepts(List.filled(25, 0)), isFalse);

    final cloud = _board('105');
    final nearMiss = [...cloud.solution];
    for (final i in [34, 35, 44, 45]) {
      nearMiss[i] = 0;
    }
    for (final i in [53, 54, 63, 64]) {
      nearMiss[i] = 1;
    }
    expect(
      components(cloud.layout, [
        for (final (i, value) in nearMiss.indexed)
          if (value == 1) i,
      ]),
      hasLength(8),
    );
    expect(cloud.rules.last.accepts(cloud.solution), isTrue);
    expect(cloud.rules.last.accepts(nearMiss), isFalse);
  });

  test(
    '093 links letters between shapes and 135 checks sum and distinct hex runs',
    () {
      final kakuro = _board('093');
      final a = [
        for (final e in kakuro.cellLabels.entries)
          if (e.value == 'A') e.key,
      ];
      final equality = _scope(kakuro, a);
      expect(equality.accepts(kakuro.solution), isTrue);
      expect(equality.accepts([...kakuro.solution]..[a.last] = 0), isFalse);
      final hex = _board('135');
      final run = hex.clues.first.cells;
      final sums = _scope(hex, run);
      final distinct = hex.rules.firstWhere(
        (rule) => _matches(rule.cells, run),
      );
      expect(sums.accepts(hex.solution), isTrue);
      expect(sums.accepts([...hex.solution]..[run.first] = 0), isFalse);
      expect(
        distinct.accepts(
          [...hex.solution]..[run.first] = hex.solution[run.last],
        ),
        isFalse,
      );
    },
  );

  test(
    '124 keeps the inventory but rejects pieces swapped against printed clues',
    () {
      final board = magicPieces;
      final swapped = [...board.solution]
        ..[0] = board.solution[1]
        ..[1] = board.solution[0];
      expect(board.canRestore(swapped), isTrue);
      expect(board.rules[1].accepts(board.solution), isTrue);
      expect(board.rules[1].accepts(swapped), isFalse);
      expect(board.won(swapped), isFalse);
    },
  );

  test('true axial rows and square diagonals are distinct geometries', () {
    final hex = LogicLayout.hexagon(2);
    final center = hex.index[(x: 0, y: 0)]!;
    expect(hex.neighbors(center), hasLength(6));
    expect(hex.neighbors(center), contains(hex.index[(x: -1, y: 1)]));
    expect(hex.neighbors(center), isNot(contains(hex.index[(x: 1, y: 1)])));
    final square = LogicLayout.square(3, 3);
    expect(square.neighbors(4), hasLength(4));
    expect(square.neighbors(4, corners: true), hasLength(8));
  });
}

LogicPuzzle _board(String id) =>
    diogenLogicGames.singleWhere((g) => g.id == id).puzzle;

bool _matches(List<int> a, List<int> b) =>
    a.length == b.length && a.indexed.every((e) => b[e.$1] == e.$2);

LogicRule _scope(LogicPuzzle board, List<int> cells) =>
    board.rules.lastWhere((rule) => _matches(rule.cells, cells));

void _rejectSwapped(LogicPuzzle board, LogicClue clue, int a, int b) {
  final edges = board.clues.where((c) => c.kind == LogicClueKind.edge).toList();
  final rule =
      board.rules[board.rules.length - edges.length + edges.indexOf(clue)];
  final cells = clue.cells;
  final x = cells[a], y = cells[b];
  final swapped = [...board.solution]
    ..[x] = board.solution[y]
    ..[y] = board.solution[x];
  expect(rule.accepts(board.solution), isTrue);
  expect(rule.accepts(swapped), isFalse);
}
