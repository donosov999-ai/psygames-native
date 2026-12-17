import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/schulte/progression_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'old high level and stars are retained when new levels advance',
    () async {
      SharedPreferences.setMockInitialValues({
        SharedState.levelKey('schulte_table', 'nzt48'): '60',
        'psygames_schulte_table_best___shared__': '72',
        'psygames_schulte_table_stars___shared__': '{"18":2,"35":3}',
      });
      final state = await SharedState.open();
      final store = SharedLevelStore(state, profile: 'nzt48');
      final levels = SchulteProgressionStore(store);
      final speed = SchulteSpeedStore(store);
      expect(await levels.readInt('schulte_table.level'), 19);
      expect(await levels.readInt('schulte_table.best'), 19);
      expect(await speed.readInt('schulte_table_speed.level'), 42);
      expect(await speed.readInt('schulte_table_speed.best'), 54);
      expect(await levels.readStars('schulte_table'), {18: 2});
      await levels.writeInt('schulte_table.level', 20);
      await levels.writeInt('schulte_table.best', 20);
      await levels.writeStars('schulte_table', {18: 2, 19: 3});
      await speed.writeInt('schulte_table_speed.level', 43);
      expect(state.get(SharedState.levelKey('schulte_table', 'nzt48')), '60');
      expect(state.get('psygames_schulte_table_best___shared__'), '72');
      expect(
        state.get('psygames_schulte_table_stars___shared__'),
        '{"18":2,"35":3}',
      );
      expect(await levels.readInt('schulte_table.level'), 20);
      expect(await levels.readStars('schulte_table'), {18: 2, 19: 3});
      expect(await speed.readInt('schulte_table_speed.level'), 43);
    },
  );

  test(
    'classic level and stars remain available to existing consumers',
    () async {
      SharedPreferences.setMockInitialValues({
        SharedState.levelKey('schulte_table', 'nzt48'): '17',
      });
      final state = await SharedState.open();
      final store = SharedLevelStore(state, profile: 'nzt48');
      final levels = SchulteProgressionStore(store);
      await levels.writeInt('schulte_table.level', 18);
      await levels.writeInt('schulte_table.best', 18);
      await levels.writeStars('schulte_table', {17: 3});
      expect(await store.readInt('schulte_table.level'), 18);
      expect(await store.readInt('schulte_table.best'), 18);
      expect(await store.readStars('schulte_table'), {17: 3});
    },
  );

  test('crossing level 18 keeps its classic stars', () async {
    SharedPreferences.setMockInitialValues({
      SharedState.levelKey('schulte_table', 'nzt48'): '18',
      'psygames_schulte_table_best___shared__': '18',
    });
    final state = await SharedState.open();
    final store = SharedLevelStore(state, profile: 'nzt48');
    final levels = SchulteProgressionStore(store);
    await levels.writeInt('schulte_table.level', 19);
    await levels.writeInt('schulte_table.best', 19);
    await levels.writeStars('schulte_table', {18: 3});
    expect(await store.readStars('schulte_table'), {18: 3});
  });

  test('legacy timed stars appear in speed without altering old or new ladder stars', () async {
    SharedPreferences.setMockInitialValues({
      SharedState.levelKey('schulte_table', 'nzt48'): '60',
      'psygames_schulte_table_best___shared__': '72',
      'psygames_schulte_table_stars___shared__': '{"18":2,"19":2,"35":3}',
      'psygames_schulte_table_speed_stars___shared__': '{"2":3,"17":1}',
    });
    final state = await SharedState.open();
    final storage = SharedLevelStore(state, profile: 'nzt48');
    final speed = SchulteSpeedStore(storage);
    final progression = SchulteProgressionStore(storage);
    expect(await speed.readStars('schulte_table_speed'), {1: 2, 2: 3, 17: 3});
    expect(await progression.readStars('schulte_table'), {18: 2});
    await speed.writeStars('schulte_table_speed', {1: 3, 2: 3, 17: 3});
    expect(await speed.readStars('schulte_table_speed'), {1: 3, 2: 3, 17: 3});
    expect(
      state.get('psygames_schulte_table_stars___shared__'),
      '{"18":2,"19":2,"35":3}',
    );
    expect(await progression.readStars('schulte_table'), {18: 2});
  });
}
