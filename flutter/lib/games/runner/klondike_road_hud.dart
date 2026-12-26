import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../card_solitaire/klondike.dart' hide Column;
import '../card_solitaire/screen.dart' show KlondikeBoard;
import 'klondike_road.dart';

class KlondikeRoadHud extends StatefulWidget {
  const KlondikeRoadHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });

  final KlondikeRoad run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  @override
  State<KlondikeRoadHud> createState() => _KlondikeRoadHudState();
}

class _KlondikeRoadHudState extends State<KlondikeRoadHud> {
  int? _picker;
  KlondikeRoad get run => widget.run;

  Widget _label(String text, {String? id, double size = 13}) => Text(
    text,
    key: id == null ? null : ValueKey(id),
    textAlign: TextAlign.center,
    style: TextStyle(
      color: widget.ink,
      fontWeight: FontWeight.w700,
      fontSize: size,
    ),
  );

  void _select(Source source) {
    setState(() => _picker = null);
    widget.updated(() => run.selectSource(source));
  }

  void _departStock() {
    setState(() => _picker = null);
    widget.updated(() => run.choose(KlondikeRoad.stockLane));
  }

  Widget _action(String id, String text, VoidCallback? onPressed) => TextButton(
    key: ValueKey(id),
    style: TextButton.styleFrom(
      foregroundColor: widget.ink,
      visualDensity: VisualDensity.compact,
    ),
    onPressed: onPressed,
    child: Text(text),
  );

  Widget _expandedPicker(int pick) {
    final column = run.game.columns[pick];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 4,
      children: [
        for (var i = column.hidden; i < column.cards.length; i++)
          _action(
            'runner-klondike-pick-$pick-$i',
            '${column.cards[i]}',
            () => _select(FromColumn(pick, i)),
          ),
      ],
    );
  }

  String get _transit {
    if (run.aimedGate == KlondikeRoad.stockLane) {
      return L.t(
        run.game.stock.isEmpty ? 'runnerKlondikeRecycle' : 'runnerKlondikeDraw',
      );
    }
    return '${run.cargo.join('  ')} → ${run.gates[run.aimedGate!]}';
  }

  @override
  Widget build(BuildContext context) {
    if (run.aimedGate != null) {
      return _label(_transit, id: 'runner-klondike-transit', size: 17);
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 385),
        child: LayoutBuilder(
          builder: (context, size) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _label(
                run.cargo.isEmpty
                    ? L.t('runnerKlondikePick')
                    : L.f('runnerKlondikeCarry', {'c': run.cargo.join('  ')}),
                id: 'runner-klondike-status',
              ),
              KlondikeBoard(
                game: run.game,
                height: min(size.maxWidth * .57, 211),
                hint: run.hint,
                onStock: run.canAim(KlondikeRoad.stockLane)
                    ? _departStock
                    : null,
                onSource: _select,
              ),
              Row(
                textDirection: TextDirection.ltr,
                children: [
                  for (final (i, col) in run.game.columns.indexed)
                    Expanded(
                      child: IconButton(
                        key: ValueKey('runner-klondike-column-picker-$i'),
                        tooltip: L.f('runnerKlondikeColumn', {'n': '${i + 1}'}),
                        color: i == _picker
                            ? const Color(0xffffcb6c)
                            : widget.ink,
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        onPressed: col.isEmpty
                            ? null
                            : () => setState(
                                () => _picker = _picker == i ? null : i,
                              ),
                        icon: Text(
                          '${i + 1}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                ],
              ),
              if (_picker case final pick?) _expandedPicker(pick),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (var p = 0; p < KlondikeRoad.pageCount; p++)
                    _action(
                      'runner-klondike-page-$p',
                      p == 2 ? '7' : '${p * 3 + 1}–${p * 3 + 3}',
                      p == run.page || !run.canEdit
                          ? null
                          : () => widget.updated(() {
                              run.showPage(p);
                              _picker = null;
                            }),
                    ),
                  _action(
                    'runner-klondike-undo',
                    L.t('btn_undo'),
                    run.canUndo ? () => widget.updated(run.undoMove) : null,
                  ),
                  _action(
                    'runner-klondike-hint',
                    '${L.t('btn_hint')} · ${KlondikeRoad.hintLimit - run.hints}',
                    run.hints < KlondikeRoad.hintLimit
                        ? () => widget.updated(run.showHint)
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
