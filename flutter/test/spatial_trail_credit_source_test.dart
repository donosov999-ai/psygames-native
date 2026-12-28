import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/navigator/types.dart';
import 'package:psygames_flutter/games/one_line/model.dart';
import 'package:psygames_flutter/games/spatial_hub/trail_credit_source.dart';

dynamic read(String path) => jsonDecode(File(path).readAsStringSync());

void main() {
  final trail = (read('assets/levels/spatial-trail.json') as List)
      .cast<Map<String, dynamic>>();
  final modes = read('assets/puzzles/modes.json') as Map<String, dynamic>;
  final banks = {
    for (final bank in spatialBankFiles.values)
      bank: (read('assets/levels/$bank.json')['levels'] as List)
          .cast<Map<String, dynamic>>(),
  };
  final pin = RegExp(r'TATHAM_SHA=([0-9a-f]{40})')
      .firstMatch(
        File('../.github/workflows/flutter-pilot.yml').readAsStringSync(),
      )!
      .group(1)!;
  List<SpatialCreditRow> sources() => spatialCreditSources(
    trail: trail,
    tathamModes: modes,
    banks: banks,
    navigatorVersion: navigatorGeneratorVersion,
    navigatorModes: NavigatorMode.values.map((mode) => mode.wire).toList(),
    navigatorLevels: navigatorLevels,
    tathamVersion: 'tatham:$pin',
  );

  test(
    'all current trail tasks have exact identities or a trail-only reason',
    () {
      final rows = sources();
      const publishedCount = 812;
      const previousOneLineCount = 30;
      final oneLine = banks['one_line']!;
      final added = oneLine.skip(previousOneLineCount).toList();
      expect(added, hasLength(100));
      expect(rows, hasLength(publishedCount + added.length));
      expect(rows.map((row) => row.trailTaskId), trail.map((row) => row['id']));
      expect(rows.where((row) => row.trailOnlyReason != null), hasLength(419));
      final published = rows.take(publishedCount);
      expect(published.where((row) => row.trailOnlyReason == null), hasLength(393));
      final additions = rows.skip(publishedCount).toList();
      for (final (index, row) in additions.indexed) {
        final id = added[index]['id'] as String;
        expect(row.trailTaskId, 'one-line/$id');
        expect(row.source.gameId, 'one_line');
        expect(row.source.sourceLevelId, id);
        expect(row.personalLevel, previousOneLineCount + index + 1);
        expect(row.trailOnlyReason, isNull, reason: id);
        expect(
          matchSpatialCredit(
            rows,
            source: row.source,
            earnedWin: true,
            stars: 3,
            trailTaskId: row.trailTaskId,
          ),
          row,
          reason: id,
        );
      }
      final report = Platform.environment['SPATIAL_CREDIT_TABLE'];
      if (report != null) {
        final lines = [
          'trailTaskId\troute\tcredit\tgameId\tmodeId\tsourceLevelId\tpersonalLevel\tparams\tseed\tversion\treason',
          for (final row in rows)
            [
              row.trailTaskId,
              row.route,
              row.trailOnlyReason == null ? 'shared' : 'trailOnly',
              row.source.gameId,
              row.source.modeId,
              row.source.sourceLevelId,
              row.personalLevel,
              row.source.params,
              row.source.seed,
              row.source.version,
              row.trailOnlyReason,
            ].map((value) => value ?? '').join('\t'),
        ];
        File(report).writeAsStringSync('${lines.join('\n')}\n');
      }
    },
  );

  test('a real authored win links both ways and leaves a neighboring attempt alone', () {
    final rows = sources();
    final row = rows.singleWhere(
      (row) => row.trailTaskId == 'one-line/one-line:authored:kite',
    );
    final levels = OneLineLevelSet.fromJsonString(
      File('assets/levels/one_line.json').readAsStringSync(),
    );
    final board = levels.byLevel(row.personalLevel!);
    expect(
      banks['one_line']![row.personalLevel! - 1]['id'],
      row.source.sourceLevelId,
    );
    final personal = OneLineGame(levels.byLevel(2));
    final personalBoard = personal.level;
    personal.startAt(personalBoard.solutionVertexIds.first);
    final first = personalBoard.solutionEdgeIds.first;
    expect(personal.walk(first), isTrue);

    final guest = OneLineGame(board)..startAt(board.solutionVertexIds.first);
    for (final edge in board.solutionEdgeIds) {
      expect(guest.walk(edge), isTrue);
    }
    expect(guest.isWon, isTrue);
    expect(
      matchSpatialCredit(
        rows,
        source: row.source,
        earnedWin: guest.isWon,
        stars: 3,
      ),
      row,
    );
    expect(
      matchSpatialCredit(
        rows,
        source: row.source,
        earnedWin: guest.isWon,
        stars: 3,
        trailTaskId: row.trailTaskId,
      ),
      row,
    );
    expect(personal.trail, [first]);
    personal.undo();
    expect(personal.trail, isEmpty);
  });

  test('unproven outcomes, wrong versions, modes, parameters, seeds and task IDs do not match', () {
    final rows = sources();
    final row = rows.firstWhere(
      (row) =>
          row.source.gameId == 'puzzles_slide' && row.trailOnlyReason == null,
    );
    final key = row.source;
    SpatialCreditRow? match(
      SpatialSourceKey source, {
      bool win = true,
      String? id,
      int stars = 3,
    }) => matchSpatialCredit(
      rows,
      source: source,
      earnedWin: win,
      stars: stars,
      trailTaskId: id,
    );
    expect(match(key), row);
    expect(match(key, win: false), isNull);
    expect(match(key, stars: 0), isNull);
    expect(match(key, id: 'different-task'), isNull);
    expect(
      match((
        gameId: key.gameId,
        modeId: 'Sokoban',
        sourceLevelId: key.sourceLevelId,
        version: key.version,
        params: key.params,
        seed: key.seed,
      )),
      isNull,
    );
    expect(
      match((
        gameId: key.gameId,
        modeId: key.modeId,
        sourceLevelId: key.sourceLevelId,
        version: 'previous-engine',
        params: key.params,
        seed: key.seed,
      )),
      isNull,
    );
    expect(
      match((
        gameId: key.gameId,
        modeId: key.modeId,
        sourceLevelId: key.sourceLevelId,
        version: key.version,
        params: 'different-parameters',
        seed: key.seed,
      )),
      isNull,
    );
    expect(
      match((
        gameId: key.gameId,
        modeId: key.modeId,
        sourceLevelId: key.sourceLevelId,
        version: key.version,
        params: key.params,
        seed: -1,
      )),
      isNull,
    );
    final intro = rows.singleWhere(
      (row) => row.trailTaskId == 'tatham/Slide/7x6m5#1',
    );
    expect(match(intro.source, id: intro.trailTaskId), isNull);
  });

  test('personal ordering changes the index, never the bank identity', () {
    final before = sources().firstWhere(
      (row) => row.source.gameId == 'one_line',
    );
    final list = banks['one_line']!;
    list.add(list.removeAt(0));
    try {
      final after = sources().singleWhere(
        (row) => row.trailTaskId == before.trailTaskId,
      );
      expect(after.source, before.source);
      expect(after.personalLevel, isNot(before.personalLevel));
    } finally {
      list.insert(0, list.removeLast());
    }
  });
}
