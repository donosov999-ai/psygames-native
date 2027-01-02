import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_sound_family.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/hub_screen.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/resume_store.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/native_lesson.dart';
import '../word_crossword/model.dart';
import '../word_puzzles/locale.dart';
import 'bank.dart';
import 'model.dart';

const kropkiWordPairRoute = '/games/kropki-loop-crossword';
const _gameId = 'kropki_loop_crossword';
typedef _Placement = ({CrosswordCell start, bool down});

HubCard? kropkiWordPairCard(String language) =>
    kropkiWordPairBanks.containsKey(language)
    ? HubCard(
        route: kropkiWordPairRoute,
        icon: 'grid',
        nameKey: 'kropkiPairTitle',
        descKey: 'kropkiPairRules',
        type: null,
        levelKey: wordPuzzleProgressId(_gameId, language),
      )
    : null;

class KropkiWordPairScreen extends StatefulWidget {
  const KropkiWordPairScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<KropkiWordPairScreen> createState() => _KropkiWordPairState();
}

class _KropkiWordPairState extends State<KropkiWordPairScreen> {
  late final _bank = kropkiWordPairBanks[widget.state.wordLanguage];
  late final _id = wordPuzzleProgressId(_gameId, widget.state.wordLanguage);
  late final _ladder = LevelLadder(
    gameId: _id,
    store: SharedLevelStore(widget.state),
    maxLevel: _bank!.length,
  );
  late final _resume = ResumeStore(widget.state, _id, 1);
  late final _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
  late final _haptics = GameCues(widget.state);

  final _links = <LoopEdge>{};
  final _words = <String, _Placement>{};
  KropkiSide _side = KropkiSide.loop;
  GarlandPlacement? _garland;
  bool _placingGarland = false;
  String? _selected;
  bool _down = false, _busy = false, _ready = false, _playing = false;
  bool? _won;
  bool _wrong = false;
  int _level = 1;

  KropkiWordPair get _board => _bank![_level - 1];
  WordCrosswordBoard get _crossword => _board.crossword(_garland);
  bool get _loopSolved => _board.acceptsLoop(_links, _garland);
  bool get _wordsSolved =>
      _words.length == _board.words.length && _crossword.accepts(_letters());

  Map<CrosswordCell, String> _letters({String? without}) => {
    for (final entry in _words.entries)
      if (entry.key != without)
        ..._crossword.placement(
          entry.key,
          entry.value.start,
          down: entry.value.down,
        ),
  };

  bool _compatible(String word, _Placement placement) {
    final field = _letters(without: word);
    final tiles = _crossword.placement(
      word,
      placement.start,
      down: placement.down,
    );
    return tiles.entries.every(
      (tile) =>
          _crossword.inside(tile.key) &&
          (field[tile.key] == null || field[tile.key] == tile.value),
    );
  }

  @override
  void initState() {
    super.initState();
    if (_bank != null) unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _ready = true;
      _playing = GamePreset.autostart || !_personal;
      _restore();
    });
  }

  void _restore() {
    _level = _ladder.level.clamp(1, _bank!.length);
    _links.clear();
    _words.clear();
    _side = KropkiSide.loop;
    _garland = null;
    _placingGarland = false;
    _down = false;
    _wrong = false;
    _selected = _board.words.first;

    final saved = _personal ? _resume.peek() : null;
    if (saved?['level'] != _level || saved == null) return;
    if (saved['garland'] case [
      final int side,
      final int row,
      final int column,
    ]) {
      final start = (row: row, column: column);
      if (side >= 0 &&
          side < KropkiSide.values.length &&
          _board.validAnchor(start)) {
        _garland = (side: KropkiSide.values[side], start: start);
      }
    }
    if (saved['edges'] case final List edges) {
      for (final item in edges) {
        if (item case [final int a, final int b]) {
          if (a >= 0 && a < _board.size && _board.neighbors(a).contains(b)) {
            final link = loopEdge(a, b);
            if (_degree(a) < 2 && _degree(b) < 2) _links.add(link);
          }
        }
      }
    }
    if (saved['words'] case final Map words) {
      for (final word in _board.words) {
        if (words[word] case [
          final int row,
          final int column,
          final bool down,
        ]) {
          final position = (start: (row: row, column: column), down: down);
          if (_compatible(word, position)) _words[word] = position;
        }
      }
    }
  }

  int _degree(int cell) =>
      _links.where((link) => link.first == cell || link.second == cell).length;

  Future<void> _edit(VoidCallback edit) async {
    if (_busy || _won != null) return;
    setState(() {
      _busy = true;
      edit();
    });
    try {
      final garland = _garland;
      final complete =
          _words.length == _board.words.length &&
          _links.length == _board.size &&
          garland != null;
      if (garland != null &&
          complete &&
          _board.accepts(
            placement: garland,
            loop: _links,
            filled: _letters(),
          )) {
        final won = await _ladder.win(stars: 3);
        if (_personal) await _resume.clear();
        unawaited(_haptics.win());
        if (mounted) {
          setState(() {
            _won = won;
            _wrong = false;
          });
        }
      } else {
        unawaited(complete ? _haptics.miss() : _haptics.hit());
        if (mounted) setState(() => _wrong = complete);
        if (_personal) {
          await _resume.save({
            'level': _level,
            'edges': [
              for (final edge in _links) [edge.first, edge.second],
            ],
            'words': {
              for (final entry in _words.entries)
                entry.key: [
                  entry.value.start.row,
                  entry.value.start.column,
                  entry.value.down,
                ],
            },
            if (garland != null)
              'garland': [
                garland.side.index,
                garland.start.row,
                garland.start.column,
              ],
          });
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _edge(LoopEdge edge) {
    if (!_links.contains(edge) &&
        (_degree(edge.first) >= 2 || _degree(edge.second) >= 2)) {
      unawaited(_haptics.miss());
      return;
    }
    unawaited(
      _edit(() {
        if (!_links.remove(edge)) _links.add(edge);
      }),
    );
  }

  void _cell(CrosswordCell cell) {
    if (_placingGarland) {
      if (!_board.validAnchor(cell)) {
        unawaited(_haptics.miss());
        return;
      }
      unawaited(
        _edit(() {
          _garland = (side: _side, start: cell);
          _placingGarland = false;
        }),
      );
      return;
    }
    final word = _selected;
    if (_side != KropkiSide.words || word == null) return;
    final placement = (start: cell, down: _down);
    if (!_compatible(word, placement)) {
      unawaited(_haptics.miss());
      return;
    }
    unawaited(
      _edit(() {
        _words[word] = placement;
        _selected =
            _board.words
                .where((word) => !_words.containsKey(word))
                .firstOrNull ??
            word;
      }),
    );
  }

  void _next() {
    if (_level == _bank!.length) {
      GameShell.leaveFrom(context);
    } else {
      setState(() {
        _won = null;
        _restore();
      });
    }
  }

  void _lesson() {
    final board = _bank!.first;
    final placement = board.placements().firstWhere(
      (candidate) =>
          candidate.side == KropkiSide.words &&
          board.crossword(candidate).solutions().length == 1,
    );
    NativeSpatialLesson([
      (
        explanation: L.t('kropkiPairLessonIdentical'),
        field: (_, side) =>
            _KropkiPairGrid(board: board, side: KropkiSide.loop),
      ),
      (
        explanation: L.t('kropkiPairLessonOverlay'),
        field: (_, side) => _KropkiPairGrid(
          board: board,
          side: KropkiSide.words,
          placement: placement,
        ),
      ),
    ]).open(
      context,
      title: L.t('kropkiPairTitle'),
      rule: L.t('kropkiPairRules'),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_bank == null) {
      return Scaffold(body: Center(child: Text(L.t('diogenLoadError'))));
    }
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final guest = LevelResult.authoredBoardWin(context, _ladder);
    final playable = !_busy && _won == null;
    return GameShell(
      title: L.t('kropkiPairTitle'),
      allowPause: _playing,
      onLesson: _lesson,
      setupLadder: _playing ? null : _ladder,
      onSetupLevelChanged: _playing ? null : () => setState(_restore),
      startAction: _playing
          ? null
          : GameStartAction(onTap: () => setState(() => _playing = true)),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$_level',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('kropkiPairFields'),
          value: '${(_loopSolved ? 1 : 0) + (_wordsSolved ? 1 : 0)}/2',
          icon: Icons.space_dashboard_outlined,
        ),
      ],
      field: (_, height) => _playing
          ? CenteredGameField.list(
              padding: const EdgeInsets.all(12),
              children: [
                Wrap(
                  spacing: 5,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final side in KropkiSide.values)
                      ChoiceChip(
                        key: ValueKey('kropki-pair-side-${side.name}'),
                        label: Text(
                          L.t(
                            side == KropkiSide.loop
                                ? 'kropkiPairLoop'
                                : 'anagramCrossword',
                          ),
                        ),
                        selected: _side == side,
                        onSelected: playable
                            ? (_) => setState(() => _side = side)
                            : null,
                      ),
                    FilterChip(
                      key: const Key('kropki-pair-garland'),
                      label: Text(L.t('kropkiPairGarland')),
                      selected: _placingGarland,
                      onSelected: playable
                          ? (value) => setState(() => _placingGarland = value)
                          : null,
                    ),
                  ],
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: math.max(100.0, height - 155),
                  ),
                  child: _KropkiPairGrid(
                    board: _board,
                    side: _side,
                    placement: _garland,
                    loop: _links,
                    letters: _letters(),
                    onCell:
                        playable &&
                            (_placingGarland || _side == KropkiSide.words)
                        ? _cell
                        : null,
                    onEdge:
                        playable && !_placingGarland && _side == KropkiSide.loop
                        ? _edge
                        : null,
                  ),
                ),
                if (_placingGarland) ...[
                  SizedBox(
                    height: 62,
                    child: _KropkiPairGrid(
                      board: KropkiWordPair(
                        width: _board.garlandWidth,
                        height: _board.garlandHeight,
                        dots: _board.garlandDots,
                        words: const [],
                        garlandHeight: 0,
                        garlandWidth: 0,
                        garlandDots: const {},
                      ),
                      side: KropkiSide.loop,
                    ),
                  ),
                  Text(L.t('kropkiPairAnchor'), textAlign: TextAlign.center),
                ] else if (_side == KropkiSide.words)
                  Wrap(
                    spacing: 4,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final word in _board.words)
                        ChoiceChip(
                          key: ValueKey('kropki-pair-word-$word'),
                          label: Text(word),
                          selected: _selected == word,
                          onSelected: playable
                              ? (_) => setState(() {
                                  _selected = word;
                                  _down = _words[word]?.down ?? _down;
                                })
                              : null,
                        ),
                      TextButton(
                        key: const Key('kropki-pair-direction'),
                        onPressed: playable
                            ? () => setState(() => _down = !_down)
                            : null,
                        child: Text(_down ? '↓' : '→'),
                      ),
                      if (_words.containsKey(_selected))
                        IconButton(
                          tooltip: L.t('a11yErase'),
                          icon: const Icon(Icons.backspace_outlined),
                          onPressed: playable
                              ? () => _edit(() => _words.remove(_selected))
                              : null,
                        ),
                    ],
                  ),
                if (_wrong)
                  Text(L.t('wordCrosswordRetry'), textAlign: TextAlign.center),
              ],
            )
          : SetupScroll(
              height: height,
              shellOwnsStart: true,
              onStart: null,
              children: [
                GameSetupLead.ranked(
                  slug: _id,
                  icon: Icons.grid_on,
                  preview: CompactGameExample(
                    child: _KropkiPairGrid(
                      board: _board,
                      side: KropkiSide.loop,
                    ),
                  ),
                  ladder: _ladder,
                  onPick: (step) => setState(() {
                    _ladder.selectForSetup(step);
                    _restore();
                  }),
                ),
                Text(L.t('kropkiPairRules'), textAlign: TextAlign.center),
              ],
            ),
      toolbar: _won == null
          ? null
          : GamePreset.isTransit
          ? guest == null
                ? null
                : LevelResult.pendingBoard(authoredWin: guest)
          : LevelResult.rankedRound(
              layout: GameOutcomeLayout.inline,
              passed: true,
              countedWin: _won!,
              playedLevel: _level,
              ladder: _ladder,
              next: _next,
              nextLabel: _level == _bank.length ? L.t('done') : null,
            ),
    );
  }
}

class _KropkiPairGrid extends StatelessWidget {
  const _KropkiPairGrid({
    required this.board,
    required this.side,
    this.placement,
    this.loop = const {},
    this.letters = const {},
    this.onCell,
    this.onEdge,
  });

  final KropkiWordPair board;
  final KropkiSide side;
  final GarlandPlacement? placement;
  final Set<LoopEdge> loop;
  final Map<CrosswordCell, String> letters;
  final ValueChanged<CrosswordCell>? onCell;
  final ValueChanged<LoopEdge>? onEdge;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final dots = {
      for (final dot in board.clues(side, placement))
        loopEdge(
          board.index(dot.before),
          board.index(dot.before) + (dot.down ? board.width : 1),
        ): dot.dark,
    };
    final covered = placement?.side == side
        ? board.covered(placement!.start).toSet()
        : const <CrosswordCell>{};
    return Center(
      child: LayoutBuilder(
        builder: (context, box) {
          final unit = math.min(
            math.min(box.maxWidth, 430.0) / board.width,
            box.maxHeight / board.height,
          );
          Offset center(int index) {
            final cell = board.cell(index);
            return Offset((cell.column + .5) * unit, (cell.row + .5) * unit);
          }

          return SizedBox(
            width: unit * board.width,
            height: unit * board.height,
            child: Stack(
              children: [
                for (var index = 0; index < board.size; index++)
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center: center(index),
                      width: unit,
                      height: unit,
                    ),
                    child: Material(
                      shape: RoundedRectangleBorder(
                        side: BorderSide(color: colors.boardLine),
                      ),
                      color: covered.contains(board.cell(index))
                          ? colors.stimulusField
                          : colors.cell,
                      child: InkWell(
                        key: ValueKey('kropki-pair-cell-$index'),
                        onTap: onCell == null
                            ? null
                            : () => onCell!(board.cell(index)),
                        child: Center(
                          child: Text(
                            side == KropkiSide.words
                                ? letters[board.cell(index)] ?? ''
                                : '·',
                            style: TextStyle(
                              color: covered.contains(board.cell(index))
                                  ? GameColors.auroraDark.onCell
                                  : colors.onCell,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                for (final edge in loop)
                  if (side == KropkiSide.loop)
                    Positioned.fromRect(
                      rect: Rect.fromPoints(
                        center(edge.first),
                        center(edge.second),
                      ).inflate(2),
                      child: IgnorePointer(
                        child: ColoredBox(color: colors.link),
                      ),
                    ),
                for (var index = 0; index < board.size; index++)
                  for (final adjacent
                      in board.neighbors(index).where((other) => other > index))
                    if (onEdge != null ||
                        dots.containsKey(loopEdge(index, adjacent)))
                      Positioned.fromRect(
                        rect: Rect.fromCenter(
                          center: Offset.lerp(
                            center(index),
                            center(adjacent),
                            .5,
                          )!,
                          width: unit * .5,
                          height: unit * .5,
                        ),
                        child: _KropkiPairEdge(
                          edge: loopEdge(index, adjacent),
                          dot: dots[loopEdge(index, adjacent)],
                          onTap: onEdge,
                          unit: unit,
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

class _KropkiPairEdge extends StatelessWidget {
  const _KropkiPairEdge({
    required this.edge,
    required this.dot,
    required this.onTap,
    required this.unit,
  });

  final LoopEdge edge;
  final bool? dot;
  final ValueChanged<LoopEdge>? onTap;
  final double unit;

  @override
  Widget build(BuildContext context) {
    final dark = GameColors.auroraLight.onCell;
    final light = GameColors.auroraDark.onCell;
    final mark = dot == null
        ? const SizedBox.shrink()
        : Container(
            width: unit * .21,
            height: unit * .21,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dot! ? dark : light,
              border: Border.all(color: dot! ? light : dark),
            ),
          );
    return onTap == null
        ? IgnorePointer(child: Center(child: mark))
        : GestureDetector(
            key: ValueKey('kropki-pair-edge-${edge.first}-${edge.second}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onTap!(edge),
            child: Center(child: mark),
          );
  }
}
