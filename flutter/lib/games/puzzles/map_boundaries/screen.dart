import 'package:flutter/material.dart';

import '../../../shell/game_colors.dart';
import '../../../shell/game_play_surface.dart';

import '../../../shell/puzzle_cover_art.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../diogen/modal_course.dart';
import 'model.dart';
import '../../diogen/modal_routes.dart';
import '../../diogen/modal_entry.dart';
import '../../spatial_hub/native_lesson.dart';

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
    final colors = GamePlaySurface.boardOf(context);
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
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.boardLine),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.lerp(colors.cell, colors.link, .10)!,
                        Color.lerp(colors.cell, colors.link, .24)!,
                      ],
                    ),
                  ),
                  child: Table(
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    children: [
                      _coastRow(0, colors),
                      for (var row = 0; row < _map.side; row++)
                        _boardRow(row, colors),
                      _coastRow(_map.cells.length - _map.side, colors),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (var i = 0; i < _map.capitals.length; i++)
                ChoiceChip(
                  key: ValueKey('map-boundaries-country-$i'),
                  label: Text(
                    _letter(i),
                    style: TextStyle(
                      color: colors.onCell,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  selectedColor: _land(colors, i),
                  backgroundColor: _land(colors, i),
                  showCheckmark: false,
                  side: BorderSide(
                    color: _country == i ? colors.selected : colors.boardLine,
                    width: _country == i ? 2 : 1,
                  ),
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
    return courseShell(
      context,
      game,
      teaching: DiogenModeTeaching(
        preview: _fitMap(_BoundaryBoard(map: _map)),
        lesson: () => mapBoundariesLesson(widget.inland),
      ),
    );
  }

  Widget _clue(int cell, GameColors colors, {required bool vertical}) => Center(
    child: Text(
      '${_map.clue(cell, vertical: vertical)}',
      style: TextStyle(color: colors.onCell, fontWeight: FontWeight.w700),
    ),
  );

  TableRow _coastRow(int start, GameColors colors) => TableRow(
    children: [
      SizedBox(
        height: 32,
        child: start == 0
            ? Icon(Icons.explore_outlined, size: 18, color: colors.inkPlaced)
            : null,
      ),
      for (var i = 0; i < _map.side; i++)
        _clue(start + i, colors, vertical: true),
      if (start > 0)
        Icon(Icons.waves_rounded, size: 18, color: colors.inkPlaced)
      else
        const SizedBox.shrink(),
    ],
  );

  TableRow _boardRow(int row, GameColors colors) {
    final start = row * _map.side;
    final solved = _map.solved;
    return TableRow(
      children: [
        _clue(start, colors, vertical: false),
        for (var i = start; i < start + _map.side; i++)
          _countryCell(i, colors, solved: solved),
        _clue(start + _map.side - 1, colors, vertical: false),
      ],
    );
  }

  Widget _countryCell(int i, GameColors colors, {required bool solved}) =>
      _mapCell(
        _map,
        i,
        colors,
        onTap: solved
            ? null
            : () => editCourseBoard(() => _map.label(i, _country)),
      );
}

Color _land(GameColors colors, int label) {
  final accent = switch (label) {
    0 => StonePuzzlePalette.target,
    1 => colors.link,
    2 => colors.reward,
    3 => colors.hint,
    4 => colors.wrong,
    5 => colors.selected,
    _ => null,
  };
  return accent == null ? colors.cell : Color.lerp(colors.cell, accent, .36)!;
}

Widget _mapCell(
  BoundaryMap map,
  int i,
  GameColors colors, {
  VoidCallback? onTap,
  bool marked = false,
}) {
  final country = map.cells[i];
  final capital = map.capitals.contains(i);
  final side = map.side;
  BorderSide edge(int? other) {
    if (other != null && country >= 0 && map.cells[other] == country) {
      return BorderSide.none;
    }
    final border = other == null || country >= 0 && map.cells[other] >= 0;
    return BorderSide(
      width: border ? 1.3 : .55,
      color: border ? colors.boardLineStrong : colors.boardLine,
    );
  }

  return Material(
    color: marked
        ? Color.lerp(_land(colors, country), colors.highlight, .55)
        : _land(colors, country),
    child: InkWell(
      key: ValueKey('map-boundaries-cell-$i'),
      onTap: capital ? null : onTap,
      child: AspectRatio(
        aspectRatio: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: edge(i < side ? null : i - side),
              left: edge(i % side == 0 ? null : i - 1),
              right: edge(i % side == side - 1 ? null : i + 1),
              bottom: edge(i >= map.cells.length - side ? null : i + side),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, bounds) {
              final width = bounds.biggest.shortestSide;
              final label = country < 0 ? '·' : _mapLetter(country);
              return Center(
                child: capital
                    ? Container(
                        key: ValueKey('map-capital-$i'),
                        width: width * .76,
                        height: width * .76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.cell,
                          border: Border.all(color: colors.boardLineStrong),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.star_rounded,
                              size: width * .30,
                              color: colors.inkPlaced,
                            ),
                            Text(
                              label,
                              style: TextStyle(
                                height: 1,
                                fontSize: width * .28,
                                color: colors.onCell,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Text(
                        label,
                        style: TextStyle(
                          color: country < 0 ? colors.notesInk : colors.onCell,
                          fontSize: width * .34,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              );
            },
          ),
        ),
      ),
    ),
  );
}

String _mapLetter(int country) => String.fromCharCode(65 + country);

Widget _fitMap(Widget field) => FittedBox(
  fit: BoxFit.scaleDown,
  child: SizedBox(width: 330, child: field),
);

NativeSpatialLesson mapBoundariesLesson(bool inland) {
  BoundaryMap sample() =>
      inland ? BoundaryMap.inlandMap() : BoundaryMap.levels().first;
  final before = sample();
  final after = sample()..label(1, 0);
  return NativeSpatialLesson([
    (
      explanation: inland
          ? L.t('diogenTeachMapInland')
          : L.t('diogenTeachMapEdge'),
      field: (_, _) =>
          _fitMap(_BoundaryBoard(map: before, marked: inland ? {12} : {0, 1})),
    ),
    (
      explanation: L.t('diogenTeachMapExtend'),
      field: (_, _) => _fitMap(_BoundaryBoard(map: after, marked: {0, 1})),
    ),
  ]);
}

class _BoundaryBoard extends StatelessWidget {
  const _BoundaryBoard({required this.map, this.marked = const {}});
  final BoundaryMap map;
  final Set<int> marked;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            _coastRow(0),
            for (var row = 0; row < map.side; row++) _boardRow(context, row),
            _coastRow(map.cells.length - map.side),
          ],
        ),
      ),
    ),
  );

  Widget _clue(int cell, {required bool vertical}) =>
      Center(child: Text('${map.clue(cell, vertical: vertical)}'));

  TableRow _coastRow(int start) => TableRow(
    children: [
      const SizedBox(height: 36),
      for (var i = 0; i < map.side; i++) _clue(start + i, vertical: true),
      const SizedBox.shrink(),
    ],
  );

  TableRow _boardRow(BuildContext context, int row) {
    final start = row * map.side;
    final colors = GamePlaySurface.boardOf(context);
    return TableRow(
      children: [
        _clue(start, vertical: false),
        for (var i = start; i < start + map.side; i++)
          _mapCell(map, i, colors, marked: marked.contains(i)),
        _clue(start + map.side - 1, vertical: false),
      ],
    );
  }
}
