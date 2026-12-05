import '../languages/learning_profile.dart';

typedef LearningWordPair = ({String id, String left, String right});

List<LearningWordPair> selectLearningWordPairs({
  required List<Map<String, String>> vocabulary,
  required LearningStore store,
  required String anchor,
  required String target,
  required int count,
  String? workoutId,
}) {
  final choices = <String, LearningWordPair>{};
  final leftCounts = <String, int>{};
  final rightCounts = <String, int>{};
  for (final row in vocabulary) {
    final id = vocabularyId(row);
    final left = row[anchor]?.trim();
    final right = row[target]?.trim();
    if (id == null ||
        left == null ||
        right == null ||
        left.isEmpty ||
        right.isEmpty) {
      continue;
    }
    choices[id] = (id: id, left: left, right: right);
    leftCounts.update(left.toLowerCase(), (n) => n + 1, ifAbsent: () => 1);
    rightCounts.update(right.toLowerCase(), (n) => n + 1, ifAbsent: () => 1);
  }
  choices.removeWhere(
    (_, pair) =>
        leftCounts[pair.left.toLowerCase()] != 1 ||
        rightCounts[pair.right.toLowerCase()] != 1,
  );
  final selected = store
      .select(
        target,
        vocabulary,
        eligible: choices.keys.toSet(),
        newLimit: store.newWordLimit(1, 0, workoutId),
      )
      .toSet();
  final profile = store.read(target);
  for (final id in store.rank(target, vocabulary, profile)) {
    if (profile.words.containsKey(id) && choices.containsKey(id)) {
      selected.add(id);
    }
  }
  return [for (final id in selected.take(count)) choices[id]!];
}
