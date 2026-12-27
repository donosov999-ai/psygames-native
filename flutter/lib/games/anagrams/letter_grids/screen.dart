import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../shell/app_haptics.dart';
import '../../../shell/game_preset.dart';
import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../../shell/level_ladder.dart';
import '../../../shell/level_result.dart';
import '../../../shell/shared_level_store.dart';
import '../../../shell/shared_state.dart';
import '../../word_puzzles/locale.dart';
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
  late final _language = wordPuzzleLocale(widget.state.language);
  bool get linked => widget.mode == LetterGridMode.linked;
  String get gameId => wordPuzzleProgressId(
    linked ? 'anagrams_linked_grid' : 'anagrams_honeycomb',
    _language,
  );
  List<LetterGridPuzzle> get boards {
    final russian = _language == 'ru';
    if (linked) return russian ? russianLinkedBoards : linkedBoards;
    return russian ? russianHoneycombBoards : honeycombBoards;
  }

  int level = 1;
  LetterGridPuzzle get puzzle => boards[level - 1];
  int get size => puzzle.paths.length ~/ 2;
  Iterable<GridCell> get editableCells => linked
      ? [
          for (var row = 0; row < size; row++)
            for (var col = 0; col < size; col++) (x: col, y: row),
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
  bool? won;

  @override
  void initState() {
    super.initState();
    // Capture the launch scope before awaiting ladder or preferences.
    _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
    _load();
  }

  Future<void> _load() async {
    await ladder.load();
    if (!mounted) return;
    setState(() {
      _restore();
      started = GamePreset.autostart || GamePreset.isTransit;
      ready = true;
    });
  }

  void _restore() {
    level = ladder.level.clamp(1, boards.length);
    selected = null;
    wrong = false;
    letters.clear();
    final alphabet = puzzle.words.join().split('').toSet();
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
      wrong = false;
      if (value == null) {
        letters.remove(cell);
      } else {
        letters[cell] = value;
      }
    });
    unawaited(_haptics.hit());
    if (!_personal) return;
    await widget.state.set(
      draft,
      jsonEncode({
        for (final entry in letters.entries)
          '${entry.key.x},${entry.key.y}': entry.value,
      }),
    );
  }

  Future<void> _check() async {
    if (busy || won != null) return;
    if (!puzzle.accepts(letters, widget.mode)) {
      setState(() => wrong = true);
      unawaited(_haptics.miss());
      return;
    }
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

  Widget _board(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cells = [
      ...editableCells,
      if (!linked) ...hexCentersFor(puzzle.paths.length),
    ];
    final points = {
      for (final cell in cells) cell: puzzle.center(cell, widget.mode),
    };
    final minX = points.values.map((p) => p.x).reduce(min);
    final minY = points.values.map((p) => p.y).reduce(min);
    final maxX = points.values.map((p) => p.x).reduce(max);
    final maxY = points.values.map((p) => p.y).reduce(max);
    const step = 42.0;
    return SizedBox(
      width: (maxX - minX + 1) * step + (linked ? 28 : 0),
      height: (maxY - minY + 1) * step + (linked ? 28 : 0),
      child: Stack(
        children: [
          if (linked)
            for (var i = 0; i < size; i++) ...[
              Positioned(
                left: i * step + 42,
                top: 0,
                child: Text('${puzzle.paths[i + size].length}'),
              ),
              Positioned(
                left: 5,
                top: i * step + 38,
                child: Text('${puzzle.paths[i].length}'),
              ),
            ],
          for (final MapEntry(key: cell, value: point) in points.entries)
            Positioned(
              left: (point.x - minX) * step + (linked ? 26 : 0),
              top: (point.y - minY) * step + (linked ? 23 : 0),
              child: SizedBox.square(
                dimension: 40,
                child: Material(
                  color: !editableCells.contains(cell)
                      ? scheme.inverseSurface
                      : selected == cell
                      ? scheme.primaryContainer
                      : puzzle.givens.containsKey(cell)
                      ? scheme.secondaryContainer
                      : scheme.surfaceContainerHighest,
                  shape: linked
                      ? const RoundedRectangleBorder()
                      : const _HexBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('letter-grid-${cell.x}-${cell.y}'),
                    onTap:
                        started &&
                            won == null &&
                            editableCells.contains(cell) &&
                            !puzzle.givens.containsKey(cell)
                        ? () => setState(() => selected = cell)
                        : null,
                    child: Center(
                      child: Text(
                        letters[cell] ?? '',
                        style: Theme.of(context).textTheme.titleMedium,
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
    if (!ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final alphabet = puzzle.words.join().split('').toSet().toList()..sort();
    final guestWin = LevelResult.authoredBoardWin(context, ladder);
    return GameShell(
      title: linked ? L.t('linkedWordGridTitle') : L.t('honeycombWordTitle'),
      allowPause: started,
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$level',
          icon: Icons.flag_outlined,
        ),
      ],
      startAction: started
          ? null
          : GameStartAction(onTap: () => setState(() => started = true)),
      field: (_, _) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                linked ? L.t('linkedWordGridRules') : L.t('honeycombWordRules'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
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
                      onPressed: selected == null ? null : () => _letter(null),
                    ),
                  ],
                ),
              if (wrong) Text(L.t('letterGridRetry')),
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
          : started
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(
                key: const Key('letter-grid-check'),
                onPressed: !busy && letters.length >= puzzle.cells.length
                    ? _check
                    : null,
                child: Text(L.t('check')),
              ),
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
