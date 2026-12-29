import 'package:flutter/material.dart';

import '../../../shell/game_play_surface.dart';

import '../../../shell/puzzle_cover_art.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../diogen/modal_course.dart';
import 'model.dart';
import '../../diogen/modal_routes.dart';

class MapBoundariesScreen extends StatefulWidget {
  const MapBoundariesScreen({super.key, this.inland = false});

  final bool inland;

  static String get title =>
      L.t('diogenUiPuzzlesMapBoundariesBordersAndCapitals');

  static String get inlandTitle =>
      L.t('diogenUiPuzzlesMapBoundariesCountryMap');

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
    openDiogenMode(context, inland ? 'inland_map' : 'map_boundaries');
  }

  @override
  State<MapBoundariesScreen> createState() => _MapBoundariesScreenState();
}

class _MapBoundariesScreenState extends State<MapBoundariesScreen>
    with DiogenModalCourse<MapBoundariesScreen> {
  @override
  String get courseId => widget.inland ? 'inland_map' : 'map_boundaries';

  @override
  int get courseLevelCount => _levels.length;

  @override
  bool get courseBoardSolved => _map.solved;

  @override
  void resetCourseBoard(int index) {
    _level = index;
    _levels[_level] = _newLevels()[_level];
    _country = 0;
  }

  late final _levels = _newLevels();

  List<BoundaryMap> _newLevels() => widget.inland
      ? [BoundaryMap.inlandMap()]
      : [...BoundaryMap.levels(), BoundaryMap.coastalChallenge()];
  var _level = 0;
  var _country = 0;
  BoundaryMap get _map => _levels[_level];

  String _letter(int country) => String.fromCharCode(65 + country);

  @override
  Widget build(BuildContext context) {
    final game = GameShell(
      hud: [courseLevelHud],
      title: widget.inland
          ? MapBoundariesScreen.inlandTitle
          : MapBoundariesScreen.title,
      levelMap: courseReady && coursePersonal,
      playLevel: courseReady && coursePersonal ? pickCourseLevel : null,
      toolbar: courseResult(context),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: restartCourse,
        ),
      ],
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => CenteredGameField.list(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        padding: const EdgeInsets.all(16),
        children: [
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
            alignment: WrapAlignment.center,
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
          if (_map.solved)
            Text(L.t('diogenUiPuzzlesMapBoundariesBordersRestored')),
        ],
      ),
    );
    return courseShell(context, game);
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
    final colors = GamePlaySurface.boardOf(context);
    final solved = _map.solved;
    Color tint(Color accent) =>
        Color.alphaBlend(accent.withValues(alpha: 0.28), colors.cell);
    return TableRow(
      children: [
        _clue(start, vertical: false),
        for (var i = start; i < start + _map.side; i++)
          Padding(
            padding: const EdgeInsets.all(1),
            child: Material(
              color: switch (_map.cells[i]) {
                0 => tint(colors.correct),
                1 => tint(colors.link),
                2 => tint(colors.highlight),
                3 => tint(colors.warning),
                4 => tint(colors.selected),
                5 => tint(colors.wrong),
                _ => colors.cellAlt,
              },
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
                side: BorderSide(color: colors.boardLine),
              ),
              child: InkWell(
                key: ValueKey('map-boundaries-cell-$i'),
                onTap: solved || _map.capitals.contains(i)
                    ? null
                    : () => editCourseBoard(() => _map.label(i, _country)),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Center(
                    child: Text(
                      _map.cells[i] < 0 ? '·' : _letter(_map.cells[i]),
                      style: TextStyle(
                        color: colors.onCell,
                        fontSize: 20,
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
