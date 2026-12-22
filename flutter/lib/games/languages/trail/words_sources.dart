import '../../cloze/model.dart';
import '../../lexical_decision/model.dart';
import '../../semantic_sort/model.dart';
import 'course.dart';

/// The sources describe playable boards, not where the trail puts them.
/// Add new IDs at the end of the relevant source; previously issued IDs must
/// continue to refer to the same board/rules.
final wordsAnagramBoards = List<TrailStage>.unmodifiable([
  for (final (index, entry) in const [
    ('everyday', ['book', 'water', 'game', 'love']),
    ('places', ['music', 'school', 'market', 'family']),
    ('around-us', ['letter', 'horse', 'stone', 'paper', 'museum']),
    ('people-and-travel', ['teacher', 'sister', 'driver', 'station', 'mirror']),
    (
      'time-and-home',
      ['phone', 'stairs', 'minute', 'second', 'autumn', 'kitchen'],
    ),
    (
      'longer-words',
      ['potato', 'story', 'spring', 'question', 'neighbour', 'towel'],
    ),
    (
      'extended',
      ['airport', 'library', 'difficult', 'shoulder', 'beautiful', 'happy'],
    ),
  ].indexed)
    TrailStage('anagrams/regular/words-v1-${entry.$1}', index + 2, {
      'words': entry.$2,
    }),
]);

typedef WordsGameLevel = ({TrailMode mode, int level});

/// Stop at each game's final distinct rule, not at a shared map length or
/// the UI ladder's open-ended numeric cap. SRS owns its own study bands
/// and review schedule; it must not be padded with numbered copies of a deck.
Iterable<WordsGameLevel> nativeWordsGameLevels() sync* {
  for (final level in _distinctLevels(11, semanticLevelParams)) {
    yield (mode: TrailMode.sorting, level: level);
  }
  for (final level in _distinctLevels(15, clozeLevelParams)) {
    yield (mode: TrailMode.cloze, level: level);
  }
  for (final level in _distinctLevels(15, (level) {
    final rule = ldLevelParams(level);
    return (rule.trials, rule.windowMs);
  })) {
    yield (mode: TrailMode.lexical, level: level);
  }
}

Iterable<int> _distinctLevels(int last, Object Function(int) ruleAt) sync* {
  final seen = <Object>{};
  for (var level = 1; level <= last; level++) {
    if (seen.add(ruleAt(level))) yield level;
  }
}
