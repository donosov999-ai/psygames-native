import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/runner_hubs.dart';
import 'package:psygames_flutter/runner_pilot_preview.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('all runner IDs map to distinct playable standalone cards', (
    tester,
  ) async {
    final inventory = jsonDecode(
      File('lib/games/runner/rollout_inventory.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final groups = (inventory['groups'] as List).cast<Map<String, dynamic>>();
    expect(
      groups.map((group) => group['id']),
      unorderedEquals(RunnerHub.values.map((hub) => hub.id)),
    );
    final ids = <String>{};
    var optional = 0;
    for (final group in groups) {
      for (final row
          in (group['levels'] as List).cast<Map<String, dynamic>>()) {
        if (row['kind'] == 'level') {
          final id = row['levelId'] as String;
          expect(id, startsWith('runner:${group['id']}:'));
          expect(ids.add(id), isTrue, reason: id);
        } else if (row['kind'] == 'optional') {
          optional++;
          expect(row['levelId'], isNull);
        }
      }
    }
    expect(ids, hasLength(122));
    expect(optional, 19);
    final pilots = (inventory['playablePilots'] as List)
        .cast<Map<String, dynamic>>();
    final entries = pilots.map((pilot) => pilot['entry'] as String).toList();
    final mapped = pilots
        .map((pilot) => pilot['levelId'])
        .whereType<String>()
        .toList();
    expect(entries.toSet(), hasLength(entries.length));
    expect(mapped.toSet(), hasLength(mapped.length));
    expect(ids.containsAll(mapped), isTrue);
    expect(
      pilots.where((pilot) => pilot['levelId'] == null).single['entry'],
      '/games/space-runner',
    );

    SharedPreferences.setMockInitialValues({});
    final state = SharedState(await SharedPreferences.getInstance());
    late List<RunnerPreviewCard> live;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            live = runnerPreviewCards(context, state);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(live.map((card) => card.entry), unorderedEquals(entries));
    expect(live.map((card) => card.key).toSet(), hasLength(live.length));
    expect(
      live.every((card) => card.key != null && card.onTap != null),
      isTrue,
    );
  });
}
