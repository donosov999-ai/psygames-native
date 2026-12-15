import 'package:flutter/material.dart' hide Step;
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/chess_common/trail_tape.dart';
import 'package:psygames_flutter/games/counter/screen.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/catalog_options.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/game_clock_fake.dart';

void main() {
  setUpAll(() async => L.load('ru'));
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'psygames_counter_level_nzt48': '12',
      'psygames_counter_stars_nzt48': '{"11":3}',
    });
  });

  test('all four maps load with the expected sizes and unique IDs', () async {
    for (final (i, trail) in HubTrailKind.values.indexed) {
      final steps = await trail.load();
      expect(steps, hasLength([89, 67, 161, 325][i]));
      expect(steps.map((s) => s.id).toSet(), hasLength(steps.length));
    }
  });

  test('progress follows task identities while projection order changes', () async {
    final state = await SharedState.open();
    const host = 'test_hub_trail';
    final profile = state.activeProfile;
    final store = AuthoredTrailProgress(state, profile, host, ['a', 'b'], 1);
    await store.writeStars(host, {1: 2});
    expect(AuthoredTrailProgress.read(state, profile, host), {'a': 2});
    final revised = AuthoredTrailProgress(state, profile, host, ['new', 'b', 'a'], 1);
    expect(await revised.readStars(host), {3: 2});
    expect(await revised.readInt('$host.level'), 1);
  });

  test('chess replay preserves ordered actions and remaining time after a long exit', () {
    var clock = 1000;
    final before = ChessTrailTape(() => clock);
    clock += 300;
    before.record('tap', 'e2');
    clock += 420;
    before.record('tap', 'e4');
    clock += 230;
    final saved = before.snapshot();
    clock += 500000;
    final restored = ChessTrailTape(() => clock);
    final replayed = <(int, String, Object?)>[];
    restored.restore(saved, (name, value) {
      replayed.add((restored.now(), name, value));
    });
    expect(replayed, [(301, 'tap', 'e2'), (721, 'tap', 'e4')]);
    expect(restored.now(), 951);
    clock += 200;
    expect(restored.now(), 1151);
    expect(restored.snapshot()['events'], saved['events']);
  });

  testWidgets('real hub card opens its own trail, restores a partial board and advances once', (
    tester,
  ) async {
    useFakeGameClock(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 930);
    addTearDown(tester.view.reset);
    GamePreset.set({CatalogOptions.orderParam: 'alphabet'});
    addTearDown(GamePreset.clear);
    final savedEffects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() => LevelResult.effects = savedEffects);
    final state = await SharedState.open();
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    const hub = '/games/counting-hub';
    const route = '/games/counting-trail';
    expect(HybridApp.native.containsKey(route), hubTrailsPreview);
    if (!hubTrailsPreview) return; // Normal builds intentionally hide the preview.
    HubCardTap? choice;
    nav.currentState!
        .push<HubCardTap>(MaterialPageRoute(builder: (_) => HybridApp.native[hub]!(state)))
        .then((result) => choice = result);
    final card = find.byKey(const ValueKey('hub-card-$route'));
    await tester.runAsync(() async {
      for (var i = 0; i < 70 && card.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
        await tester.pump(const Duration(milliseconds: 25));
      }
    });
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
    final gameCards = find.byWidgetPredicate(
      (widget) => widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('hub-card-'),
    );
    expect(gameCards.evaluate().first.widget.key, const ValueKey('hub-card-$route'));
    tester.widget<InkWell>(card).onTap!();
    await tester.pumpAndSettle();
    expect(choice?.route, route);
    nav.currentState!.push<void>(MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)));
    final start = find.byKey(const Key('authored-trail-start'));
    await tester.runAsync(() async {
      for (var i = 0; i < 40 && start.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
        await tester.pump(const Duration(milliseconds: 25));
      }
    });
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    CounterField board() => tester.widget<CounterField>(find.byType(CounterField));
    final numbers = [...board().numbers];
    final target = board().target;
    final pair = [
      for (var i = 0; i < numbers.length; i++)
        for (var j = i + 1; j < numbers.length; j++)
          if (numbers[i] + numbers[j] == target) [i, j],
    ].first;
    await tester.tap(find.byKey(Key('cell${pair.first}')));
    await tester.pump(const Duration(milliseconds: 400));
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(AuthoredTrailProgress.read(state, state.activeProfile, HubTrailKind.counting.host), isEmpty);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(board().numbers, numbers);
    expect(board().picked, {pair.first});
    await tester.tap(find.byKey(Key('cell${pair.last}')));
    await tester.pump(const Duration(milliseconds: 850));
    final second = board();
    final secondPair = [
      for (var i = 0; i < second.numbers.length; i++)
        for (var j = i + 1; j < second.numbers.length; j++)
          if (second.numbers[i] + second.numbers[j] == second.target) [i, j],
    ].first;
    for (final i in secondPair) {
      await tester.tap(find.byKey(Key('cell$i')));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 850));
    await tester.pump(LevelTransition.closeDelay + const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    final stars = AuthoredTrailProgress.read(state, state.activeProfile, HubTrailKind.counting.host);
    expect(stars.keys, ['counter/intro-two']);
    expect(state.get('psygames_counter_level_nzt48'), '12');
    expect(state.get('psygames_counter_stars_nzt48'), '{"11":3}');
  });
}
