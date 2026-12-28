import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/l10n.dart';
import 'shikaku.dart';

class ShikakuBoardView extends StatefulWidget {
  const ShikakuBoardView({
    super.key,
    required this.round,
    this.erase = false,
    this.showCaption = true,
    this.onMove,
  });

  final ShikakuRound round;
  final bool erase, showCaption;
  final void Function(ShikakuRect rect, bool erase)? onMove;

  @override
  State<ShikakuBoardView> createState() => _ShikakuBoardViewState();
}

class _ShikakuBoardViewState extends State<ShikakuBoardView> {
  int? _pointer;
  ({int x, int y})? _start;
  ShikakuRect? _preview;
  ShikakuIssue? _issue;
  bool _erasing = false;

  ShikakuPuzzle get _puzzle => widget.round.puzzle;

  ({int x, int y})? _cell(Offset offset, double unit) {
    final x = (offset.dx / unit).floor();
    final y = (offset.dy / unit).floor();
    return x >= 0 && y >= 0 && x < _puzzle.width && y < _puzzle.height
        ? (x: x, y: y)
        : null;
  }

  void _down(PointerDownEvent event, double unit) {
    if (_pointer != null || widget.onMove == null) return;
    final cell = _cell(event.localPosition, unit);
    if (cell == null) return;
    final rect = ShikakuRect.between(cell, cell);
    setState(() {
      _preview = rect;
      if (!_puzzle.contains(cell.x, cell.y)) {
        _issue = ShikakuIssue.cutout;
        return;
      }
      _pointer = event.pointer;
      _start = cell;
      _erasing = widget.erase;
      _issue = null;
    });
  }

  ShikakuIssue? _check(ShikakuRect rect, {required bool outside}) => outside
      ? ShikakuIssue.cutout
      : _puzzle.issue(rect, widget.round.regions, erase: _erasing);

  void _move(PointerMoveEvent event, double unit) {
    if (_pointer != event.pointer) return;
    final cell = _cell(event.localPosition, unit);
    final rect = cell == null ? _preview! : ShikakuRect.between(_start!, cell);
    final issue = _check(rect, outside: cell == null);
    setState(() {
      _preview = rect;
      _issue = issue == ShikakuIssue.clue ? null : issue;
    });
  }

  void _up(PointerUpEvent event, double unit) {
    if (_pointer != event.pointer) return;
    final cell = _cell(event.localPosition, unit);
    final rect = cell == null ? _preview! : ShikakuRect.between(_start!, cell);
    final issue = _check(rect, outside: cell == null);
    setState(() {
      _pointer = null;
      _start = null;
      _preview = issue == null ? null : rect;
      _issue = issue;
    });
    if (issue == null) widget.onMove?.call(rect, _erasing);
  }

  void _cancel(int pointer) {
    if (_pointer != pointer) return;
    setState(() {
      _pointer = null;
      _start = null;
      _preview = null;
      _issue = null;
    });
  }

  @override
  void didUpdateWidget(ShikakuBoardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.round != widget.round ||
        widget.onMove == null ||
        oldWidget.erase != widget.erase) {
      _pointer = null;
      _start = null;
      _preview = null;
      _issue = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final roles = GameColors.of(context);
    final preview = _preview;
    final count = preview
        ?.indices(_puzzle.width)
        .where((cell) => !_puzzle.cutouts.contains(cell))
        .length;
    final caption = switch (_issue) {
      ShikakuIssue.cutout => L.t('shikakuCutout'),
      ShikakuIssue.overlap => L.t('shikakuOverlap'),
      ShikakuIssue.clue => L.t('a11yWrong'),
      null => widget.erase ? L.t('puzzleSecondErase') : '',
    };
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (_, bounds) {
              final unit = math.min(
                (bounds.maxWidth - 12) / _puzzle.width,
                (bounds.maxHeight - 12) / _puzzle.height,
              );
              if (unit <= 0) return const SizedBox.shrink();
              final size = Size(unit * _puzzle.width, unit * _puzzle.height);
              return Center(
                child: Listener(
                  key: const Key('shikaku-board'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => _down(e, unit),
                  onPointerMove: (e) => _move(e, unit),
                  onPointerUp: (e) => _up(e, unit),
                  onPointerCancel: (e) => _cancel(e.pointer),
                  child: RepaintBoundary(
                    key: const Key('shikaku-field-paint'),
                    child: CustomPaint(
                      size: size,
                      painter: _ShikakuPainter(
                        puzzle: _puzzle,
                        regions: widget.round.regions,
                        roles: roles,
                        dark: Theme.of(context).brightness == Brightness.dark,
                        preview: preview,
                        invalid: _issue != null,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (widget.showCaption)
          SizedBox(
            height: 40,
            child: Center(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  [
                    if (count != null) L.f('shikakuArea', {'n': '$count'}),
                    if (caption.isNotEmpty) caption,
                  ].join(' · '),
                  key: const Key('shikaku-preview-count'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: _issue == null ? null : roles.wrong),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Give adjacent regions different saturated fills against either board theme.
List<Color> shikakuRegionFills(
  List<ShikakuRect> regions,
  Color paper, {
  required bool dark,
}) {
  final picked = <int>[];
  for (final (index, region) in regions.indexed) {
    final taken = {
      for (var i = 0; i < index; i++)
        if (regions[i].touches(region)) picked[i],
    };
    picked.add(
      Iterable.generate(
        RegionMarkPalette.distinct.length,
        (i) => (index + i) % RegionMarkPalette.distinct.length,
      ).firstWhere(
        (colour) => !taken.contains(colour),
        orElse: () => index % RegionMarkPalette.distinct.length,
      ),
    );
  }
  return [
    for (final colour in picked)
      Color.lerp(paper, RegionMarkPalette.distinct[colour], dark ? .87 : .93)!,
  ];
}

/// Black or white, whichever maximizes contrast on the final fill.
Color shikakuRegionInk(Color fill) =>
    fill.computeLuminance() >= .179 ? Colors.black : Colors.white;

class _ShikakuPainter extends CustomPainter {
  const _ShikakuPainter({
    required this.puzzle,
    required this.regions,
    required this.roles,
    required this.dark,
    required this.preview,
    required this.invalid,
  });

  final ShikakuPuzzle puzzle;
  final List<ShikakuRect> regions;
  final GameColors roles;
  final bool dark, invalid;
  final ShikakuRect? preview;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / puzzle.width;
    final fill = Paint();
    final thin = Paint()
      ..color = roles.boardLine
      ..strokeWidth = 1;
    final edge = Paint()
      ..color = roles.boardLineStrong
      ..strokeWidth = 2.2;
    Rect area(ShikakuRect r) => Rect.fromLTRB(
      r.left * unit,
      r.top * unit,
      (r.right + 1) * unit,
      (r.bottom + 1) * unit,
    );
    Rect cell(int x, int y) => Rect.fromLTWH(x * unit, y * unit, unit, unit);

    for (final index in puzzle.cells) {
      canvas.drawRect(
        cell(index % puzzle.width, index ~/ puzzle.width),
        fill..color = roles.cell,
      );
    }
    final fills = shikakuRegionFills(regions, roles.cell, dark: dark);
    final printedOn = {
      for (final (i, region) in regions.indexed)
        for (final cell in region.indices(puzzle.width)) cell: fills[i],
    };
    for (final (i, region) in regions.indexed) {
      canvas.drawRect(area(region), fill..color = fills[i]);
    }
    final selected = preview;
    if (selected != null) {
      for (final index in selected.indices(puzzle.width)) {
        final box = cell(index % puzzle.width, index ~/ puzzle.width);
        if (puzzle.cutouts.contains(index)) {
          final mark = box.deflate(unit * .30);
          final cross = Paint()
            ..color = roles.wrong
            ..strokeWidth = 2.5;
          canvas.drawLine(mark.topLeft, mark.bottomRight, cross);
          canvas.drawLine(mark.topRight, mark.bottomLeft, cross);
        } else {
          canvas.drawRect(
            box,
            fill
              ..color = (invalid ? roles.wrong : roles.selected).withValues(
                alpha: .18,
              ),
          );
        }
      }
    }
    for (final index in puzzle.cells) {
      final x = index % puzzle.width, y = index ~/ puzzle.width;
      final box = cell(x, y);
      canvas.drawLine(
        box.topLeft,
        box.topRight,
        puzzle.contains(x, y - 1) ? thin : edge,
      );
      canvas.drawLine(
        box.topLeft,
        box.bottomLeft,
        puzzle.contains(x - 1, y) ? thin : edge,
      );
      if (!puzzle.contains(x + 1, y)) {
        canvas.drawLine(box.topRight, box.bottomRight, edge);
      }
      if (!puzzle.contains(x, y + 1)) {
        canvas.drawLine(box.bottomLeft, box.bottomRight, edge);
      }
    }
    final strong = Paint()
      ..color = roles.boardLineStrong
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke;
    for (final region in regions) {
      canvas.drawRect(area(region).deflate(1.2), strong);
    }
    if (selected != null) {
      canvas.drawRect(
        area(selected).deflate(1.5),
        strong
          ..color = invalid ? roles.wrong : roles.selected
          ..strokeWidth = 3,
      );
    }
    for (final MapEntry(key: index, value: clue) in puzzle.clues.entries) {
      final centre = cell(index % puzzle.width, index ~/ puzzle.width).center;
      final fill = printedOn[index];
      final text = TextPainter(
        text: TextSpan(
          text: '$clue',
          style: TextStyle(
            fontSize: unit * .49,
            fontWeight: FontWeight.w800,
            color: fill == null ? roles.onCell : shikakuRegionInk(fill),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, centre - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_ShikakuPainter old) =>
      old.puzzle != puzzle ||
      old.regions != regions ||
      old.roles != roles ||
      old.dark != dark ||
      old.preview != preview ||
      old.invalid != invalid;
}
