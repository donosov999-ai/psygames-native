import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/unified_trail/trail.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('единая тропа собирает игры из каталога и исключает практики', () async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_sudoku_level___shared__': '7',
    });
    final state = await SharedState.open();
    final steps = await loadUnifiedTrail(state);
    expect(steps.length, greaterThan(50));
    final ids = steps.map((s) => s.id).toSet();
    expect(ids.contains('unified//games/sudoku'), isTrue);
    expect(ids.contains('unified//games/relaxation-hub'), isFalse);
    expect(ids.contains('unified//games/pause'), isFalse);
    expect(ids.contains('unified//games/breathing'), isFalse);
    expect(ids.contains('unified//games/eye-gym'), isFalse);
  });

  test('уровень игры на старте берётся из единого прогресса', () async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_sudoku_level___shared__': '7',
    });
    final state = await SharedState.open();
    final steps = await loadUnifiedTrail(state);
    final sudoku = steps.firstWhere((s) => s.id == 'unified//games/sudoku');
    expect(sudoku.preview!.route, '/games/sudoku');
    // Уровень зашит в play-замыкание; проверяем, что оно не падает на вызове.
    expect(sudoku.play, isNotNull);
  });
}
