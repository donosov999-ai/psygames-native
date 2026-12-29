import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../shell/app_haptics.dart';
import '../../../shell/game_colors.dart';
import '../../../shell/game_preset.dart';
import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../../shell/lesson.dart';
import '../../../shell/lesson_player.dart';
import '../../../shell/level_ladder.dart';
import '../../../shell/level_result.dart';
import '../../../shell/puzzle_cover_art.dart';
import '../../../shell/setup_scroll.dart';
import '../../../shell/shared_level_store.dart';
import '../../../shell/shared_state.dart';
import '../../word_puzzles/locale.dart';
import '../authored_bank.dart';
import 'model.dart';

class LetterGridScreen extends StatefulWidget {
  const LetterGridScreen({super.key, required this.state, required this.mode});

  final SharedState state;
  final LetterGridMode mode;

  @override
  State<LetterGridScreen> createState() => _LetterGridState();
}

class _LetterGridState extends State<LetterGridScreen> {
  late final _haptics = AppHaptics(widget.state);
  late final bool _personal;
  late final _language = wordPuzzleLocale(widget.state.uiLanguage);
  late final AuthoredAnagramBank _bank;
  bool get linked => widget.mode == LetterGridMode.linked;
  String get gameId => wordPuzzleProgressId(
    linked ? 'anagrams_linked_grid' : 'anagrams_honeycomb',
    _language,
  );
  List<LetterGridPuzzle> get boards => linked ? _bank.linked : _bank.honeycomb;
  String get _title =>
      linked ? L.t('linkedWordGridTitle') : L.t('honeycombWordTitle');
  String get _rule =>
      linked ? L.t('linkedWordGridRules') : L.t('honeycombWordRules');

  int level = 1;
  LetterGridPuzzle get puzzle => boards[level - 1];
  Iterable<GridCell> get editableCells => linked
      ? [
          for (var row = 0; row < puzzle.linkedRows.length; row++)
            for (var col = 0; col < puzzle.linkedColumns.length; col++)
              (x: col, y: row),
        ]
      : puzzle.cells;

  String get draft =>
      'psygames_${gameId}_draft_${widget.state.activeProfile}_${puzzle.id}';
  late final ladder = LevelLadder(
    gameId: gameId,
    store: SharedLevelStore(widget.state),
    maxLevel: boards.length,
  );
  final letters = <GridCell, String>{};
  GridCell? selected;
  bool ready = false, started = false, busy = false, wrong = false;
  bool _loadFailed = false;
  bool? won;

  @override
  void initState() {
    super.initState();
    // Capture the launch scope before awaiting ladder or preferences.
    _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
    unawaited(_load());
  }

  Future<void> _load() async {
    final auto = GamePreset.autostart || GamePreset.isTransit;
    try {
      final bank = await AuthoredAnagramBank.load(_language);
      if (!mounted) return;
      _bank = bank;
      if (boards.isEmpty) {
        throw const FormatException('Missing word-grid boards');
      }
      await ladder.load();
      if (!mounted) return;
      setState(() {
        _restore();
        started = auto;
        ready = true;
      });
      if (started && _personal) _finishRestoredDraft();
    } on Exception {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  void _restore() {
    final requested = GamePreset.isPreset
        ? GamePreset.num('lvl', ladder.level)
        : ladder.level;
    level = requested.clamp(1, boards.length);
    selected = null;
    wrong = false;
    letters.clear();
    final alphabet = puzzle.words.expand(puzzle.tilesFor).toSet();
    final raw = _personal ? widget.state.get(draft) : null;
    if (raw != null && raw.isNotEmpty) {
      try {
        final values = jsonDecode(raw) as Map;
        for (final cell in editableCells) {
          final letter = values['${cell.x},${cell.y}'];
          if (letter is String && alphabet.contains(letter)) {
            letters[cell] = letter;
          }
        }
      } on FormatException {
        letters.clear();
      } on TypeError {
        letters.clear();
      }
    }
    letters.addAll(puzzle.givens);
  }

  Future<void> _letter(String? value) async {
    final cell = selected;
    if (cell == null || busy || won != null || letters[cell] == value) return;
    setState(() {
      if (value == null) {
        letters.remove(cell);
      } else {
        letters[cell] = value;
      }
      wrong =
          letters.length == puzzle.cells.length &&
          !puzzle.accepts(letters, widget.mode);
    });
    if (puzzle.accepts(letters, widget.mode)) {
      await _win();
      return;
    }
    unawaited(wrong ? _haptics.miss() : _haptics.hit());
    if (!_personal) return;
    await widget.state.set(
      draft,
      jsonEncode({
        for (final entry in letters.entries)
          '${entry.key.x},${entry.key.y}': entry.value,
      }),
    );
  }

  Future<void> _win() async {
    setState(() => busy = true);
    try {
      final counted = await ladder.win(stars: 3);
      unawaited(_haptics.win());
      if (_personal) await widget.state.set(draft, '');
      if (mounted) setState(() => won = counted);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _finishRestoredDraft() {
    if (!busy &&
        won == null &&
        letters.length > puzzle.givens.length &&
        puzzle.accepts(letters, widget.mode)) {
      unawaited(_win());
    }
  }

  void _start() {
    setState(() => started = true);
    _finishRestoredDraft();
  }

  void _next() {
    if (GamePreset.isTransit || GamePreset.isWarmup) return;
    if (level == boards.length) {
      GameShell.leaveFrom(context);
      return;
    }
    setState(() {
      won = null;
      _restore();
    });
  }

  void _lesson() {
    final sample = linked ? _bank.linkedExample : _bank.honeycombExample;
    final units = puzzle.tilesFor(sample);
    final reverse = units.reversed.join();
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LessonPlayerScreen(
          title: _title,
          rule: _rule,
          steps: linked
              ? [
                  LessonStep(
                    text: L.f('linkedWordGridLessonPair', {'word': sample}),
                  ),
                  LessonStep(
                    text: L.f('linkedWordGridLessonReverse', {
                      'word': sample,
                      'reverse': reverse,
                    }),
                  ),
                ]
              : [
                  LessonStep(
                    text: L.f('honeycombWordLesson', {'word': sample}),
                  ),
                ],
          board: (context, _, shown) {
            if (!linked) {
              final ring = wordHoneycomb('lesson', [sample], const {});
              final units = sample.characters.toList();
              final ringLetters = {
                for (final (i, cell) in ring.paths.single.indexed)
                  cell: units[i],
              };
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: _board(context, demo: ring, demoLetters: ringLetters),
              );
            }
            final line = shown == 0 ? units : units.reversed;
            final scheme = Theme.of(context).colorScheme;
            return Center(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Wrap(
                  spacing: 4,
                  children: [
                    for (final letter in line)
                      Container(
                        alignment: Alignment.center,
                        width: 42,
                        height: 42,
                        color:
                            line.where((value) => value == letter).length == 2
                            ? scheme.primaryContainer
                            : scheme.surfaceContainerHighest,
                        child: Text(
                          letter,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _board(
    BuildContext context, {
    LetterGridPuzzle? demo,
    Map<GridCell, String>? demoLetters,
  }) {
    final board = demo ?? puzzle;
    final editable = demo?.cells ?? editableCells.toSet();
    final scheme = Theme.of(context).colorScheme;
    final cells = [
      ...editable,
      if (!linked) ...hexCentersFor(board.paths.length),
    ];
    final points = {
      for (final cell in cells) cell: board.center(cell, widget.mode),
    };
    final minX = points.values.map((p) => p.x).reduce(min);
    final minY = points.values.map((p) => p.y).reduce(min);
    final maxX = points.values.map((p) => p.x).reduce(max);
    final maxY = points.values.map((p) => p.y).reduce(max);
    const step = 42.0;
    final activePaths = demo == null && selected != null
        ? board.paths
              .where((path) => path.contains(selected))
              .expand((path) => path)
              .toSet()
        : const <GridCell>{};
    final quotaStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
      color: scheme.onSurface,
      fontWeight: FontWeight.w800,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return SizedBox(
      width: (maxX - minX + 1) * step + (linked ? 28 : 0),
      height: (maxY - minY + 1) * step + (linked ? 28 : 0),
      child: Stack(
        children: [
          if (linked) ...[
            for (final (index, path) in board.linkedColumns.indexed)
              Positioned(
                left: index * step + 42,
                top: 0,
                child: Text('${path.length}', style: quotaStyle),
              ),
            for (final (index, path) in board.linkedRows.indexed)
              Positioned(
                left: 5,
                top: index * step + 38,
                child: Text('${path.length}', style: quotaStyle),
              ),
          ],
          for (final MapEntry(key: cell, value: point) in points.entries)
            Positioned(
              left: (point.x - minX) * step + (linked ? 26 : 0),
              top: (point.y - minY) * step + (linked ? 23 : 0),
              child: SizedBox.square(
                dimension: 40,
                child: Material(
                  color: !editable.contains(cell)
                      ? scheme.scrim
                      : demo == null && selected == cell
                      ? scheme.primary
                      : board.givens.containsKey(cell)
                      ? scheme.secondaryContainer
                      : activePaths.contains(cell)
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest,
                  shape: linked
                      ? RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        )
                      : const _HexBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('letter-grid-${cell.x}-${cell.y}'),
                    onTap:
                        demo == null &&
                            started &&
                            won == null &&
                            editable.contains(cell) &&
                            !board.givens.containsKey(cell)
                        ? () => setState(() => selected = cell)
                        : null,
                    child: Center(
                      child: !editable.contains(cell)
                          ? Icon(
                              Icons.rotate_right,
                              size: 21,
                              color: Colors.white,
                            )
                          : Text(
                              (demoLetters ?? letters)[cell] ?? '',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: demo == null && selected == cell
                                        ? scheme.onPrimary
                                        : board.givens.containsKey(cell)
                                        ? scheme.onSecondaryContainer
                                        : scheme.onSurface,
                                  ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loadFailed) {
      return GameShell(
        title: _title,
        allowPause: false,
        field: (_, _) => Center(child: Text(L.t('diogenLoadError'))),
      );
    }
    if (!ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final alphabet = puzzle.words.expand(puzzle.tilesFor).toSet().toList()
      ..sort();
    final guestWin = LevelResult.authoredBoardWin(context, ladder);
    return GameShell(
      title: _title,
      allowPause: started,
      onLesson: _lesson,
      setupLadder: started ? null : ladder,
      onSetupLevelChanged: started ? null : () => setState(_restore),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$level',
          icon: Icons.flag_outlined,
        ),
      ],
      startAction: started ? null : GameStartAction(onTap: _start),
      field: (_, height) => !started
          ? SetupScroll(
              height: height,
              shellOwnsStart: true,
              onStart: null,
              children: [
                GameSetupLead.ranked(
                  slug: gameId,
                  icon: Icons.grid_view_outlined,
                  art: PuzzleCoverArt.path(linked ? '110' : '134'),
                  ladder: ladder,
                  onPick: (step) => setState(() {
                    ladder.selectForSetup(step);
                    _restore();
                  }),
                ),
                Text(_rule, textAlign: TextAlign.center),
              ],
            )
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      (puzzle.words.toList()..sort()).join(' · '),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    _board(context),
                    if (started && won == null)
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 5,
                        children: [
                          for (final letter in alphabet)
                            ActionChip(
                              label: Text(letter),
                              onPressed: selected == null
                                  ? null
                                  : () => _letter(letter),
                            ),
                          ActionChip(
                            label: const Icon(Icons.backspace_outlined),
                            onPressed: selected == null
                                ? null
                                : () => _letter(null),
                          ),
                        ],
                      ),
                    if (wrong)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          L.t(linked ? 'letterGridRetry' : 'incorrect'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: GameColors.of(context).wrongInk,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
      toolbar: won != null
          ? GamePreset.isTransit
                ? guestWin == null
                      ? null
                      : LevelResult.pendingBoard(authoredWin: guestWin)
                : LevelResult.rankedRound(
                    layout: GameOutcomeLayout.inline,
                    passed: true,
                    countedWin: won!,
                    playedLevel: level,
                    ladder: ladder,
                    next: _next,
                    nextLabel: level == boards.length ? L.t('done') : null,
                  )
          : null,
    );
  }
}

class _HexBorder extends OutlinedBorder {
  const _HexBorder();

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final mid = rect.center;
    final x = rect.width / 2;
    final y = rect.height / 2;
    return Path()
      ..moveTo(mid.dx, mid.dy - y)
      ..lineTo(mid.dx + x, mid.dy - y / 2)
      ..lineTo(mid.dx + x, mid.dy + y / 2)
      ..lineTo(mid.dx, mid.dy + y)
      ..lineTo(mid.dx - x, mid.dy + y / 2)
      ..lineTo(mid.dx - x, mid.dy - y / 2)
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}
  @override
  OutlinedBorder copyWith({BorderSide? side}) => this;
  @override
  ShapeBorder scale(double t) => this;
}
