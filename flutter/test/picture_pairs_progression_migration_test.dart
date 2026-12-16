import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/picture_pairs/model.dart';
import 'package:psygames_flutter/games/picture_pairs/progression_map.g.dart';
import 'package:psygames_flutter/games/picture_pairs/progression_migration.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const profile = 'nzt48';
  const level = 'psygames_picture_pairs_level___shared__';
  const best = 'psygames_picture_pairs_best___shared__';
  const stars = 'psygames_picture_pairs_stars___shared__';
  const map = 'psygames_picture_pairs_map___shared__';
  const journal = 'psygames_picture_pairs_map_pending___shared__';
  const classic = 'psygames_resume_picture_pairs___shared__';
  const ranked = 'psygames_resume_picture_pairs_progression___shared__';

  test(
    'upgrading a numeric-only L46 keeps the same quartet and timestamp',
    () async {
      final old = PairsGame.common(47, Random(29));
      for (final card in old.cards.where(
        (card) => card.symbol == old.cards.first.symbol,
      )) {
        card.matched = true;
      }
      old.moves = 6;
      old.errors = 2;
      final snapshot = pairsSnapshot(old, free: false, score: 3, elapsed: 16.25)
        ..remove('boardKey')
        ..['level'] = 46;
      final time = DateTime.now()
          .subtract(const Duration(days: 3))
          .millisecondsSinceEpoch;
      final oldEnvelope = jsonEncode({
        'v': 1,
        'savedAt': time,
        'state': snapshot,
      });
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': profile,
        level: '46',
        best: '47',
        stars: '{"45":3,"46":2}',
        ranked: oldEnvelope,
        classic: oldEnvelope,
      });
      final state = await SharedState.open();
      await ensurePairsProgressionCurrent(
        state,
        profile: profile,
        maxLevel: 9999,
      );
      expect(state.get(level), '47');
      expect(state.get(best), '48');
      expect(jsonDecode(state.get(stars)!), {'45': 3, '47': 2});
      expect(state.get(classic), oldEnvelope);
      expect(jsonDecode(state.get(ranked)!)['savedAt'], time);
      expect(state.get(journal), isNull);
      final record = ResumeStore(
        state,
        pairsProgressionResumeId,
        pairsResumeVersion,
      ).peek();
      expect(record, {...snapshot, 'level': 47, 'boardKey': 'practice/1'});
      final restored = pairsRestore(record, common: true)!;
      expect(restored.game.cfg.groupSize, 4);
      expect(restored.game.matchedGroups, 1);
      expect(restored.game.moves, 6);
      expect(restored.elapsed, 16.25);
      expect(PairsCommonStep.of(46).key, 'numbers/2/4');
      await ensurePairsProgressionCurrent(
        state,
        profile: profile,
        maxLevel: 9999,
      );
      expect(state.get(level), '47');
    },
  );

  test('replay of interrupted migration keeps absolute positions', () async {
    SharedPreferences.setMockInitialValues({
      level: '47', // already shifted when the first write succeeded
      best: '47',
      stars: '{"46":2}',
      journal: jsonEncode({
        level: '47',
        best: '48',
        stars: '{"47":2}',
        map: jsonEncode(pairsProgressionMap),
      }),
    });
    final state = await SharedState.open();
    await ensurePairsProgressionCurrent(
      state,
      profile: profile,
      maxLevel: 9999,
    );
    expect(state.get(level), '47');
    expect(state.get(best), '48');
    expect(state.get(stars), '{"47":2}');
    expect(state.get(journal), isNull);
  });
}
