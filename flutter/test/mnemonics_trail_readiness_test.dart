import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/memory_palace/model.dart';
import 'package:psygames_flutter/games/memory_palace/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('same trail task must replay the same palace board', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final content = MemoryPalaceContent.fromJsonString(
      File('assets/memory-palace.json').readAsStringSync(),
    );
    GamePreset.set({
      'auto': '1',
      'lvl': '1',
      'ladderGame': 'mnemonics_trail',
      'trailTask': 'memory-palace/regular/l1',
    });
    addTearDown(GamePreset.clear);

    Future<MemoryPalaceRound> open() async {
      await tester.pumpWidget(
        MaterialApp(
          home: MemoryPalaceScreen(state: state, content: content),
        ),
      );
      await tester.pump();
      await tester.pump();
      return (tester.state(
            find.byType(MemoryPalaceScreen),
          ) as dynamic).session.round
          as MemoryPalaceRound;
    }

    final first = await open();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final repeated = await open();
    expect(repeated.level, first.level);
    expect(
      repeated.seed,
      first.seed,
      reason: 'taskId must reproduce the same round',
    );
    expect(
      repeated.targetItems.map((item) => item.id),
      first.targetItems.map((item) => item.id),
    );
    expect(
      repeated.recallCandidates.map((item) => item.id),
      first.recallCandidates.map((item) => item.id),
    );
    await tester.tap(find.byKey(const Key('mp-to-place')));
    await tester.pump();
    await tester.tap(
      find
          .byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('item-'),
          )
          .first,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('locus-0')));
    await tester.pump();
    final screen = find.byType(MemoryPalaceScreen);
    MemoryPalaceSession session() =>
        (tester.state(screen) as dynamic).session as MemoryPalaceSession;
    final placement = session().placements.first;
    expect(placement, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await open();
    expect(session().phase, MemoryPalacePhase.place);
    expect(session().placements.first, placement);
    expect(state.get('psygames_resume_memory_palace_nzt48'), isNull);
  });
}
