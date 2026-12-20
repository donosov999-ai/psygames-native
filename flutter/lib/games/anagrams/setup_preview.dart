import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/shared_state.dart';
import '../languages/bilingual.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import 'all_words_board.dart';
import 'bilingual_game.dart';
import 'board.dart';
import 'crossword.dart';
import 'crossword_board.dart';
import 'learning_rounds.dart';
import 'model.dart';
import 'options.dart';
import 'puzzle_learning.dart';
import 'ring.dart';
import 'ring_board.dart';
import 'word_lang.dart';

/// One passive instance of the selected mode's board. Loading an example
/// never changes the current deal, study queue, drafts, clock, or choice.
class AnagramSetupExample extends StatefulWidget {
  const AnagramSetupExample({
    super.key,
    required this.state,
    required this.mode,
    required this.level,
    required this.lang,
    required this.bilingual,
    required this.secondLang,
    required this.theme,
  });

  // Generated 4×4 squares need room for the four direction markers as well
  // as the minimum 18 px cells in the shared board.
  static const height = 296.0;
  final SharedState state;
  final AnagramMode mode;
  final int level;
  final String lang;
  final bool bilingual;
  final String secondLang;
  final String theme;

  @override
  State<AnagramSetupExample> createState() => _AnagramSetupExampleState();
}

class _AnagramSetupExampleState extends State<AnagramSetupExample> {
  static const _height = AnagramSetupExample.height - 16;
  late final Future<Widget?> _board = _load();

  static void _noPick(int _) {}

  Future<Widget?> _load() async {
    final mode = widget.mode;
    final lang = widget.lang;
    final level = widget.level;
    if (mode == AnagramMode.classic) return _classic();
    final generated =
        languageLearningPilot &&
        switch (mode) {
          AnagramMode.classic => false,
          AnagramMode.all => const {'hi', 'zh'}.contains(lang),
          AnagramMode.cross => const {'ar', 'hi', 'zh'}.contains(lang),
          AnagramMode.square => !RingPacks.locales.contains(lang),
          AnagramMode.guess => false,
        };
    PuzzleLearning? samples;
    if (generated) {
      samples = PuzzleLearning(
        widget.state,
        lang,
        preserveSpelling: mode == AnagramMode.square,
        previewOnly: true,
      );
      await samples.load();
    }

    switch (mode) {
      case AnagramMode.classic:
      // «Угадай слово» показывает свой пример на своей настройке (guess/screen.dart).
      case AnagramMode.guess:
        return null;
      case AnagramMode.all:
        final pack = samples == null
            ? (await WordBank.load(lang)).packForLevel(level)
            : samples.dealSharedWords(level);
        if (pack == null) return null;
        return AllWordsBoard(
          pack: pack,
          letters: allWordsLetters(pack, level),
          picked: const [],
          found: const [],
          fieldHeight: _height,
          onPick: _noPick,
        );
      case AnagramMode.cross:
        final Crossword grid;
        final WordPack pack;
        if (samples != null) {
          final sample = samples.dealSharedCrossword(level);
          if (sample == null) return null;
          grid = sample.grid;
          pack = sample.pack;
        } else {
          final sample = (await WordBank.load(lang)).packForLevel(level);
          if (sample == null) return null;
          pack = sample;
          grid = buildCrossword(crossWordsOfLevel(pack, level), level);
        }
        return CrosswordBoard(
          crossword: grid,
          letters: allWordsLetters(pack, level),
          picked: const [],
          revealed: const {},
          fieldHeight: _height,
          textDirection: lang == 'ar' ? TextDirection.rtl : null,
          onPick: _noPick,
        );
      case AnagramMode.square:
        final ring = samples == null
            ? (await RingPacks.load(lang)).ringForLevel(level)
            : samples.dealSharedRing(level);
        if (ring == null) return null;
        return RingBoard(
          ring: ring,
          letters: ring.bank,
          picked: const [],
          solved: const {},
          fieldHeight: _height,
          showDirections: generated,
          onPick: _noPick,
        );
    }
  }

  Future<Widget?> _classic() async {
    final rng = Random(31721 + widget.level);
    final level = AnagramLevel.of(widget.level);
    final native = languageLearningPilot
        ? learningAnchor(widget.state)
        : widget.state.language;
    final primary = widget.bilingual && widget.lang == native
        ? pairFor(native).first
        : widget.lang;
    final second = secondNotFirst(native, primary, widget.secondLang);
    final themes = await AnagramWordThemes.load(widget.lang);
    AnagramRound? example;
    if (languageLearningPilot) {
      example = learningAnagramPreview(
        vocabulary: await loadLearningVocabulary(),
        languages: widget.bilingual ? [native, primary, second] : [primary],
        primary: primary,
        level: level,
        theme: widget.theme,
        wordThemes: themes,
        random: rng,
      );
    } else {
      if (widget.bilingual) {
        final deck = await BilingualGame.create(
          nativeLang: native,
          firstLang: primary,
          secondLang: second,
          triples: 1,
          rnd: rng,
        );
        final sample = deck.steps
            .where((step) => step.lang == primary)
            .firstOrNull;
        if (sample != null) {
          final word = sample.word.toUpperCase();
          example = AnagramRound(
            target: word,
            letters: ClassicGame.shuffleLetters(word, rng),
          );
        }
      }
      if (example == null) {
        final bank = await WordBank.load(widget.lang);
        final words = bank.classicBank(level.length);
        if (words.isEmpty) return null;
        final themed = [
          for (final word in words)
            if (themes[word.toLowerCase()] == widget.theme) word,
        ];
        example = ClassicGame(
          bank: bank,
          level: level,
          words: widget.theme != 'all' && themed.length >= 4 ? themed : words,
          rnd: rng,
        ).next();
      }
    }
    if (example == null) return null;
    return AnagramBoard(
      target: example.target,
      letters: example.letters,
      picked: const [],
      fieldHeight: _height,
      textDirection: primary == 'ar' ? TextDirection.rtl : null,
      onPick: _noPick,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Widget?>(
    future: _board,
    builder: (context, snapshot) {
      final board = snapshot.data;
      if (board == null) return const Icon(Icons.shuffle_rounded, size: 32);
      return Padding(
        key: ValueKey(
          'anagram-example-${widget.mode.name}-${widget.lang}-${widget.level}',
        ),
        padding: const EdgeInsets.all(8),
        child: SizedBox(height: _height, child: board),
      );
    },
  );
}
