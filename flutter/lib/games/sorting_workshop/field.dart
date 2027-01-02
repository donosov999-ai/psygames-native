part of 'screen.dart';

/// ПОЛЯ ДВАДЦАТИ ИГР. Ход делается самим предметом: трубой, стопкой, ёмкостью, монетой, вагоном. Отдельные
/// кнопки остаются только там, где предмета нет (сдвинуть указатель, пропустить бусину).
///
/// Поле рисуется на листе шириной [_sheet] и целиком вписывается в отведённое место, поэтому ни на узком
/// телефоне, ни в окошке входа ничего не уезжает за край и не прокручивается.
class _WorkshopField extends StatelessWidget {
  const _WorkshopField(this.board, this.onAction);

  final WorkshopBoard board;
  final ValueChanged<int>? onAction;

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
            children: _Drawing(
              board,
              GamePlaySurface.boardOf(context),
              onAction,
            ).parts(),
          ),
        ),
      ),
    ),
  );
}

class _Drawing {
  const _Drawing(this.board, this.roles, this.onAction);

  final WorkshopBoard board;
  final GameColors roles;
  final ValueChanged<int>? onAction;

  List<Widget> parts() => switch (board) {
    final NeighborSwap b => _neighbors(b),
    final TwoEnds b => _tube(b),
    final TwoCriteria b => _cards(b),
    final Intersections b => _venn(
      b.zones,
      b.items,
      b.index,
      (item) => item,
      b.won ? null : _traits(b.items[b.index], b.zones),
    ),
    final IntersectionEvidence b => [
      ..._venn(
        b.groups.length,
        b.items,
        b.index,
        b.zoneOf,
        b.won ? null : PuzzlePiece(hue: 6, text: '${b.items[b.index]}'),
      ),
      _lists(b.groups),
    ],
    final Seating b => _seats(b),
    final Kits b => _kits(b),
    final ParkingStacks b => _parking(b),
    final WeightBins b => _bins(b),
    final Preferences b => _gifts(b),
    final FirstFit b => _shelves(b),
    final Dispatch b => _stations(b),
    final CoinCycle b => _coins(b),
    final QueueMerge b => _merge(b),
    final RunScore b => _runs(b),
    final RailTransfer b => _rails(b),
    final DominoChain b => _dominoes(b),
    final CrewSchedule b => _calendar(b),
    final CrewIntervals b => _shifts(b),
    final DecisionSort b => _tree(b),
    final ConditionalKit b => _bouquet(b),
    final Subsequence b => _beads(b),
  };

  /// Предмет, который и есть ход [action].
  Widget _press(
    int action,
    Widget child, {
    double radius = 14,
    bool dim = true,
  }) {
    final done = _used(board, action);
    return Semantics(
      button: true,
      enabled: onAction != null && !done,
      label: _actionLabel(board, action),
      excludeSemantics: true,
      child: Opacity(
        opacity: done && dim ? .32 : 1,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey('workshop-action-$action'),
            borderRadius: BorderRadius.circular(radius),
            onTap: onAction == null || done ? null : () => onAction!(action),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _row(List<Widget> children, {double gap = 8}) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: gap,
    runSpacing: gap,
    children: children,
  );

  double _fit(int count, {double gap = 8, double most = 60, double room = _WorkshopField._sheet}) =>
      math.min(most, (room - gap * (count - 1)) / count);

  /// Очередь: первый крупный и обведён, остальные ждут.
  Widget _queue(List<Widget Function(double size, bool first)> items) => SizedBox(
    height: 66,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        spacing: 6,
        children: [
          for (final (i, item) in items.indexed) item(i == 0 ? 50 : 34, i == 0),
        ],
      ),
    ),
  );

  // ─── порядок ──────────────────────────────────────────────────────────────────────────────────

  List<Widget> _neighbors(NeighborSwap b) {
    final size = _fit(b.row.length, most: 64);
    return [
      PuzzlePlate(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 8,
          children: [
            for (final (i, value) in b.row.indexed)
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    PuzzlePiece(
                      key: ValueKey('workshop-neighbor-tile-$i'),
                      hue: value - 1,
                      text: '$value',
                      width: size,
                      height: 40 + value * 26,
                      ring: i == b.cursor || i == b.cursor + 1,
                    ),
                    Icon(
                      Icons.arrow_drop_up_rounded,
                      size: 30,
                      color: i == b.cursor || i == b.cursor + 1
                          ? roles.selected
                          : roles.cell,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: _press(0, const PuzzleKeyFace(icon: Icons.chevron_left_rounded)),
          ),
          Expanded(
            flex: 2,
            child: _press(
              1,
              PuzzleKeyFace(
                icon: Icons.swap_horiz_rounded,
                text: L.t('workshopSwap'),
              ),
            ),
          ),
          Expanded(
            child: _press(2, const PuzzleKeyFace(icon: Icons.chevron_right_rounded)),
          ),
        ],
      ),
    ];
  }

  Widget _ball(int value, double size, {bool ghost = false, bool ring = false}) =>
      PuzzlePiece(
        hue: value - 1,
        text: '$value',
        width: size,
        height: size,
        round: true,
        ghost: ghost,
        ring: ring,
      );

  List<Widget> _tube(TwoEnds b) {
    final size = _fit(b.tube.length, gap: 4, most: 50, room: 212);
    return [
      PuzzleCaption(L.t('workshopTubeGoal'), icon: Icons.flag_rounded),
      _row([for (final value in b.goal) _ball(value, 34)], gap: 4),
      Row(
        children: [
          _press(0, const SizedBox(width: 54, child: PuzzleKeyFace(icon: Icons.east_rounded, height: 66))),
          Expanded(
            child: Container(
              height: 66,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: roles.cellAlt,
                border: Border.symmetric(
                  horizontal: BorderSide(color: roles.onCell, width: 4),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 4,
                children: [for (final value in b.tube) _ball(value, size)],
              ),
            ),
          ),
          _press(1, const SizedBox(width: 54, child: PuzzleKeyFace(icon: Icons.west_rounded, height: 66))),
        ],
      ),
      PuzzleCaption(L.t('workshopIncoming')),
      _queue([
        for (final value in b.feed.skip(b.index))
          (size, first) => _ball(value, size, ring: first),
      ]),
    ];
  }

  Widget _card((int, int) value, {double width = 62}) => PuzzlePiece(
    hue: value.$1 - 1,
    width: width,
    height: width * 1.3,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '${value.$1}',
          style: TextStyle(
            color: PieceHues.ink,
            fontSize: width * .48,
            height: 1,
            fontWeight: FontWeight.w800,
          ),
        ),
        Container(
          width: width * .5,
          height: 1.5,
          margin: EdgeInsets.symmetric(vertical: width * .06),
          color: PieceHues.ink.withValues(alpha: .6),
        ),
        Text(
          '${value.$2}',
          style: TextStyle(
            color: PieceHues.ink,
            fontSize: width * .3,
            height: 1,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  List<Widget> _cards(TwoCriteria b) {
    final size = _fit(b.cards.length, gap: 4, most: 56, room: 320);
    return [
      PuzzleCaption(L.t('workshopPrimarySecondary')),
      PuzzlePlate(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 4,
          children: [
            for (var i = 0; i < b.cards.length; i++)
              if (i < b.order.length)
                _card(b.cards[b.order[i]], width: size)
              else
                PuzzleSlot(
                  width: size,
                  height: size * 1.3,
                  active: i == b.order.length,
                ),
          ],
        ),
      ),
      _row([
        for (final (i, card) in b.cards.indexed) _press(i, _card(card)),
      ]),
    ];
  }

  Widget _letterPiece(int id, double size, {bool ring = false, bool ghost = false, bool round = true}) =>
      PuzzlePiece(
        hue: id,
        text: _id(id),
        width: size,
        height: size,
        round: round,
        ring: ring,
        ghost: ghost,
      );

  List<Widget> _seats(Seating b) => [
    SizedBox.square(
      dimension: 250,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: BlockMaterialPalette.boardWood,
              border: Border.all(
                color: BlockMaterialPalette.warmTargetDark,
                width: 5,
              ),
            ),
            child: const Icon(
              Icons.rotate_right_rounded,
              size: 46,
              color: PieceHues.ink,
            ),
          ),
          for (var i = 0; i < b.count; i++)
            Transform.translate(
              offset: Offset(
                96 * math.sin(i * 2 * math.pi / b.count),
                -96 * math.cos(i * 2 * math.pi / b.count),
              ),
              child: i < b.order.length
                  ? _letterPiece(b.order[i], 54)
                  : PuzzleSlot(
                      width: 54,
                      height: 54,
                      round: true,
                      active: i == b.order.length,
                    ),
            ),
        ],
      ),
    ),
    PuzzleCaption(L.t('workshopAllowedPairs')),
    _row([
      for (final (a, other) in b.links)
        PuzzlePlate(
          padding: const EdgeInsets.all(5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [_letterPiece(a, 28), _letterPiece(other, 28)],
          ),
        ),
    ]),
    _row([
      for (var i = 0; i < b.count; i++)
        _press(i, _letterPiece(i, 50), radius: 25),
    ], gap: 6),
  ];

  // ─── группы ───────────────────────────────────────────────────────────────────────────────────

  /// Жетон со своими признаками: буквы в цветных кружках; без признаков — пустой.
  Widget _traits(int mask, int zones) => PuzzlePlate(
    active: true,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        for (var i = 0; i < zones; i++)
          _letterPiece(i, 40, ghost: mask & (1 << i) == 0),
      ],
    ),
  );

  static const _two = <int, Offset>{
    0: Offset(172, 232),
    1: Offset(72, 108),
    2: Offset(272, 108),
    3: Offset(172, 108),
  };
  static const _three = <int, Offset>{
    0: Offset(312, 246),
    1: Offset(82, 82),
    2: Offset(262, 82),
    3: Offset(172, 62),
    4: Offset(172, 226),
    5: Offset(112, 160),
    6: Offset(232, 160),
    7: Offset(172, 124),
  };

  List<Widget> _venn(
    int zones,
    List<int> items,
    int index,
    int Function(int item) zoneOf,
    Widget? token,
  ) {
    final spots = zones == 2 ? _two : _three;
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 14,
        children: [
          SizedBox(height: 60, child: Center(child: token)),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: PuzzleProgress(index, items.length),
            ),
          ),
        ],
      ),
      SizedBox(
        width: _WorkshopField._sheet,
        height: 274,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _VennPainter(zones, roles))),
            for (final (i, at)
                in (zones == 2
                        ? const [Offset(40, 30), Offset(304, 30)]
                        : const [Offset(34, 26), Offset(310, 26), Offset(76, 250)])
                    .indexed)
              Positioned(
                left: at.dx - 17,
                top: at.dy - 17,
                child: _letterPiece(i, 34),
              ),
            for (final MapEntry(key: zone, value: at) in spots.entries)
              Positioned(
                left: at.dx - 24,
                top: at.dy - 24,
                child: _press(
                  zone,
                  radius: 24,
                  PuzzleSlot(
                    width: 48,
                    height: 48,
                    round: true,
                    child: Text(
                      '${items.take(index).where((item) => zoneOf(item) == zone).length}',
                      style: TextStyle(
                        color: roles.onCell,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _lists(List<List<int>> groups) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      for (final (i, group) in groups.indexed)
        Expanded(
          child: PuzzlePlate(
            tint: PieceHues.of(i),
            child: Column(
              spacing: 6,
              children: [
                _letterPiece(i, 28),
                Text(
                  group.join('  '),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: roles.onCell,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _branch(SortRule rule) => switch (rule) {
    SortLeaf(:final zone) => PuzzlePiece(
      hue: 6 + zone % 2,
      icon: null,
      text: '${zone + 1}',
      width: 38,
      height: 34,
    ),
    SortBranch(:final trait, :final yes, :final no) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _letterPiece(trait, 42),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (next, right) in [(yes, true), (no, false)])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.rotate(
                      angle: right ? .5 : -.5,
                      child: Container(
                        width: 3,
                        height: 22,
                        color: right ? roles.correct : roles.wrong,
                      ),
                    ),
                    Icon(
                      right ? Icons.check_rounded : Icons.close_rounded,
                      size: 22,
                      color: right ? roles.correct : roles.wrong,
                    ),
                    _branch(next),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  };

  List<Widget> _tree(DecisionSort b) => [
    Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 14,
      children: [
        SizedBox(
          height: 60,
          child: Center(child: b.won ? null : _traits(b.items[b.index], 3)),
        ),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: PuzzleProgress(b.index, b.items.length),
          ),
        ),
      ],
    ),
    PuzzlePlate(
      child: Center(
        child: FittedBox(fit: BoxFit.scaleDown, child: _branch(b.rules)),
      ),
    ),
    Row(
      spacing: 10,
      children: [
        for (var zone = 0; zone < b.zones; zone++)
          Expanded(
            child: _press(
              zone,
              PuzzlePlate(
                tint: PieceHues.of(6 + zone % 2),
                child: Column(
                  children: [
                    const Icon(Icons.shopping_basket_outlined, size: 30),
                    Text(
                      '${zone + 1}',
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
  ];

  // ─── склад ────────────────────────────────────────────────────────────────────────────────────

  static const _parts = [
    Icons.settings,
    Icons.bolt,
    Icons.extension,
    Icons.water_drop,
  ];

  Widget _part(int type, {bool ghost = false, double size = 30}) => PuzzlePiece(
    hue: type,
    icon: _parts[type % _parts.length],
    width: size,
    height: size,
    ghost: ghost,
  );

  List<Widget> _kits(Kits b) {
    final rest = b.remaining;
    return [
      PuzzleCaption(L.t('workshopKitsGoal'), icon: Icons.flag_rounded),
      PuzzleProgress(b.completed, b.target, icon: Icons.inventory_2),
      PuzzlePlate(
        child: Column(
          spacing: 8,
          children: [
            PuzzleCaption(L.t('workshopSupply')),
            for (final (type, stock) in b.stock.indexed)
              _row([
                for (var i = 0; i < stock; i++)
                  _part(type, ghost: i >= rest[type], size: 36),
              ], gap: 6),
          ],
        ),
      ),
      _row([
        for (final (i, recipe) in b.recipes.indexed)
          _press(
            i,
            SizedBox(
              width: 104,
              child: PuzzlePlate(
                active: b.included(i),
                padding: const EdgeInsets.all(8),
                child: Column(
                  spacing: 6,
                  children: [
                    Icon(
                      b.included(i)
                          ? Icons.check_circle
                          : Icons.inventory_2_outlined,
                      size: 24,
                      color: b.included(i) ? roles.correct : roles.onCell,
                    ),
                    _row([
                      for (final (type, amount) in recipe.indexed)
                        for (var n = 0; n < amount; n++) _part(type, size: 26),
                    ], gap: 3),
                  ],
                ),
              ),
            ),
          ),
      ]),
    ];
  }

  Widget _car(int id, {double width = 58, bool ring = false}) => PuzzlePiece(
    hue: id,
    width: width,
    height: width * .62,
    ring: ring,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.directions_car_filled, color: PieceHues.ink, size: width * .44),
        Text(
          _id(id),
          style: TextStyle(
            color: PieceHues.ink,
            fontSize: width * .3,
            height: 1,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  List<Widget> _parking(ParkingStacks b) => [
    for (final (caption, icon, cars, now) in [
      (
        L.t('workshopArrivals'),
        Icons.login_rounded,
        [for (var id = b.arrived; id < b.departure.length; id++) id],
        b.arriving,
      ),
      (
        L.t('workshopDepartures'),
        Icons.logout_rounded,
        b.departure.skip(b.departed).toList(),
        !b.arriving,
      ),
    ]) ...[
      PuzzleCaption(caption, icon: icon),
      SizedBox(
        height: 44,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            spacing: 6,
            children: [
              for (final (i, id) in cars.indexed)
                _car(id, width: now && i == 0 ? 70 : 46, ring: now && i == 0),
            ],
          ),
        ),
      ),
    ],
    Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 14,
      children: [
        for (final (i, stack) in b.stacks.indexed)
          _press(
            i,
            Container(
              width: 96,
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              decoration: BoxDecoration(
                color: roles.cellAlt,
                border: Border(
                  left: BorderSide(color: roles.onCell, width: 4),
                  right: BorderSide(color: roles.onCell, width: 4),
                  bottom: BorderSide(color: roles.onCell, width: 4),
                ),
              ),
              child: Column(
                spacing: 4,
                children: [
                  Icon(
                    b.arriving
                        ? Icons.arrow_downward_rounded
                        : Icons.arrow_upward_rounded,
                    size: 22,
                  ),
                  for (var slot = b.capacity[i] - 1; slot >= 0; slot--)
                    if (slot < stack.length)
                      _car(stack[slot], width: 72)
                    else
                      const PuzzleSlot(width: 72, height: 44.6),
                ],
              ),
            ),
          ),
      ],
    ),
  ];

  Widget _weight(int value, {bool ring = false}) => PuzzlePiece(
    hue: value - 1,
    width: 30.0 + value * 4,
    height: 30.0 + value * 3,
    ring: ring,
    text: '$value',
  );

  List<Widget> _bins(WeightBins b) => [
    PuzzleCaption(L.t('workshopIncomingWeight')),
    SizedBox(
      height: 64,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 6,
          children: [
            for (final (i, value) in b.weights.skip(b.index).indexed)
              _weight(value, ring: i == 0),
          ],
        ),
      ),
    ),
    Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 10,
      children: [
        for (final (i, load) in b.loads.indexed)
          _press(
            i,
            SizedBox(
              width: _fit(b.loads.length, gap: 10, most: 92),
              child: Column(
                spacing: 6,
                children: [
                  Container(
                    height: 150,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: roles.cellAlt,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(14),
                      ),
                      border: Border(
                        left: BorderSide(color: roles.onCell, width: 4),
                        right: BorderSide(color: roles.onCell, width: 4),
                        bottom: BorderSide(color: roles.onCell, width: 4),
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        FractionallySizedBox(
                          heightFactor: load / b.capacity,
                          widthFactor: 1,
                          child: ColoredBox(color: PieceHues.of(i)),
                        ),
                        Column(
                          children: [
                            for (var line = 0; line < b.capacity; line++)
                              Expanded(
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: Container(
                                    width: 10,
                                    height: 1.5,
                                    color: roles.onCell.withValues(alpha: .5),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$load / ${b.capacity}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
    PuzzleCaption(L.t('workshopBinLimit')),
    PuzzleProgress(b.used, b.limit, icon: Icons.inbox, limit: true),
  ];

  List<Widget> _gifts(Preferences b) {
    final columns = b.scores.first.length;
    final cell = _fit(columns, gap: 5, most: 64, room: 290);
    Widget stars(int count) => count == 0
        ? Icon(Icons.close_rounded, color: roles.wrong, size: cell * .5)
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < count; i++)
                Icon(
                  Icons.star_rounded,
                  size: math.min(20, (cell - 6) / 3),
                  color: FallingPiecePalette.sand[1],
                ),
            ],
          );
    return [
      PuzzleCaption(L.t('workshopPointsGoal')),
      PuzzleProgress(b.score, b.target, icon: Icons.star_rounded),
      Column(
        spacing: 5,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 5,
            children: [
              const SizedBox(width: 44),
              for (var item = 0; item < columns; item++)
                SizedBox(
                  width: cell,
                  child: Center(
                    child: _letterPiece(
                      item,
                      math.min(44, cell),
                      round: false,
                      ghost: b.order.contains(item),
                    ),
                  ),
                ),
            ],
          ),
          for (final (person, scores) in b.scores.indexed)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 5,
              children: [
                SizedBox(
                  width: 44,
                  child: Icon(
                    person < b.order.length
                        ? Icons.how_to_reg_rounded
                        : Icons.person_rounded,
                    size: 34,
                    color: person == b.order.length
                        ? roles.selected
                        : roles.onCell.withValues(alpha: .6),
                  ),
                ),
                for (final (item, count) in scores.indexed)
                  if (person == b.order.length)
                    _press(
                      item,
                      PuzzleSlot(
                        width: cell,
                        height: 50,
                        active: true,
                        child: stars(count),
                      ),
                    )
                  else
                    Opacity(
                      opacity: person < b.order.length && b.order[person] != item
                          ? .35
                          : 1,
                      child: person < b.order.length && b.order[person] == item
                          ? PuzzlePiece(
                              hue: item,
                              width: cell,
                              height: 50,
                              child: stars(count),
                            )
                          : PuzzleSlot(
                              width: cell,
                              height: 50,
                              child: stars(count),
                            ),
                    ),
              ],
            ),
        ],
      ),
    ];
  }

  List<Widget> _shelves(FirstFit b) {
    final unit = 300 / b.widths.reduce(math.max);
    Widget bar(int id, {double scale = 1}) => PuzzlePiece(
      hue: id,
      text: '${b.blocks[id]}',
      width: b.blocks[id] * unit * scale,
      height: 46,
    );
    return [
      PuzzlePlate(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            for (final (i, width) in b.widths.indexed)
              Container(
                width: width * unit + 8,
                height: 58,
                padding: const EdgeInsets.fromLTRB(0, 4, 0, 4),
                decoration: BoxDecoration(
                  color: roles.cellAlt,
                  border: Border(
                    left: BorderSide(color: roles.onCell, width: 4),
                    right: BorderSide(color: roles.onCell, width: 4),
                    bottom: BorderSide(color: roles.onCell, width: 4),
                  ),
                ),
                child: Row(
                  children: [
                    for (final id in b.slots[i]) bar(id),
                    for (var n = b.occupied(i); n < width; n++)
                      Container(
                        width: unit,
                        height: 46,
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: roles.onCell.withValues(alpha: .25),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      _row([for (var i = 0; i < b.blocks.length; i++) _press(i, bar(i))]),
    ];
  }

  // ─── потоки ───────────────────────────────────────────────────────────────────────────────────

  List<Widget> _stations(Dispatch b) {
    final scale = 250 / (b.goal + b.durations.fold(0, (m, d) => math.max(m, math.max(d.$1, d.$2))));
    return [
      PuzzleCaption(L.t('workshopDispatchGoal'), icon: Icons.flag_rounded),
      Text(
        '${b.makespan}  ›  ${b.goal}',
        style: TextStyle(
          color: b.makespan > b.goal ? roles.correct : null,
          fontSize: 22,
          fontWeight: FontWeight.w800,
        ),
      ),
      SizedBox(
        width: _WorkshopField._sheet,
        height: 148,
        child: Stack(
          children: [
            for (final (line, color, label) in [
              (b.cutoff, roles.link, L.t('workshopQueueCutoff')),
              (b.goal, roles.correct, ''),
            ])
              Positioned(
                left: 48 + line * scale - 1.5,
                top: 0,
                bottom: 0,
                child: Semantics(
                  label: '$label $line',
                  child: Column(
                    children: [
                      Text(
                        '$line',
                        style: TextStyle(color: color, fontWeight: FontWeight.w800),
                      ),
                      Expanded(child: Container(width: 3, color: color)),
                    ],
                  ),
                ),
              ),
            for (final (worker, lane) in b.lanes.indexed)
              Positioned(
                left: 0,
                top: 24.0 + worker * 62,
                child: Row(
                  children: [
                    SizedBox(
                      width: 48,
                      child: PuzzlePiece(
                        hue: 6 + worker,
                        text: '${worker + 1}',
                        width: 42,
                        height: 50,
                      ),
                    ),
                    for (final job in lane)
                      PuzzlePiece(
                        hue: job,
                        text: _id(job),
                        height: 50,
                        width: (worker == 0 ? b.times(job).$1 : b.times(job).$2) * scale,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      PuzzleCaption('${L.t('workshopQueueCutoff')}: ${b.cutoff}'),
      _row([
        for (var job = 0; job < b.actionCount; job++)
          _press(
            job,
            SizedBox(
              width: 104,
              child: PuzzlePlate(
                padding: const EdgeInsets.all(7),
                child: Row(
                  spacing: 6,
                  children: [
                    _letterPiece(job, 34, round: false),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 3,
                        children: [
                          for (final (worker, time) in [
                            (0, b.times(job).$1),
                            (1, b.times(job).$2),
                          ])
                            PuzzlePiece(
                              hue: 6 + worker,
                              width: 18.0 + time * 4,
                              height: 20,
                              text: '$time',
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ]),
    ];
  }

  List<Widget> _merge(QueueMerge b) => [
    PuzzleCaption(L.t('workshopOutputOrder'), icon: Icons.flag_rounded),
    _row([
      for (final (i, value) in b.target.indexed)
        _ball(value, 36, ghost: i > b.emitted, ring: i == b.emitted),
    ], gap: 4),
    for (final (i, lane) in b.rows.indexed)
      _press(
        i,
        PuzzlePlate(
          child: Row(
            spacing: 6,
            children: [
              Icon(Icons.arrow_back_rounded, size: 28, color: roles.onCell),
              for (final (n, value) in lane.skip(b.taken(i)).indexed)
                _ball(value, n == 0 ? 54 : 42),
              if (b.taken(i) == lane.length)
                const SizedBox(height: 54)
              else
                const Spacer(),
            ],
          ),
        ),
      ),
  ];

  List<Widget> _coins(CoinCycle b) {
    final size = _fit(b.slots.length, gap: 6, most: 60, room: 332);
    Widget coin(int value, {bool right = false}) => PuzzlePiece(
      hue: value - 1,
      text: '$value',
      width: size,
      height: size,
      round: true,
      ring: right,
    );
    return [
      PuzzlePlate(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            for (final (i, value) in b.slots.indexed)
              Column(
                spacing: 6,
                children: [
                  _press(
                    i,
                    value == null
                        ? PuzzleSlot(width: size, height: size, round: true, active: true)
                        : coin(value, right: value == i + 1),
                    radius: size / 2,
                  ),
                  Text(
                    '${i + 1}',
                    style: TextStyle(
                      color: roles.onCell,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
      PuzzleCaption(L.t('workshopBuffer'), icon: Icons.inbox_rounded),
      _press(
        b.slots.length,
        PuzzlePlate(
          active: b.buffer != null,
          child: b.buffer == null
              ? PuzzleSlot(width: size, height: size, round: true)
              : coin(b.buffer!),
        ),
      ),
    ];
  }

  List<Widget> _runs(RunScore b) {
    final size = _fit(b.row.length, gap: 5, most: 62);
    bool paired(int i) =>
        (i > 0 && b.row[i - 1] == b.row[i]) ||
        (i + 1 < b.row.length && b.row[i + 1] == b.row[i]);
    return [
      PuzzleCaption(L.t('workshopPointsGoal'), icon: Icons.flag_rounded),
      PuzzleProgress(b.score, b.target),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 5,
        children: [
          for (final (i, value) in b.row.indexed)
            Column(
              spacing: 5,
              children: [
                _press(
                  i,
                  PuzzlePiece(
                    hue: value - 1,
                    text: _id(value - 1),
                    width: size,
                    height: size * 1.35,
                  ),
                ),
                Icon(
                  Icons.check_circle,
                  size: 20,
                  color: paired(i) ? roles.correct : roles.cellAlt,
                ),
              ],
            ),
        ],
      ),
      PuzzleCaption(L.t('workshopReplacement')),
      _queue([
        for (final value in b.replacements.skip(b.changed.length))
          (size, first) => PuzzlePiece(
            hue: value - 1,
            text: _id(value - 1),
            width: size,
            height: size * 1.25,
            ring: first,
          ),
      ]),
    ];
  }

  Widget _wagon(int value, {double size = 42}) => PuzzlePiece(
    hue: value - 1,
    text: '$value',
    width: size,
    height: size * .8,
  );

  Widget _track(List<int> wagons, {double size = 44, bool left = false}) => SizedBox(
    height: 52,
    child: CustomPaint(
      painter: _TrackPainter(roles.onCell.withValues(alpha: .55)),
      child: Row(
        spacing: 4,
        mainAxisAlignment: left ? MainAxisAlignment.start : MainAxisAlignment.end,
        children: [for (final value in wagons) _wagon(value, size: size)],
      ),
    ),
  );

  List<Widget> _rails(RailTransfer b) => [
    PuzzleCaption(L.t('workshopFirstDepotGoal'), icon: Icons.flag_rounded),
    _row([for (final value in b.target) _wagon(value, size: 36)], gap: 4),
    PuzzleCaption(L.t('workshopMainLine')),
    PuzzlePlate(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: _track(b.rail, left: true),
    ),
    for (final (i, depot) in b.depots.indexed)
      Row(
        spacing: 6,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                const Icon(Icons.warehouse_rounded, size: 26),
                Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          Expanded(
            child: PuzzlePlate(
              active: i == 0,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: _track(depot, size: 42),
            ),
          ),
          for (final (action, icon) in [
            (i * 2, Icons.north_rounded),
            (i * 2 + 1, Icons.south_rounded),
          ])
            _press(
              action,
              SizedBox(width: 54, child: PuzzleKeyFace(icon: icon)),
            ),
        ],
      ),
  ];

  // ─── сборка ───────────────────────────────────────────────────────────────────────────────────

  Widget _domino((int, int) value, {double size = 32, bool ring = false}) =>
      Container(
        width: size * 2 + 4,
        height: size + 4,
        decoration: BoxDecoration(
          color: PieceHues.ink,
          borderRadius: BorderRadius.circular(size * .2),
          border: Border.all(
            color: ring ? roles.selected : StencilMaterialPalette.groove,
            width: ring ? 3 : 1.6,
          ),
        ),
        child: CustomPaint(painter: _PipsPainter(value)),
      );

  List<Widget> _dominoes(DominoChain b) => [
    PuzzleCaption(L.t('workshopDominoChain'), icon: Icons.link_rounded),
    PuzzlePlate(
      child: SizedBox(
        width: double.infinity,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 84),
          child: Center(
            child: _row([
              for (final (i, action) in b.order.indexed)
                _domino(
                  b.oriented(action),
                  size: 36,
                  ring: i == b.order.length - 1,
                ),
              if (!b.won) const PuzzleSlot(width: 76, height: 40, active: true),
            ], gap: 3),
          ),
        ),
      ),
    ),
    _row([
      for (var tile = 0; tile < b.tiles.length; tile++)
        PuzzlePlate(
          padding: const EdgeInsets.all(4),
          child: Column(
            children: [
              for (final action in [tile * 2, tile * 2 + 1])
                if (!b.duplicateSide(action))
                  _press(
                    action,
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: _domino(b.oriented(action), size: 32),
                    ),
                  ),
            ],
          ),
        ),
    ], gap: 6),
  ];

  static const _flowers = [
    Icons.filter_vintage,
    Icons.local_florist,
    Icons.eco,
  ];
  static const _flowerHues = [5, 4, 2];

  Widget _flower(int type, {double size = 40, bool ghost = false}) => PuzzlePiece(
    hue: _flowerHues[type],
    icon: _flowers[type],
    width: size,
    height: size,
    round: true,
    ghost: ghost,
  );

  List<Widget> _bouquet(ConditionalKit b) => [
    Row(
      spacing: 10,
      children: [
        for (final (flower, count) in [(0, b.minimumA), (1, b.minimumB)])
          Expanded(
            child: PuzzlePlate(
              active: b.order.isNotEmpty && b.order.first == flower,
              child: _row([
                for (var i = 0; i < b.total; i++)
                  _flower(i < count ? flower : 2, size: 30),
              ], gap: 4),
            ),
          ),
      ],
    ),
    SizedBox(
      width: _WorkshopField._sheet,
      height: 148,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          CustomPaint(
            size: const Size(150, 110),
            painter: _VasePainter(roles),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _row([
              for (var i = 0; i < b.total; i++)
                if (i < b.order.length)
                  _flower(b.order[i], size: 50)
                else
                  PuzzleSlot(
                    width: 50,
                    height: 50,
                    round: true,
                    active: i == b.order.length,
                  ),
            ], gap: 4),
          ),
        ],
      ),
    ),
    Row(
      spacing: 10,
      children: [
        for (final (type, stock) in b.stock.indexed)
          Expanded(
            child: _press(
              type,
              PuzzlePlate(
                child: Column(
                  spacing: 4,
                  children: [
                    _flower(type, size: 46, ghost: stock == b.countOf(type)),
                    Text(
                      '× ${stock - b.countOf(type)}',
                      style: TextStyle(
                        color: roles.onCell,
                        fontSize: 18,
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
  ];

  List<Widget> _beads(Subsequence b) => [
    PuzzleCaption(
      b.increasing ? L.t('workshopIncreasing') : L.t('workshopDecreasing'),
      icon: b.increasing ? Icons.trending_up_rounded : Icons.trending_down_rounded,
    ),
    SizedBox(
      height: 76,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 6,
          children: [
            for (final (i, value) in b.queue.skip(b.index).indexed)
              _ball(value, i == 0 ? 74 : 34, ring: i == 0),
          ],
        ),
      ),
    ),
    Row(
      spacing: 10,
      children: [
        Expanded(
          child: _press(
            0,
            PuzzleKeyFace(icon: Icons.redo_rounded, text: L.t('skip')),
          ),
        ),
        Expanded(
          child: _press(
            1,
            PuzzleKeyFace(
              icon: Icons.south_rounded,
              text: L.t('workshopBeadTake'),
            ),
          ),
        ),
      ],
    ),
    PuzzlePlate(
      child: SizedBox(
        width: double.infinity,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Center(
            child: _row([
              for (final bead in b.selected) _ball(bead, 44),
              if (!b.won) const PuzzleSlot(round: true, active: true),
            ], gap: 2),
          ),
        ),
      ),
    ),
    PuzzleCaption(b.byLength ? L.t('workshopBeadCount') : L.t('workshopBeadSum')),
    PuzzleProgress(b.score, b.target),
  ];

  // ─── расписание ───────────────────────────────────────────────────────────────────────────────

  Widget _crew(int count, int hue) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < count; i++)
        Icon(Icons.person, size: 15, color: PieceHues.of(hue)),
    ],
  );

  List<Widget> _calendar(CrewSchedule b) {
    const side = 84.0;
    final day = (_WorkshopField._sheet - side - 3) / b.deadline;
    int busy(int at, int Function(CrewJob) of) => [
      for (final (i, start) in b.starts.indexed)
        if (start <= at && at < start + b.jobs[i].days) of(b.jobs[i]),
    ].fold(0, (sum, n) => sum + n);
    Widget grid(Widget Function(int day) cell, {double height = 34}) => Row(
      children: [
        for (var at = 0; at < b.deadline; at++)
          Container(
            width: day,
            height: height,
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: roles.onCell.withValues(alpha: .25)),
              ),
            ),
            child: cell(at),
          ),
      ],
    );
    return [
      PuzzlePlate(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final (i, job) in b.jobs.indexed)
              Container(
                color: i == b.starts.length ? roles.selectionFill : null,
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: side,
                      child: Row(
                        spacing: 3,
                        children: [
                          const SizedBox(width: 1),
                          Column(
                            children: [
                              _letterPiece(
                                i,
                                job.after == null ? 30 : 24,
                                round: false,
                              ),
                              if (job.after case final after?)
                                Text(
                                  '${_id(after)} →',
                                  style: TextStyle(
                                    color: roles.onCell,
                                    fontSize: 11,
                                    height: 1.1,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                            ],
                          ),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _crew(job.crewA, 0),
                                  _crew(job.crewB, 3),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Stack(
                      children: [
                        grid((_) => const SizedBox(), height: 38),
                        if (i <= b.starts.length)
                          Positioned(
                            left: (i < b.starts.length ? b.starts[i] : 0) * day + 1,
                            top: 3,
                            child: PuzzlePiece(
                              hue: i,
                              text: '${job.days}',
                              width: job.days * day - 2,
                              height: 32,
                              ghost: i == b.starts.length,
                            ),
                          )
                        else
                          Positioned(
                            left: 1,
                            top: 3,
                            child: Opacity(
                              opacity: .45,
                              child: PuzzlePiece(
                                hue: i,
                                text: '${job.days}',
                                width: job.days * day - 2,
                                height: 32,
                                ghost: true,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            Divider(height: 1, color: roles.boardLine),
            for (final (hue, limit, of) in [
              (0, b.capacityA, (CrewJob job) => job.crewA),
              (3, b.capacityB, (CrewJob job) => job.crewB),
            ])
              Row(
                children: [
                  SizedBox(
                    width: side,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: _crew(limit, hue),
                      ),
                    ),
                  ),
                  grid((at) {
                    final used = busy(at, of);
                    return Center(
                      child: FittedBox(
                        child: Text(
                          '$used/$limit',
                          style: TextStyle(
                            color: used == limit ? roles.wrong : roles.onCell,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    );
                  }, height: 28),
                ],
              ),
          ],
        ),
      ),
      PuzzleCaption(L.t('workshopSelectDay')),
      Row(
        children: [
          for (var at = 0; at < b.deadline; at++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _press(at, PuzzleKeyFace(text: '${at + 1}', height: 60)),
              ),
            ),
        ],
      ),
    ];
  }

  List<Widget> _shifts(CrewIntervals b) {
    final end = b.shifts.fold(0, (last, shift) => math.max(last, shift.$2));
    final unit = (_WorkshopField._sheet - 20) / end;
    return [
      PuzzleCaption(L.t('workshopShiftsGoal'), icon: Icons.flag_rounded),
      PuzzleProgress(b.count, b.target),
      PuzzlePlate(
        child: Column(
          spacing: 6,
          children: [
            SizedBox(
              height: 20,
              child: Stack(
                children: [
                  for (var hour = 0; hour <= end; hour++)
                    Positioned(
                      left: math.min(hour * unit, end * unit - 14),
                      child: Text(
                        '$hour',
                        style: TextStyle(color: roles.onCell, fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
            for (final (i, shift) in b.shifts.indexed)
              Padding(
                padding: EdgeInsets.only(left: shift.$1 * unit),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _press(
                    i,
                    dim: false,
                    PuzzlePiece(
                      hue: i,
                      text: '${shift.$1}–${shift.$2}',
                      width: (shift.$2 - shift.$1) * unit - 2,
                      height: 44,
                      ring: b.used(i),
                      ghost: !b.used(i),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
  }
}

extension on IntersectionEvidence {
  /// В каких списках стоит число: та же маска, которую ждёт ход.
  int zoneOf(int item) => [
    for (final (i, group) in groups.indexed)
      if (group.contains(item)) 1 << i,
  ].fold(0, (mask, bit) => mask | bit);
}

class _VennPainter extends CustomPainter {
  const _VennPainter(this.zones, this.roles);

  final int zones;
  final GameColors roles;

  @override
  void paint(Canvas canvas, Size size) {
    final circles = zones == 2
        ? const [(Offset(122, 108), 102.0), (Offset(222, 108), 102.0)]
        : const [
            (Offset(122, 96), 92.0),
            (Offset(222, 96), 92.0),
            (Offset(172, 178), 92.0),
          ];
    for (final (i, (center, radius)) in circles.indexed) {
      canvas
        ..drawCircle(
          center,
          radius,
          Paint()..color = PieceHues.of(i).withValues(alpha: .26),
        )
        ..drawCircle(
          center,
          radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = PieceHues.of(i),
        );
    }
  }

  @override
  bool shouldRepaint(_VennPainter old) => old.zones != zones || old.roles != roles;
}

class _TrackPainter extends CustomPainter {
  const _TrackPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..strokeWidth = 2.5;
    for (final y in [size.height - 9, size.height - 3]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    for (var x = 5.0; x < size.width; x += 14) {
      canvas.drawLine(Offset(x, size.height - 12), Offset(x, size.height), line);
    }
  }

  @override
  bool shouldRepaint(_TrackPainter old) => old.color != color;
}

class _PipsPainter extends CustomPainter {
  const _PipsPainter(this.value);

  final (int, int) value;

  static const _spots = <List<(double, double)>>[
    [],
    [(.5, .5)],
    [(.25, .25), (.75, .75)],
    [(.25, .25), (.5, .5), (.75, .75)],
    [(.25, .25), (.75, .25), (.25, .75), (.75, .75)],
    [(.25, .25), (.75, .25), (.5, .5), (.25, .75), (.75, .75)],
    [(.25, .25), (.75, .25), (.25, .5), (.75, .5), (.25, .75), (.75, .75)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final half = size.width / 2;
    final ink = Paint()..color = StencilMaterialPalette.cutBacking;
    canvas.drawLine(
      Offset(half, size.height * .15),
      Offset(half, size.height * .85),
      ink..strokeWidth = 1.6,
    );
    for (final (side, count) in [(0, value.$1), (1, value.$2)]) {
      for (final (x, y) in _spots[count]) {
        canvas.drawCircle(
          Offset(side * half + x * half, y * size.height),
          size.height * .09,
          ink,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PipsPainter old) => old.value != value;
}

class _VasePainter extends CustomPainter {
  const _VasePainter(this.roles);

  final GameColors roles;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final vase = Path()
      ..moveTo(w * .2, 0)
      ..lineTo(w * .8, 0)
      ..quadraticBezierTo(w * .66, h * .25, w * .9, h * .55)
      ..quadraticBezierTo(w, h * .9, w * .7, h)
      ..lineTo(w * .3, h)
      ..quadraticBezierTo(0, h * .9, w * .1, h * .55)
      ..quadraticBezierTo(w * .34, h * .25, w * .2, 0)
      ..close();
    canvas
      ..drawPath(vase, Paint()..color = PieceHues.of(0))
      ..drawPath(
        vase,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = roles.onCell.withValues(alpha: .6),
      );
  }

  @override
  bool shouldRepaint(_VasePainter old) => old.roles != roles;
}
