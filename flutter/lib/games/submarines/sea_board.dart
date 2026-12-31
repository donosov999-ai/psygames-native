part of 'screen.dart';

/// Render the visible starting position without allocating hidden ships or
/// running the opponent simulation.
class SubmarinesSetupField extends StatelessWidget {
  const SubmarinesSetupField({super.key, required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final rules = subLevelFor(level);
    return Semantics(
      excludeSemantics: true,
      label: '${rules.size}×${rules.size}',
      child: _SeaBoard(
        level: rules,
        sea: Sea(size: rules.size, fleet: rules.fleet, ships: const {}),
        reveal: false,
      ),
    );
  }
}

/// Both boards fit in the small preview window. Fleets and shot marks are
/// samples only; this does not create a match or start a turn.
class SeaDuelSetupField extends StatelessWidget {
  const SeaDuelSetupField({
    super.key,
    required this.opponent,
    required this.level,
  });

  final SeaDuelOpponent opponent;
  final int level;

  @override
  Widget build(BuildContext context) {
    final random = math.Random(735 + opponent.index * 47 + level);
    final target = Sea.random(duelRules.size, duelRules.fleet, random);
    final own = Sea.random(duelRules.size, duelRules.fleet, random);
    final hit = target.ships.values.first.first;
    target.fire(hit.$1, hit.$2);
    final miss = [
      (0, 0), (2, 5), (7, 2), (9, 9),
    ].where((cell) =>
        !target.ships.values.any((ship) => ship.contains(cell))).firstOrNull;
    if (miss != null) target.fire(miss.$1, miss.$2);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          Expanded(child: _SeaBoard(level: duelRules, sea: target, reveal: false, compact: true)),
          const Icon(Icons.swap_horiz_rounded, size: 20),
          Expanded(child: _SeaBoard(level: duelRules, sea: own, reveal: true, compact: true)),
        ],
      ),
    );
  }
}

class _SeaBoard extends StatelessWidget {
  const _SeaBoard({
    required this.level,
    required this.sea,
    required this.reveal,
    this.fire,
    this.onPlaceTap,
    this.onMoveShip,
    this.selectedShip,
    this.compact = false,
  });

  final SubLevel level;
  final Sea sea;
  final bool reveal;
  final void Function(int, int)? fire;
  final ValueChanged<Cell>? onPlaceTap;
  final void Function(Cell, Cell)? onMoveShip;
  final String? selectedShip;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = _SeaPaletteSource.of(context);
    final sunkCells = {for (final id in sea.sunk) ...sea.ships[id]!};
    final fleet = level.fleet;
    return LayoutBuilder(
      builder: (context, limits) {
        final inset = compact ? 0.0 : 6.0;
        // По флоту сверяются всю партию: корабль не мельче 32 (GAME_STANDARDS, правило 23).
        final deck = _tallyDeck(fleet, limits.maxWidth - 2 * inset);
        final lines = _tallyLines(fleet, deck, limits.maxWidth - 2 * inset);
        final fleetHeight = compact ? 0.0 : lines * 32.0 + (lines - 1) * 6 + 8;
        final side = math.max(
          0.0,
          math.min(
            limits.maxWidth - 2 * inset,
            limits.maxHeight - fleetHeight - 2 * inset,
          ),
        );
        if (side <= 0) return const SizedBox.shrink();
        final step = side / sea.size;
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                key: const ValueKey('sub-board'),
                dimension: side,
                child: _ShipDragSurface(
                  step: step,
                  onMove: onMoveShip,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _SeaPainter(sea.size, palette),
                          ),
                        ),
                        // Never lay out a hidden ship. Only hits already made are visible before it sinks.
                        for (final MapEntry(key: id, value: cells)
                            in sea.ships.entries)
                          if (reveal || sea.sunk.contains(id))
                            _shipOnBoard(
                              id,
                              cells,
                              step,
                              palette,
                              sea.sunk.contains(id),
                            ),
                        for (var r = 0; r < sea.size; r++)
                          for (var c = 0; c < sea.size; c++)
                            Positioned(
                              left: c * step,
                              top: r * step,
                              width: step,
                              height: step,
                              child: _cell(
                                r,
                                c,
                                palette,
                                sunk: sunkCells.contains((r, c)),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!compact) const SizedBox(height: 8),
              if (!compact)
                SizedBox(
                  height: fleetHeight - 8,
                  width: side,
                  key: const ValueKey('sub-fleet'),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final ship in fleet)
                        Semantics(
                          label:
                              '${L.t('subFleet')} · ${ship.length}${sea.sunk.contains(ship.name) ? ' · ${L.t('subSunk')}' : ''}',
                          child: SizedBox(
                            width: ship.length * deck,
                            height: 32,
                            child: CustomPaint(
                              painter: _HullPainter(
                                palette,
                                // The tally uses faded silhouettes for already-sunk ships.
                                sunk: sea.sunk.contains(ship.name),
                                tally: true,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// Палуба в счётчике флота. Флот не помещается в строку — строк две, а корабли крупные.
  static double _tallyDeck(List<ShipSpec> fleet, double width) {
    final decks = fleet.fold(0, (sum, ship) => sum + ship.length);
    final fit = (width - 8 * (fleet.length - 1)) / decks;
    return fit < 16 ? 24 : math.min(fit, 24.0);
  }

  static int _tallyLines(List<ShipSpec> fleet, double deck, double width) {
    var lines = 1;
    var used = 0.0;
    for (final ship in fleet) {
      final next = ship.length * deck;
      if (used > 0 && used + 8 + next > width + .01) {
        lines++;
        used = next;
      } else {
        used += (used > 0 ? 8 : 0) + next;
      }
    }
    return lines;
  }

  Widget _cell(int r, int c, _SeaPalette palette, {required bool sunk}) {
    final shot = sea.shots[(r, c)];
    final canFire = fire != null && !reveal && shot == null;
    final canPlace = onPlaceTap != null;
    final state = sunk
        ? L.t('subSunk')
        : (shot == true
              ? L.t('subHit')
              : (shot == false ? L.t('subMiss') : ''));
    return Semantics(
      button: canFire || canPlace,
      label: '${r + 1}, ${c + 1}${state.isEmpty ? '' : ' · $state'}',
      child: GestureDetector(
        key: ValueKey('sub-cell-$r-$c'),
        behavior: canFire || canPlace
            ? HitTestBehavior.opaque
            : HitTestBehavior.translucent,
        onTap: canFire
            ? () => fire!(r, c)
            : canPlace
            ? () => onPlaceTap!((r, c))
            : null,
        child: CustomPaint(
          key: shot == null || sunk
              ? null
              : ValueKey('sub-${shot ? 'hit' : 'miss'}-$r-$c'),
          painter: shot == null || sunk ? null : _ShotPainter(shot, palette),
        ),
      ),
    );
  }

  Widget _shipOnBoard(
    String id,
    List<Cell> cells,
    double step,
    _SeaPalette palette,
    bool sunk,
  ) {
    final (row, col) = cells.first;
    final horizontal = row == cells.last.$1;
    return Positioned(
      left: col * step,
      top: row * step,
      width: step * (horizontal ? cells.length : 1),
      height: step * (horizontal ? 1 : cells.length),
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: id == selectedShip
                ? Border.all(color: palette.foam, width: 2)
                : null,
            borderRadius: BorderRadius.circular(6),
          ),
          child: CustomPaint(
            key: ValueKey('sub-ship-$id'),
            painter: _HullPainter(palette, vertical: !horizontal, sunk: sunk),
          ),
        ),
      ),
    );
  }
}

// Maritime artwork only; effects and rim take their semantic colours from the shared shell.
typedef _SeaPalette = ({
  Color shallow,
  Color deep,
  Color foam,
  Color rim,
  Color hit,
  Color hull,
  Color deck,
  Color revealed,
});

abstract final class _SeaPaletteSource {
  static _SeaPalette of(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final colors = GameColors.of(context);
    return (
      shallow: dark ? const Color(0xFF1A566D) : const Color(0xFF246D83),
      deep: dark ? const Color(0xFF071F3A) : const Color(0xFF123751),
      // The sea stays blue in both themes. Contrast is against water, not
      // against the shell's accent (whose foreground may be dark).
      foam: Colors.white,
      rim: colors.boardLineStrong,
      hit: Color.lerp(colors.wrong, const Color(0xFFFF765E), 0.6)!,
      hull: const Color(0xFF183043),
      deck: const Color(0xFFC4E2EA),
      revealed: colors.reward,
    );
  }
}

class _SeaPainter extends CustomPainter {
  const _SeaPainter(this.cells, this.colors);
  final int cells;
  final _SeaPalette colors;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.shallow, colors.deep],
        ).createShader(bounds),
    );
    final ripple = Paint()
      ..color = colors.foam.withValues(alpha: 0.13)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 9; i++) {
      final y = size.height * (0.09 + i * 0.105);
      final x = size.width * (i.isEven ? 0.01 : 0.22);
      canvas.drawPath(
        Path()
          ..moveTo(x, y + size.height * 0.025)
          ..cubicTo(
            size.width * 0.38,
            y - size.height * 0.15,
            size.width * 0.68,
            y + size.height * 0.13,
            size.width,
            y - size.height * 0.03,
          ),
        ripple,
      );
    }
    final grid = Paint()
      ..color = colors.foam.withValues(alpha: 0.38)
      ..strokeWidth = 0.9;
    for (var i = 1; i < cells; i++) {
      final x = size.width * i / cells, y = size.height * i / cells;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds.deflate(0.8), const Radius.circular(11)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Color.lerp(
          colors.foam,
          colors.rim,
          0.25,
        )!.withValues(alpha: 0.78),
    );
  }

  @override
  bool shouldRepaint(_SeaPainter oldDelegate) =>
      oldDelegate.cells != cells || oldDelegate.colors != colors;
}

class _HullPainter extends CustomPainter {
  const _HullPainter(
    this.colors, {
    this.vertical = false,
    required this.sunk,
    this.tally = false,
  });
  final _SeaPalette colors;
  final bool vertical;
  final bool sunk;
  final bool tally;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    if (vertical) {
      canvas.translate(size.width, 0);
      canvas.rotate(math.pi / 2);
    }
    final long = vertical ? size.height : size.width;
    final short = vertical ? size.width : size.height;
    final cap = math.min(short * 0.11, 4.0);
    final end = long - cap;
    final middle = short / 2;
    final beam = math.min(short * 0.7, end * 0.45) / 2;
    final bow = math.min(beam * 1.55, long * 0.25);
    final tail = cap + bow * 0.45;
    final path = Path()
      ..moveTo(cap, middle - beam * 0.64)
      ..lineTo(tail, middle - beam)
      ..lineTo(end - bow, middle - beam)
      ..quadraticBezierTo(end - bow * 0.23, middle - beam * 0.6, end, middle)
      ..quadraticBezierTo(
        end - bow * 0.23,
        middle + beam * 0.6,
        end - bow,
        middle + beam,
      )
      ..lineTo(tail, middle + beam)
      ..lineTo(cap, middle + beam * 0.64)
      ..close();
    final frame = tally
        ? colors.deck.withValues(alpha: sunk ? 0.40 : 1)
        : (sunk ? colors.deck : colors.revealed);
    final deck = tally && sunk
        ? colors.deck.withValues(alpha: 0.38)
        : colors.deck;
    canvas.drawPath(
      path,
      Paint()
        ..color = tally && sunk
            ? colors.hull.withValues(alpha: 0.36)
            : colors.hull,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = tally ? 0.9 : 1.5
        ..color = frame,
    );
    final cabinWidth = math.min((end - tail) * 0.33, beam * 2.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          width: cabinWidth,
          height: beam * 0.94,
          center: Offset(long * 0.45, middle),
        ),
        Radius.circular(beam * 0.19),
      ),
      Paint()..color = deck,
    );
    if (!tally) {
      canvas.drawCircle(
        Offset(end - bow * 1.25, middle),
        beam * 0.30,
        Paint()..color = deck,
      );
      canvas.drawLine(
        Offset(tail + beam * 0.45, middle),
        Offset(tail + beam, middle),
        Paint()
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round
          ..color = deck,
      );
    } else if (sunk) {
      canvas.drawLine(
        Offset(cap, middle + beam),
        Offset(end, middle - beam),
        Paint()
          ..color = colors.hit
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HullPainter oldDelegate) =>
      oldDelegate.colors != colors ||
      oldDelegate.sunk != sunk ||
      oldDelegate.vertical != vertical ||
      oldDelegate.tally != tally;
}

class _ShotPainter extends CustomPainter {
  const _ShotPainter(this.hit, this.colors);
  final bool hit;
  final _SeaPalette colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final scale = math.min(size.width, size.height);
    if (hit) {
      final a = scale * 0.16;
      final stroke = Paint()
        ..color = colors.hit
        ..strokeWidth = math.max(1.6, scale * 0.075)
        ..strokeCap = StrokeCap.round;
      canvas.drawCircle(
        center,
        scale * 0.28,
        Paint()..color = colors.deep.withValues(alpha: 0.86),
      );
      canvas.drawLine(center.translate(-a, -a), center.translate(a, a), stroke);
      canvas.drawLine(center.translate(a, -a), center.translate(-a, a), stroke);
    } else {
      canvas.drawCircle(
        center,
        scale * 0.15,
        Paint()
          ..color = colors.foam.withValues(alpha: 0.92)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
      canvas.drawCircle(center, scale * 0.05, Paint()..color = colors.foam);
    }
  }

  @override
  bool shouldRepaint(_ShotPainter oldDelegate) =>
      oldDelegate.hit != hit || oldDelegate.colors != colors;
}
