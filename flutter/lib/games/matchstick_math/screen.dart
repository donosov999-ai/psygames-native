import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/aurora_scope.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/puzzle_cover_art.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_state.dart';
import '../../shell/shared_level_store.dart';
import '../diogen/ranked_board.dart';
import '../sudoku/keypad.dart';
import 'glyphs.dart';
import 'model.dart';

const matchstickRomanRoute = '/games/matchstick-math?mode=roman';

class MatchstickMathScreen extends StatefulWidget {
  const MatchstickMathScreen({
    super.key,
    required this.state,
    this.roman = false,
  });

  final SharedState state;
  final bool roman;

  @override
  State<MatchstickMathScreen> createState() => _MatchstickMathScreenState();
}

class _MatchstickMathScreenState extends State<MatchstickMathScreen> {
  late bool _roman = widget.roman;
  DiogenRankedBoard? _course;
  bool _ready = false;
  bool _playing = false;
  int _level = 1;
  final _moves = <List<int>>[];
  late MatchEquation _equation;
  MatchSlot? _selected;
  var _number = '';

  String get _rule =>
      _roman ? L.t('matchstickRomanRule') : L.t('matchstickEquationRule');

  @override
  void initState() {
    super.initState();
    _open(_roman, auto: GamePreset.autostart || GamePreset.isTransit);
  }

  Future<void> _open(bool roman, {bool auto = false}) async {
    _course?.dispose();
    final course = DiogenRankedBoard(
      widget.state,
      LevelLadder(
        gameId: roman ? 'matchstick_math_roman' : 'matchstick_math',
        store: SharedLevelStore(widget.state),
        maxLevel: roman ? 1 : MatchEquation.deals.length,
      ),
    );
    setState(() {
      _course = course;
      _roman = roman;
      _ready = false;
    });
    await course.ladder.load();
    if (!mounted || !identical(_course, course)) return;
    setState(() => _ready = true);
    if (auto) _begin();
  }

  void _tap(MatchSlot slot) {
    if (_equation.occupied(slot)) {
      setState(() => _selected = _selected == slot ? null : slot);
    } else if (_selected case final from?) {
      if (!_equation.move(from, slot)) return;
      setState(() {
        _moves.add([from.digit, from.segment, slot.digit, slot.segment]);
        _selected = null;
      });
      if (_equation.solved) {
        unawaited(_finish());
      } else {
        _course!.save(_level, _moves);
        if (_equation.moves == MatchEquation.movesNeeded) {
          unawaited(_course!.completion.rejectBoard());
        } else {
          _course!.completion.editAccepted();
        }
      }
    }
  }

  void _begin({bool restore = true}) {
    final course = _course!;
    course.completion.reset();
    final level = course.level;
    final equation = MatchEquation(MatchEquation.deals[level - 1]);
    final draft = restore ? course.restore(level) : null;
    final moves = <List<int>>[];
    var number = '';
    if (_roman) {
      if (draft is String &&
          RegExp(r'^\d{1,4}$').hasMatch(draft) &&
          !solvesTwentyTwo(int.parse(draft))) {
        number = draft;
      }
    } else if (draft is List && draft.length <= MatchEquation.movesNeeded) {
      for (final row in draft) {
        if (row is! List ||
            row.length != 4 ||
            row.any((index) => index is! int)) {
          break;
        }
        final m = row.cast<int>();
        if ([m[0], m[2]].any((i) => i < 0 || i > 2) ||
            [m[1], m[3]].any((i) => i < 0 || i > 6) ||
            !equation.move(
              (digit: m[0], segment: m[1]),
              (digit: m[2], segment: m[3]),
            )) {
          break;
        }
        moves.add(m);
      }
      if (moves.length != draft.length || equation.solved) {
        equation.reset();
        moves.clear();
      }
    }
    if (!restore) course.save(level, null);
    setState(() {
      _level = level;
      _equation = equation;
      _moves
        ..clear()
        ..addAll(moves);
      _selected = null;
      _number = number;
      _playing = true;
    });
  }

  Future<void> _finish() async {
    final course = _course!;
    final next = await course.win(context);
    if (!mounted || !identical(_course, course)) return;
    if (next) {
      _begin(restore: false);
    } else {
      setState(() {});
    }
  }

  void _lesson() {
    final roman = _roman;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LessonPlayerScreen(
          title: roman ? L.t('matchstickRomanTitle') : L.t('matchstickMath'),
          rule: _rule,
          steps: roman
              ? [LessonStep(text: L.t('matchstickRomanLesson'))]
              : [
                  LessonStep(text: L.t('matchstickEquationLesson')),
                  LessonStep(text: L.t('matchstickEquationAfter')),
                ],
          board: (context, _, shown) {
            if (roman) {
              const example = 12;
              final numeral = romanNumber(example);
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MatchGlyphs(
                      symbols: {
                        '1': arabicMatchStrokes(1),
                        '2': arabicMatchStrokes(2),
                      },
                    ),
                    Text('$example · ${arabicMatches(example)}'),
                    MatchGlyphs(
                      symbols: {
                        'X': romanMatchStrokes['X']!,
                        'I': romanMatchStrokes['I']!,
                      },
                    ),
                    Text('$numeral · ${romanMatches(numeral)}'),
                  ],
                ),
              );
            }
            final sample = MatchEquation(const [6, 4, 4]);
            if (shown > 0) {
              sample.move((digit: 0, segment: 6), (digit: 0, segment: 1));
            }
            return Center(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    _digit(
                      context,
                      0,
                      example: sample,
                      focus: (digit: 0, segment: shown == 0 ? 6 : 1),
                    ),
                    const Text(' + '),
                    _digit(context, 1, example: sample),
                    const Text(' = '),
                    _digit(context, 2, example: sample),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _course?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final course = _course!;
    if (!_playing) {
      return GameShell(
        title: L.t('matchstickMath'),
        allowPause: false,
        onLesson: _lesson,
        setupLadder: course.ladder,
        onSetupLevelChanged: () => setState(() {}),
        startAction: GameStartAction(
          key: const Key('matchstick-start'),
          onTap: _begin,
        ),
        field: (_, height) => SetupScroll(
          height: height,
          shellOwnsStart: true,
          onStart: null,
          children: [
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  avatar: const PuzzleCover('010', size: 22),
                  label: Text(L.t('matchstickEquations')),
                  selected: !_roman,
                  onSelected: (_) {
                    if (_roman) _open(false);
                  },
                ),
                ChoiceChip(
                  avatar: const PuzzleCover('021', size: 22),
                  label: Text(L.t('matchstickRomanTitle')),
                  selected: _roman,
                  onSelected: (_) {
                    if (!_roman) _open(true);
                  },
                ),
              ],
            ),
            GameSetupLead.ranked(
              slug: course.ladder.gameId,
              icon: Icons.bolt,
              art: PuzzleCoverArt.path(_roman ? '021' : '010'),
              ladder: course.ladder,
              onPick: (level) =>
                  setState(() => course.ladder.selectForSetup(level)),
            ),
            Text(_rule, textAlign: TextAlign.center),
          ],
        ),
      );
    }
    final solved = _roman
        ? solvesTwentyTwo(int.tryParse(_number) ?? 0)
        : _equation.solved;
    return GameShell(
      title: _roman ? L.t('matchstickRomanTitle') : L.t('matchstickMath'),
      onLesson: _lesson,
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: () => _begin(restore: false),
        ),
      ],
      toolbar: solved
          ? course.completion.guestResult(context)
          : _roman
          ? _romanKeys(context)
          : null,
      field: (context, _) => CenteredGameField.list(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        padding: const EdgeInsets.all(16),
        children: [
          if (_roman) ..._romanMode(context) else ..._equationMode(context),
        ],
      ),
    );
  }

  List<Widget> _equationMode(BuildContext context) {
    final done = _equation.moves == MatchEquation.movesNeeded;
    final colors = GamePlaySurface.boardOf(context);
    return [
      Text(_rule),
      const SizedBox(height: 12),
      Text('${_equation.moves}/${MatchEquation.movesNeeded}'),
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color.lerp(colors.cell, colors.reward, .09)!,
                    Color.lerp(colors.cell, colors.reward, .23)!,
                  ],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.boardLineStrong),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
                child: Row(
                  children: [
                    _digit(context, 0),
                    _operator('+', colors.onCell),
                    _digit(context, 1),
                    _operator('=', colors.onCell),
                    _digit(context, 2),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      if (done)
        Text(_equation.solved ? L.t('a11yCorrect') : L.t('diogenTryAgain')),
    ];
  }

  Widget _operator(String sign, Color color) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: Text(
      sign,
      style: TextStyle(color: color, fontSize: 24, fontWeight: FontWeight.w700),
    ),
  );

  Widget _digit(
    BuildContext context,
    int digit, {
    MatchEquation? example,
    MatchSlot? focus,
  }) {
    final colors = GamePlaySurface.boardOf(context);
    // Segment order follows digitSegments: top, upper right, lower right,
    // bottom, lower left, upper left, center.
    const segments = [
      Rect.fromLTWH(.22, .04, .56, .20),
      Rect.fromLTWH(.75, .17, .25, .27),
      Rect.fromLTWH(.75, .56, .25, .27),
      Rect.fromLTWH(.22, .76, .56, .20),
      Rect.fromLTWH(0, .56, .25, .27),
      Rect.fromLTWH(0, .17, .25, .27),
      Rect.fromLTWH(.24, .40, .52, .20),
    ];
    return Expanded(
      child: AspectRatio(
        aspectRatio: .65,
        child: LayoutBuilder(
          builder: (_, bounds) => Stack(
            children: [
              for (var segment = 0; segment < segments.length; segment++)
                Builder(
                  builder: (_) {
                    final slot = (digit: digit, segment: segment);
                    final area = segments[segment];
                    final filled = (example ?? _equation).occupied(slot);
                    return Positioned(
                      left: area.left * bounds.maxWidth,
                      top: area.top * bounds.maxHeight,
                      width: area.width * bounds.maxWidth,
                      height: area.height * bounds.maxHeight,
                      child: Semantics(
                        button: example == null,
                        label: L.f('matchstickSlot', {
                          'digit': '${digit + 1}',
                          'position': '${segment + 1}',
                          'value': filled
                              ? L.t('matchstickPiece')
                              : L.t('a11yEmpty'),
                        }),
                        child: GestureDetector(
                          key: example == null
                              ? ValueKey('match-slot-$digit-$segment')
                              : null,
                          behavior: HitTestBehavior.opaque,
                          onTap:
                              example != null ||
                                  _equation.moves == MatchEquation.movesNeeded
                              ? null
                              : () => _tap(slot),
                          child: CustomPaint(
                            painter: MatchSlotPainter(
                              colors,
                              vertical:
                                  segment == 1 ||
                                  segment == 2 ||
                                  segment == 4 ||
                                  segment == 5,
                              occupied: filled,
                              selected:
                                  slot == (example == null ? _selected : focus),
                              available:
                                  !filled &&
                                  example == null &&
                                  _selected != null,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _editRoman(String text) {
    if (solvesTwentyTwo(int.tryParse(_number) ?? 0) || text == _number) return;
    setState(() => _number = text);
    if (solvesTwentyTwo(int.tryParse(text) ?? 0)) {
      unawaited(_finish());
    } else {
      _course!.save(_level, text.isEmpty ? null : text);
      if (text.length == 4) {
        unawaited(_course!.completion.rejectBoard());
      } else {
        _course!.completion.editAccepted();
      }
    }
  }

  List<Widget> _romanMode(BuildContext context) {
    final value = int.tryParse(_number) ?? 0;
    final notation = _number.length == 4 ? romanNumber(value) : '';
    final solved = _number.length == 4 && solvesTwentyTwo(value);
    final arabicGlyphs = {
      for (var digit = 0; digit <= 9; digit++)
        '$digit': arabicMatchStrokes(digit),
    };
    return [
      Text(_rule),
      const SizedBox(height: 12),
      Semantics(
        liveRegion: true,
        child: Text(
          "${L.t('matchstickNumber')}: ${_number.isEmpty ? '—' : _number}",
          key: const Key('matchstick-roman-number'),
        ),
      ),
      _notation(
        context,
        L.t('matchstickArabicNotation'),
        _number,
        _number.isEmpty
            ? null
            : _number
                  .split('')
                  .fold<int>(
                    0,
                    (sum, digit) => sum + arabicGlyphs[digit]!.length,
                  ),
        arabicGlyphs,
      ),
      _notation(
        context,
        L.t('matchstickRomanNotation'),
        notation,
        notation.isEmpty ? null : romanMatches(notation),
        romanMatchStrokes,
      ),
      if (solved) Text(L.t('matchstickRomanSolved')),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(L.t('matchstickGlyphReference')),
        children: [
          Text(L.t('matchstickArabicNotation')),
          MatchGlyphs(symbols: arabicGlyphs),
          Text(L.t('matchstickRomanNotation')),
          const MatchGlyphs(symbols: romanMatchStrokes),
        ],
      ),
    ];
  }

  Widget _romanKeys(BuildContext context) => Theme(
    data: AuroraFrame.of(context) ?? Theme.of(context),
    child: SudokuKeys(
      values: sudokuDecimalDigits,
      firstRowCount: 5,
      onDigit: (digit) {
        if (_number.length < 4 && (_number.isNotEmpty || digit != 0)) {
          _editRoman('$_number$digit');
        }
      },
      onErase: () {
        if (_number.isNotEmpty) {
          _editRoman(_number.substring(0, _number.length - 1));
        }
      },
      onPaint: (_) {},
    ),
  );

  Widget _notation(
    BuildContext context,
    String label,
    String notation,
    int? count,
    Map<String, List<MatchStroke>> glyphs,
  ) {
    final theme = Theme.of(context);
    final colors = GamePlaySurface.boardOf(context);
    final target = count == 22;
    return Card(
      color: Color.lerp(
        colors.cell,
        target ? colors.correct : colors.reward,
        target ? .22 : .12,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: target ? colors.correct : colors.boardLine),
      ),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(label, style: theme.textTheme.titleMedium),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${count ?? '—'} / 22',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (target) Icon(Icons.check, size: 18, color: colors.onCell),
              ],
            ),
            if (notation.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(notation, textDirection: TextDirection.ltr),
              MatchGlyphs(symbols: glyphs, sequence: notation),
            ],
          ],
        ),
      ),
    );
  }
}
