part of 'screen.dart';

/// ПОЛЯ ШЕСТНАДЦАТИ ИГР-СХЕМ. Правила лежат в `archive_models.dart` и не менялись: здесь только рисунок и то,
/// где у него кнопки. Ответом служит сам предмет: узел, ящик, лампа, постройка, ряд фигур.
///
/// Лист шириной [_sheet] целиком вписывается в поле: ничего не прокручивается и не прыгает между ходами.
class _ArchiveField extends StatelessWidget {
  const _ArchiveField({
    required this.puzzle,
    required this.move,
    required this.rejected,
    required this.onPick,
    required this.playing,
  });

  final ArchivePuzzle puzzle;
  final WorkshopMove move;
  final int? rejected;
  final ValueChanged<int>? onPick;
  final bool playing;

  static const _sheet = 344.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    child: Center(
      child: FittedBox(
        child: SizedBox(
          width: _sheet,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 14,
            children: _parts(GamePlaySurface.boardOf(context)),
          ),
        ),
      ),
    ),
  );

  List<int> get _cells => move.cells;

  List<Widget> _parts(GameColors roles) => switch (puzzle) {
    final TileLanguage p => [
      _graph(
        roles,
        count: p.arrows.length,
        edges: [
          for (final (i, next) in p.arrows.indexed)
            for (final to in next) (i, to),
        ],
        node: (i) => _shape(p.labels?[i] ?? i, 52),
        flag: p.start,
        goal: p.end,
      ),
      ..._rows(roles, p.patterns),
    ],
    final BalloonFrame p => _balloons(roles, p),
    final BrickTransfer p => _bricks(roles, p),
    final ZoneSearch p => _zones(roles, p),
    final RingSupplies p => _supplies(roles, p),
    final LogicLamps p => _lamps(roles, p),
    final TokenTransitions p => _tokens(roles, p),
    final SeparatingLine p => [
      SizedBox.square(
        dimension: 300,
        child: Stack(
          children: [
            for (var y = 0; y < 6; y++)
              for (var x = 0; x < 6; x++)
                Positioned(
                  left: x * 50,
                  top: y * 50,
                  width: 50,
                  height: 50,
                  child: Center(
                    child: (x, y) == p.probe
                        ? const PuzzleSlot(
                            width: 44,
                            height: 44,
                            round: true,
                            active: true,
                            child: Text(
                              '?',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        : p.first.contains((x, y))
                        ? _shape(0, 42)
                        : p.second.contains((x, y))
                        ? _shape(1, 42)
                        : Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: roles.onCell.withValues(alpha: .35),
                            ),
                          ),
                  ),
                ),
          ],
        ),
      ),
      _keys(roles, [
        _shape(0, 44),
        _shape(1, 44),
        const Text('?', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
      ]),
    ],
    final BuildingOrder p => [
      Row(
        spacing: 10,
        children: [
          for (final (i, rows) in p.buildings.indexed)
            Expanded(
              child: _press(
                roles,
                i,
                PuzzlePlate(
                  padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
                  child: Column(
                    spacing: 8,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 150,
                        child: CustomPaint(painter: _BuildingPainter(rows, roles)),
                      ),
                      Text(
                        pieceLetter(i),
                        style: TextStyle(
                          color: roles.onCell,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ],
    final FlowerCopy p => _flowers(roles, p),
    final KeyPaths p => [
      _graph(
        roles,
        count: p.next.length,
        edges: [
          for (final (i, to) in p.next.indexed)
            if (to >= 0) (i, to),
        ],
        flag: p.goal,
        node: (i) => _press(
          roles,
          i,
          radius: 26,
          PuzzlePiece(
            hue: i,
            text: pieceLetter(i),
            width: 52,
            height: 52,
            round: true,
            ring: _cells[i] == 1,
            ghost: _cells[i] != 1,
          ),
        ),
      ),
      _done(roles, p.next.length),
    ],
    final PyramidPaths p => _pyramid(roles, p),
    final PartTransform p => _transform(roles, p),
    final RouteRead p => [
      _graph(
        roles,
        count: p.next.length,
        edges: [
          for (final (i, to) in p.next.indexed)
            if (to >= 0) (i, to),
        ],
        flag: p.start,
        goal: p.next.indexOf(-1),
        node: (i) => p.objects[i] < 0
            ? const PuzzleSlot(width: 40, height: 40, round: true)
            : _shape(p.objects[i], 50),
      ),
      ..._rows(roles, p.options),
    ],
    final TraceLayers p => _layers(roles, p),
    final TreeGrowth p => [
      SizedBox(
        width: _sheet,
        height: 250,
        child: CustomPaint(painter: _GrowthPainter(p, roles)),
      ),
      _keys(roles, [
        for (final days in p.estimates)
          Text(
            '$days',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
      ]),
    ],
    _ => const [],
  };

  // ─── общее ────────────────────────────────────────────────────────────────────────────────────

  Widget _press(
    GameColors roles,
    int action,
    Widget child, {
    double radius = 14,
    String? label,
  }) => Semantics(
    button: true,
    enabled: onPick != null,
    label: label ?? puzzle.buttons[action],
    excludeSemantics: true,
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: rejected == action
            ? Border.all(color: roles.wrong, width: 4)
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: playing ? ValueKey('workshop-action-$action') : null,
          borderRadius: BorderRadius.circular(radius),
          onTap: onPick == null ? null : () => onPick!(action),
          child: child,
        ),
      ),
    ),
  );

  Widget _shape(int kind, double size, {bool ghost = false, bool ring = false}) =>
      PuzzlePiece(
        hue: kind,
        width: size,
        height: size,
        round: true,
        ghost: ghost,
        ring: ring,
        child: CustomPaint(
          size: Size.square(size * .5),
          painter: _ShapePainter(
            kind,
            ghost ? PieceHues.of(kind) : PieceHues.ink,
          ),
        ),
      );

  Widget _keys(GameColors roles, List<Widget> faces) => Row(
    spacing: 10,
    children: [
      for (final (i, face) in faces.indexed)
        Expanded(
          child: _press(
            roles,
            i,
            PuzzlePlate(
              child: SizedBox(height: 46, child: Center(child: face)),
            ),
          ),
        ),
    ],
  );

  /// «Готово»: проверить отмеченное.
  Widget _done(GameColors roles, int action) => _press(
    roles,
    action,
    const PuzzleKeyFace(icon: Icons.check_rounded, hue: 2),
  );

  List<Widget> _rows(GameColors roles, List<List<int>> options) => [
    for (final (i, row) in options.indexed)
      _press(
        roles,
        i,
        PuzzlePlate(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 3,
            children: [
              for (final (n, kind) in row.indexed) ...[
                if (n > 0) const Icon(Icons.arrow_forward_rounded, size: 16),
                _shape(kind, 38),
              ],
            ],
          ),
        ),
      ),
  ];

  /// Узлы по кругу и стрелки между ними. Флажок — начало, мишень — конец.
  Widget _graph(
    GameColors roles, {
    required int count,
    required List<(int, int)> edges,
    required Widget Function(int) node,
    int? flag,
    int? goal,
  }) {
    const box = Size(_sheet, 268);
    final points = [
      for (var i = 0; i < count; i++)
        Offset(
          box.width / 2 + 128 * math.sin(i * 2 * math.pi / count),
          box.height / 2 - 98 * math.cos(i * 2 * math.pi / count),
        ),
    ];
    return SizedBox.fromSize(
      size: box,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _ArrowsPainter(points, edges, roles.onCell),
            ),
          ),
          for (final (i, at) in points.indexed) ...[
            Positioned(
              left: at.dx - 32,
              top: at.dy - 32,
              width: 64,
              height: 64,
              child: Center(child: node(i)),
            ),
            if (i == flag || i == goal)
              Positioned(
                left: at.dx + (at.dx < box.width / 2 - 4 ? -46 : 18),
                top: at.dy - 40,
                child: Icon(
                  i == goal ? Icons.adjust_rounded : Icons.flag_rounded,
                  size: 30,
                  color: i == goal ? roles.correct : roles.selected,
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ─── воздушные трубки ─────────────────────────────────────────────────────────────────────────

  Widget _airGrid(GameColors roles, BalloonFrame p, List<int> lengths, double cell) {
    final owner = <int, int>{
      for (final (i, length) in lengths.indexed)
        for (final at in p.squares(i, length)) at: i,
    };
    return Column(
      children: [
        for (var y = 0; y < p.side; y++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var x = 0; x < p.side; x++)
                Padding(
                  padding: const EdgeInsets.all(1),
                  child: owner[y * p.side + x] == null
                      ? PuzzleSlot(width: cell - 2, height: cell - 2)
                      : PuzzlePiece(
                          hue: owner[y * p.side + x]!,
                          width: cell - 2,
                          height: cell - 2,
                        ),
                ),
            ],
          ),
      ],
    );
  }

  List<Widget> _balloons(GameColors roles, BalloonFrame p) {
    final cell = _sheet / (p.side + 2);
    return [
      PuzzleCaption(L.t('workshopTarget'), icon: Icons.flag_rounded),
      _airGrid(roles, p, p.target, 24),
      SizedBox.square(
        dimension: _sheet,
        child: Stack(
          children: [
            Positioned(
              left: cell,
              top: cell,
              child: _airGrid(roles, p, _cells, cell),
            ),
            for (final (i, stem) in p.stems.indexed)
              Positioned(
                left: (stem.x + 1 - stem.dx) * cell,
                top: (stem.y + 1 - stem.dy) * cell,
                width: cell,
                height: cell,
                child: Center(
                  child: _press(
                    roles,
                    i,
                    radius: cell / 2,
                    PuzzlePiece(
                      hue: i,
                      width: cell - 4,
                      height: cell - 4,
                      round: true,
                      ring: _cells[i] > 0,
                      icon: stem.dx == 1
                          ? Icons.arrow_forward_rounded
                          : stem.dx == -1
                          ? Icons.arrow_back_rounded
                          : stem.dy == 1
                          ? Icons.arrow_downward_rounded
                          : Icons.arrow_upward_rounded,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  // ─── кирпичи ──────────────────────────────────────────────────────────────────────────────────

  Widget _wall(
    GameColors roles,
    BrickTransfer p,
    List<List<int>> bricks,
    List<int> heights, {
    required bool outline,
  }) {
    const width = 88.0, height = 38.0;
    final rows = [
      for (final stack in bricks) stack.length,
    ].reduce(math.max);
    return SizedBox(
      width: width * (p.columns + .5),
      height: rows * height,
      child: Stack(
        children: [
          for (final (column, stack) in bricks.indexed)
            for (final (row, kind) in stack.indexed)
              if (row < heights[column] || outline)
                Positioned(
                  left: (column + (row.isOdd ? .5 : 0)) * width + 1,
                  top: (rows - 1 - row) * height + 1,
                  child: PuzzlePiece(
                    hue: kind,
                    width: width - 2,
                    height: height - 2,
                    ghost: row >= heights[column],
                    child: CustomPaint(
                      size: const Size.square(18),
                      painter: _ShapePainter(
                        kind,
                        row >= heights[column]
                            ? PieceHues.of(kind)
                            : PieceHues.ink,
                      ),
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  List<Widget> _bricks(GameColors roles, BrickTransfer p) {
    final left = _cells.take(p.columns).toList();
    final built = _cells.skip(p.columns).toList();
    return [
      _wall(roles, p, p.from, left, outline: false),
      const Icon(Icons.keyboard_double_arrow_down_rounded, size: 30),
      _wall(roles, p, p.destination, built, outline: true),
      Row(
        spacing: 8,
        children: [
          for (var goal = 0; goal < p.columns; goal++)
            Expanded(
              child: PuzzlePlate(
                padding: const EdgeInsets.all(4),
                child: Column(
                  spacing: 4,
                  children: [
                    Text(
                      '↓ ${goal + 1}',
                      style: TextStyle(
                        color: roles.onCell,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (var source = 0; source < p.columns; source++)
                          _press(
                            roles,
                            source * p.columns + goal,
                            radius: 8,
                            left[source] == 0
                                ? const PuzzleSlot(width: 32, height: 46)
                                : PuzzlePiece(
                                    hue: p.from[source][left[source] - 1],
                                    width: 32,
                                    height: 46,
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        CustomPaint(
                                          size: const Size.square(15),
                                          painter: _ShapePainter(
                                            p.from[source][left[source] - 1],
                                            PieceHues.ink,
                                          ),
                                        ),
                                        Text(
                                          '${source + 1}',
                                          style: const TextStyle(
                                            color: PieceHues.ink,
                                            fontSize: 13,
                                            height: 1,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ];
  }

  // ─── поиск по областям ────────────────────────────────────────────────────────────────────────

  List<Widget> _zones(GameColors roles, ZoneSearch p) {
    final [possible, picked, queries, reply] = _cells;
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 16,
        children: [
          PuzzleProgress(queries, p.minimum, icon: Icons.search_rounded),
          Icon(
            reply == 1 ? Icons.add_circle : Icons.remove_circle,
            size: 44,
            color: reply < 0
                ? roles.cellAlt
                : reply == 1
                ? roles.correct
                : roles.wrong,
          ),
        ],
      ),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < p.regions; i++)
            _press(
              roles,
              i,
              possible & (1 << i) == 0
                  ? PuzzleSlot(
                      width: 78,
                      height: 68,
                      child: Icon(
                        Icons.close_rounded,
                        color: roles.onCell.withValues(alpha: .3),
                      ),
                    )
                  : PuzzlePiece(
                      hue: 0,
                      text: pieceLetter(i),
                      width: 78,
                      height: 68,
                      ghost: picked & (1 << i) == 0,
                      ring: picked & (1 << i) != 0,
                    ),
            ),
        ],
      ),
      _press(
        roles,
        p.regions,
        const PuzzleKeyFace(icon: Icons.search_rounded, text: '?', hue: 2),
      ),
    ];
  }

  // ─── тайники по краю ──────────────────────────────────────────────────────────────────────────

  List<Widget> _supplies(GameColors roles, RingSupplies p) {
    const box = 330.0;
    Offset at(double turn, double reach) => Offset(
      box / 2 + reach * math.sin(turn),
      box / 2 - reach * math.cos(turn),
    );
    final step = 2 * math.pi / p.regions;
    final nodes = [for (var i = 0; i < p.regions; i++) at(i * step, 136)];
    final clues = <Offset>[
      for (final clue in p.clues)
        () {
          final x = clue.neighbors.fold(0.0, (s, i) => s + math.sin(i * step));
          final y = clue.neighbors.fold(0.0, (s, i) => s + math.cos(i * step));
          return at(math.atan2(x, y), 70);
        }(),
    ];
    return [
      SizedBox.square(
        dimension: box,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _SpokesPainter([
                  for (final (i, clue) in p.clues.indexed)
                    for (final node in clue.neighbors) (clues[i], nodes[node], i),
                ]),
              ),
            ),
            Center(
              child: PuzzlePlate(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 2,
                  children: [
                    Icon(Icons.inventory_2, size: 20, color: roles.onCell),
                    Text(
                      '${p.total}',
                      style: TextStyle(
                        color: roles.onCell,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            for (final (i, clue) in p.clues.indexed)
              Positioned(
                left: clues[i].dx - 17,
                top: clues[i].dy - 17,
                child: PuzzlePiece(
                  hue: i,
                  text: '${clue.count}',
                  width: 34,
                  height: 34,
                  round: true,
                ),
              ),
            for (final (i, point) in nodes.indexed)
              Positioned(
                left: point.dx - 27,
                top: point.dy - 27,
                child: _press(
                  roles,
                  i,
                  radius: 27,
                  _cells.single & (1 << i) != 0
                      ? const PuzzlePiece(
                          hue: 7,
                          icon: Icons.inventory_2,
                          width: 54,
                          height: 54,
                          round: true,
                          ring: true,
                        )
                      : PuzzleSlot(
                          width: 54,
                          height: 54,
                          round: true,
                          child: Text(
                            pieceLetter(i),
                            style: TextStyle(
                              color: roles.onCell,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                ),
              ),
          ],
        ),
      ),
      _done(roles, p.regions),
    ];
  }

  // ─── лампы ────────────────────────────────────────────────────────────────────────────────────

  List<Widget> _lamps(GameColors roles, LogicLamps p) {
    final level = List.filled(p.input.length, 0, growable: true);
    for (final (a, b, _) in p.gates) {
      level.add(1 + math.max(level[a], level[b]));
    }
    final depth = level.reduce(math.max);
    const width = _sheet, height = 300.0;
    final points = <Offset>[
      for (final (i, at) in level.indexed)
        () {
          final peers = [
            for (final (n, other) in level.indexed)
              if (other == at) n,
          ];
          return Offset(
            30 + at * (width - 60) / depth,
            height * (peers.indexOf(i) + .5) / peers.length +
                (at.isOdd && peers.length > 1 ? 10 : 0),
          );
        }(),
    ];
    Widget lamp(bool on, double size) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? FallingPiecePalette.sand[1] : roles.cellAlt,
        border: Border.all(color: roles.onCell, width: 2),
      ),
      child: Icon(
        Icons.lightbulb_rounded,
        size: size * .62,
        color: on
            ? StencilMaterialPalette.cutBacking
            : roles.onCell.withValues(alpha: .45),
      ),
    );
    return [
      SizedBox(
        width: width,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _WiresPainter([
                  for (final (i, gate) in p.gates.indexed) ...[
                    (points[gate.$1], points[p.input.length + i]),
                    (points[gate.$2], points[p.input.length + i]),
                  ],
                ], roles.onCell.withValues(alpha: .6)),
              ),
            ),
            for (final (i, on) in p.input.indexed)
              Positioned(
                left: points[i].dx - 21,
                top: points[i].dy - 21,
                child: lamp(on, 42),
              ),
            for (final (i, gate) in p.gates.indexed)
              Positioned(
                left: points[p.input.length + i].dx - 30,
                top: points[p.input.length + i].dy - 30,
                width: 60,
                height: 60,
                child: Builder(
                  builder: (_) {
                    final output = p.outputs.indexOf(p.input.length + i);
                    final sign = PuzzlePiece(
                      hue: gate.$3 ? 3 : 0,
                      text: gate.$3 ? '1' : '2',
                      width: output < 0 ? 36 : 24,
                      height: output < 0 ? 36 : 24,
                    );
                    if (output < 0) return Center(child: sign);
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        _press(
                          roles,
                          output,
                          radius: 26,
                          lamp(_cells[output] == 1, 52),
                        ),
                        Positioned(left: 0, top: 0, child: IgnorePointer(child: sign)),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
      _done(roles, p.outputs.length),
    ];
  }

  // ─── сеть жетонов ─────────────────────────────────────────────────────────────────────────────

  List<Widget> _tokens(GameColors roles, TokenTransitions p) {
    List<int> set(int mask) => [
      for (var i = 0; i < p.places; i++)
        if (mask & (1 << i) != 0) i,
    ];
    final size = (_sheet - 10 * (p.places - 1)) / p.places;
    Widget letter(int i, double side) => PuzzlePiece(
      hue: i,
      text: pieceLetter(i),
      width: side,
      height: side,
    );
    return [
      Row(
        spacing: 10,
        children: [
          for (var i = 0; i < p.places; i++)
            SizedBox(
              width: size,
              child: PuzzlePlate(
                active: p.goal & (1 << i) != 0,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  spacing: 6,
                  children: [
                    Icon(
                      Icons.adjust_rounded,
                      size: 24,
                      color: p.goal & (1 << i) != 0 ? roles.correct : roles.cell,
                    ),
                    if (_cells.single & (1 << i) != 0)
                      PuzzlePiece(
                        hue: 7,
                        icon: Icons.star_rounded,
                        width: size - 20,
                        height: size - 20,
                        round: true,
                      )
                    else
                      PuzzleSlot(width: size - 20, height: size - 20, round: true),
                    letter(i, 30),
                  ],
                ),
              ),
            ),
        ],
      ),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final (i, (from, to)) in p.transitions.indexed)
            _press(
              roles,
              i,
              SizedBox(
                width: 166,
                child: PuzzlePlate(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 3,
                    children: [
                      for (final at in set(from)) letter(at, 34),
                      const Icon(Icons.arrow_forward_rounded, size: 24),
                      for (final at in set(to)) letter(at, 34),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ];
  }

  // ─── клумба ───────────────────────────────────────────────────────────────────────────────────

  List<Widget> _flowers(GameColors roles, FlowerCopy p) {
    final size = math.min(52.0, (_sheet - 4 * (p.signs.length - 1)) / p.signs.length);
    return [
      PuzzlePlate(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            spacing: 4,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, sign) in p.signs.indexed)
                Column(
                  children: [
                    SizedBox(
                      height: 32,
                      child: i == p.start
                          ? Icon(
                              Icons.flag_rounded,
                              size: 30,
                              color: roles.selected,
                            )
                          : null,
                    ),
                    if (sign < 0)
                      PuzzleSlot(width: size, height: size)
                    else
                      _shape(sign, size, ghost: true),
                    Container(
                      width: 4,
                      height: 16,
                      color: sign < 0 ? roles.cell : BlockMaterialPalette.boardWood,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 4,
          children: [
            for (var i = 0; i < p.signs.length; i++)
              if (i < _cells.length)
                _shape(_cells[i], size)
              else
                PuzzleSlot(
                  width: size,
                  height: size,
                  round: true,
                  active: i == _cells.length,
                ),
          ],
        ),
      ),
      _keys(roles, [for (var kind = 0; kind < 3; kind++) _shape(kind, 44)]),
    ];
  }

  // ─── пирамида ─────────────────────────────────────────────────────────────────────────────────

  List<Widget> _pyramid(GameColors roles, PyramidPaths p) {
    const spots = [
      Offset(172, 34),
      Offset(122, 112),
      Offset(222, 112),
      Offset(72, 190),
      Offset(172, 190),
      Offset(272, 190),
    ];
    Widget path(Melody steps, bool must) => PuzzlePlate(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          Icon(
            must ? Icons.check_circle : Icons.cancel,
            size: 26,
            color: must ? roles.correct : roles.wrong,
          ),
          _shape(steps.$1, 30),
          const Icon(Icons.arrow_forward_rounded, size: 14),
          _shape(steps.$2, 30),
          const Icon(Icons.arrow_forward_rounded, size: 14),
          _shape(steps.$3, 30),
        ],
      ),
    );
    return [
      SizedBox(
        width: _sheet,
        height: 224,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _ArrowsPainter(
                  spots,
                  const [(0, 1), (0, 2), (1, 3), (1, 4), (2, 4), (2, 5)],
                  roles.onCell,
                  bend: 0,
                ),
              ),
            ),
            for (final (i, at) in spots.indexed)
              Positioned(
                left: at.dx - 29,
                top: at.dy - 29,
                child: _press(
                  roles,
                  i,
                  radius: 29,
                  _shape(_cells[i], 58, ring: _cells.last == i),
                ),
              ),
          ],
        ),
      ),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final steps in p.must) path(steps, true),
          for (final steps in p.banned) path(steps, false),
        ],
      ),
      _done(roles, p.start.length),
    ];
  }

  // ─── изменение деталей ────────────────────────────────────────────────────────────────────────

  Widget _features(Features value, {double size = 15}) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      for (final (kind, count) in [(0, value.$1), (1, value.$2), (2, value.$3)])
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            for (var i = 0; i < 3; i++)
              CustomPaint(
                size: Size.square(size),
                painter: i < count
                    ? _ShapePainter(kind, PieceHues.of(kind))
                    : null,
              ),
          ],
        ),
    ],
  );

  List<Widget> _transform(GameColors roles, PartTransform p) {
    Widget card(Features value) => PuzzlePlate(
      padding: const EdgeInsets.all(8),
      child: _features(value),
    );
    Widget line(Features base, Features input, Widget result, {bool active = false}) => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 6,
      children: [
        card(base),
        const Icon(Icons.add_rounded, size: 24),
        card(input),
        const Icon(Icons.arrow_forward_rounded, size: 24),
        result,
      ],
    );
    return [
      for (final (base, input, result) in p.examples)
        line(base, input, card(result)),
      PuzzlePlate(
        active: true,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: line(
          p.before,
          p.stimulus,
          const PuzzleSlot(
            width: 66,
            height: 70,
            active: true,
            child: Text('?', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
          ),
        ),
      ),
      Row(
        spacing: 10,
        children: [
          for (final (i, option) in p.options.indexed)
            Expanded(
              child: _press(
                roles,
                i,
                PuzzlePlate(child: Center(child: _features(option, size: 20))),
              ),
            ),
        ],
      ),
    ];
  }

  // ─── следы ────────────────────────────────────────────────────────────────────────────────────

  List<Widget> _layers(GameColors roles, TraceLayers p) => [
    Row(
      spacing: 8,
      children: [
        for (final (below, above) in p.crossings)
          Expanded(
            child: PuzzlePlate(
              child: SizedBox(
                height: 130,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _TracksPainter(below, above, roles)),
                    ),
                    Align(
                      alignment: Alignment.topLeft,
                      child: _shape(below, 32),
                    ),
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: _shape(above, 32),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
    Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 8,
      children: [
        for (var i = 0; i < p.layers; i++)
          if (i < _cells.length)
            _shape(_cells[i], 52)
          else
            PuzzleSlot(width: 52, height: 52, round: true, active: i == _cells.length),
      ],
    ),
    _keys(roles, [
      for (var kind = 0; kind < p.layers; kind++)
        _shape(kind, 44, ghost: _cells.contains(kind)),
    ]),
  ];
}

/// Круг, треугольник, квадрат, ромб, звезда, пятиугольник — рисуем сами: значков ✦ и ⬟ на части телефонов нет.
class _ShapePainter extends CustomPainter {
  const _ShapePainter(this.kind, this.color);

  final int kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    final center = size.center(Offset.zero), reach = size.shortestSide / 2;
    if (kind == 0) {
      canvas.drawCircle(center, reach * .92, fill);
      return;
    }
    if (kind == 2) {
      canvas.drawRect(
        Rect.fromCenter(center: center, width: reach * 1.7, height: reach * 1.7),
        fill,
      );
      return;
    }
    final (corners, inner) = switch (kind) {
      1 => (3, 1.0),
      3 => (4, 1.0),
      4 => (5, .45),
      _ => (5, 1.0),
    };
    final path = Path();
    final steps = inner < 1 ? corners * 2 : corners;
    for (var i = 0; i < steps; i++) {
      final far = inner < 1 && i.isOdd ? reach * inner : reach * 1.06;
      final turn = i * 2 * math.pi / steps;
      final at = center + Offset(math.sin(turn), -math.cos(turn)) * far;
      i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
    }
    canvas.drawPath(path..close(), fill);
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.kind != kind || old.color != color;
}

/// Стрелки между узлами; встречные расходятся дугами, петля рисуется над узлом.
class _ArrowsPainter extends CustomPainter {
  const _ArrowsPainter(this.points, this.edges, this.color, {this.bend = 22});

  final List<Offset> points;
  final List<(int, int)> edges;
  final Color color;
  final double bend;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color.withValues(alpha: .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final tip = Paint()..color = color.withValues(alpha: .85);
    void head(Offset at, Offset along) {
      final unit = along / along.distance, side = Offset(-unit.dy, unit.dx);
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy)
          ..lineTo((at - unit * 13 + side * 7).dx, (at - unit * 13 + side * 7).dy)
          ..lineTo((at - unit * 13 - side * 7).dx, (at - unit * 13 - side * 7).dy)
          ..close(),
        tip,
      );
    }

    for (final (from, to) in edges) {
      final a = points[from], b = points[to];
      if (from == to) {
        final out = a - size.center(Offset.zero);
        final unit = out.distance < 1 ? const Offset(0, -1) : out / out.distance;
        final center = a + unit * 30;
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: 17),
          unit.direction - 2.3,
          4.4,
          false,
          line,
        );
        final end = center + Offset.fromDirection(unit.direction + 2.1, 17);
        head(end, a - end);
        continue;
      }
      final along = (b - a) / (b - a).distance;
      final side = Offset(-along.dy, along.dx);
      final control = (a + b) / 2 + side * bend;
      final start = a + (control - a) / (control - a).distance * 29;
      final end = b + (control - b) / (control - b).distance * 29;
      canvas.drawPath(
        Path()
          ..moveTo(start.dx, start.dy)
          ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy),
        line,
      );
      head(end, b - control);
    }
  }

  @override
  bool shouldRepaint(_ArrowsPainter old) =>
      old.points != points || old.edges != edges || old.color != color;
}

class _SpokesPainter extends CustomPainter {
  const _SpokesPainter(this.lines);

  final List<(Offset, Offset, int)> lines;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (from, to, hue) in lines) {
      canvas.drawLine(
        from,
        to,
        Paint()
          ..color = PieceHues.of(hue).withValues(alpha: .8)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_SpokesPainter old) => old.lines != lines;
}

class _WiresPainter extends CustomPainter {
  const _WiresPainter(this.wires, this.color);

  final List<(Offset, Offset)> wires;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (final (a, b) in wires) {
      final middle = (a.dx + b.dx) / 2;
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..cubicTo(middle, a.dy, middle, b.dy, b.dx, b.dy),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_WiresPainter old) => old.wires != wires || old.color != color;
}

/// Постройка из знаков модели: ▲ крыша, = мост, ■ кубик, ▭ брус.
class _BuildingPainter extends CustomPainter {
  const _BuildingPainter(this.rows, this.roles);

  final List<String> rows;
  final GameColors roles;

  @override
  void paint(Canvas canvas, Size size) {
    final columns = rows.first.length;
    final w = size.width / columns;
    final h = math.min(w * 1.25, size.height / rows.length);
    final top = size.height - h * rows.length;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = StencilMaterialPalette.cutBacking;
    for (final (y, row) in rows.indexed) {
      for (var x = 0; x < columns; x++) {
        final cell = Rect.fromLTWH(x * w, top + y * h, w, h);
        switch (row[x]) {
          case '▲':
            final roof = Path()
              ..moveTo(cell.center.dx, cell.top + h * .1)
              ..lineTo(cell.right, cell.bottom)
              ..lineTo(cell.left, cell.bottom)
              ..close();
            canvas
              ..drawPath(roof, Paint()..color = PieceHues.of(3))
              ..drawPath(roof, edge);
          case '■':
            canvas
              ..drawRect(cell.deflate(.8), Paint()..color = PieceHues.of(0))
              ..drawRect(cell.deflate(.8), edge);
          case '▭':
            final bar = Rect.fromLTRB(cell.left + w * .18, cell.top, cell.right - w * .18, cell.bottom);
            canvas
              ..drawRect(bar, Paint()..color = PieceHues.of(2))
              ..drawRect(bar, edge);
        }
      }
      final start = row.indexOf('='), end = row.lastIndexOf('=');
      if (start < 0) continue;
      final plank = Rect.fromLTRB(
        start * w,
        top + y * h + h * .45,
        (end + 1) * w,
        top + (y + 1) * h,
      );
      canvas
        ..drawRect(plank, Paint()..color = BlockMaterialPalette.boardWood)
        ..drawRect(plank, edge);
    }
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      Paint()
        ..color = roles.onCell
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_BuildingPainter old) => old.rows != rows || old.roles != roles;
}

/// Два следа крест-накрест: верхний разрывает нижний.
class _TracksPainter extends CustomPainter {
  const _TracksPainter(this.below, this.above, this.roles);

  final int below, above;
  final GameColors roles;

  @override
  void paint(Canvas canvas, Size size) {
    final a = const Offset(16, 16), b = Offset(size.width - 8, size.height - 16);
    final c = Offset(16, size.height - 16), d = Offset(size.width - 8, 16);
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(a, b, stroke(PieceHues.of(below), 13))
      ..drawLine(c, d, stroke(roles.cell, 23))
      ..drawLine(c, d, stroke(PieceHues.of(above), 13));
  }

  @override
  bool shouldRepaint(_TracksPainter old) =>
      old.below != below || old.above != above || old.roles != roles;
}
