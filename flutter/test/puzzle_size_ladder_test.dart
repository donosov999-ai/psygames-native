import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/setup_examples.dart';
import 'package:psygames_flutter/games/puzzles/size_ladder.dart';
import 'package:psygames_flutter/shell/hub_mode_home.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));

  test('every size in every hub puzzle has a bundled preview', () async {
    const squareSizes = ['4×4', '5×5', '6×6', '7×7', '8×8', '9×9'];
    const expected = {
      'Towers': squareSizes,
      'Solo': squareSizes,
      'Unequal': squareSizes,
      'Keen': squareSizes,
      'Singles': squareSizes,
      'Filling': squareSizes,
      'Unruly': ['6×6', '8×8'],
      'Undead': ['4×4', '5×5', '6×6', '7×6', '8×6', '9×6'],
    };
    for (final entry in expected.entries) {
      final steps = puzzleSizeLadder(entry.key);
      expect(steps.map((step) => step.title), entry.value);
      final examples = await PuzzleSetupExamples.load(entry.key, rootBundle);
      for (final step in steps) {
        expect(
          examples.forParams(step.params),
          isNotNull,
          reason: '${entry.key} ${step.params}',
        );
      }
    }
  });

  test('existing puzzle progress keeps default settings until the new track is selected', () async {
    const key = 'puzzles_towers';
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'kids',
      'psygames_puzzles_towers_level_kids': '3',
    });
    final state = await SharedState.open();
    const mode = (
      route: '/games/puzzles?mode=Towers',
      name: 'Towers',
      description: '',
      art: null,
      icon: Icons.grid_on,
      level: 3,
      levelKey: key,
    );
    expect(HubModeHome.quickParams(mode, state), {'auto': '1'});
    await state.set(puzzleSizeChoiceKey(state, key), '1');
    expect(HubModeHome.quickParams(mode, state), {
      'auto': '1',
      'puzzleSizeLadder': '1',
    });
    expect(state.get('psygames_puzzles_towers_level_kids'), '3');
    expect(state.get('psygames_puzzles_towers_sizes_level_kids'), isNull);
  });

  test('Dominosa teaches on five small boards before the regular ladder', () {
    final steps = puzzleSizeLadder('Dominosa');
    expect(steps.map((step) => step.params), ['1dt', '2dt', '3dt', '4dt', '5dt']);
    expect(steps.map((step) => step.title), ['2×3', '3×4', '4×5', '5×6', '6×7']);
  });

  test('Dominosa soft entry previews use the actual board of each small step', () async {
    final examples = await PuzzleSetupExamples.load('Dominosa', rootBundle);
    for (final step in puzzleSizeLadder('Dominosa')) {
      expect(examples.forParams(step.params), isNotNull, reason: step.params);
    }
  });
}
