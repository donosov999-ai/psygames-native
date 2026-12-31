import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/l10n.dart';
import 'logic_model.dart';
import 'logic_pieces.dart';

class _RoadTile extends CustomPainter {
  const _RoadTile(this.colors, this.arms);

  final GameColors colors;
  final List<Offset> arms;

  @override
  void paint(Canvas canvas, Size size) {
    final stamp = size.shortestSide;
    final width = stamp * .34;
    final center = size.center(Offset.zero);
    final asphalt = Color.lerp(colors.onCell, colors.cell, .26)!;
    final paint = Paint()
      ..color = asphalt
      ..strokeWidth = width;
    canvas.drawCircle(center, width / 2, paint);
    for (final d in arms) {
      final length = (d.dx == 0 ? size.height : size.width) / 2;
      canvas.drawLine(center, center + d * (length + .5), paint);
    }
    if (arms.isEmpty) {
      canvas.drawCircle(center, width * .17, Paint()..color = colors.cell);
    }
    final stripe = Paint()
      ..color = colors.cell
      ..strokeWidth = stamp * .024;
    for (final d in arms) {
      canvas.drawLine(
        center + d * (stamp * .20),
        center + d * (stamp * .37),
        stripe,
      );
    }
  }

  @override
  bool shouldRepaint(_RoadTile old) =>
      old.colors != colors ||
      old.arms.length != arms.length ||
      !arms.every(old.arms.contains);
}

String logicSymbol(LogicSymbols symbols, int value) {
  if (value == unentered) return '';
  return switch (symbols) {
    LogicSymbols.letters => value == 0 ? '×' : String.fromCharCode(64 + value),
    LogicSymbols.gaps => value == 0 ? '×' : '$value',
    LogicSymbols.land => value == 0 ? '■' : '·',
    LogicSymbols.clouds || LogicSymbols.shading => value == 1 ? '■' : '·',
    LogicSymbols.ribbons || LogicSymbols.pieces => '',
    LogicSymbols.digits => '$value',
  };
}

class LogicBoardView extends StatelessWidget {
  const LogicBoardView({
    super.key,
    required this.puzzle,
    required this.values,
    required this.selected,
    required this.marks,
    required this.onTap,
    this.showMistakes = false,
    this.showConstraintMistakes = false,
    this.draft,
    this.pencilDraft = false,
    this.streetMap = false,
  });

  final LogicPuzzle puzzle;
  final List<int> values, marks;
  final int selected;
  final ValueChanged<int> onTap;
  final bool showMistakes, showConstraintMistakes, pencilDraft;
  final int? draft;
  final bool streetMap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final roles = GamePlaySurface.boardOf(context);
    final pieces = puzzle is MagicPiecesPuzzle
        ? puzzle as MagicPiecesPuzzle
        : null;
    final layout = pieces?.boardLayout ?? puzzle.layout;
    final regions = pieces?.slots ?? puzzle.regions;
    final centers = layout.cells.map((p) => _point(p, layout.hex)).toList();
    final xMin = centers.map((p) => p.dx).reduce(math.min);
    final xMax = centers.map((p) => p.dx).reduce(math.max);
    final yMin = centers.map((p) => p.dy).reduce(math.min);
    final yMax = centers.map((p) => p.dy).reduce(math.max);
    final edges = puzzle.clues.where((c) => c.kind == LogicClueKind.edge);
    final hexClues = layout.hex
        ? _hexClues(layout, edges)
        : const <LogicPoint, List<(LogicClue, String)>>{};
    final margin = hexClues.isNotEmpty ? 1.57 : (edges.isNotEmpty ? 1.23 : .62);
    final width = xMax - xMin + 2 * margin;
    final height = yMax - yMin + 2 * margin;
    final regionFor = {
      for (final (j, region) in regions.indexed)
        for (final i in region) i: j,
    };
    final badges = {
      for (final c in puzzle.clues)
        if (c.kind == LogicClueKind.center) c.cells.first: c.label,
      ...puzzle.cellLabels,
    };
    return LayoutBuilder(
      builder: (context, size) {
        final unit = math.min(size.maxWidth / width, size.maxHeight / height);
        Offset local(Offset point) =>
            (point + Offset(margin - xMin, margin - yMin)) * unit;
        return Center(
          child: SizedBox(
            width: width * unit,
            height: height * unit,
            child: DecoratedBox(
              decoration: pieces == null
                  ? const BoxDecoration()
                  : BoxDecoration(
                      borderRadius: BorderRadius.circular(unit * .65),
                      gradient: RadialGradient(
                        radius: .88,
                        colors: [
                          Color.lerp(
                            roles.cellAlt,
                            MagicPuzzlePalette.gem(0),
                            .24,
                          )!,
                          Color.lerp(
                            roles.cell,
                            MagicPuzzlePalette.gem(1),
                            .09,
                          )!,
                        ],
                      ),
                    ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var i = 0; i < layout.cells.length; i++)
                    _tile(
                      i: i,
                      layout: layout,
                      center: local(centers[i]),
                      unit: unit,
                      scheme: scheme,
                      roles: roles,
                      regions: regionFor,
                      badge: badges[i],
                      pieces: pieces,
                    ),
                  for (final clue in puzzle.clues)
                    if (clue.kind == LogicClueKind.gap ||
                        (!layout.hex && clue.kind == LogicClueKind.edge))
                      _clue(clue, centers, local, unit, scheme),
                  for (final entry in hexClues.entries)
                    _hexClueTile(
                      entry.value,
                      local(_point(entry.key, true)),
                      unit,
                      scheme,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Positioned _tile({
    required int i,
    required LogicLayout layout,
    required Offset center,
    required double unit,
    required ColorScheme scheme,
    required GameColors roles,
    required Map<int, int> regions,
    required String? badge,
    required MagicPiecesPuzzle? pieces,
  }) {
    final index = pieces == null ? i : i ~/ pieces.shape.length;
    final active = index == selected;
    final pending = active ? draft : null;
    final value = pending ?? values[index];
    final printed = pieces?.digitAt(values, i);
    final number = pieces == null
        ? logicSymbol(puzzle.symbols, value)
        : printed?.toString() ?? '';
    final fixed = puzzle.givens[index] != unentered;
    final shaded =
        (puzzle.symbols == LogicSymbols.land && value == 0) ||
        ((puzzle.symbols == LogicSymbols.clouds ||
                puzzle.symbols == LogicSymbols.shading) &&
            value == 1);
    final ribbon = puzzle.symbols == LogicSymbols.ribbons && value != unentered;
    final land = puzzle.symbols == LogicSymbols.land;
    final sky = puzzle.symbols == LogicSymbols.clouds;
    final region = ribbon ? value : regions[i];
    final gemKind = pieces == null
        ? null
        : value == unentered
        ? 0
        : value;
    final gemStroke = gemKind == null
        ? null
        : MagicPuzzlePalette.stroke(roles, gemKind);
    final planted = pieces != null && value != unentered;
    final conflict =
        pending == null &&
        value != unentered &&
        (showMistakes
            ? value != puzzle.solution[index]
            : showConstraintMistakes
            ? puzzle.localConflict(index, values)
            : (pieces != null || puzzle.symbols == LogicSymbols.shading) &&
                  puzzle.conflicts(index, values));
    final color = conflict
        ? roles.wrongFill
        : gemKind != null
        ? MagicPuzzlePalette.fill(roles, gemKind, placed: planted)
        : streetMap && land
        ? Color.lerp(
            roles.cell,
            value == 0 ? roles.reward : roles.correct,
            value == unentered ? .09 : .23,
          )!
        : sky
        ? Color.lerp(roles.cell, roles.link, shaded ? .33 : .08)!
        : shaded
        ? (land || puzzle.symbols == LogicSymbols.shading
              ? roles.link
              : scheme.inverseSurface)
        : land && value == 1
        ? Color.lerp(roles.cell, roles.correct, .22)!
        : region != null
        ? [
            roles.cell,
            Color.lerp(roles.cell, roles.link, .22)!,
            Color.lerp(roles.cell, roles.highlight, .32)!,
          ][region % 3]
        : fixed
        ? roles.cellAlt
        : roles.cell;
    final ink = pending != null
        ? scheme.onSurfaceVariant
        : conflict
        ? roles.wrongInk
        : gemKind != null
        ? roles.onCell
        : shaded
        ? scheme.onInverseSurface
        : fixed
        ? roles.onCell
        : roles.inkPlaced;
    final p = layout.cells[i];
    const offsets = [(x: 0, y: -1), (x: 1, y: 0), (x: 0, y: 1), (x: -1, y: 0)];
    final lines = [
      for (final d in offsets)
        _edge(
          layout.index[(x: p.x + d.x, y: p.y + d.y)],
          region,
          regions,
          ribbon,
          roles,
          gemStroke: gemStroke,
        ),
    ];
    final markText = marks.isEmpty || value != unentered
        ? ''
        : [
            for (final (j, digit) in puzzle.domain.indexed)
              if ((marks[index] & (1 << j)) != 0)
                logicSymbol(puzzle.symbols, digit),
          ].join(' ');
    final tileSize = Size(unit, layout.hex ? unit * 1.15 : unit);
    final textValue = streetMap && value != unentered
        ? [?badge, L.t(value == 0 ? 'diogenHouse' : 'diogenRoad')].join(', ')
        : badge != null && number.isNotEmpty
        ? '$badge, $number'
        : badge ?? (number.isEmpty ? L.t('puzzleSecondEmpty') : number);
    final cell = Semantics(
      key: Key('diogen-logic-cell-$i'),
      button: true,
      selected: active,
      label: L.f('diogenCell', {
        'row': '${p.y - layout.cells.map((p) => p.y).reduce(math.min) + 1}',
        'col': '${p.x - layout.cells.map((p) => p.x).reduce(math.min) + 1}',
        'value': textValue,
      }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(index),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            gradient: gemKind == null || conflict
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color,
                      Color.lerp(color, roles.cell, planted ? .32 : .20)!,
                    ],
                  ),
            border: layout.hex
                ? null
                : Border(
                    top: lines[0],
                    right: lines[1],
                    bottom: lines[2],
                    left: lines[3],
                  ),
          ),
          child: Stack(
            children: [
              if (streetMap && value == 1)
                Positioned.fill(
                  child: CustomPaint(
                    key: ValueKey('diogen-street-road-$i'),
                    painter: _RoadTile(roles, [
                      for (final direction in offsets)
                        if (layout.index[(
                              x: p.x + direction.x,
                              y: p.y + direction.y,
                            )]
                            case final index? when values[index] == 1)
                          Offset(
                            direction.x.toDouble(),
                            direction.y.toDouble(),
                          ),
                    ]),
                  ),
                ),
              if (pieces != null &&
                  i % pieces.shape.length == 4 &&
                  value == unentered &&
                  number.isEmpty)
                Center(
                  child: ExcludeSemantics(
                    child: Icon(
                      Icons.auto_awesome,
                      size: unit * .55,
                      color: gemStroke?.withValues(alpha: .68),
                    ),
                  ),
                ),
              if (badge != null)
                Positioned(
                  left: unit * .08,
                  top: unit * .045,
                  width: unit * .46,
                  height: unit * .30,
                  child: ExcludeSemantics(
                    child: DecoratedBox(
                      decoration: streetMap
                          ? BoxDecoration(
                              color: roles.cell,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: roles.boardLine),
                            )
                          : const BoxDecoration(),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: streetMap
                            ? Alignment.center
                            : Alignment.topLeft,
                        child: Text(
                          badge,
                          style: TextStyle(
                            fontSize: math.max(8, unit * .27),
                            fontWeight: FontWeight.w800,
                            color: streetMap
                                ? roles.onCell
                                : shaded
                                ? ink
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (streetMap && value == 0)
                Center(
                  child: ExcludeSemantics(
                    child: Icon(
                      key: ValueKey('diogen-street-house-$i'),
                      Icons.home_rounded,
                      size: unit * .68,
                      color: conflict
                          ? roles.wrongInk
                          : StonePuzzlePalette.pitEdge,
                    ),
                  ),
                )
              else if (streetMap && value == 1)
                const SizedBox.shrink()
              else if (sky && value != unentered)
                Center(
                  child: ExcludeSemantics(
                    child: Icon(
                      shaded ? Icons.cloud_rounded : Icons.wb_sunny_outlined,
                      size: unit * (shaded ? .75 : .38),
                      color: conflict
                          ? roles.wrongInk
                          : shaded
                          ? roles.onCell
                          : roles.notesInk,
                    ),
                  ),
                )
              else
                Center(
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: badge == null ? 0 : unit * .21,
                    ),
                    child: ExcludeSemantics(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: unit * .10),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            shaded && !conflict
                                ? ''
                                : (number.isEmpty ? markText : number),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize:
                                  unit *
                                  (markText.isNotEmpty ||
                                          (pending != null && pencilDraft)
                                      ? .21
                                      : .48),
                              color: ink,
                              fontStyle: pending == null
                                  ? null
                                  : FontStyle.italic,
                              fontWeight: fixed
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (active || conflict)
                Positioned.fill(
                  child: IgnorePointer(
                    child: layout.hex
                        ? CustomPaint(
                            painter: _HexOutline(
                              conflict ? scheme.error : roles.selected,
                            ),
                          )
                        : DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: conflict
                                    ? scheme.error
                                    : gemStroke ?? roles.selected,
                                width: 2,
                              ),
                            ),
                          ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return Positioned(
      left: center.dx - tileSize.width / 2,
      top: center.dy - tileSize.height / 2,
      width: tileSize.width,
      height: tileSize.height,
      child: layout.hex
          ? ClipPath(
              clipper: const _Hexagon(),
              child: ColoredBox(
                color: roles.boardLineStrong,
                child: Padding(
                  padding: const EdgeInsets.all(.65),
                  child: ClipPath(clipper: const _Hexagon(), child: cell),
                ),
              ),
            )
          : cell,
    );
  }

  BorderSide _edge(
    int? neighbor,
    int? region,
    Map<int, int> regions,
    bool ribbon,
    GameColors roles, {
    Color? gemStroke,
  }) {
    final peer = neighbor == null
        ? null
        : ribbon
        ? values[neighbor]
        : regions[neighbor];
    final same = region != null && region == peer;
    final outline = neighbor == null || (region != null && !same);
    return BorderSide(
      width: outline ? 1.35 : .65,
      color: outline
          ? gemStroke ?? roles.boardLineStrong
          : gemStroke?.withValues(alpha: .43) ?? roles.boardLine,
    );
  }

  Widget _clue(
    LogicClue clue,
    List<Offset> centers,
    Offset Function(Offset) place,
    double unit,
    ColorScheme scheme,
  ) {
    final gap = clue.kind == LogicClueKind.gap;
    final cells = clue.cells;
    final anchor = centers[clue.end ? cells.last : cells.first];
    final direction = clue.direction;
    final vector = direction == null
        ? Offset.zero
        : _point(direction, false) * (clue.end ? .75 : -.75);
    final point = place(
      gap ? (centers[cells.first] + centers[cells.last]) / 2 : anchor + vector,
    );
    final radius = unit * (gap ? .28 : .39);
    final focused = cells.contains(selected);
    return Positioned(
      left: point.dx - radius,
      top: point.dy - radius,
      width: radius * 2,
      height: radius * 2,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: focused
                ? scheme.tertiaryContainer
                : scheme.surfaceContainerHigh,
            border: Border.all(
              color: focused ? scheme.tertiary : scheme.outlineVariant,
              width: focused ? 1.2 : .6,
            ),
          ),
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: unit * .035),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  clue.label,
                  style: TextStyle(
                    fontSize: math.max(8, unit * (gap ? .24 : .33)),
                    color: focused
                        ? scheme.onTertiaryContainer
                        : scheme.onSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Map<LogicPoint, List<(LogicClue, String)>> _hexClues(
    LogicLayout layout,
    Iterable<LogicClue> clues,
  ) {
    final cells = <LogicPoint, List<(LogicClue, String)>>{};
    for (final clue in clues) {
      final anchor =
          layout.cells[clue.end ? clue.cells.last : clue.cells.first];
      final vector = clue.direction!;
      final sign = clue.end ? -1 : 1;
      final dx = vector.x * sign, dy = vector.y * sign;
      final arrow = switch ((dx, dy)) {
        (1, 0) => '→',
        (-1, 0) => '←',
        (0, 1) => '↘',
        (0, -1) => '↖',
        (-1, 1) => '↙',
        (1, -1) => '↗',
        _ => '',
      };
      final tile = (x: anchor.x - dx, y: anchor.y - dy);
      (cells[tile] ??= []).add((clue, arrow));
    }
    return cells;
  }

  Widget _hexClueTile(
    List<(LogicClue, String)> clues,
    Offset center,
    double unit,
    ColorScheme scheme,
  ) => Positioned(
    left: center.dx - unit / 2,
    top: center.dy - unit * .575,
    width: unit,
    height: unit * 1.15,
    child: IgnorePointer(
      child: ClipPath(
        clipper: const _Hexagon(),
        child: ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: unit * .08),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (clue, arrow) in clues)
                      Text(
                        '$arrow ${clue.label}',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: clue.cells.contains(selected)
                              ? scheme.primary
                              : scheme.onSurface,
                          fontSize: unit * (clues.length > 2 ? .24 : .29),
                          height: 1.12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  static Offset _point(LogicPoint p, bool hex) => hex
      ? Offset(p.x + p.y / 2, p.y * .8660254)
      : Offset(p.x.toDouble(), p.y.toDouble());
}

class _HexOutline extends CustomPainter {
  const _HexOutline(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = const _Hexagon().getClip(size);
    canvas.drawPath(
      outline,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_HexOutline oldDelegate) => oldDelegate.color != color;
}

class _Hexagon extends CustomClipper<Path> {
  const _Hexagon();

  @override
  Path getClip(Size s) => Path()
    ..moveTo(s.width / 2, 0)
    ..lineTo(s.width, s.height / 4)
    ..lineTo(s.width, s.height * .75)
    ..lineTo(s.width / 2, s.height)
    ..lineTo(0, s.height * .75)
    ..lineTo(0, s.height / 4)
    ..close();

  @override
  bool shouldReclip(_Hexagon oldClipper) => false;
}
