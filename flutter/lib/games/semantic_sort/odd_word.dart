import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/app_haptics.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../word_puzzles/locale.dart';

import 'odd_word_glyphs.dart';

class OddWordScreen extends StatefulWidget {
  const OddWordScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<OddWordScreen> createState() => _OddWordState();
}

class _OddWordState extends State<OddWordScreen> {
  late final _haptics = AppHaptics(widget.state);
  late final _language = wordPuzzleLocale(widget.state.wordLanguage);
  late final ladder = LevelLadder(
    gameId: wordPuzzleProgressId('semantic_sort_odd_word_visual', _language),
    store: SharedLevelStore(widget.state),
    maxLevel: boards.length,
  );
  late List<OddWordRound> boards;
  bool loadFailed = false;
  int? level;
  bool started = false;
  bool busy = false;
  bool? counted;
  String? rejected;

  String get draft =>
      'psygames_${ladder.gameId}_draft_${widget.state.activeProfile}_v1_$level';

  void _restore() {
    level = ladder.level.clamp(1, boards.length);
    final saved = widget.state.get(draft);
    rejected = saved != null && boards[level! - 1].words.contains(saved)
        ? saved
        : null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      boards = await loadOddWordBoards(_language, await loadOddWordGlyphs());
      if (!mounted) return;
      await ladder.load();
    } catch (_) {
      if (mounted) setState(() => loadFailed = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      _restore();
      started = GamePreset.autostart;
    });
  }

  Future<void> _pick(String word) async {
    if (busy || counted != null) return;
    if (!boards[level! - 1].accepts(word)) {
      unawaited(_haptics.miss());
      setState(() => rejected = word);
      await widget.state.set(draft, word);
      return;
    }
    setState(() => busy = true);
    unawaited(_haptics.win());
    try {
      final savedDraft = draft;
      final win = await ladder.win(stars: rejected == null ? 3 : 2);
      await widget.state.set(savedDraft, '');
      if (mounted) setState(() => counted = win);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _next() {
    if (level == boards.length) {
      GameShell.leaveFrom(context);
      return;
    }
    setState(() {
      _restore();
      counted = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final played = level;
    if (played == null) {
      return Scaffold(
        body: Center(
          child: loadFailed
              ? Text(L.t('diogenLoadError'))
              : const CircularProgressIndicator(),
        ),
      );
    }
    final round = boards[played - 1];
    final colors = Theme.of(context).colorScheme;
    return GameShell(
      title: L.t('oddWordTitle'),
      allowPause: started,
      startAction: started
          ? null
          : GameStartAction(onTap: () => setState(() => started = true)),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$played',
          icon: Icons.flag_outlined,
        ),
      ],
      field: (_, _) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(L.t('oddWordRules'), textAlign: TextAlign.center),
              if (started) ...[
                const SizedBox(height: 16),
                for (final word in round.words)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton(
                      key: ValueKey('odd-word-$word'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(184, 54),
                        backgroundColor: rejected == word
                            ? colors.errorContainer
                            : colors.surfaceContainerLow,
                        foregroundColor: rejected == word
                            ? colors.onErrorContainer
                            : colors.onSurface,
                        side: BorderSide(
                          color: rejected == word
                              ? colors.error
                              : colors.outlineVariant,
                          width: rejected == word ? 2 : 1,
                        ),
                      ),
                      onPressed: counted == null && !busy
                          ? () => _pick(word)
                          : null,
                      child: round.shapes.isEmpty
                          ? _GlyphWord(
                              word: word,
                              showAxis: round.showAxis,
                              glyphs: round.glyphs,
                              glyphWidth: round.glyphWidth,
                            )
                          : _ConnectedWord(
                              word: word,
                              rows: round.shapes[word]!,
                              showAxis: round.showAxis,
                            ),
                    ),
                  ),
                if (rejected != null && counted == null)
                  Text(L.t('oddWordRetry')),
              ],
            ],
          ),
        ),
      ),
      toolbar: counted == null
          ? null
          : LevelResult.rankedRound(
              layout: GameOutcomeLayout.inline,
              passed: true,
              countedWin: counted!,
              playedLevel: played,
              ladder: ladder,
              next: _next,
              nextLabel: played == boards.length ? L.t('done') : null,
            ),
    );
  }
}

/// Draws the puzzle's literal letter shapes at integer cell positions.
class _GlyphWord extends StatelessWidget {
  const _GlyphWord({
    required this.word,
    required this.showAxis,
    required this.glyphs,
    required this.glyphWidth,
  });

  final String word;
  final bool showAxis;
  final OddWordGlyphs glyphs;
  final int glyphWidth;

  @override
  Widget build(BuildContext context) {
    final color =
        IconTheme.of(context).color ?? Theme.of(context).colorScheme.primary;
    final dot = glyphWidth > 5 ? 2.0 : 3.0;
    return Semantics(
      label: word,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: CustomPaint(
          size: Size(
            (word.characters.length * (glyphWidth + 1) - 1) * dot,
            glyphs[word.characters.first]!.length * dot,
          ),
          painter: _GlyphWordPainter(
            word,
            color,
            showAxis,
            glyphs,
            glyphWidth,
            dot,
          ),
        ),
      ),
    );
  }
}

class _GlyphWordPainter extends CustomPainter {
  const _GlyphWordPainter(
    this.word,
    this.color,
    this.showAxis,
    this.glyphs,
    this.glyphWidth,
    this.dot,
  );

  final String word;
  final Color color;
  final bool showAxis;
  final OddWordGlyphs glyphs;
  final int glyphWidth;

  final double dot;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = color;
    if (showAxis) {
      final guide = Paint()
        ..color = color.withValues(alpha: 0.24)
        ..strokeWidth = 1;
      for (double x = 0; x < size.width; x += 4) {
        canvas.drawLine(
          Offset(x, size.height / 2),
          Offset(x + 2, size.height / 2),
          guide,
        );
      }
    }
    for (final (index, letter) in word.characters.indexed) {
      final rows = glyphs[letter]!;
      for (var y = 0; y < rows.length; y++) {
        for (var x = 0; x < glyphWidth; x++) {
          if (rows[y] & (1 << (glyphWidth - 1 - x)) == 0) continue;
          canvas.drawRect(
            Rect.fromLTWH(
              (index * (glyphWidth + 1) + x) * dot,
              y * dot,
              dot,
              dot,
            ),
            ink,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GlyphWordPainter oldDelegate) =>
      word != oldDelegate.word ||
      color != oldDelegate.color ||
      showAxis != oldDelegate.showAxis ||
      glyphs != oldDelegate.glyphs ||
      glyphWidth != oldDelegate.glyphWidth ||
      dot != oldDelegate.dot;
}

/// Connected scripts use a silhouette of the complete shaped word.
class _ConnectedWord extends StatelessWidget {
  const _ConnectedWord({
    required this.word,
    required this.rows,
    required this.showAxis,
  });

  final String word;
  final List<String> rows;
  final bool showAxis;

  @override
  Widget build(BuildContext context) {
    final color =
        IconTheme.of(context).color ?? Theme.of(context).colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: CustomPaint(
              size: Size(rows.first.length * 2.5, rows.length * 2.5),
              painter: _ConnectedWordPainter(rows, color, showAxis),
            ),
          ),
        ),
        Text(word, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _ConnectedWordPainter extends CustomPainter {
  const _ConnectedWordPainter(this.rows, this.color, this.showAxis);

  final List<String> rows;
  final Color color;
  final bool showAxis;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = color;
    final dot = size.width / rows.first.length;
    if (showAxis) {
      final guide = Paint()..color = color.withValues(alpha: 0.24);
      for (var x = 0.0; x < size.width; x += 4) {
        canvas.drawLine(
          Offset(x, size.height / 2),
          Offset(x + 2, size.height / 2),
          guide,
        );
      }
    }
    for (final (y, row) in rows.indexed) {
      for (var x = 0; x < row.length; x++) {
        if (row.codeUnitAt(x) == 35) {
          canvas.drawRect(Rect.fromLTWH(x * dot, y * dot, dot, dot), ink);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ConnectedWordPainter oldDelegate) =>
      rows != oldDelegate.rows ||
      color != oldDelegate.color ||
      showAxis != oldDelegate.showAxis;
}
