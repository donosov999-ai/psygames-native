import 'package:flutter/material.dart';

import '../../../shell/puzzle_cover_art.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import 'model.dart';

class MapBoundariesScreen extends StatefulWidget {
  const MapBoundariesScreen({super.key, this.inland = false});

  final bool inland;

  static String get title =>
      L.locale == 'ru' ? 'Границы и столицы' : 'Borders and capitals';

  static String get inlandTitle =>
      L.locale == 'ru' ? 'Карта стран' : 'Country map';

  static void choose(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final inland in [false, true])
              ListTile(
                leading: PuzzleCover(inland ? '075' : '013', size: 40),
                title: Text(inland ? inlandTitle : title),
                onTap: () {
                  Navigator.of(sheet).pop();
                  open(context, inland: inland);
                },
              ),
          ],
        ),
      ),
    );
  }

  static void open(BuildContext context, {bool inland = false}) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => MapBoundariesScreen(inland: inland)),
    );
  }

  @override
  State<MapBoundariesScreen> createState() => _MapBoundariesScreenState();
}

class _MapBoundariesScreenState extends State<MapBoundariesScreen> {
  late var _levels = _newLevels();

  List<BoundaryMap> _newLevels() => widget.inland
      ? [BoundaryMap.inlandMap()]
      : [...BoundaryMap.levels(), BoundaryMap.coastalChallenge()];
  var _level = 0;
  var _country = 0;
  BoundaryMap get _map => _levels[_level];

  String _letter(int country) => String.fromCharCode(65 + country);

  void _next() {
    if (_level + 1 < _levels.length) {
      _level++;
    } else {
      _levels = _newLevels();
      _level = 0;
    }
    _country = 0;
  }

  @override
  Widget build(BuildContext context) {
    final russian = L.locale == 'ru';
    return GameShell(
      title: widget.inland
          ? MapBoundariesScreen.inlandTitle
          : MapBoundariesScreen.title,
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.inland
                ? russian
                      ? 'Раздели карту на шесть стран. Клетки каждой страны должны быть соединены со своей столицей по сторонам. Страна может находиться внутри карты. Число у края считает клетки страны, которая начинается с этого края.'
                      : 'Divide the map into six countries. Each country must connect its cells to its capital along shared sides. A country may be inland. A clue counts cells of the neighboring country in that line.'
                : russian
                ? 'Назначь каждой клетке страну. Соедини клетки каждой страны со столицей и побережьем. Число на краю показывает, сколько клеток её страны есть в этой строке или столбце.'
                : 'Assign every cell to a country. Each country must connect its capital to the coast. An edge clue counts cells of the neighboring country in that row or column.',
          ),
          const SizedBox(height: 8),
          if (!widget.inland)
            Wrap(
              spacing: 8,
              children: [
                for (final (index, map) in _levels.indexed)
                  ChoiceChip(
                    key: ValueKey('map-boundaries-level-$index'),
                    label: Text('${map.side}×${map.side}'),
                    selected: _level == index,
                    onSelected: (_) => setState(() {
                      _level = index;
                      _country = 0;
                    }),
                  ),
              ],
            ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Table(
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    _coastRow(0),
                    for (var row = 0; row < _map.side; row++) _boardRow(row),
                    _coastRow(_map.cells.length - _map.side),
                  ],
                ),
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < _map.capitals.length; i++)
                ChoiceChip(
                  key: ValueKey('map-boundaries-country-$i'),
                  label: Text(_letter(i)),
                  selected: _country == i,
                  onSelected: (_) => setState(() => _country = i),
                ),
              ChoiceChip(
                label: Text(L.t('clear')),
                selected: _country == -1,
                onSelected: (_) => setState(() => _country = -1),
              ),
            ],
          ),
          if (_map.solved) ...[
            Text(russian ? 'Границы восстановлены' : 'Borders restored'),
            FilledButton(
              onPressed: () => setState(_next),
              child: Text(
                _level + 1 < _levels.length
                    ? (russian ? 'Следующая карта' : 'Next map')
                    : (russian ? 'Играть снова' : 'Play again'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _clue(int cell, {required bool vertical}) =>
      Center(child: Text('${_map.clue(cell, vertical: vertical)}'));

  TableRow _coastRow(int start) => TableRow(
    children: [
      const SizedBox(height: 36),
      for (var i = 0; i < _map.side; i++) _clue(start + i, vertical: true),
      const SizedBox.shrink(),
    ],
  );

  TableRow _boardRow(int row) {
    final start = row * _map.side;
    final colors = Theme.of(context).colorScheme;
    final solved = _map.solved;
    Color tint(Color accent) =>
        Color.alphaBlend(accent.withValues(alpha: 0.26), colors.surface);
    return TableRow(
      children: [
        _clue(start, vertical: false),
        for (var i = start; i < start + _map.side; i++)
          Padding(
            padding: const EdgeInsets.all(1),
            child: Material(
              color: switch (_map.cells[i]) {
                0 => colors.primaryContainer,
                1 => colors.secondaryContainer,
                2 => colors.tertiaryContainer,
                3 => tint(Colors.orange),
                4 => tint(Colors.teal),
                5 => tint(Colors.blue),
                _ => colors.surfaceContainerHighest,
              },
              child: InkWell(
                key: ValueKey('map-boundaries-cell-$i'),
                onTap: solved || _map.capitals.contains(i)
                    ? null
                    : () => setState(() => _map.label(i, _country)),
                child: SizedBox(
                  height: 48,
                  child: Center(
                    child: Text(
                      _map.cells[i] < 0 ? '·' : _letter(_map.cells[i]),
                      style: TextStyle(
                        fontWeight: _map.capitals.contains(i)
                            ? FontWeight.bold
                            : FontWeight.normal,
                        decoration: _map.capitals.contains(i)
                            ? TextDecoration.underline
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        _clue(start + _map.side - 1, vertical: false),
      ],
    );
  }
}
