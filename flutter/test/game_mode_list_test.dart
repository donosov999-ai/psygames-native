import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/one_map.dart';
import 'package:psygames_flutter/shell/hub_mode_home.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a puzzle home shows one level map, not two tracks', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(312, 730);
    addTearDown(t.view.reset);
    await L.load('ru');
    await PuzzleModes.load();
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_puzzles_towers_level_nzt48': '4',
      'psygames_puzzles_towers_sizes_level_nzt48': '2',
      'psygames_puzzles_towers_size_track_nzt48': '0',
    });
    final state = await SharedState.open();
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const SizedBox()));
    final opened = nav.currentState!.push<HubModeHomeChoice>(
      MaterialPageRoute(
        builder: (_) => HubModeHome(
          state: state,
          mode: (
            route: '/games/puzzles?mode=Towers',
            name: 'Towers',
            description: '',
            art: null,
            icon: Icons.grid_on,
            level: 4,
            levelKey: 'puzzles_towers',
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(GameModeList), findsNothing);
    expect(find.textContaining(L.t('sudokuRoadEasy')), findsNothing);
    final map = (await loadPuzzleOneMap('Towers'));
    // Четвёртая доска прежней карты (6dh) стоит на едином пути пятой.
    expect(map[4].step.params, '6dh');
    final board = t.widget<Text>(
      find.byKey(const Key('hub-mode-selected-puzzle-board')),
    );
    expect(board.data, contains('6×6'));
    await t.tap(find.byKey(const Key('hub-mode-home-start')));
    await t.pumpAndSettle();
    expect((await opened)?.params, {'auto': '1'});
    expect(state.get('psygames_puzzles_towers_level_nzt48'), '4');
    expect(state.get('psygames_puzzles_towers_size_track_nzt48'), '0');
    expect(t.takeException(), isNull);
  });
}
