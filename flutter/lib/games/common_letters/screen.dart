import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/game_sound_family.dart';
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
import '../word_puzzles/locale.dart';
import 'model.dart';

const commonLettersRoute = '/games/common-letters';

String _progressId(String language) =>
    wordPuzzleProgressId('common_letters', language);

HubCard? commonLettersCard(String language) =>
    !commonLettersBanks.containsKey(language)
    ? null
    : HubCard(
        route: commonLettersRoute,
        icon: 'text',
        nameKey: 'commonLettersTitle',
        descKey: 'commonLettersRules',
        type: null,
        levelKey: _progressId(language),
      );

class CommonLettersScreen extends StatefulWidget {
  const CommonLettersScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<CommonLettersScreen> createState() => _CommonLettersState();
}

class _CommonLettersState extends State<CommonLettersScreen> {
  late final _bank = commonLettersBanks[widget.state.wordLanguage];
  late final _id = _progressId(widget.state.wordLanguage);
  late final _ladder = LevelLadder(
    gameId: _id,
    store: SharedLevelStore(widget.state),
    maxLevel: _bank!.length,
  );
  late final _resume = ResumeStore(widget.state, _id, 1);
  late final _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
  final _entries = <int, String>{};
  int _level = 1;
  int _selected = 0;
  bool _ready = false;
  bool _playing = false;
  bool _busy = false;
  bool? _won;

  CommonLettersBoard get _board => _bank![_level - 1];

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
    _entries.clear();
    final draft = _personal ? _resume.peek() : null;
    final entries = draft?['entries'];
    if (draft?['level'] == _level && entries is Map) {
      for (final entry in entries.entries) {
        final key = entry.key;
        final node = key is String ? int.tryParse(key) : null;
        final word = entry.value;
        if (node != null &&
            node >= 0 &&
            node < _board.words.length &&
            word is String &&
            _board.words.contains(word) &&
            !_entries.containsValue(word)) {
          _entries[node] = word;
        }
      }
    }
    _selected = _nextFree(0) ?? 0;
  }

  int? _nextFree(int from) {
    for (var offset = 0; offset < _board.words.length; offset++) {
      final index = (from + offset) % _board.words.length;
      if (!_entries.containsKey(index)) return index;
    }
    return null;
  }

  Future<void> _place(String? word) async {
    if (_busy ||
        _won != null ||
        (word == null
            ? !_entries.containsKey(_selected)
            : _entries[_selected] == word)) {
      return;
    }
    setState(() {
      _busy = true;
      if (word == null) {
        _entries.remove(_selected);
      } else {
        _entries.removeWhere((_, old) => old == word);
        _entries[_selected] = word;
        _selected = _nextFree(_selected + 1) ?? _selected;
      }
    });
    final feedback = GameCues(widget.state);
    try {
      if (_board.accepts(_entries)) {
        unawaited(feedback.win());
        final counted = await _ladder.win(stars: 3);
        if (_personal) await _resume.clear();
        if (mounted) setState(() => _won = counted);
      } else {
        if (_entries.length == _board.words.length) {
          unawaited(feedback.miss());
        } else if (word != null &&
            _board.clues.every((clue) => _board.matches(clue, _entries))) {
          unawaited(feedback.hit());
        }
        if (_personal) {
          if (_entries.isEmpty) {
            await _resume.clear();
          } else {
            await _resume.save({
              'level': _level,
              'entries': {
                for (final entry in _entries.entries)
                  '${entry.key}': entry.value,
              },
            });
          }
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
    final example = _bank!.first;
    final clue = example.clues.first;
    final solution = example.solutions().single;
    final a = solution[clue.from]!;
    final b = solution[clue.to]!;
    NativeSpatialLesson([
      (
        explanation: L.f('commonLettersLessonFirst', {'word': a}),
        field: (_, side) => _LetterGraph(board: example, selected: clue.from),
      ),
      (
        explanation: L.f('commonLettersLessonSecond', {
          'first': a,
          'second': b,
          'count': '${clue.count}',
        }),
        field: (_, side) => _LetterGraph(
          board: example,
          entries: {clue.from: a, clue.to: b},
          focused: clue,
        ),
      ),
    ]).open(
      context,
      title: L.t('commonLettersTitle'),
      rule: L.t('commonLettersRules'),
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
    final playable = !_busy && _won == null;
    final guestWin = LevelResult.authoredBoardWin(context, _ladder);
    return GameShell(
      title: L.t('commonLettersTitle'),
      onLesson: _lesson,
      allowPause: _playing,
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
          label: L.t('commonLettersPlaced'),
          value: '${_entries.length}/${_board.words.length}',
          icon: Icons.grid_view,
        ),
      ],
      field: (_, height) => _playing
          ? CenteredGameField.list(
              padding: const EdgeInsets.all(12),
              children: [
                _LetterGraph(
                  board: _board,
                  entries: _entries,
                  selected: _won == null ? _selected : null,
                  onSelect: playable
                      ? (node) => setState(() => _selected = node)
                      : null,
                ),
                Wrap(
                  spacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final word in _board.words)
                      TextButton(
                        key: ValueKey('common-letters-word-$word'),
                        onPressed: playable ? () => _place(word) : null,
                        child: Text(word),
                      ),
                    if (_entries.containsKey(_selected))
                      IconButton(
                        tooltip: L.t('a11yErase'),
                        onPressed: playable ? () => _place(null) : null,
                        icon: const Icon(Icons.backspace_outlined),
                      ),
                  ],
                ),
              ],
            )
          : SetupScroll(
              height: height,
              shellOwnsStart: true,
              onStart: null,
              children: [
                GameSetupLead.ranked(
                  slug: _id,
                  icon: Icons.text_fields,
                  preview: CompactGameExample(
                    child: _LetterGraph(board: _board),
                  ),
                  ladder: _ladder,
                  onPick: (level) => setState(() {
                    _ladder.selectForSetup(level);
                    _restore();
                  }),
                ),
                Text(L.t('commonLettersRules'), textAlign: TextAlign.center),
              ],
            ),
      toolbar: _won == null
          ? null
          : GamePreset.isTransit
          ? guestWin == null
                ? null
                : LevelResult.pendingBoard(authoredWin: guestWin)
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

class _LetterGraph extends StatelessWidget {
  const _LetterGraph({
    required this.board,
    this.entries = const {},
    this.selected,
    this.onSelect,
    this.focused,
  });

  final CommonLettersBoard board;
  final Map<int, String> entries;
  final int? selected;
  final ValueChanged<int>? onSelect;
  final SharedLettersClue? focused;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: AspectRatio(
          aspectRatio: 1.22,
          child: LayoutBuilder(
            builder: (context, size) {
              final width = size.maxWidth;
              final height = size.maxHeight;
              final nodeWidth = width * .41;
              const nodeHeight = 48.0;
              final vertices = board.words.length == 3
                  ? [
                      Offset(width / 2, nodeHeight / 2),
                      Offset(width * .24, height - 24),
                      Offset(width * .76, height - 24),
                    ]
                  : [
                      Offset(width * .24, nodeHeight / 2),
                      Offset(width * .76, nodeHeight / 2),
                      Offset(width * .76, height - 24),
                      Offset(width * .24, height - 24),
                    ];
              final full = entries.length == board.words.length;
              return Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: _LetterEdges(
                      vertices,
                      board.clues,
                      colors.boardLineStrong,
                    ),
                  ),
                  for (final clue in board.clues)
                    Builder(
                      builder: (context) {
                        final point = Offset.lerp(
                          vertices[clue.from],
                          vertices[clue.to],
                          .5,
                        )!;
                        final wrong = full && !board.matches(clue, entries);
                        return Positioned(
                          left: point.dx - 14,
                          top: point.dy - 14,
                          width: 28,
                          height: 28,
                          child: Center(
                            child: Material(
                              color: wrong
                                  ? colors.wrongFill
                                  : clue == focused
                                  ? colors.selected
                                  : colors.cellAlt,
                              shape: const CircleBorder(),
                              child: SizedBox.expand(
                                child: Center(
                                  child: Text(
                                    '${clue.count}',
                                    key: wrong
                                        ? ValueKey(
                                            'common-letters-error-${clue.from}-${clue.to}',
                                          )
                                        : null,
                                    style: TextStyle(
                                      color: wrong
                                          ? colors.wrongInk
                                          : clue == focused
                                          ? colors.onStrong
                                          : colors.onCell,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  for (final (index, point) in vertices.indexed)
                    Positioned(
                      left: point.dx - nodeWidth / 2,
                      top: point.dy - nodeHeight / 2,
                      width: nodeWidth,
                      height: nodeHeight,
                      child: Material(
                        color: index == selected
                            ? colors.selected
                            : colors.cell,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: colors.boardLine),
                        ),
                        child: InkWell(
                          key: ValueKey('common-letters-node-$index'),
                          onTap: onSelect == null
                              ? null
                              : () => onSelect!(index),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  entries[index] ?? '…',
                                  style: TextStyle(
                                    color: index == selected
                                        ? colors.onStrong
                                        : colors.onCell,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LetterEdges extends CustomPainter {
  const _LetterEdges(this.vertices, this.clues, this.color);

  final List<Offset> vertices;
  final List<SharedLettersClue> clues;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (final clue in clues) {
      canvas.drawLine(vertices[clue.from], vertices[clue.to], stroke);
    }
  }

  @override
  bool shouldRepaint(_LetterEdges oldDelegate) =>
      oldDelegate.vertices != vertices ||
      oldDelegate.clues != clues ||
      oldDelegate.color != color;
}
