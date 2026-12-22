import 'dart:math';

import 'package:flutter/material.dart' show StringCharacters;

import '../crossword.dart';
import '../model.dart';
import '../word_lang.dart';
import 'model.dart';
import 'repository.dart';

enum CourseRhythm { normal, boss, megaboss, recovery }

class DifficultyBounds {
  const DifficultyBounds({
    required this.maxLetters,
    required this.maxTargets,
    required this.maxRank,
    required this.maxTraps,
  });

  final int maxLetters;
  final int maxTargets;
  final int maxRank;
  final int maxTraps;
}

double difficultyScore({
  required int maxLetters,
  required int targetCount,
  required int rarestRank,
  required int trapCount,
  required DifficultyBounds bounds,
}) {
  double ratio(int value, int top) => top <= 0 ? 0 : value / top;
  double logRatio(int value, int top) =>
      top <= 0 ? 0 : log(1 + value) / log(1 + top);
  final score =
      100 *
      (ratio(maxLetters, bounds.maxLetters) +
          ratio(targetCount, bounds.maxTargets) +
          logRatio(rarestRank, bounds.maxRank) +
          logRatio(trapCount, bounds.maxTraps)) /
      4;
  return score.clamp(0, 100).toDouble();
}

class AnagramDeal {
  const AnagramDeal({
    required this.id,
    required this.language,
    required this.mode,
    required this.targets,
    required this.tiles,
    required this.translations,
    required this.rank,
    required this.trapCount,
    required this.score,
    required this.contentVersion,
    required this.block,
    required this.rhythm,
  });

  final String id;
  final String language;
  final AnagramMode mode;
  final List<String> targets;
  final List<String> tiles;
  final Map<String, String> translations;
  final int rank;
  final int trapCount;
  final double score;
  final String contentVersion;
  final int block;
  final CourseRhythm rhythm;

  int get maxLetters => targets.fold(
    0,
    (length, target) => max(length, target.characters.length),
  );

  AnagramDeal copyWith({
    String? id,
    double? score,
    int? block,
    CourseRhythm? rhythm,
  }) => AnagramDeal(
    id: id ?? this.id,
    language: language,
    mode: mode,
    targets: targets,
    tiles: tiles,
    translations: translations,
    rank: rank,
    trapCount: trapCount,
    score: score ?? this.score,
    contentVersion: contentVersion,
    block: block ?? this.block,
    rhythm: rhythm ?? this.rhythm,
  );
}

class AnagramCatalog {
  AnagramCatalog(AnagramWordRepository repository)
    : this.fromContent(
        config: repository.config,
        targets: repository.targets,
        packs: repository.packs,
        rings: repository.rings,
      );

  AnagramCatalog.fromContent({
    required this.config,
    required List<CourseTarget> targets,
    required List<CoursePack> packs,
    required List<CourseRing> rings,
  }) {
    final targetByWord = {
      for (final target in targets) target.word.toLowerCase(): target,
    };
    final exactAnagrams = <String, int>{};
    for (final target in targets) {
      final key = _sortedLetters(target.word);
      exactAnagrams[key] = (exactAnagrams[key] ?? 0) + 1;
    }
    final raw = <AnagramDeal>[];
    final byLength = <int, List<CourseTarget>>{};
    for (final target in targets) {
      byLength.putIfAbsent(target.word.characters.length, () => []).add(target);
    }
    for (final entry in byLength.entries) {
      for (final count in const [3, 4, 6, 8, 10]) {
        for (
          var start = 0;
          start + count <= entry.value.length;
          start += count
        ) {
          final party = entry.value.sublist(start, start + count);
          final words = party.map((target) => target.word).toList();
          final id = 'classic:${entry.key}:$start:$count:${words.join('+')}';
          raw.add(
            AnagramDeal(
              id: id,
              mode: AnagramMode.classic,
              targets: words,
              tiles: ClassicGame.shuffleLetters(
                words.first.toUpperCase(),
                Random(_stableSeed(id)),
              ),
              translations: _translations(config, targetByWord, words),
              rank: party.fold(0, (rank, target) => max(rank, target.rank)),
              trapCount: party.fold(
                0,
                (traps, target) =>
                    traps + max(0, (exactAnagrams[target.word] ?? 1) - 1),
              ),
              score: 0,
              language: config.targetLanguage,
              contentVersion: config.contentVersion,
              block: 0,
              rhythm: CourseRhythm.normal,
            ),
          );
        }
      }
    }
    for (final coursePack in packs) {
      final pack = coursePack.pack;
      final ranked = [...pack.words]
        ..sort((a, b) {
          final byRank = (targetByWord[a]?.rank ?? 0).compareTo(
            targetByWord[b]?.rank ?? 0,
          );
          return byRank != 0 ? byRank : a.compareTo(b);
        });
      for (var count = 3; count <= ranked.length; count++) {
        final words = ranked.take(count).toList();
        for (final mode in [AnagramMode.all, AnagramMode.cross]) {
          final id = '${mode.name}:${coursePack.id}:${words.join('+')}';
          raw.add(
            AnagramDeal(
              id: id,
              mode: mode,
              targets: words,
              tiles: pack.base.characters.toList(),
              translations: _translations(config, targetByWord, words),
              rank: words.fold(
                0,
                (rank, word) => max(rank, targetByWord[word]?.rank ?? 0),
              ),
              trapCount: pack.words.length - words.length,
              score: 0,
              language: config.targetLanguage,
              contentVersion: config.contentVersion,
              block: 0,
              rhythm: CourseRhythm.normal,
            ),
          );
        }
      }
    }
    for (final courseRing in rings) {
      final ring = courseRing.ring;
      raw.add(
        AnagramDeal(
          id: 'square:${courseRing.id}',
          mode: AnagramMode.square,
          targets: ring.words,
          tiles: ring.bank,
          translations: _translations(config, targetByWord, ring.words),
          rank: ring.words.fold(
            0,
            (rank, word) => max(rank, targetByWord[word]?.rank ?? 0),
          ),
          trapCount: courseRing.trapCount,
          score: 0,
          language: config.targetLanguage,
          contentVersion: config.contentVersion,
          block: 0,
          rhythm: CourseRhythm.normal,
        ),
      );
    }
    final bounds = DifficultyBounds(
      maxLetters: raw.fold(0, (top, deal) => max(top, deal.maxLetters)),
      maxTargets: raw.fold(0, (top, deal) => max(top, deal.targets.length)),
      maxRank: raw.fold(0, (top, deal) => max(top, deal.rank)),
      maxTraps: raw.fold(0, (top, deal) => max(top, deal.trapCount)),
    );
    for (final deal in raw) {
      final scored = deal.copyWith(
        id: '${config.targetLanguage}:${deal.id}',
        score: difficultyScore(
          maxLetters: deal.maxLetters,
          targetCount: deal.targets.length,
          rarestRank: deal.rank,
          trapCount: deal.trapCount,
          bounds: bounds,
        ),
      );
      _byMode.putIfAbsent(deal.mode, () => []).add(scored);
      _byId[scored.id] = scored;
    }
    for (final deals in _byMode.values) {
      deals.sort((a, b) {
        final byScore = a.score.compareTo(b.score);
        return byScore != 0 ? byScore : a.id.compareTo(b.id);
      });
    }
  }

  final AnagramCourseConfig config;
  final _byMode = <AnagramMode, List<AnagramDeal>>{};
  final _byId = <String, AnagramDeal>{};
  final _validCrosswords = <String, bool>{};
  late final _advanced = [
    for (final deals in _byMode.values)
      for (final deal in deals)
        if (deal.mode != AnagramMode.cross || isConstructible(deal)) deal,
  ]..sort((a, b) {
    final byScore = a.score.compareTo(b.score);
    return byScore != 0 ? byScore : a.id.compareTo(b.id);
  });

  AnagramDeal? dealById(String id, int level) {
    if (level < 1) return null;
    return _byId[id]?.copyWith(
      block: _blockAt(level),
      rhythm: _rhythmAt(level),
    );
  }

  AnagramDeal? deal(
    int level, {
    List<String> recentIds = const [],
    Set<String> excludedIds = const {},
  }) {
    if (level < 1) return null;
    final mode = _modeAt(level);
    final block = _blockAt(level);
    final modeDeals = _byMode[mode] ?? const <AnagramDeal>[];
    final eligible = level > 25
        ? _advanced
        : [
            for (final deal in modeDeals)
              if (_fitsBand(deal, level) &&
                  (mode != AnagramMode.cross || isConstructible(deal)))
                deal,
          ];
    if (eligible.isEmpty) return null;
    var floor = 0.0;
    for (var index = 0; index < recentIds.length; index++) {
      final recentLevel = level - recentIds.length + index;
      if (recentLevel < 1 || _blockAt(recentLevel) != block) continue;
      final recentScore = _byId[recentIds[index]]?.score;
      if (recentScore != null) floor = max(floor, recentScore);
    }

    // Reserve the highest deals for later positions in this block. Otherwise
    // selecting the maximum on its first position starves the later positions:
    // they can only repeat that deal immediately or regress below the floor.
    var remaining = 0;
    while (_blockAt(level + remaining + 1) == block) {
      remaining++;
    }
    final ceiling = max(
      floor,
      eligible[max(0, eligible.length - remaining - 1)].score,
    );
    final last = recentIds.lastOrNull;
    final nonRepeating = [
      for (final deal in eligible)
        if (deal.score >= floor && deal.id != last &&
            !excludedIds.contains(deal.id)) deal,
    ];
    if (nonRepeating.isEmpty) return null;
    final reserved = nonRepeating.where((deal) => deal.score <= ceiling).toList();
    final pool = reserved.isNotEmpty ? reserved : nonRepeating;
    final fresh = pool.where((deal) => !recentIds.contains(deal.id)).toList();
    final options = fresh.isNotEmpty ? fresh : pool;
    final preferred = options.where((deal) => deal.mode == mode).toList();
    final available = preferred.isNotEmpty ? preferred : options;
    if (fresh.isEmpty) {
      // Reusing an old eligible deal is preferable to a blank, lowering the
      // difficulty, or giving the identical board twice in a row.
      final oldest = available.reduce(
        (a, b) => recentIds.indexOf(a.id) <= recentIds.indexOf(b.id) ? a : b,
      );
      return oldest.copyWith(block: block, rhythm: _rhythmAt(level));
    }
    final index = recentIds.isEmpty || level == block
        ? min(level - 1, available.length - 1)
        : 0;
    return available[index].copyWith(block: block, rhythm: _rhythmAt(level));
  }

  Crossword crosswordFor(AnagramDeal deal) => buildCrossword(
    deal.targets.map((word) => word.toUpperCase()).toList(),
    _stableSeed(deal.id),
  );

  bool isConstructible(AnagramDeal deal) {
    if (deal.mode == AnagramMode.classic) {
      return deal.targets.every(
        (target) => madeOfTiles(target, target.characters.toList()),
      );
    }
    if (deal.mode != AnagramMode.cross) {
      return deal.targets.every((target) => madeOfTiles(target, deal.tiles));
    }
    return _validCrosswords.putIfAbsent(deal.id, () {
      final grid = buildCrossword(deal.targets, _stableSeed(deal.id));
      if (grid.outside.isNotEmpty || grid.words.length != deal.targets.length) {
        return false;
      }
      if (grid.letters.isEmpty) return false;
      final seen = <int>{};
      final queue = <int>[grid.letters.keys.first];
      while (queue.isNotEmpty) {
        final key = queue.removeLast();
        if (!seen.add(key)) continue;
        final row = key ~/ grid.cols;
        final col = key % grid.cols;
        for (final neighbour in [
          (row - 1) * grid.cols + col,
          (row + 1) * grid.cols + col,
          row * grid.cols + col - 1,
          row * grid.cols + col + 1,
        ]) {
          if (grid.letters.containsKey(neighbour)) queue.add(neighbour);
        }
      }
      return seen.length == grid.letters.length;
    });
  }
}

List<String> validateCourseLadder(List<AnagramDeal> deals) {
  final errors = <String>[];
  for (var index = 1; index < deals.length; index++) {
    final previous = deals[index - 1];
    final current = deals[index];
    if (previous.block != current.block) continue;
    if (current.score < previous.score &&
        !(current.rhythm == CourseRhythm.recovery &&
            (previous.rhythm == CourseRhythm.boss ||
                previous.rhythm == CourseRhythm.megaboss))) {
      errors.add(
        '${current.id}: score regresses inside block ${current.block}',
      );
    }
  }
  return errors;
}

AnagramMode _modeAt(int level) {
  if (level <= 10) return AnagramMode.classic;
  if (level <= 15) return AnagramMode.all;
  if (level <= 20) return AnagramMode.cross;
  if (level <= 25) return AnagramMode.square;
  return AnagramMode.values[(level - 26) % AnagramMode.values.length];
}

int _blockAt(int level) {
  if (level <= 3) return 1;
  if (level <= 6) return 4;
  if (level <= 10) return 7;
  if (level <= 15) return 11;
  if (level <= 20) return 16;
  if (level <= 25) return 21;
  return 26 + ((level - 26) ~/ 4) * 4;
}

CourseRhythm _rhythmAt(int level) {
  if (level % 50 == 0) return CourseRhythm.megaboss;
  if (level % 10 == 0) return CourseRhythm.boss;
  final previous = level - 1;
  if (previous > 0 && previous % 10 == 0) return CourseRhythm.recovery;
  return CourseRhythm.normal;
}

bool _fitsBand(AnagramDeal deal, int level) {
  if (level <= 3) {
    return deal.mode == AnagramMode.classic &&
        deal.maxLetters <= 4 &&
        deal.targets.length == 3;
  }
  if (level <= 6) {
    return deal.mode == AnagramMode.classic &&
        deal.maxLetters >= 4 &&
        deal.maxLetters <= 5 &&
        deal.targets.length >= 4 &&
        deal.targets.length <= 6;
  }
  if (level <= 10) {
    return deal.mode == AnagramMode.classic &&
        deal.maxLetters <= 6 &&
        deal.targets.length >= 6 &&
        deal.targets.length <= 10;
  }
  if (level <= 15) {
    return deal.mode == AnagramMode.all &&
        deal.tiles.length <= 5 &&
        deal.targets.length <= 4;
  }
  if (level <= 20) {
    return deal.mode == AnagramMode.cross &&
        deal.tiles.length <= 5 &&
        deal.targets.length <= 4;
  }
  if (level <= 25) return deal.mode == AnagramMode.square;
  return true;
}

Map<String, String> _translations(
  AnagramCourseConfig config,
  Map<String, CourseTarget> targets,
  List<String> words,
) {
  if (config.kind == AnagramCourseKind.native) return const {};
  return {
    for (final word in words)
      word:
          targets[word.toLowerCase()]?.translations[config.baseLanguage] ??
          (throw StateError('Missing translation for $word')),
  };
}

String _sortedLetters(String word) {
  final letters = word.toLowerCase().characters.toList()..sort();
  return letters.join();
}

int _stableSeed(String id) =>
    id.codeUnits.fold(0, (seed, unit) => (seed * 31 + unit) & 0x7fffffff);
