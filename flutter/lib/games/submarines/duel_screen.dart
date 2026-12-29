part of 'screen.dart';

const seaDuelKeys = <String>[
  'seaDuelRules',
  'seaDuelHunt',
  'seaDuelBot',
  'seaDuelFriend',
  'seaDuelWon',
  'seaDuelBotWon',
  'easy',
  'medium',
  'hard',
];

class SeaDuelScreen extends StatefulWidget {
  const SeaDuelScreen({
    super.key, required this.state, required this.opponent, this.seed,
  });

  final SharedState state;
  final SeaDuelOpponent opponent;
  final int? seed;

  @override
  State<SeaDuelScreen> createState() => _SeaDuelScreenState();
}

class _SeaDuelScreenState extends State<SeaDuelScreen>
    with SingleTickerProviderStateMixin {
  late final _random = math.Random(widget.seed);
  late SeaDuel _match = SeaDuel(widget.opponent, _random);
  late final _course = RankedSortingCourse.withLadder(
    widget.state,
    LevelLadder(
      gameId: widget.opponent.gameId,
      store: SharedLevelStore(widget.state),
      maxLevel: widget.opponent.levelCount,
      sessionType: 'submarines',
      sessionMode: 'duel_${widget.opponent.name}',
      onEarnedVictoryCue: _feedback.victory,
    ),
  );
  late final _feedback = AnswerFeedback(widget.state);
  SeaDuelDifficulty get _difficulty =>
      SeaDuelDifficulty.values[_course.level - 1];
  bool _loaded = false;
  String? _selected;
  bool _invalidPlacement = false;
  ({int shooter, Cell target})? _shot;
  late final AnimationController _flight;
  late final VoidCallback _releaseHold;
  GameTimer? _bot;

  @override
  void initState() {
    super.initState();
    _flight =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 620),
        )..addStatusListener((status) {
          if (status != AnimationStatus.completed || _shot == null) return;
          final shot = _shot!;
          ShotResult? outcome;
          setState(() {
            outcome = _match.fire(shot.target);
            _shot = null;
          });
          if (outcome case final result?) {
            unawaited(_feedback.show('duel', 'duel', right: result != ShotResult.miss));
            _save();
          }
          if (_match.winner != null) {
            _finish();
          } else if (_match.botTurn) {
            _scheduleBot();
          }
        });
    _releaseHold = onGameHold((held) {
      if (_shot == null) return;
      if (held) {
        _flight.stop(canceled: false);
      } else {
        _flight.forward();
      }
    });
    unawaited(_load());
  }

  Future<void> _load() async {
    final saved = await _course.load();
    if (!mounted) return;
    if (SeaDuel.restore(widget.opponent, _random, saved?['match']) case final match?) {
      _match = match;
    }
    setState(() => _loaded = true);
    if (_match.winner != null) {
      _finish();
    } else if (_match.botTurn) {
      _scheduleBot();
    }
  }

  void _save() => _course.save({'match': _match.toJson()});

  void _finish() {
    final winner = _match.winner;
    if (winner == null) return;
    final won = widget.opponent == SeaDuelOpponent.friend || winner == 0;
    final hits = _match.fleets[1 - winner].shots.values.where((hit) => hit).length;
    final pending = _course.finish(won: won, score: hits);
    setState(() {});
    unawaited(pending.whenComplete(() { if (mounted) setState(() {}); }));
  }

  @override
  void dispose() {
    _bot?.cancel();
    _releaseHold();
    _flight.dispose();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  void _restart() => _redeal();

  void _redeal({bool next = false, int? level}) {
    if (_course.passed != null && !_course.settled) return;
    if (level == null) {
      _course.begin(next: next);
    } else {
      _course.pick(level);
    }
    _bot?.cancel();
    _flight.stop();
    setState(() {
      _shot = null;
      _match = SeaDuel(widget.opponent, _random);
      _selected = null;
      _invalidPlacement = false;
    });
    _save();
  }

  void _place(String ship, Cell start, {required bool horizontal}) {
    setState(() {
      _selected = ship;
      _invalidPlacement = !_match.position(ship, start, horizontal: horizontal);
    });
    if (!_invalidPlacement) _save();
  }

  void _select(Cell cell) {
    final ship = _match.shipAt(cell);
    if (ship != null) {
      setState(() {
        _selected = ship;
        _invalidPlacement = false;
      });
    } else if (_selected case final id?) {
      final before = _match.own.ships[id]!;
      _place(id, cell, horizontal: before.first.$1 == before.last.$1);
    }
  }

  void _move(Cell from, Cell to) {
    final ship = _match.shipAt(from);
    if (ship == null) return;
    final before = _match.own.ships[ship]!;
    final (row, col) = before.first;
    _place(ship, (
      row + to.$1 - from.$1,
      col + to.$2 - from.$2,
    ), horizontal: before.first.$1 == before.last.$1);
  }

  void _rotate() {
    final ship = _selected!;
    final positions = _match.own.ships[ship]!;
    _place(
      ship,
      positions.first,
      horizontal: positions.first.$1 != positions.last.$1,
    );
  }

  void _ready() {
    setState(() {
      _match.ready();
      _selected = null;
      _invalidPlacement = false;
    });
    _save();
  }

  void _playerFire(int row, int col) {
    if (_match.botTurn || _shot != null) return;
    _launch((row, col));
  }

  void _launch(Cell target) {
    setState(() => _shot = (shooter: _match.turn, target: target));
    _flight.value = 0;
    if (!isGameHeld()) _flight.forward();
  }

  void _scheduleBot() {
    _bot?.cancel();
    _bot = gameTimeout(const Duration(milliseconds: 350), () {
      if (!mounted || !_match.botTurn) return;
      _launch(_match.botChoice(_difficulty));
    });
  }

  String _player(int index) => L.f('seaDuelPlayer', {'n': '${index + 1}'});

  GameStartAction? get _primaryAction {
    if (_match.winner != null) return null;
    if (_match.handoff) {
      return GameStartAction(
        key: const Key('sea-duel-take-turn'),
        label: L.t('seaDuelReady'),
        onTap: () {
          setState(_match.resume);
          _save();
        },
        announceRound: false,
      );
    }
    if (_match.deploying) {
      return GameStartAction(
        key: const Key('sea-duel-launch'),
        label: L.t('seaDuelReady'),
        onTap: _ready,
        announceRound: false,
      );
    }
    return null;
  }

  String get _status {
    final winner = _match.winner;
    if (winner != null) {
      return widget.opponent == SeaDuelOpponent.bot
          ? L.t(winner == 0 ? 'seaDuelWon' : 'seaDuelBotWon')
          : L.f('seaDuelWinner', {'name': _player(winner)});
    }
    if (_match.handoff) {
      return L.f('seaDuelPass', {'name': _player(_match.turn)});
    }
    if (_match.deploying) {
      return L.f('seaDuelSetFleet', {'name': _player(_match.turn)});
    }
    if (_match.botTurn) return L.t('seaDuelBotTurn');
    return L.f('seaDuelTurn', {'name': _player(_match.turn)});
  }

  Widget _deploymentTools() => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    children: [
      OutlinedButton.icon(
        key: const Key('sea-duel-random'),
        onPressed: () {
          setState(() {
            _match.randomize();
            _selected = null;
            _invalidPlacement = false;
          });
          _save();
        },
        icon: const Icon(Icons.shuffle),
        label: Text(L.t('seaDuelRandom')),
      ),
      OutlinedButton.icon(
        key: const Key('sea-duel-rotate'),
        onPressed: _selected == null ? null : _rotate,
        icon: const Icon(Icons.rotate_right),
        label: Text(L.t('diogenUiLogicalFleetRotate')),
      ),
    ],
  );

  Widget _field(BuildContext context, double height) {
    final style = Theme.of(context).textTheme.titleMedium;
    final stopped = _match.handoff || _match.winner != null;
    if (stopped) {
      return Center(
        key: const Key('sea-duel-private'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(_status, style: style, textAlign: TextAlign.center),
        ),
      );
    }
    return SizedBox(
      height: height,
      child: Column(
        children: [
          Text(_status, style: style, textAlign: TextAlign.center),
          if (_match.deploying) ...[
            if (widget.opponent == SeaDuelOpponent.bot)
              Text(L.t(_difficulty.name)),
            _deploymentTools(),
            if (_invalidPlacement)
              Text(L.t('seaDuelInvalid'), textAlign: TextAlign.center),
            Expanded(
              child: _SeaBoard(
                level: duelRules,
                sea: _match.own,
                reveal: true,
                onPlaceTap: _select,
                onMoveShip: _move,
                selectedShip: _selected,
              ),
            ),
          ] else
            Expanded(child: _battle()),
        ],
      ),
    );
  }

  Widget _battle() => LayoutBuilder(
    builder: (context, limits) {
      const gunBand = 32.0;
      const between = 6.0;
      final side = math.min(
        limits.maxWidth - 8,
        (limits.maxHeight - 2 * gunBand - between) / 2,
      );
      if (side <= 0) return const SizedBox.shrink();
      final width = side;
      final height = side * 2 + gunBand * 2 + between;
      final viewer = widget.opponent == SeaDuelOpponent.bot ? 0 : _match.turn;
      final shot = _shot;

      Widget board({required int owner, required double top}) => Positioned(
        top: top,
        left: 0,
        child: SizedBox.square(
          dimension: side,
          key: Key('sea-duel-fleet-$owner'),
          child: _SeaBoard(
            level: duelRules,
            sea: _match.fleets[owner],
            reveal: owner == viewer,
            compact: true,
            fire: shot == null && !_match.botTurn && owner != viewer
                ? _playerFire
                : null,
          ),
        ),
      );

      final top = gunBand;
      final bottom = top + side + between;
      final scheme = Theme.of(context).colorScheme;
      return Center(
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(
            children: [
              board(owner: 1, top: top),
              board(owner: 0, top: bottom),
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: _flight,
                  builder: (context, _) => CustomPaint(
                    key: shot == null
                        ? null
                        : Key('sea-duel-shot-${shot.shooter}'),
                    size: Size(width, height),
                    painter: _DuelFirePainter(
                      shot: shot,
                      progress: _flight.value,
                      upperY: top,
                      lowerY: bottom,
                      ink: scheme.onSurface,
                      upper: scheme.tertiary,
                      lower: scheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  void _lesson() {
    final example = SeaDuel(SeaDuelOpponent.bot, math.Random(33))..ready();
    example.fire(example.target.ships.values.first.first);
    LessonUsed.mark();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: L.t('seaDuelTitle'),
        rule: L.t('seaDuelRules'),
        steps: [
          LessonStep(text: L.t('seaDuelRules')),
          LessonStep(text: L.t('seaDuelTeachShot')),
        ],
        board: (_, _, step) => Center(
          child: AspectRatio(aspectRatio: 1, child: _SeaBoard(
            level: duelRules, sea: step == 0 ? example.own : example.fleets[1],
            reveal: step == 0, compact: true,
          )),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    final passed = _course.passed;
    return GameShell(
    title: L.t('seaDuelTitle'),
    profilePlaySurface: true,
    field: _field,
    startAction: _primaryAction,
    onLesson: _lesson,
    playLevel: (level) async => _redeal(level: level),
    toolbar: passed == null ? null : LevelResult.rankedRound(
      layout: GameOutcomeLayout.inline,
      passed: passed,
      countedWin: _course.counted,
      settled: _course.settled,
      playedLevel: _course.level,
      ladder: _course.ladder,
      next: () => _redeal(next: true),
      details: Text(_status),
    ),
    onRules: () => showGameRules(
      context,
      title: L.t('seaDuelTitle'),
      ruleKey: 'seaDuelRules',
    ),
    pauseActions: [
      PauseAction(
        label: L.t('restart'),
        icon: Icons.refresh,
        onPressed: _restart,
      ),
    ],
    );
  }
}

/// The shot overlay uses the same square and cell size as the two tap grids.
class _DuelFirePainter extends CustomPainter {
  const _DuelFirePainter({
    required this.shot,
    required this.progress,
    required this.upperY,
    required this.lowerY,
    required this.ink,
    required this.upper,
    required this.lower,
  });

  final ({int shooter, Cell target})? shot;
  final double progress;
  final double upperY;
  final double lowerY;
  final Color ink;
  final Color upper;
  final Color lower;

  @override
  void paint(Canvas canvas, Size size) {
    final topGun = Offset(size.width / 2, 17);
    final bottomGun = Offset(size.width / 2, size.height - 17);
    final active = shot;
    final cell = size.width / duelRules.size;
    Offset? aim;
    if (active != null) {
      final (row, col) = active.target;
      aim = Offset(
        (col + .5) * cell,
        (active.shooter == 0 ? upperY : lowerY) + (row + .5) * cell,
      );
    }
    final swivel = Curves.easeOut.transform((progress / .22).clamp(0.0, 1.0));
    final upperIdle = topGun + const Offset(0, 22);
    final lowerIdle = bottomGun - const Offset(0, 22);
    _gun(
      canvas,
      topGun,
      active?.shooter == 1 ? Offset.lerp(upperIdle, aim!, swivel)! : upperIdle,
      upper,
    );
    _gun(
      canvas,
      bottomGun,
      active?.shooter == 0 ? Offset.lerp(lowerIdle, aim!, swivel)! : lowerIdle,
      lower,
    );
    if (aim == null || active == null) return;

    final origin = active.shooter == 0 ? bottomGun : topGun;
    final color = active.shooter == 0 ? lower : upper;
    final heading = (aim - origin) / (aim - origin).distance;
    final launch = origin + heading * 23;
    final flight = ((progress - .22) / .78).clamp(0.0, 1.0);
    final crosshair = Paint()
      ..color = ink
      ..strokeWidth = 1.8;
    final radius = cell * .38;
    canvas.drawCircle(aim, radius, crosshair..style = PaintingStyle.stroke);
    for (final axis in [const Offset(1, 0), const Offset(0, 1)]) {
      canvas.drawLine(
        aim + axis * (radius - 2),
        aim + axis * (radius + 4),
        crosshair,
      );
      canvas.drawLine(
        aim - axis * (radius - 2),
        aim - axis * (radius + 4),
        crosshair,
      );
    }
    if (flight > 0) {
      final shell = Offset.lerp(launch, aim, Curves.easeIn.transform(flight))!;
      canvas.drawLine(
        shell - heading * 11,
        shell,
        Paint()
          ..color = color.withValues(alpha: .56)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(shell, 4, Paint()..color = ink);
      canvas.drawCircle(shell, 2.7, Paint()..color = color);
    }
  }

  void _gun(Canvas canvas, Offset base, Offset target, Color color) {
    final direction = target - base;
    final metal = Color.lerp(color, Colors.black, .73)!;
    final light = Color.lerp(color, Colors.white, .63)!;
    canvas.drawCircle(base, 12, Paint()..color = metal);
    canvas.drawCircle(
      base,
      10.5,
      Paint()
        ..color = color
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke,
    );
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.rotate(direction.direction);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-5, -5.5, 28, 11),
        const Radius.circular(3),
      ),
      Paint()..color = metal,
    );
    canvas.drawLine(
      const Offset(-1, -3),
      const Offset(19, -3),
      Paint()
        ..color = light
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(23, 0), width: 6, height: 12),
      Paint()..color = light,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(23.6, 0), width: 3.2, height: 8),
      Paint()..color = metal,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DuelFirePainter old) =>
      shot != old.shot ||
      progress != old.progress ||
      upperY != old.upperY ||
      lowerY != old.lowerY ||
      ink != old.ink ||
      upper != old.upper ||
      lower != old.lower;
}

/// Translate drag ends using the same cell size as the tap targets.
class _ShipDragSurface extends StatefulWidget {
  const _ShipDragSurface({
    required this.step,
    this.onMove,
    required this.child,
  });

  final double step;
  final void Function(Cell, Cell)? onMove;
  final Widget child;

  @override
  State<_ShipDragSurface> createState() => _ShipDragSurfaceState();
}

class _ShipDragSurfaceState extends State<_ShipDragSurface> {
  Cell? _start;
  Cell? _end;

  Cell _cell(Offset offset) =>
      ((offset.dy / widget.step).floor(), (offset.dx / widget.step).floor());

  void _clear() => _start = _end = null;

  @override
  Widget build(BuildContext context) {
    if (widget.onMove == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanDown: (details) => _start = _cell(details.localPosition),
      onPanUpdate: (details) => _end = _cell(details.localPosition),
      onPanEnd: (_) {
        final start = _start;
        final end = _end;
        _clear();
        if (start != null && end != null && end != start) {
          widget.onMove?.call(start, end);
        }
      },
      onPanCancel: _clear,
      child: widget.child,
    );
  }
}
