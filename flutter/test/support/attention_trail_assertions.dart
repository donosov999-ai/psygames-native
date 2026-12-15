import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/shared_state.dart';

/// Single-game fixtures resolve one native route. When the next task uses that
/// route, verify the actual launch before closing it to end the fixture.
Future<void> expectAttentionAdvance(
  WidgetTester tester,
  Finder game,
  AttentionPlan plan,
  int index,
) async {
  final next = plan.steps[index + 1];
  if (next.route == plan.steps[index].route) {
    expect(game, findsOneWidget);
    expect(GamePreset.str('trailTask'), next.key);
    Navigator.of(tester.element(game)).pop();
    await tester.pumpAndSettle();
  }
  expect(game, findsNothing);
}

void expectAttentionAttemptCleared(SharedState state, String task) {
  final encoded = base64Url.encode(utf8.encode(task)).replaceAll('=', '');
  expect(state.get('psygames_resume_trail_attention_trail_${encoded}_${state.activeProfile}'),
      isNull);
}
