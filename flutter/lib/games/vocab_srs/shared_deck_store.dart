import '../../shell/shared_state.dart';
import 'model.dart';

/// Колода поверх общей памяти: та же запись, что пишет веб-сторона.
class SharedDeckStore implements DeckStore {
  SharedDeckStore(this.state);
  final SharedState state;

  @override
  Future<String?> read(String key) async => state.get(key);

  @override
  Future<void> write(String key, String value) => state.set(key, value);
}
