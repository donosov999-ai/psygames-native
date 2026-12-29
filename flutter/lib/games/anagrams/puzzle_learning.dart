import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/game_preset.dart';
import '../../shell/shared_state.dart';
import '../languages/lang_names.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_setup.dart';
import 'crossword.dart';
import 'model.dart';
import 'ring.dart';
import 'shared_rings.dart';

/// Selects a whole authored puzzle. Its tiles and mandatory solutions stay
/// together even when only a few of the solutions are shared vocabulary.
class PuzzleLearning {
  static const _lookAhead = 96;
  PuzzleLearning(
    SharedState state,
    this.language, {
    this.preserveSpelling = false,
    this.previewOnly = false,
  }) : _store = LearningStore(state, now: DateTime.now);

  final String language;
  final bool preserveSpelling;
  final bool previewOnly;

  String _form(String word) => preserveSpelling
      ? word.trim().toLowerCase()
      : puzzleWordForm(word, language);
  final LearningStore _store;
  late final List<Map<String, String>> _catalog;
  late final LangNames _names;
  final _idsByForm = <String, String>{};
  final _forms = <String>{};
  Set<String> _planned = const {};

  Future<void> load() async {
    _catalog = await loadLearningVocabulary();
    if (!previewOnly) {
      _names = await LangNames.load();
      await _store.loadCourse();
    }
    final ambiguous = <String>{};
    for (final row in _catalog) {
      final word = row[language];
      final id = vocabularyId(row);
      if (word == null || id == null) continue;
      final form = _form(word);
      _forms.add(form);
      final first = _idsByForm.putIfAbsent(form, () => id);
      if (first != id) ambiguous.add(form);
    }
    for (final form in ambiguous) {
      _idsByForm.remove(form);
    }
  }

  Future<bool> prepare(BuildContext context) => prepareLearning(
    context: context,
    store: _store,
    languages: [language],
    anchor: learningAnchor(_store.state),
    vocabulary: _catalog,
    names: _names,
    auto: GamePreset.autostart,
  );

  bool isCatalogWord(String word) => _forms.contains(_form(word));

  T deal<T>(
    List<T> ladder,
    int level,
    Iterable<String> Function(T) solutions, {
    T? previous,
    Iterable<String> Function(T)? confirmedSolutions,
  }) {
    final index = (max(level, 1) - 1) % ladder.length;
    final nearby = <T>[
      for (
        var offset = 0;
        offset <= _lookAhead && offset < ladder.length;
        offset++
      ) ...[
        if (index + offset < ladder.length) ladder[index + offset],
        if (offset > 0 && index - offset >= 0) ladder[index - offset],
      ],
    ];
    Set<String> idsFor(Iterable<String> words) => {
      for (final word in words)
        if (_idsByForm[_form(word)] case final String id) id,
    };
    final ids = {
      for (final puzzle in nearby) puzzle: idsFor(solutions(puzzle)),
    };
    final eligible = ids.values.expand((ids) => ids).toSet();
    final order = _store
        .select(language, _catalog, eligible: eligible)
        .take(20) // вес — сдвиг бит, длиннее незачем
        .toList();
    int score(Set<String> ids) {
      var result = 0;
      for (final (rank, id) in order.indexed) {
        // A higher-ranked review outweighs any combination of later cards.
        if (ids.contains(id)) result += 1 << (order.length - rank - 1);
      }
      return result;
    }

    var best = ladder[index];
    var bestScore = 0;
    for (final puzzle in nearby) {
      if (identical(puzzle, previous)) continue;
      final possible = score(ids[puzzle]!);
      if (possible <= bestScore) continue;
      if (confirmedSolutions != null) {
        ids[puzzle] = idsFor(confirmedSolutions(puzzle));
      }
      final playable = score(ids[puzzle]!);
      if (playable > bestScore) {
        best = puzzle;
        bestScore = playable;
      }
    }
    _planned = bestScore == 0
        ? const {}
        : ids[best]!.intersection(order.toSet());
    return best;
  }

  /// Creates a small solvable wheel from review and available new cards
  /// for languages without an authored All Words bank.
  WordPack? dealSharedWords(int level, {WordPack? previous}) {
    final forms = <String, String>{
      for (final entry in _idsByForm.entries)
        if (_fitsWordWheel(entry.key)) entry.value: entry.key,
    };
    final chosen = previewOnly
        ? _previewOrder(forms.keys, level).take(24).toList()
        : {
            ..._store.select(language, _catalog, eligible: forms.keys.toSet()),
            for (final id in _store.read(language).words.keys)
              if (forms.containsKey(id)) id,
          }.take(24).toList();
    final maxWords = level < 7 ? 3 : 4;
    List<String> bestIds = [];
    List<String> bestTiles = [];
    for (final first in chosen) {
      final ids = <String>[];
      var tiles = <String>[];
      for (final id in [first, ...chosen.where((id) => id != first)]) {
        final joined = _mergeTiles(tiles, forms[id]!);
        if (joined.length > 8) continue;
        ids.add(id);
        tiles = joined;
        if (ids.length == maxWords) break;
      }
      if (ids.length < 2) continue;
      if (bestIds.isEmpty) {
        bestIds = ids;
        bestTiles = tiles;
      }
      if (previous != null &&
          ids.length == previous.words.length &&
          ids.every((id) => previous.words.contains(forms[id]))) {
        continue;
      }
      bestIds = ids;
      bestTiles = tiles;
      break;
    }
    _planned = bestIds.toSet();
    if (bestIds.isEmpty) return null;
    return WordPack(
      base: '',
      tiles: List.unmodifiable(bestTiles),
      words: [for (final id in bestIds) forms[id]!],
    );
  }

  ({Crossword grid, WordPack pack})? dealSharedCrossword(
    int level, {
    WordPack? previous,
  }) {
    final forms = <String, String>{
      for (final entry in _idsByForm.entries)
        if (_fitsWordWheel(entry.key)) entry.value: entry.key,
    };
    final goal = level < 7 ? 3 : 4;
    final profile = previewOnly ? null : _store.read(language);
    final quota = profile?.availableNew(_store.now()) ?? goal;
    bool known(String id) => profile?.words.containsKey(id) ?? false;
    final ids = profile == null
        ? _previewOrder(forms.keys, level)
        : {
            ..._store.select(
              language,
              _catalog,
              eligible: forms.keys.toSet(),
              newLimit: 0,
            ),
            ..._store
                .rank(language, _catalog, profile)
                .where(forms.containsKey),
          }.where((id) => quota > 0 || known(id)).toList();
    Crossword? grid;
    var tiles = <String>[];
    var planned = <String>[];
    for (final start in ids.take(32)) {
      final first = forms[start]!;
      var chosen = [start];
      var wheel = first.characters.toList();
      var remaining = quota - (known(start) ? 0 : 1);
      Crossword? candidate;
      for (final id in ids) {
        if (chosen.contains(id)) continue;
        final newWord = !known(id);
        if (newWord && remaining == 0) continue;
        final word = forms[id]!;
        if (!word.characters.any(wheel.contains)) continue;
        final parts = _mergeTiles(wheel, word);
        if (parts.length > 8) continue;
        final next = [...chosen, id];
        final result = buildCrossword(
          [for (final id in next) forms[id]!.toUpperCase()],
          level,
          restarts: 3,
          limit: 8,
          graphemes: true,
        );
        if (result.outside.isNotEmpty) continue;
        candidate = result;
        chosen = next;
        wheel = parts;
        if (newWord) remaining--;
        if (chosen.length == goal) break;
      }
      if (candidate == null) continue;
      final repeats =
          previous != null &&
          chosen.length == previous.words.length &&
          chosen.every((id) => previous.words.contains(forms[id]));
      if (grid == null || !repeats) {
        grid = candidate;
        tiles = wheel;
        planned = chosen;
      }
      if (!repeats) break;
    }
    _planned = planned.toSet();
    if (grid == null) return null;
    return (
      grid: grid,
      pack: WordPack(
        base: '',
        words: [for (final id in planned) forms[id]!],
        tiles: List.unmodifiable(tiles),
      ),
    );
  }

  Ring? dealSharedRing(int level, {Ring? previous}) {
    final forms = {
      for (final entry in _idsByForm.entries)
        if (_fitsWordWheel(entry.key)) entry.value: entry.key,
    };
    if (previewOnly) {
      return buildSharedRing(
        {for (final id in _previewOrder(forms.keys, level)) forms[id]!: false},
        newLimit: 4,
        preferredLength: level < 7 ? 3 : 4,
        rightToLeft: language == 'ar',
        preferredWords: const {},
      );
    }
    final profile = _store.read(language);
    final quota = profile.availableNew(_store.now());
    final order = <String>{
      ..._store.select(
        language,
        _catalog,
        eligible: forms.keys.toSet(),
        newLimit: 0,
      ),
      ..._store.rank(language, _catalog, profile).where(forms.containsKey),
    };
    final progress = _store.progress(language, profile);
    final preferred =
        _store.course.bands[language]?[progress?.group ?? 0] ?? const [];
    final ring = buildSharedRing(
      {for (final id in order) forms[id]!: profile.words.containsKey(id)},
      newLimit: quota,
      preferredLength: level < 7 ? 3 : 4,
      previous: previous,
      rightToLeft: language == 'ar',
      preferredWords: {
        for (final id in preferred)
          if (forms.containsKey(id)) forms[id]!,
      },
    );
    _planned = ring == null
        ? const {}
        : ring.words.map((word) => _idsByForm[word]!).toSet();
    return ring;
  }

  Future<void> record(String word) async {
    if (previewOnly) return;
    final id = _idsByForm[_form(word)];
    if (id == null) return;
    final known = _store.read(language).words.containsKey(id);
    if (!known && !_planned.contains(id)) return;
    final key = (lang: language, id: id);
    if (!await _store.show(key)) return;
    await _store.answerForm(key, true);
  }

  List<String> _previewOrder(Iterable<String> ids, int level) =>
      ids.toList()..shuffle(Random(31721 + level));
}

String puzzleWordForm(String word, String language) {
  final lowered = word.trim().toLowerCase();
  if (language == 'ja') {
    return String.fromCharCodes(
      lowered.runes.map(
        (rune) => rune >= 0x3041 && rune <= 0x3096 ? rune + 0x60 : rune,
      ),
    );
  }
  if (language != 'ko') return lowered;
  // Catalog words use modern Hangul syllables. These three puzzle banks use
  // compatibility jamo as separate tiles, including compound finals.
  const initials = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';
  const vowels = 'ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ';
  const finals = ' ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ';
  final out = StringBuffer();
  for (final rune in lowered.runes) {
    final syllable = rune - 0xac00;
    if (syllable < 0 || syllable >= 11172) {
      out.writeCharCode(rune);
      continue;
    }
    final tail = syllable % 28;
    out.write(initials[syllable ~/ 588]);
    out.write(vowels[(syllable % 588) ~/ 28]);
    if (tail != 0) out.write(finals[tail]);
  }
  return out.toString();
}

final _wordWheelText = RegExp(r'^\p{L}[\p{L}\p{M}]*$', unicode: true);

bool _fitsWordWheel(String word) =>
    word.characters.length >= 2 &&
    word.characters.length <= 4 &&
    _wordWheelText.hasMatch(word);

List<String> _mergeTiles(List<String> tiles, String word) {
  final left = [...tiles];
  final joined = [...tiles];
  for (final part in word.characters) {
    if (!left.remove(part)) joined.add(part);
  }
  return joined;
}
