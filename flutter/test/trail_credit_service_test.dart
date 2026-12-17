import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/credit_service.dart';
import 'package:psygames_flutter/shell/trail/progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const board = (
    gameId: 'fixed_game',
    modeId: 'rated',
    sourceLevelId: '2',
    difficultyVersion: 'v1',
    variantKey: 'same-real-board',
  );
  const first = (id: 'a', source: board);
  const second = (id: 'b', source: board);

  test(
    'hub loaded after restart still sees the matching source victory',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final service = TrailCreditService.of(state);
      await Future.wait([
        for (final stars in [2, 3, 1])
          service.recordSourceVictory(
            profile: 'kid',
            source: board,
            stars: stars,
          ),
      ]);
      final reopened = TrailCreditService.of(await SharedState.open());
      reopened.register(
        hub: 'new',
        tasks: [
          first,
          (
            id: 'new-version',
            source: (
              gameId: board.gameId,
              modeId: board.modeId,
              sourceLevelId: board.sourceLevelId,
              difficultyVersion: 'v2',
              variantKey: board.variantKey,
            ),
          ),
          (id: 'trail-only', source: null),
        ],
        applySourceCredit: (_, _, _) async => fail('Personal win was echoed'),
      );
      expect(reopened.stars('new', 'kid'), {first.id: 3});
      expect(reopened.stars('new', 'other'), {first.id: 3});
      const positions = {1: 'a', 2: 'new-version', 3: 'trail-only'};
      for (final (protected, next) in [(true, 1), (false, 2)]) {
        expect(
          reopened.nextTrailPosition(
            hub: 'new',
            profile: 'kid',
            from: 1,
            last: 3,
            taskIdAt: (n) => positions[n],
            protected: (_) => protected,
          ),
          next,
        );
      }
    },
  );

  test(
    'one actual result updates both hub projections and one ordinary record',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final service = TrailCreditService.of(state);
      expect(TrailCreditService.of(state), same(service));
      var writes = 0;
      service.register(
        hub: 'one',
        tasks: [first],
        applySourceCredit: (profile, source, stars) async {
          expect((profile, source, stars), (SharedState.sharedProgressProfile, board, 2));
          writes++;
        },
      );
      service.register(
        hub: 'two',
        tasks: [second],
        applySourceCredit: (_, _, _) async =>
            fail('Ordinary result was echoed'),
      );
      final binding = service.guest('one', first.id)!;
      final victory = ConfirmedTrailVictory(
        profile: 'kid',
        origin: TrailVictoryOrigin.trail,
        source: board,
        taskId: first.id,
        stars: 2,
      );
      await binding.record(victory);
      await binding.record(victory);
      expect(writes, 1);
      expect(service.project('one', 'kid').stars, {first.id: 2});
      expect(service.project('two', 'kid').stars, {second.id: 2});
      expect(service.project('two', 'other').stars, {second.id: 2});
      expect(
        service.nextSourceLevel(
          hub: 'one',
          profile: 'kid',
          from: 1,
          sourceAt: (level) => level == 2 ? board : null,
        ),
        1,
      );
      expect(
        service.nextSourceLevel(
          hub: 'one',
          profile: 'kid',
          from: 2,
          sourceAt: (level) => level == 2 ? board : null,
        ),
        3,
      );
    },
  );

  test('старые записи по профилям читаются в общий прогресс', () async {
    String legacyKey(String profile, String hub) =>
        'psygames_trail_credit_v1_${base64Url.encode(utf8.encode(jsonEncode([profile, hub])))}';
    SharedPreferences.setMockInitialValues({
      legacyKey('kid', 'legacy'): jsonEncode({
        'stars': {'a': 2},
        'delivered': <String, int>{},
        'pending': <String, dynamic>{},
      }),
      legacyKey('other', 'legacy'): jsonEncode({
        'stars': {'a': 3, 'b': 1},
        'delivered': <String, int>{},
        'pending': <String, dynamic>{},
      }),
    });
    final state = await SharedState.open();
    final service = TrailCreditService.of(state);
    service.register(
      hub: 'legacy',
      tasks: [first, second],
      applySourceCredit: (_, _, _) async {},
    );
    expect(service.stars('legacy', 'any'), {'a': 3, 'b': 1});
  });
}
