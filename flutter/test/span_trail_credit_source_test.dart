import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/picture_pairs/model.dart';
import 'package:psygames_flutter/games/span_hub/trail_credit_source.dart';
import 'package:psygames_flutter/games/span_hub/trail_map.g.dart';
import 'package:psygames_flutter/games/span_hub/trail_credit_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('all published keys are classified and source modes stay distinct', () {
    expect(spanCreditSources.keys, spanTrailMap);
    expect(
      spanCreditSources.values.where((source) => source.shared),
      hasLength(46),
    );
    for (final (first, second) in [
      ('corsi/grid/1', 'corsi/classic/1'),
      ('matrix/static/1', 'matrix/sequential/1'),
      ('targets/field/1', 'targets/joker/1'),
    ]) {
      final a = spanCreditSources[first]!;
      final b = spanCreditSources[second]!;
      expect(a.board.gameId, b.board.gameId);
      expect(a.board.modeId, isNot(b.board.modeId));
      expect(a.shared || b.shared, isFalse);
    }
  });

  test(
    'the exact authored deal identifies one source despite overlapping numbers',
    () {
      final source = spanCreditSources['picture-pairs/numbers/2/4']!;
      final game = PairsGame.common(46, Random(123));
      final (mode, version, fingerprint) = game.authoredCreditIdentity!;
      final actual = (
        gameId: pairsGameId,
        modeId: mode,
        sourceLevelId: game.boardKey!,
        difficultyVersion: version,
        variantKey: fingerprint,
      );
      expect(actual, source.shellKey);
      expect(
        spanShellTrailTasks
            .where((task) => task.source == actual)
            .map((task) => task.id),
        [source.trailTaskId],
      );
      expect(
        spanCreditSources['picture-pairs/numbers/2/3']!.shellKey,
        isNot(actual),
      );
      expect(spanCreditSources['matrix/static/1']!.shellKey, isNull);
    },
  );

  test('a resumed authored board has the same identity only when the layout matches', () {
    final game = PairsGame.common(46, Random(12));
    final saved = pairsSnapshot(game, free: false, score: 0, elapsed: 1);
    expect(
      pairsRestore(saved, common: true)?.game.authoredCreditIdentity,
      game.authoredCreditIdentity,
    );
    final cards = saved['cards'] as List;
    final a = cards.first as Map;
    final b =
        cards.firstWhere((c) => (c as Map)['symbol'] != a['symbol']) as Map;
    final symbol = a['symbol'];
    a['symbol'] = b['symbol'];
    b['symbol'] = symbol;
    expect(
      pairsRestore(saved, common: true)?.game.authoredCreditIdentity,
      isNull,
    );
  });

  test(
    'source credit preserves cursor, another profile, and the unfinished deal',
    () async {
      SharedPreferences.setMockInitialValues({
        'psygames_picture_pairs_level_one': '5',
        'psygames_picture_pairs_best_one': '5',
        'psygames_picture_pairs_stars_one': '{"4":3}',
        'psygames_picture_pairs_stars_two': '{"46":3}',
        'psygames_resume_picture_pairs_progression_one': 'untouched-deal',
      });
      final state = await SharedState.open();
      final source = spanCreditSources['picture-pairs/numbers/2/4']!.shellKey!;
      await applySpanSourceCredit(state, 'one', source, 2);
      await applySpanSourceCredit(state, 'one', source, 1);
      await applySpanSourceCredit(state, 'one', source, 2);
      expect(state.get('psygames_picture_pairs_level_one'), '5');
      expect(state.get('psygames_picture_pairs_best_one'), '5');
      expect(state.get('psygames_picture_pairs_stars_one'), '{"4":3,"46":2}');
      expect(state.get('psygames_picture_pairs_stars_two'), '{"46":3}');
      expect(
        state.get('psygames_resume_picture_pairs_progression_one'),
        'untouched-deal',
      );
    },
  );
}
