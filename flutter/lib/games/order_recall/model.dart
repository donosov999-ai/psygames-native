import 'dart:math';

import '../card_solitaire/klondike.dart' show PlayingCard, Suit;

enum RecallKind {
  pictures(
    'picture_order',
    'picture-order',
    'spanPictureOrder',
    'spanPictureOrderDesc',
  ),
  cards('card_order', 'card-order', 'spanCardOrder', 'spanCardOrderDesc');

  const RecallKind(this.id, this.slug, this.titleKey, this.ruleKey);

  final String id, slug, titleKey, ruleKey;

  List<List<int>> get boards => switch (this) {
    pictures => pictureRows,
    cards => cardRows,
  };
}

const pictures = [
  '🍎',
  '🔑',
  '🫖',
  '🌿',
  '🚲',
  '🏠',
  '🎈',
  '🌙',
  '🧸',
  '🐟',
  '🌻',
  '🚂',
];

/// Stable ordering: the puzzle banks and their progress refer to these IDs.
const pictureAssets = [
  'apple',
  'key',
  'teapot',
  'sprig',
  'bicycle',
  'house',
  'balloon',
  'moon',
  'teddy',
  'fish',
  'sunflower',
  'train',
];

// Independently authored rows. Card IDs encode suit × 13 + rank − 1.
const pictureRows = <List<int>>[
  [2, 3, 1],
  [4, 8, 5],
  [9, 6, 7],
  [5, 2, 10, 0],
  [8, 1, 11, 6],
  [9, 0, 4, 7],
  [11, 3, 7, 1, 8],
  [6, 2, 9, 4, 10],
  [0, 5, 8, 11, 3],
];

const cardRows = <List<int>>[
  [0, 19, 47],
  [29, 15, 51],
  [33, 38, 10],
  [17, 43, 5, 12],
  [28, 24, 39, 20],
  [50, 36, 9, 11],
  [22, 35, 40, 6, 13],
  [18, 30, 48, 2, 7],
  [32, 1, 44, 15, 27],
];

PlayingCard recallCard(int id) =>
    PlayingCard(Suit.values[id ~/ 13], id % 13 + 1);

class RecallRound {
  RecallRound(List<int> sequence, {Random? random})
    : sequence = List.unmodifiable(sequence),
      pictureChoices = _shuffled(sequence, random ?? Random());
  RecallRound._restore(
    List<int> sequence,
    List<int> choices,
    List<int> selected,
  ) : sequence = List.unmodifiable(sequence),
      pictureChoices = List.unmodifiable(choices) {
    _selected.addAll(selected);
  }
  final List<int> sequence;
  final List<int> pictureChoices;
  final _selected = <int>[];

  List<int> get selected => List.unmodifiable(_selected);
  bool get complete => _selected.length == sequence.length;

  bool pick(int id) {
    if (complete || _selected.contains(id)) return false;
    _selected.add(id);
    return true;
  }

  void undo() {
    if (!complete && _selected.isNotEmpty) _selected.removeLast();
  }

  int get hits => [
    for (var i = 0; i < _selected.length; i++)
      if (_selected[i] == sequence[i]) i,
  ].length;

  bool get passed => complete && hits == sequence.length;

  static List<int> _shuffled(List<int> sequence, Random random) {
    return List.unmodifiable([...sequence]..shuffle(random));
  }
}

enum RecallStage { study, retention, recall }

class RecallDraft {
  const RecallDraft({
    required this.level,
    required this.stage,
    required this.round,
    required this.elapsedMs,
    required this.remainingMs,
    this.suit,
  });

  static const retentionMs = 900;
  final int level, elapsedMs, remainingMs;
  final RecallStage stage;
  final RecallRound round;
  final Suit? suit;

  Map<String, Object?> get snapshot => {
    'level': level,
    'stage': stage.name,
    'sequence': round.sequence,
    'choices': round.pictureChoices,
    'selected': round.selected,
    'elapsed': elapsedMs,
    'remaining': remainingMs,
    'suit': suit?.index,
  };

  static RecallDraft? read(RecallKind kind, Map<String, Object?>? value) {
    if (value == null) return null;
    final level = value['level'];
    final elapsed = value['elapsed'];
    final remaining = value['remaining'];
    final stage = RecallStage.values
        .where((s) => s.name == value['stage'])
        .firstOrNull;
    if (level is! int ||
        level < 1 ||
        level > kind.boards.length ||
        elapsed is! int ||
        elapsed < 0 ||
        remaining is! int ||
        remaining < 0 ||
        stage == null) {
      return null;
    }
    final board = kind.boards[level - 1];
    final sequence = value['sequence'];
    final choices = value['choices'];
    final selected = value['selected'];
    final suit = value['suit'];
    if (sequence is! List ||
        sequence.length != board.length ||
        !board.indexed.every((entry) => sequence[entry.$1] == entry.$2) ||
        choices is! List ||
        choices.length != board.length ||
        choices.toSet().length != board.length ||
        !choices.every((id) => id is int && board.contains(id)) ||
        selected is! List ||
        selected.length >= board.length ||
        selected.toSet().length != selected.length ||
        !selected.every(
          (id) =>
              id is int &&
              (kind == RecallKind.pictures
                  ? board.contains(id)
                  : id >= 0 && id < 52),
        )) {
      return null;
    }
    if (suit != null &&
        (kind != RecallKind.cards ||
            suit is! int ||
            suit < 0 ||
            suit >= Suit.values.length)) {
      return null;
    }
    switch (stage) {
      case RecallStage.study:
        if (remaining > board.length * 1000 ||
            selected.isNotEmpty ||
            suit != null) {
          return null;
        }
      case RecallStage.retention:
        if (remaining > retentionMs || selected.isNotEmpty || suit != null) {
          return null;
        }
      case RecallStage.recall:
        if (remaining != 0) return null;
    }
    return RecallDraft(
      level: level,
      stage: stage,
      round: RecallRound._restore(
        board,
        choices.cast<int>(),
        selected.cast<int>(),
      ),
      elapsedMs: elapsed,
      remainingMs: remaining,
      suit: suit == null ? null : Suit.values[suit as int],
    );
  }
}
