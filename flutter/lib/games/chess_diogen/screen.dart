import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/app_haptics.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_result.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_state.dart';
import 'board.dart';

String _text(String ru, String en) => L.locale == 'ru' ? ru : en;

String chessDiogenTitle(ChessDiogen mode) => switch (mode) {
  ChessDiogen.knight => _text('Маршрут коня', 'Knight route'),
  ChessDiogen.chain => _text('Цепь угроз · урок', 'Attack chain · lesson'),
  ChessDiogen.queens => _text('Ферзи по подсказкам', 'Queen clues'),
  ChessDiogen.arrows => _text('Числа со стрелками', 'Arrow numbers'),
};

String _rule(ChessDiogen mode, DiogenBoard board) => switch (mode) {
  ChessDiogen.knight => _text(
    'Начните с клетки с конём. Посетите ${board.goal} клеток. Не пересекайте маршрут, не повторяйте клетки и не занимайте клетки с крестом.',
    'Start on the knight square. Visit ${board.goal} cells without crossing the route, revisiting squares, or landing on crosses.',
  ),
  ChessDiogen.chain => _text(
    'В уроке четыре фигуры. Расставьте ладью, слона, коня и пешку. Каждая фигура должна угрожать ровно одной другой, а все угрозы — образовать один цикл. Пешка бьёт по диагонали вверх. Отмеченные фигуры закреплены, на кресты ставить нельзя. Кресты не перекрывают угрозы.',
    'This lesson uses four pieces. Place a rook, bishop, knight and pawn. Each piece must attack exactly one other piece and all attacks must form one cycle. The pawn attacks diagonally upward. Marked pieces are fixed. Crosses block placement but do not block attacks.',
  ),
  ChessDiogen.queens => _text(
    'Поставьте ферзей на пустые клетки. Число показывает, сколько ферзей видят клетку. Ферзь за другим ферзём не виден.',
    'Place queens on empty cells. Each number counts the queens that see it. A queen blocks the view behind it.',
  ),
  ChessDiogen.arrows =>
    board.legacyArrows
        ? _text(
            'Прежнее поле. Каждая стрелка должна видеть хотя бы одно число. Другая стрелка или чёрная клетка останавливает луч.',
            'Previous board. Each arrow must see a number. Another arrow or a black cell stops the ray.',
          )
        : _text(
            'Стрелки с края смотрят внутрь поля. Стрелки внутреннего кольца смотрят в центральный квадрат или наружу. Заданные стрелки закреплены. Каждая стрелка видит хотя бы одно число. Число считает попавшие в него лучи. Чёрная клетка или другая стрелка останавливает луч.',
            'Edge arrows point into the board. Inner-ring arrows point into the central square or outward. Given arrows are fixed. Every arrow must see a number. Each number counts the rays reaching it. A black cell or another arrow stops the ray.',
          ),
};

Future<void> openChessDiogen(
  BuildContext context,
  SharedState state,
  ChessDiogen mode,
) async {
  final release = holdGame();
  try {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChessDiogenScreen(state: state, mode: mode),
      ),
    );
  } finally {
    release();
  }
}

class ChessDiogenScreen extends StatefulWidget {
  const ChessDiogenScreen({super.key, required this.state, required this.mode});
  final SharedState state;
  final ChessDiogen mode;

  @override
  State<ChessDiogenScreen> createState() => _ChessDiogenScreenState();
}

class _ChessDiogenScreenState extends State<ChessDiogenScreen> {
  late final String _profile = widget.state.activeProfile;
  late int _level;
  late DiogenBoard _board;
  late ResumeStore _store;

  List<DiogenBoard> get _levels => widget.mode.levels;
  bool _legacy = false;

  String _roundId(int level, {bool legacy = false}) {
    final levelId = widget.mode.levelId(level);
    // The corrected fields have different geometry. The original storage stays
    // available under the old key and is never interpreted as a new position.
    return widget.mode == ChessDiogen.arrows && !legacy
        ? '${levelId}_rings'
        : levelId;
  }

  ResumeStore _resume(int level, {bool legacy = false}) => ResumeStore(
    widget.state,
    _roundId(level, legacy: legacy),
    1,
    profile: _profile,
  );
  String _winKey(int level, {bool legacy = false}) =>
      '${SharedState.prefix}${_roundId(level, legacy: legacy)}_won_${SharedState.progressProfile(_profile)}';
  bool _won(int level, {bool legacy = false}) =>
      widget.state.get(_winKey(level, legacy: legacy)) == '1';

  bool _hasLegacy(int level) =>
      widget.mode == ChessDiogen.arrows &&
      (_won(level, legacy: true) ||
          _resume(level, legacy: true).peek() != null);

  final _moves = <int>[];
  late final _haptics = AppHaptics(widget.state);
  final _cells = <int, int>{};
  Future<void> _pending = Future.value();
  var _selected = 0;
  var _invalid = false;
  var _saving = false;
  var _saveFailed = false;

  @override
  void initState() {
    super.initState();
    var level = 1;
    while (level < _levels.length && _won(level)) {
      level++;
    }
    _loadLevel(level);
  }

  void _loadLevel(int level, {bool legacy = false}) {
    _level = level;
    _legacy = legacy;
    _board = legacy ? legacyArrowLevels[level - 1] : _levels[level - 1];
    _store = _resume(level, legacy: legacy);
    _moves.clear();
    _cells
      ..clear()
      ..addAll(_board.given);
    _selected = widget.mode == ChessDiogen.chain
        ? Iterable<int>.generate(chainPieces.length)
              .firstWhere((piece) => !_board.given.containsValue(piece))
        : 0;
    _invalid = false;
    _saveFailed = false;
    final saved = _store.peek();
    final moves = saved?['moves'];
    if (moves is List) {
      for (final move in moves) {
        if (move is int &&
            _moves.length < _board.goal &&
            _board.canExtendKnight(_moves, move)) {
          _moves.add(move);
        }
      }
    }
    final cells = saved?['cells'];
    if (cells is Map) {
      for (final entry in cells.entries) {
        final cell = int.tryParse(entry.key.toString());
        final value = entry.value;
        if (cell != null &&
            _board.contains(cell) &&
            value is int &&
            _validValue(cell, value) &&
            (widget.mode != ChessDiogen.chain ||
                (value < chainPieces.length && !_cells.containsValue(value)))) {
          _cells[cell] = value;
        }
      }
    }
    if (_solved && !_won(_level, legacy: _legacy)) _save();
  }

  void _changeLevel(int level, {bool legacy = false}) {
    if (_saving || _profile != widget.state.activeProfile) return;
    setState(() => _loadLevel(level, legacy: legacy));
  }

  bool _validValue(int cell, int value) => switch (widget.mode) {
    ChessDiogen.knight => false,
    ChessDiogen.chain =>
      !_locked(cell) &&
          value >= 0 &&
          value <= chainPieces.length &&
          !_board.given.containsValue(value) &&
          (value != 3 || cell >= _board.size),
    ChessDiogen.queens => !_board.clues.containsKey(cell) && value == 1,
    ChessDiogen.arrows =>
      _board.arrowCells.contains(cell) &&
          !_board.given.containsKey(cell) &&
          value >= 0 &&
          value < directions.length &&
          _board.arrowTargets(cell, value).isNotEmpty,
  };

  bool get _solved => switch (widget.mode) {
    ChessDiogen.knight => _moves.length == _board.goal,
    ChessDiogen.chain => _board.chainSolved(_cells),
    ChessDiogen.queens => _board.queensSolved(_cells.keys.toSet()),
    ChessDiogen.arrows => _board.arrowsSolved(_cells),
  };

  void _save() {
    final draft = <String, Object?>{
      'moves': List<int>.of(_moves),
      'cells': {for (final e in _cells.entries) '${e.key}': e.value},
    };
    final won = _solved;
    final winKey = _winKey(_level, legacy: _legacy);
    final store = _store;
    _saving = true;
    _saveFailed = false;
    _pending = _pending.then((_) async {
      try {
        await store.save(draft);
        if (won) await widget.state.set(winKey, '1');
        if (mounted) setState(() => _saving = false);
      } catch (_) {
        if (mounted) {
          setState(() {
            _saving = false;
            _saveFailed = true;
          });
        }
      }
    });
    unawaited(_pending);
  }

  void _tap(int cell) {
    if (_saving || _solved || _profile != widget.state.activeProfile) return;
    final valid = switch (widget.mode) {
      ChessDiogen.knight => _board.canExtendKnight(_moves, cell),
      ChessDiogen.chain => _validValue(cell, _selected),
      ChessDiogen.queens => _validValue(cell, 1),
      ChessDiogen.arrows => _board.arrowCells.contains(cell),
    };
    setState(() {
      _invalid = !valid;
      if (!valid) return;
      switch (widget.mode) {
        case ChessDiogen.knight:
          _moves.add(cell);
        case ChessDiogen.chain:
          if (_selected == chainPieces.length || _cells[cell] == _selected) {
            _cells.remove(cell);
          } else {
            _cells.removeWhere((_, value) => value == _selected);
            _cells[cell] = _selected;
          }
        case ChessDiogen.queens:
          if (_cells.remove(cell) == null) _cells[cell] = 1;
        case ChessDiogen.arrows:
          final options = [
            for (var d = 0; d < directions.length; d++)
              if (_board.arrowTargets(cell, d).isNotEmpty) d,
          ];
          final index = options.indexOf(_cells[cell] ?? -1) + 1;
          if (index == options.length) {
            _cells.remove(cell);
          } else {
            _cells[cell] = options[index];
          }
      }
      _save();
    });
    unawaited(
      !valid
          ? _haptics.miss()
          : _solved
          ? _haptics.win()
          : _haptics.hit(),
    );
  }

  void _restart() {
    if (_saving || _profile != widget.state.activeProfile) return;
    setState(() {
      _moves.clear();
      _cells
        ..clear()
        ..addAll(_board.given);
      _invalid = false;
      _save();
    });
  }

  String _cell(int index) {
    if (_board.blocked.contains(index)) {
      return widget.mode == ChessDiogen.arrows ? '■' : '×';
    }
    return switch (widget.mode) {
      ChessDiogen.knight =>
        _moves.contains(index)
            ? '${_moves.indexOf(index) + 1}'
            : index == _board.start
            ? '♘'
            : '',
      ChessDiogen.chain =>
        _cells.containsKey(index) ? chainPieces[_cells[index]!] : '',
      ChessDiogen.queens =>
        _board.clues[index]?.toString() ??
            (_cells.containsKey(index) ? '♕' : ''),
      ChessDiogen.arrows =>
        _board.clues[index]?.toString() ??
            (_cells.containsKey(index) ? arrowGlyphs[_cells[index]!] : ''),
    };
  }

  bool _locked(int cell) =>
      _board.blocked.contains(cell) ||
      switch (widget.mode) {
        ChessDiogen.knight => false,
        ChessDiogen.chain => _board.given.containsKey(cell),
        ChessDiogen.queens => _board.clues.containsKey(cell),
        ChessDiogen.arrows =>
          !_board.arrowCells.contains(cell) || _board.given.containsKey(cell),
      };

  Color _background(int cell, ColorScheme colors) {
    if (widget.mode == ChessDiogen.arrows && !_legacy) {
      if (_board.blocked.contains(cell)) return colors.onSurface;
      if (_board.given.containsKey(cell)) return colors.primaryContainer;
      if (_board.arrowCells.contains(cell)) return colors.tertiaryContainer;
      if (_board.isArrowCore(cell)) return colors.secondaryContainer;
      return colors.surfaceContainerHigh;
    }
    if (_board.given.containsKey(cell)) return colors.tertiaryContainer;
    final size = _board.size;
    return (cell ~/ size + cell % size).isEven
        ? colors.surfaceContainerHigh
        : colors.primaryContainer;
  }

  @override
  Widget build(BuildContext context) {
    final title = chessDiogenTitle(widget.mode);
    final size = _board.size;
    final hasNext =
        _level < _levels.length && (!_legacy || _hasLegacy(_level + 1));
    final selectedLevel = _legacy ? _level + _levels.length : _level;
    return GameShell(
      title: title,
      levelMap: false,
      allowFavorite: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, height) {
        final colors = Theme.of(context).colorScheme;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButton<int>(
                  key: const Key('chess-diogen-levels'),
                  value: selectedLevel,
                  onChanged: _saving
                      ? null
                      : (level) {
                          if (level == null || level == selectedLevel) return;
                          if (level > _levels.length) {
                            _changeLevel(level - _levels.length, legacy: true);
                          } else {
                            _changeLevel(level);
                          }
                        },
                  items: [
                    for (var level = 1; level <= _levels.length; level++)
                      DropdownMenuItem(
                        value: level,
                        child: Text(
                          "${_text('Уровень', 'Level')} $level/${_levels.length}${_won(level) ? ' ✓' : ''}",
                        ),
                      ),
                    for (var level = 1; level <= _levels.length; level++)
                      if (_hasLegacy(level))
                        DropdownMenuItem(
                          value: level + _levels.length,
                          child: Text(
                            "${_text('Прежнее поле', 'Previous board')} $level${_won(level, legacy: true) ? ' ✓' : ''}",
                          ),
                        ),
                  ],
                ),
                Text(_rule(widget.mode, _board), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: size > 6 ? 560 : 320),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        GridView.count(
                          padding: EdgeInsets.zero,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: size,
                          children: [
                            for (var i = 0; i < _board.cellCount; i++)
                              Material(
                                color: _background(i, colors),
                                child: InkWell(
                                  key: Key('chess-diogen-cell-$i'),
                                  onTap: _locked(i) || _saving || _solved
                                      ? null
                                      : () => _tap(i),
                                  child: Semantics(
                                    label:
                                        '${String.fromCharCode(97 + i % size)}${size - i ~/ size}',
                                    child: Center(
                                      child: Text(
                                        _cell(i),
                                        style: TextStyle(
                                          fontSize: size > 6 ? 18 : 25,
                                          color:
                                              widget.mode ==
                                                      ChessDiogen.arrows &&
                                                  !_legacy &&
                                                  _board.blocked.contains(i)
                                              ? colors.onInverseSurface
                                              : null,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (widget.mode == ChessDiogen.knight &&
                            _moves.length > 1)
                          IgnorePointer(
                            child: CustomPaint(
                              painter: _KnightLines(
                                List.of(_moves),
                                colors.primary,
                                size,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (widget.mode == ChessDiogen.chain)
                  Wrap(
                    spacing: 6,
                    children: [
                      for (var i = 0; i <= chainPieces.length; i++)
                        ChoiceChip(
                          key: Key('chess-diogen-piece-$i'),
                          label: Text(
                            i == chainPieces.length
                                ? _text('Стереть', 'Erase')
                                : chainPieces[i],
                          ),
                          selected: _selected == i,
                          onSelected: _solved || _board.given.containsValue(i)
                              ? null
                              : (_) => setState(() => _selected = i),
                        ),
                    ],
                  ),
                if (_invalid)
                  Text(
                    _text('Ход недоступен', 'Move unavailable'),
                    style: TextStyle(color: colors.error),
                  ),
                if (_saveFailed)
                  TextButton(
                    onPressed: () => setState(_save),
                    child: Text(_text('Повторить сохранение', 'Retry saving')),
                  ),
                if (_solved && !_saving && !_saveFailed) ...[
                  LevelResult.adapt(
                    ReportOutcomeAdapter(
                      layout: GameOutcomeLayout.inline,
                      title: L.t('done'),
                      titleKey: const Key('chess-diogen-win'),
                      goalMet: true,
                      action: GameResultAction(
                        label: hasNext
                            ? _text('Следующий уровень', 'Next level')
                            : L.t('restart'),
                        icon: hasNext ? Icons.arrow_forward : Icons.refresh,
                        onTap: hasNext
                            ? () => _changeLevel(_level + 1, legacy: _legacy)
                            : _restart,
                      ),
                    ),
                  ),
                  if (hasNext)
                    TextButton(
                      onPressed: _restart,
                      child: Text(L.t('restart')),
                    ),
                ] else
                  Wrap(
                    children: [
                      if (widget.mode == ChessDiogen.knight &&
                          _moves.isNotEmpty)
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () => setState(() {
                                  _moves.removeLast();
                                  _invalid = false;
                                  _save();
                                }),
                          child: Text(_text('Отменить ход', 'Undo move')),
                        ),
                      TextButton(
                        onPressed: _saving ? null : _restart,
                        child: Text(L.t('restart')),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _KnightLines extends CustomPainter {
  _KnightLines(this.path, this.color, this.size);
  final List<int> path;
  final Color color;
  final int size;

  @override
  void paint(Canvas canvas, Size bounds) {
    Offset point(int i) => Offset(
      (i % size + .5) * bounds.width / size,
      (i ~/ size + .5) * bounds.height / size,
    );
    final paint = Paint()
      ..color = color.withValues(alpha: .55)
      ..strokeWidth = 3;
    for (var i = 1; i < path.length; i++) {
      canvas.drawLine(point(path[i - 1]), point(path[i]), paint);
    }
  }

  @override
  bool shouldRepaint(_KnightLines oldDelegate) =>
      oldDelegate.path != path ||
      oldDelegate.color != color ||
      oldDelegate.size != size;
}
