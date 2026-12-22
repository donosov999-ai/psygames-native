import 'package:flutter/material.dart';

import '../all_words_board.dart';
import '../board.dart';
import '../crossword_board.dart';
import '../model.dart';
import '../ring.dart';
import '../ring_board.dart';
import '../word_lang.dart';
import 'catalog.dart';
import 'model.dart';
import 'runtime.dart';

/// A passive view of the actual next deal. No assignment, draft, timers,
/// voice or writes are produced just by displaying the course setup.
class AnagramCoursePreview extends StatefulWidget {
  const AnagramCoursePreview({
    super.key,
    required this.config,
    required this.level,
  });

  static const height = 240.0;
  final AnagramCourseConfig config;
  final int level;

  @override
  State<AnagramCoursePreview> createState() => _AnagramCoursePreviewState();
}

class _AnagramCoursePreviewState extends State<AnagramCoursePreview> {
  late final _example = _load();

  Future<({AnagramCourseContent content, AnagramDeal deal})?> _load() async {
    final content = await AnagramCourseContent.load(widget.config);
    final deal = await content.deal(widget.level);
    return deal == null ? null : (content: content, deal: deal);
  }

  static void _noPick(int _) {}

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _example,
    builder: (context, snapshot) {
      final item = snapshot.data;
      if (item == null) return const SizedBox.shrink();
      final deal = item.deal;
      const height = AnagramCoursePreview.height - 16;
      final rtl = deal.language == 'ar' ? TextDirection.rtl : null;
      final round = anagramCourseRound(deal, 0);
      final pack = WordPack(base: deal.tiles.join(), words: deal.targets);
      final letters = allWordsLetters(pack, widget.level);
      return IgnorePointer(
        key: const ValueKey('anagram-course-preview'),
        child: ExcludeSemantics(
          child: switch (deal.mode) {
            AnagramMode.classic => AnagramBoard(
              target: round.target,
              letters: round.letters,
              picked: const [],
              fieldHeight: height,
              textDirection: rtl,
              hint: deal.translations[deal.targets.first],
              onPick: _noPick,
            ),
            AnagramMode.all => AllWordsBoard(
              pack: pack,
              letters: letters,
              picked: const [],
              found: const [],
              fieldHeight: height,
              onPick: _noPick,
            ),
            AnagramMode.cross => CrosswordBoard(
              crossword: item.content.catalog.crosswordFor(deal),
              letters: letters,
              picked: const [],
              revealed: const {},
              fieldHeight: height,
              onPick: _noPick,
              textDirection: rtl,
            ),
            AnagramMode.square => RingBoard(
              ring: Ring(
                top: deal.targets[0],
                right: deal.targets[1],
                bottom: deal.targets[2],
                left: deal.targets[3],
                bank: List.of(deal.tiles),
              ),
              letters: deal.tiles,
              picked: const [],
              solved: const {},
              fieldHeight: height,
              onPick: _noPick,
            ),
            AnagramMode.guess => const SizedBox.shrink(),
          },
        ),
      );
    },
  );
}
