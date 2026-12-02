import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/hidden_character/model.dart';
import 'package:psygames_flutter/games/hidden_character/screen.dart';
import 'package:psygames_flutter/games/set_game/model.dart';
import 'package:psygames_flutter/games/set_game/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));
  tearDown(() {
    GamePreset.clear();
    SessionReport.sink = null;
  });

  Finder key(String value) => find.byKey(Key(value));
  Finder tiles(String prefix) => find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(prefix),
  );
  for (final (set, id, level, prefix, live) in [
    (true, 'set_game', 11, 'set-setup-card-', 'карта0'),
    (false, 'hidden_character', 13, 'hc-setup-suspect-', 'hc-suspect-0'),
  ]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '$id $brightness: preview follows selection without starting',
        (t) async {
          t.view.physicalSize = const Size(320, 568);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final levelKey = 'psygames_${id}_level_nzt48';
          final bestKey = 'psygames_${id}_best_nzt48';
          SharedPreferences.setMockInitialValues({
            'psygames_active_profile': 'nzt48',
            levelKey: '$level',
            bestKey: '$level',
            'psygames_${id}_stars_nzt48': '{"1":2}',
            // The common rule notice is independent of preview rendering.
            if (set) 'psygames_rulehint_set_game_timelimit': '1',
          });
          final state = await SharedState.open();
          final before = state.snapshot();
          LevelLadder.newScreen();
          var reports = 0;
          SessionReport.sink = (_) async {
            reports++;
          };
          await t.pumpWidget(
            MaterialApp(
              theme: appShellTheme(state, brightness: brightness),
              home: set
                  ? SetGameScreen(state: state, rnd: createRng('played-round'))
                  : HiddenCharacterScreen(state: state, seed: 97),
            ),
          );
          await t.pumpAndSettle();
          final preview = find.byType(GameSetupPreview);
          final map = find.byType(LevelSetupTrail);
          final renderedTiles = tiles(prefix);
          expect(t.widget<GameSetupPreview>(preview).art, isNull);
          expect(t.widget<LevelSetupTrail>(map).current, level);
          expect(
            renderedTiles,
            findsNWidgets(set ? setBoardSize : hiddenStep(level).suspects),
          );
          final inside = t.getRect(preview).inflate(0.5);
          for (var i = 0; i < renderedTiles.evaluate().length; i++) {
            final tile = renderedTiles.at(i);
            final rect = t.getRect(tile);
            expect(
              inside.contains(rect.topLeft) &&
                  inside.contains(rect.bottomRight),
              isTrue,
            );
            expect(tile.hitTestable(), findsNothing);
          }
          await t.pump(const Duration(minutes: 1));
          expect(key(live), findsNothing);
          expect(find.byType(LevelResult), findsNothing);
          expect(reports, 0);
          expect(state.snapshot(), before);

          final horizontal = find.descendant(
            of: key('setup-level-trail'),
            matching: find.byType(Scrollable),
          );
          t.state<ScrollableState>(horizontal).position.jumpTo(0);
          await t.pumpAndSettle();
          final first = key('level-node-1');
          await t.ensureVisible(first);
          await t.pumpAndSettle();
          expect(first.hitTestable(), findsOneWidget);
          await t.tap(first.hitTestable());
          await t.pumpAndSettle();
          expect(t.widget<LevelSetupTrail>(map).current, 1);
          expect(find.byKey(const Key('setup-level-stars-1')), findsOneWidget);
          expect(
            renderedTiles,
            findsNWidgets(set ? setBoardSize : hiddenStep(1).suspects),
          );
          expect(state.snapshot(), before);
          expect(reports, 0);

          final start = key('game-start').hitTestable();
          expect(start, findsOneWidget);
          await t.tap(start);
          await t.pump();
          expect(key(live), findsOneWidget);
          expect(preview, findsNothing);
          expect(LevelLadder.current!.level, 1);
          expect(
            state.get(levelKey),
            '$level',
            reason: 'replay cannot move reached level',
          );
          expect(reports, 0);
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}
