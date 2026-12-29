import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/game_colors.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/shared_state.dart';
import '../../shell/shared_level_store.dart';
import '../sorting_hub/procedural_course.dart';
import 'model.dart';

class NumberChainsScreen extends StatefulWidget {
  const NumberChainsScreen({
    super.key,
    required this.state,
    required this.difficulty,
  });

  final SharedState state;
  final ChainDifficulty difficulty;

  @override
  State<NumberChainsScreen> createState() => _NumberChainsScreenState();
}

class _NumberChainsScreenState extends State<NumberChainsScreen> {
  late final _course = RankedSortingCourse.withLadder(
    widget.state,
    LevelLadder(
      gameId: widget.difficulty.gameId,
      store: SharedLevelStore(widget.state),
      maxLevel: ChainDifficulty.courseLength,
      sessionType: 'number_chains',
      sessionMode: widget.difficulty.name,
      onEarnedVictoryCue: _feedback.victory,
    ),
  );
  late final _recordKey = SharedState.gamePreferenceKey(
    '${widget.difficulty.gameId}_record',
  );
  late final _feedback = AnswerFeedback(widget.state);
  late ChainBoard _board;
  ChainBoard? _previous;
  final _path = <int>[];
  bool _loaded = false;
  int get _goal => ChainDifficulty.goalAt(_course.level);
  int _resultTile = 0;
  var _record = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final saved = await _course.load();
    if (!mounted) return;
    _resultTile = (saved?['resultTile'] as int?) ?? 0;
    final board = ChainBoard.restore(widget.difficulty, saved?['board']);
    _board = board ?? _deal();
    _previous = board == null
        ? null
        : ChainBoard.restore(widget.difficulty, saved?['undo']);
    _record = max(
      _board.score,
      int.tryParse(widget.state.get(_recordKey) ?? '') ?? 0,
    );
    setState(() => _loaded = true);
    _checkResult();
  }

  ChainBoard _deal() => ChainBoard.course(widget.difficulty, _course.level);

  void _save() {
    final record = _record;
    _course.save({
      'board': _board.toJson(),
      'undo': _previous?.toJson(),
      'resultTile': _resultTile,
    }, record: () async {
      final best = int.tryParse(widget.state.get(_recordKey) ?? '') ?? 0;
      if (record > best) await widget.state.set(_recordKey, '$record');
    });
  }

  void _checkResult() {
    final won = _resultTile >= _goal;
    if (!won && _board.hasMoves) return;
    final settled = _course.finish(won: won, score: _board.score);
    setState(() {});
    unawaited(settled.whenComplete(() { if (mounted) setState(() {}); }));
  }

  void _select(int index) {
    if (_path.length >= 2 && index == _path[_path.length - 2]) {
      setState(_path.removeLast);
    } else if (_board.canAppend(_path, index)) {
      setState(() => _path.add(index));
    }
  }

  void _discard() {
    if (_path.isNotEmpty) setState(_path.clear);
  }

  void _commit() {
    if (_course.passed != null) return;
    final result = _board.result(_path);
    final next = _board.play(_path);
    if (next == null) {
      _discard();
      return;
    }
    setState(() {
      _previous = _board;
      _board = next;
      _resultTile = result;
      _record = max(_record, next.score);
      _path.clear();
    });
    _save();
    _checkResult();
    unawaited(_feedback.show('number-chains', 'number-chains'));
  }

  void _undo() {
    final previous = _previous;
    if (previous == null || _course.passed != null) return;
    setState(() {
      _board = previous;
      _previous = null;
      _resultTile = 0;
      _path.clear();
    });
    _save();
  }

  void _restart() => _redeal();

  void _redeal({bool next = false, int? level}) {
    if ((_course.passed != null && !_course.settled)) return;
    if (level == null) {
      _course.begin(next: next);
    } else {
      _course.pick(level);
    }
    setState(() {
      _board = _deal();
      _previous = null;
      _resultTile = 0;
      _path.clear();
    });
    _save();
  }

  void _lesson() {
    final example = numberChainsSample(widget.difficulty);
    final chain = [0, 1, widget.difficulty.columns + 2];
    final after = example.play(chain)!;
    LessonUsed.mark();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('numberChains'),
          rule: '${L.t('numberChainsRule')} ${L.t('courseReachTile')}',
          steps: [
            LessonStep(text: L.t('numberChainsPair')),
            LessonStep(text: L.t('numberChainsGrow')),
            LessonStep(text: L.t('numberChainsResult')),
          ],
          board: (_, _, shown) => Center(
            child: NumberChainsField(
              board: shown >= 2 ? after : example,
              path: shown >= 2 ? const [] : chain.take(shown + 2).toList(),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    unawaited(_feedback.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    final over = _course.passed != null;
    final selected = _board.result(_path);
    return GameShell(
      title: L.t('numberChains'),
      onLesson: _lesson,
      playLevel: (level) async => _redeal(level: level),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.restart_alt,
          onPressed: _restart,
        ),
      ],
      hud: [
        HudItem(
          label: L.t('runnerCounterTarget'),
          value: '$_goal',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('blockScore'),
          value: '${_board.score}',
          icon: Icons.stars_outlined,
        ),
        HudItem(
          label: L.t('hud_best'),
          value: '$_record',
          icon: Icons.emoji_events_outlined,
        ),
      ],
      auxRow: AuxBar(
        children: [
          AuxAction(
            key: const Key('chains-undo'),
            icon: Icons.undo_rounded,
            label: L.t('numberChainsUndo'),
            onPressed: over || _previous == null ? null : _undo,
          ),
          AuxAction(
            key: const Key('chains-merge'),
            icon: Icons.call_merge_rounded,
            label: L.t('numberChainsMerge'),
            onPressed: over || selected == 0 ? null : _commit,
          ),
        ],
      ),
      toolbar: _course.result(_board.score, () => _redeal(next: true)),
      field: (_, height) => CenteredGameField.list(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: min(
                440,
                max(
                  185,
                  (height - 72) *
                      widget.difficulty.columns /
                      widget.difficulty.rows,
                ),
              ),
            ),
            child: Column(
              children: [
                SizedBox(
                  height: 44,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 130),
                      child: Text(
                        selected > 0
                            ? '→ $selected'
                            : L.t(widget.difficulty.name),
                        key: ValueKey(selected),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ),
                ),
                NumberChainsField(
                  board: _board,
                  path: _path,
                  select: over ? null : _select,
                  clear: _discard,
                  commit: _commit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

ChainBoard numberChainsSample(ChainDifficulty difficulty) {
  final sample = ChainBoard.deal(difficulty, 81);
  final cells = sample.tiles.toList()
    ..[0] = 4
    ..[1] = 4
    ..[difficulty.columns + 2] = 8;
  return ChainBoard(difficulty, cells, sample.seed);
}

class NumberChainsField extends StatefulWidget {
  const NumberChainsField({
    super.key,
    required this.board,
    this.path = const [],
    this.select,
    this.clear,
    this.commit,
  });

  final ChainBoard board;
  final List<int> path;
  final ValueChanged<int>? select;
  final VoidCallback? clear, commit;

  @override
  State<NumberChainsField> createState() => _NumberChainsFieldState();
}

class _NumberChainsFieldState extends State<NumberChainsField> {
  Offset? _pointer;

  @override
  Widget build(BuildContext context) {
    final board = widget.board;
    final path = widget.path;
    final select = widget.select;
    final colors = Theme.of(context).colorScheme;
    final mode = board.difficulty;
    return AspectRatio(
      aspectRatio: mode.columns / mode.rows,
      child: LayoutBuilder(
        builder: (_, constraints) {
          final cell = constraints.maxWidth / mode.columns;
          void pick(Offset offset) {
            final x = (offset.dx / cell).floor();
            final y = (offset.dy / cell).floor();
            if (x >= 0 && x < mode.columns && y >= 0 && y < mode.rows) {
              select?.call(y * mode.columns + x);
            }
          }

          return GestureDetector(
            key: const Key('chains-board'),
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onPanStart: select == null
                ? null
                : (event) {
                    widget.clear?.call();
                    _pointer = event.localPosition;
                    pick(event.localPosition);
                  },
            onPanUpdate: select == null
                ? null
                : (event) {
                    final next = event.localPosition;
                    final from = _pointer ?? next;
                    final steps = max(
                      1,
                      ((next - from).distance / (cell / 3)).ceil(),
                    );
                    for (var i = 1; i <= steps; i++) {
                      pick(Offset.lerp(from, next, i / steps)!);
                    }
                    _pointer = next;
                  },
            onPanEnd: select == null ? null : (_) => widget.commit?.call(),
            onPanCancel: select == null ? null : widget.clear,
            onTapUp: select == null
                ? null
                : (event) => pick(event.localPosition),
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                for (final (index, tile) in board.tiles.indexed)
                  Positioned(
                    left: index % mode.columns * cell + 3,
                    top: index ~/ mode.columns * cell + 3,
                    width: cell - 6,
                    height: cell - 6,
                    child: Semantics(
                      key: ValueKey('chains-tile-$index'),
                      button: select != null,
                      selected: path.contains(index),
                      onTap: select == null ? null : () => select(index),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: path.contains(index)
                              ? colors.primary
                              : _tileColor(colors, tile),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '$tile',
                              style: TextStyle(
                                color: path.contains(index)
                                    ? colors.onPrimary
                                    : colors.onSurface,
                                fontWeight: FontWeight.w800,
                                fontSize: min(36, cell * .47),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                IgnorePointer(
                  child: CustomPaint(
                    painter: _ChainLine(
                      path.toList(),
                      mode.columns,
                      cell,
                      colors.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

Color _tileColor(ColorScheme colors, int number) {
  return Color.alphaBlend(
    NumberTilePalette.chains[(number.bitLength - 2) % NumberTilePalette.chains.length].withValues(alpha: .46),
    colors.surfaceContainerHighest,
  );
}

class _ChainLine extends CustomPainter {
  const _ChainLine(this.indices, this.columns, this.cell, this.color);
  final List<int> indices;
  final int columns;
  final double cell;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (indices.length < 2) return;
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4;
    Offset center(int i) =>
        Offset((i % columns + .5) * cell, (i ~/ columns + .5) * cell);
    for (var i = 1; i < indices.length; i++) {
      final a = center(indices[i - 1]);
      final b = center(indices[i]);
      // Draw only over the gap and edges, keeping the numerals unobstructed.
      canvas.drawLine(Offset.lerp(a, b, .27)!, Offset.lerp(a, b, .73)!, paint);
    }
  }

  @override
  bool shouldRepaint(_ChainLine old) =>
      indices != old.indices ||
      columns != old.columns ||
      cell != old.cell ||
      color != old.color;
}

class NumberChainsPreview extends StatelessWidget {
  const NumberChainsPreview({super.key, required this.difficulty, this.level});
  final ChainDifficulty difficulty;
  final int? level;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 250),
      child: NumberChainsField(
        board: level == null ? numberChainsSample(difficulty) : ChainBoard.course(difficulty, level!),
        path: level == null ? [0, 1, difficulty.columns + 2] : const [],
      ),
    ),
  );
}
