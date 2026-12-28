import 'package:flutter/material.dart';

import '../../shell/game_clock.dart';
import '../../shell/l10n.dart';
import 'board.dart';
import 'model.dart';
import 'water_pour.dart';

/// Two practice rounds before the existing three-colour level 1.
class TubeStarter extends StatefulWidget {
  const TubeStarter({super.key, required this.skin, required this.palette});

  final TubeSkin skin;
  final List<PieceColor> palette;

  @override
  State<TubeStarter> createState() => _TubeStarterState();
}

class _TubeStarterState extends State<TubeStarter>
    with SingleTickerProviderStateMixin {
  late final _animation =
      AnimationController(vsync: this, duration: TubeTransfer.duration)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => _transfer = null);
          }
        });
  TubeTransfer? _transfer;

  static const _boards = [
    TubeField(
      tubes: [
        [0, 0],
        [0, 0],
        [],
        [],
      ],
      cap: 4,
    ),
    TubeField(
      tubes: [
        [0, 0, 1, 1],
        [1, 1, 0, 0],
        [],
        [],
      ],
      cap: 4,
    ),
  ];
  late final VoidCallback _resume;
  TubeField _field = _boards.first;
  int _step = 0;
  int? _selected;

  @override
  void initState() {
    super.initState();
    _resume = holdGame();
  }

  @override
  void dispose() {
    if (widget.skin != TubeSkin.balls) _animation.dispose();
    _resume();
    super.dispose();
  }

  void _start(int step) => setState(() {
    if (_transfer != null) _animation.stop();
    _transfer = null;
    _step = step;
    _field = _boards[step];
    _selected = null;
  });

  void _pour(int from, int to) {
    if (_field.isSolved || _transfer != null) return;
    final next = pour(_field, from, to);
    if (next == null) return;
    final animate =
        widget.skin != TubeSkin.balls &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context);
    setState(() {
      if (animate) {
        _transfer = TubeTransfer(
          from: from,
          to: to,
          before: _field,
          after: next,
          hidden: const {},
          progress: _animation,
        );
      }
      _field = sealDone(next).field;
      _selected = null;
    });
    if (animate) _animation.forward(from: 0);
  }

  void _tap(int to) {
    if (_field.isSolved || _transfer != null) return;
    final from = _selected;
    if (from != null && from != to) {
      _pour(from, to);
    } else {
      setState(
        () => _selected = from == to || _field.tubes[to].isEmpty ? null : to,
      );
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(L.t('sudokuPracticeExample')),
    content: SizedBox(
      width: 320,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            L.f('teachStepOf', {'i': '${_step + 1}', 'n': '${_boards.length}'}),
          ),
          const SizedBox(height: 8),
          Text(L.t('sortGoalOneColour')),
          SizedBox(
            height: 190,
            child: TubesField(
              field: _field,
              fieldHeight: 190,
              skin: widget.skin,
              palette: widget.palette,
              hidden: const {},
              selected: _selected,
              transfer: _transfer,
              onTapTube: _tap,
              onPourTo: _pour,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(L.t('close')),
      ),
      if (!_field.isSolved)
        TextButton(onPressed: () => _start(_step), child: Text(L.t('restart'))),
      if (_field.isSolved && _transfer == null)
        FilledButton(
          key: const Key('tube-starter-next'),
          onPressed: () {
            if (_step + 1 < _boards.length) {
              _start(_step + 1);
            } else {
              Navigator.of(context).pop();
            }
          },
          child: Text(
            _step + 1 < _boards.length ? L.t('puzzleNextStep') : L.t('start'),
          ),
        ),
    ],
  );
}
