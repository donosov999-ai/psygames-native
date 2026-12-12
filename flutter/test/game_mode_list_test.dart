import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hub_mode_home.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Tatham gear opens the other ladder without selecting or launching it',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(312, 730);
      addTearDown(t.view.reset);
      await L.load('ru');
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_puzzles_rectangles_level_nzt48': '3',
        'psygames_puzzles_rectangles_sizes_level_nzt48': '2',
        'psygames_puzzles_rectangles_size_track_nzt48': '0',
      });
      final state = await SharedState.open();
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(
        MaterialApp(navigatorKey: nav, home: const SizedBox()),
      );
      final opened = nav.currentState!.push<HubModeHomeChoice>(
        MaterialPageRoute(
          builder: (_) => HubModeHome(
            state: state,
            mode: (
              route: '/games/puzzles?mode=Rectangles',
              name: 'Rectangles',
              description: '',
              art: null,
              icon: Icons.grid_on,
              level: 3,
              levelKey: 'puzzles_rectangles',
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final size = find.byKey(const Key('hub-mode-size-growth'));
      final regular = find.byKey(const Key('hub-mode-level-map'));
      expect(t.widget<ListTile>(regular).selected, isTrue);
      final gear = find.byKey(const Key('hub-mode-settings-size-growth'));
      await t.ensureVisible(gear);
      await t.tap(gear);
      await t.pumpAndSettle();
      expect(find.text(L.t('done')), findsOneWidget);
      expect(find.byType(GameModeList), findsNothing);
      expect(state.get('psygames_puzzles_rectangles_size_track_nzt48'), '0');
      await t.tap(find.byKey(const Key('hub-mode-home-start')));
      await t.pumpAndSettle();
      expect(t.widget<ListTile>(regular).selected, isTrue);
      await t.ensureVisible(size);
      await t.tap(size);
      await t.pumpAndSettle();
      expect(t.widget<ListTile>(size).selected, isTrue);
      expect(state.get('psygames_puzzles_rectangles_size_track_nzt48'), '0');
      await t.tap(find.byKey(const Key('hub-mode-home-start')));
      await t.pumpAndSettle();
      expect((await opened)?.params, {'auto': '1', 'puzzleSizeLadder': '1'});
      expect(state.get('psygames_puzzles_rectangles_size_track_nzt48'), '1');
      expect(state.get('psygames_puzzles_rectangles_level_nzt48'), '3');
      expect(t.takeException(), isNull);
    },
  );
}
