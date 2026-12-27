import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/puzzle_cover_art.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_state.dart';
import '../diogen/ranked_board.dart';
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
  int _form = 0;

  bool get _ru => L.locale == 'ru';

  @override
  void initState() {
    super.initState();
    _open(_roman, auto: GamePreset.autostart || GamePreset.isTransit);
  }

  Future<void> _open(bool roman, {bool auto = false}) async {
    _course?.dispose();
    final course = DiogenRankedBoard(
      widget.state,
      roman ? 'matchstick_math_roman' : 'matchstick_math',
      roman ? 1 : MatchEquation.deals.length,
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
      _form++;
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
                  label: Text(_ru ? 'Равенства' : 'Equations'),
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
            Text(L.t('matchstickMathDesc'), textAlign: TextAlign.center),
          ],
        ),
      );
    }
    final solved = _roman
        ? solvesTwentyTwo(int.tryParse(_number) ?? 0)
        : _equation.solved;
    return GameShell(
      title: _roman ? L.t('matchstickRomanTitle') : L.t('matchstickMath'),
      toolbar: solved ? course.completion.guestResult(context) : null,
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_roman) ..._romanMode(context) else ..._equationMode(context),
        ],
      ),
    );
  }

  List<Widget> _equationMode(BuildContext context) {
    final done = _equation.moves == MatchEquation.movesNeeded;
    return [
      Text(
        _ru
            ? 'Переложи ровно три спички между цифрами, чтобы равенство стало верным. Нажми на спичку, затем на свободное место.'
            : 'Move exactly three matches between digits to make the equation true. Tap a match, then an empty position.',
      ),
      const SizedBox(height: 12),
      Text('${_equation.moves}/${MatchEquation.movesNeeded}'),
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Row(
              children: [
                _digit(context, 0),
                const Text(' + '),
                _digit(context, 1),
                const Text(' = '),
                _digit(context, 2),
              ],
            ),
          ),
        ),
      ),
      if (done)
        Text(
          _equation.solved
              ? (_ru ? 'Равенство верно' : 'Equation solved')
              : (_ru
                    ? 'Равенство пока неверно. Попробуй ещё раз.'
                    : 'The equation is still false. Try again.'),
        ),
      Wrap(
        spacing: 8,
        children: [
          OutlinedButton(
            onPressed: _equation.solved ? null : () => _begin(restore: false),
            child: Text(L.t('restart')),
          ),
        ],
      ),
    ];
  }

  Widget _digit(BuildContext context, int digit) {
    final colors = Theme.of(context).colorScheme;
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
                    final filled = _equation.occupied(slot);
                    return Positioned(
                      left: area.left * bounds.maxWidth,
                      top: area.top * bounds.maxHeight,
                      width: area.width * bounds.maxWidth,
                      height: area.height * bounds.maxHeight,
                      child: Semantics(
                        button: true,
                        label: _ru
                            ? 'Цифра ${digit + 1}, место ${segment + 1}: ${filled ? 'спичка' : 'пусто'}'
                            : 'Digit ${digit + 1}, position ${segment + 1}: ${filled ? 'match' : 'empty'}',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _equation.moves == MatchEquation.movesNeeded
                              ? null
                              : () => _tap(slot),
                          child: FractionallySizedBox(
                            widthFactor: area.width > area.height ? .95 : .36,
                            heightFactor: area.width > area.height ? .33 : .95,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: slot == _selected
                                    ? colors.tertiary
                                    : filled
                                    ? colors.primary
                                    : colors.outlineVariant,
                                borderRadius: BorderRadius.circular(5),
                              ),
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

  List<Widget> _romanMode(BuildContext context) {
    final value = int.tryParse(_number) ?? 0;
    final notation = _number.length == 4 ? romanNumber(value) : '';
    final solved = _number.length == 4 && solvesTwentyTwo(value);
    return [
      Text(
        _ru
            ? 'Найди четырёхзначное число, которое записывается ровно 22 спичками и арабскими цифрами, и римскими.'
            : 'Find the four-digit number that needs exactly 22 matches in both Arabic and Roman notation.',
      ),
      const SizedBox(height: 8),
      MatchGlyphs(
        symbols: {
          for (var digit = 0; digit <= 9; digit++)
            '$digit': arabicMatchStrokes(digit),
        },
      ),
      const SizedBox(height: 6),
      const MatchGlyphs(symbols: romanMatchStrokes),
      const SizedBox(height: 8),
      TextFormField(
        key: ValueKey('matchstick-roman-number-$_form'),
        initialValue: _number,
        keyboardType: TextInputType.number,
        maxLength: 4,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: _ru ? 'Число' : 'Number'),
        readOnly: solved,
        onChanged: (text) {
          setState(() => _number = text);
          if (solvesTwentyTwo(int.tryParse(text) ?? 0)) {
            FocusScope.of(context).unfocus();
            unawaited(_finish());
          } else {
            _course!.save(_level, text.isEmpty ? null : text);
            if (text.length == 4) {
              unawaited(_course!.completion.rejectBoard());
            } else {
              _course!.completion.editAccepted();
            }
          }
        },
      ),
      if (notation.isNotEmpty) ...[
        Text('$value · ${arabicMatches(value)}/22'),
        Text('$notation · ${romanMatches(notation)}/22'),
      ],
      if (solved) ...[
        Text(
          _ru ? 'Обе записи требуют 22 спички' : 'Both forms need 22 matches',
        ),
      ],
    ];
  }
}
