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
          expect((profile, source, stars), ('kid', board, 2));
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
      expect(service.project('two', 'other').stars, isEmpty);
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
}
