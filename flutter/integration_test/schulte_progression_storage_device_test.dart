import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/schulte/progression_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('device storage keeps old and new Schulte results apart', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    const oldLevel = 'psygames_schulte_table_level_nzt48';
    const oldBest = 'psygames_schulte_table_best_nzt48';
    const oldStars = 'psygames_schulte_table_stars_nzt48';
    await prefs.setString(oldLevel, '52');
    await prefs.setString(oldBest, '58');
    await prefs.setString(oldStars, '{"18":2,"35":3}');
    final state = await SharedState.open();
    final storage = SharedLevelStore(state, profile: 'nzt48');
    final progression = SchulteProgressionStore(storage);
    final speed = SchulteSpeedStore(storage);
    expect(await progression.readInt('schulte_table.level'), 19);
    expect(await speed.readInt('schulte_table_speed.level'), 34);
    await progression.writeInt('schulte_table.level', 20);
    await progression.writeInt('schulte_table.best', 20);
    await progression.writeStars('schulte_table', {18: 2, 19: 3});
    await speed.writeInt('schulte_table_speed.level', 35);
    await prefs.reload();
    final reopened = await SharedState.open();
    final reloadedStore = SharedLevelStore(reopened, profile: 'nzt48');
    expect(reopened.get(oldLevel), '52');
    expect(reopened.get(oldBest), '58');
    expect(reopened.get(oldStars), '{"18":2,"35":3}');
    expect(
      await SchulteProgressionStore(reloadedStore)
          .readInt('schulte_table.level'),
      20,
    );
    expect(
      await SchulteProgressionStore(reloadedStore).readStars('schulte_table'),
      {18: 2, 19: 3},
    );
    expect(
      await SchulteSpeedStore(reloadedStore)
          .readInt('schulte_table_speed.level'),
      35,
    );
  });
}
