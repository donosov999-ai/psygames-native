import 'package:flutter/material.dart';

import '../../shell/game_clock.dart';
import '../../shell/l10n.dart';
import 'board.dart';
import 'model.dart';

/// One demonstration, then three practice boards before the existing level 1.
class GoodsFirstTriple extends StatefulWidget {
  const GoodsFirstTriple({
    super.key,
    required this.firstLevel,
    required this.shelf,
  });

  final GoodsLevel firstLevel;
  final String shelf;

  @override
  State<GoodsFirstTriple> createState() => _GoodsFirstTripleState();
}

class _GoodsFirstTripleState extends State<GoodsFirstTriple> {
  late final VoidCallback _resume;
  late GoodsPlay _play;
  bool _shown = false;
  int _step = 0;
  GoodsPick? _selection;
  late final _types = widget.firstLevel.cells
      .expand((cell) => cell)
      .toSet()
      .take(3)
      .toList();

  @override
  void initState() {
    super.initState();
    _resume = holdGame();
    final type = _types.first;
    _play = _board(
      [
        [type, type],
        [type],
        [],
      ],
      cols: 3,
      rows: 1,
      mask: const [true, true, true],
      types: 1,
    );
  }

  GoodsPlay _board(
    List<List<int>> cells, {
    required int cols,
    required int rows,
    required List<bool> mask,
    required int types,
  }) => GoodsPlay.start(
    GoodsLevel(
      level: 1,
      cols: cols,
      rows: rows,
      mask: mask,
      slots: cells.length,
      types: types,
      moveLimit: 0,
      strict: false,
      hidden: false,
      cells: cells,
      caps: List.filled(cells.length, 3),
      jokers: null,
      col: null,
      ids: null,
      queue: const [],
      back: const [],
      obstacles: List.filled(cells.length, null),
      covered: const {},
      frozenRow: null,
      frozenType: null,
      goal: Goal.fromJson({'kind': 'all'}),
      reference: 1,
      floorItem: 0,
    ),
  );

  void _start(int step) {
    final level = widget.firstLevel;
    final cells = List.generate(level.slots, (_) => <int>[]);
    for (var i = 0; i < step; i++) {
      final type = _types[i];
      cells[2 * i] = [type, type];
      cells[2 * i + 1] = [type];
    }
    setState(() {
      _step = step;
      _selection = null;
      _play = _board(
        cells,
        cols: level.cols,
        rows: level.rows,
        mask: level.mask,
        types: step,
      );
    });
  }

  bool _canDrop(GoodsPick pick, int to) =>
      !_play.won &&
      pick.cell != to &&
      _play.board.canPlace(to, pick.type, false);

  void _drop(GoodsPick pick, int to) {
    if (_play.won) return;
    final next = _play.move(pick.cell, pick.index, to);
    if (next == null) return;
    setState(() {
      _play = next;
      _selection = null;
    });
  }

  void _pick(GoodsPick pick) {
    if (_play.won) return;
    final from = _selection;
    if (from != null && _canDrop(from, pick.cell)) {
      _drop(from, pick.cell);
      return;
    }
    setState(
      () => _selection = from?.cell == pick.cell && from?.index == pick.index
          ? null
          : pick,
    );
  }

  @override
  void dispose() {
    _resume();
    super.dispose();
  }

  void _showMove() {
    final after = _play.move(1, 0, 0);
    if (after == null) return;
    setState(() {
      _play = after;
      _shown = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final demo = _step == 0;
    final height = demo ? 148.0 : 280.0;
    return AlertDialog(
      scrollable: true,
      title: Text(L.t('sudokuPracticeExample')),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!demo)
              Text(
                L.f('teachStepOf', {'i': '$_step', 'n': '${_types.length}'}),
              ),
            SizedBox(
              height: height,
              child: IgnorePointer(
                ignoring: demo,
                child: GoodsField(
                  level: _play.level,
                  board: _play.board,
                  fieldHeight: height,
                  shelf: widget.shelf,
                  obstacles: _play.obstacles,
                  covered: const {},
                  frozenRow: null,
                  selection: demo && !_shown
                      ? GoodsPick(1, 0, _types.first)
                      : _selection,
                  canDrop: demo ? (_, to) => !_shown && to == 0 : _canDrop,
                  onPickItem: _pick,
                  onTapNiche: (to) {
                    if (_selection case final GoodsPick pick) _drop(pick, to);
                  },
                  onDrop: _drop,
                ),
              ),
            ),
            Text(
              demo
                  ? (_shown
                        ? L.t('teachGoodsWhyTriple')
                        : L.t('teachGoodsTriple'))
                  : L.t('goalShortAll'),
            ),
          ],
        ),
      ),
      actions: [
        if (demo && !_shown)
          FilledButton(
            key: const Key('goods-demo-step'),
            onPressed: _showMove,
            child: Text(L.t('puzzleNextStep')),
          ),
        if (_play.won)
          FilledButton(
            key: const Key('goods-starter-next'),
            onPressed: () {
              if (_step < _types.length) {
                _start(_step + 1);
              } else {
                Navigator.of(context).pop();
              }
            },
            child: Text(
              _step < _types.length ? L.t('puzzleNextStep') : L.t('start'),
            ),
          ),
        if (!demo && !_play.won)
          TextButton(
            onPressed: () => _start(_step),
            child: Text(L.t('restart')),
          ),
        TextButton(
          key: const Key('goods-demo-close'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(L.t('close')),
        ),
      ],
    );
  }
}
