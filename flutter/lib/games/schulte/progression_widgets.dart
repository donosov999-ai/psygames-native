import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import 'pictograms.dart';
import 'progression.dart';
import 'progression_levels.dart';
import 'progression_text.dart';

enum SchulteText {
  speed,
  row,
  rows,
  forward,
  backward,
  shuffle,
  reversed,
  sequence,
}

String schulteText(SchulteText key) =>
    SchulteProgressionText.get('schulteProgression${key.index}');

String scriptLabel(String id) => switch (id) {
  'arabic' => 'العربية',
  'katakana' => 'カタカナ',
  'hangul' => '한글',
  'hanzi' => '汉字',
  'hiragana' => 'ひらがな',
  'devanagari' => 'देवनागरी',
  'greek' => 'Ελληνικά',
  'cyrillic' => L.t('scriptCyrillic'),
  _ => L.t('scriptLatin'),
};

String _spoken(Sign face) =>
    face.picture == null ? face.glyph : pictureNames()[face.picture!];

String _arrow(RowDirection direction) =>
    direction == RowDirection.forward ? '↑' : '↓';

Widget _sign(Sign face, double size) => face.picture == null
    ? Text(
        face.glyph,
        maxLines: 1,
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: size),
      )
    : SchultePictogram(id: face.picture!, size: size, label: _spoken(face));

class SequenceTile extends StatelessWidget {
  const SequenceTile({
    super.key,
    required this.cell,
    required this.board,
    required this.size,
  });

  final SequenceCell cell;
  final SequenceBoard board;
  final double size;

  @override
  Widget build(BuildContext context) {
    final marked = board.level.rows.length > 1;
    final found = board.found(cell);
    return Semantics(
      label: marked
          ? '${schulteText(SchulteText.row)} ${cell.row + 1}, ${_spoken(cell.face)}'
          : _spoken(cell.face),
      excludeSemantics: true,
      // Semantic keys make identical glyphs in different rows independently identifiable.
      child: Opacity(
        opacity: found ? .36 : 1,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (marked)
                  Text(
                    '${cell.row + 1}${_arrow(board.direction(cell.row))}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: size * .23),
                  ),
                _sign(cell.face, size * (marked ? .38 : .51)),
                if (cell.face.picture != null &&
                    board.level.rows[cell.row].hint == RowHint.initial)
                  Text(
                    _spoken(cell.face),
                    style: TextStyle(fontSize: size * .15),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SequenceGoal extends StatelessWidget {
  const SequenceGoal({super.key, required this.board});
  final SequenceBoard board;

  @override
  Widget build(BuildContext context) {
    final hint = board.level.rows[board.active].hint;
    final previous = board.previous(board.active);
    final operation = switch (hint) {
      RowHint.stepOne when previous != null => '${previous.glyph} + 1',
      RowHint.stepTwo when previous != null => '${previous.glyph} + 2',
      RowHint.doubleValue when previous != null => '${previous.glyph} × 2',
      RowHint.equivalent when board.previous(0)?.glyph != '1' =>
        board.previous(0)?.glyph,
      RowHint.initial => board.previous(1)?.glyph,
      RowHint.sum =>
        '${board.previous(0)?.glyph} + ${board.previous(1)?.glyph} = ?',
      _ => null,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (board.reversed)
          Text(
            schulteText(SchulteText.reversed),
            style: Theme.of(context).textTheme.labelSmall,
          ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          key: const Key('schulte-sequence-goal'),
          children: [
            Text(
              '${schulteText(SchulteText.row)} ${board.active + 1} ${_arrow(board.direction(board.active))}',
            ),
            if (operation != null)
              Text(
                operation,
                textDirection: TextDirection.ltr,
                style: Theme.of(context).textTheme.titleLarge,
              )
            else
              _sign(board.target, 23),
          ],
        ),
        if (board.level.rows.length > 1)
          Wrap(
            key: const Key('schulte-row-progress'),
            alignment: WrapAlignment.center,
            spacing: 10,
            children: [
              for (var row = 0; row < board.level.rows.length; row++)
                Text(
                  '${row + 1}${_arrow(board.direction(row))} ${board.completedInRow(row)}/${board.level.rows[row].signs.length}',
                  textDirection: TextDirection.ltr,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
            ],
          ),
      ],
    );
  }
}

class SequenceOverview extends StatelessWidget {
  const SequenceOverview({super.key, required this.board});
  final SequenceBoard board;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var row = 0; row < board.level.rows.length; row++)
        SequenceChain(board: board, row: row, preview: true),
      if (board.level.rows.any((row) => row.hint == RowHint.initial))
        Wrap(
          spacing: 10,
          alignment: WrapAlignment.center,
          children: [
            for (
              var index = 0;
              index < 3 && index < board.level.rows.last.signs.length;
              index++
            )
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _sign(board.level.rows.last.signs[index], 16),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      '${_spoken(board.level.rows.last.signs[index])} → ${board.level.rows[1].signs[index].glyph}',
                    ),
                  ),
                ],
              ),
          ],
        ),
      if (board.level.shuffleEvery > 0)
        Text('${schulteText(SchulteText.shuffle)} ${board.level.shuffleEvery}'),
    ],
  );
}

/// A scrollable reference preserves the whole sequence on compact screens.
class SequenceChain extends StatelessWidget {
  const SequenceChain({
    super.key,
    required this.board,
    required this.row,
    this.preview = false,
  });

  final SequenceBoard board;
  final int row;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      Text(
        '${row + 1}${_arrow(board.direction(row))}  ',
        textDirection: TextDirection.ltr,
      ),
      for (final sign in _signs())
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: _sign(sign, 14),
        ),
      if (preview && _rule() != null)
        Text(_rule()!, textDirection: TextDirection.ltr),
    ];
    if (!preview &&
        board.level.rows[row].signs.any((sign) => sign.picture != null)) {
      return Wrap(
        key: ValueKey('schulte-chain-$row'),
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: children,
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        key: ValueKey('schulte-chain-$row'),
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  String? _rule() => switch (board.level.rows[row].hint) {
    RowHint.stepOne => '+1',
    RowHint.stepTwo => '+2',
    RowHint.doubleValue => '×2',
    RowHint.sum => '?',
    _ => null,
  };

  Iterable<Sign> _signs() {
    final signs = board.direction(row) == RowDirection.forward
        ? board.level.rows[row].signs
        : board.level.rows[row].signs.reversed;
    return preview && _rule() != null ? signs.take(1) : signs;
  }
}
