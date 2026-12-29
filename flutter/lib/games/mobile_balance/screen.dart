import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/puzzle_cover_art.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_state.dart';
import '../../shell/shared_level_store.dart';
import '../diogen/ranked_board.dart';
import '../spatial_hub/spatial_hud.dart';
import 'model.dart';

class MobileBalanceScreen extends StatefulWidget {
  const MobileBalanceScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<MobileBalanceScreen> createState() => _MobileBalanceScreenState();
}

class _MobileBalanceScreenState extends State<MobileBalanceScreen> {
  late final _course = DiogenRankedBoard(
    widget.state,
    LevelLadder(
      gameId: 'mobile_balance',
      store: SharedLevelStore(widget.state),
      maxLevel: MobileBalance.levels().length,
    ),
  );
  var _level = 1;
  bool _ready = false;
  bool _playing = false;
  late MobileBalance _mobile;
  int? _selected;

  @override
  void initState() {
    super.initState();
    final auto = GamePreset.autostart || GamePreset.isTransit;
    _course.ladder.load().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      if (auto) _begin();
    });
  }

  void _begin({bool restore = true}) {
    _course.completion.reset();
    final level = _course.level;
    final board = MobileBalance.levels()[level - 1];
    final saved = restore ? _course.restore(level) : null;
    if (saved is List) {
      final candidate = MobileBalance.levels()[level - 1];
      if (saved.length == candidate.weights.length &&
          saved.indexed.every((entry) {
            final (node, value) = entry;
            final given = candidate.given[node];
            return given != null
                ? value == given
                : value == null ||
                      (value is int && candidate.setWeight(node, value));
          }) &&
          !candidate.solved) {
        for (var node = 0; node < saved.length; node++) {
          if (!board.given.containsKey(node)) {
            board.setWeight(node, candidate.weightAt(node));
          }
        }
      }
    }
    if (!restore) _course.save(level, null);
    setState(() {
      _level = level;
      _mobile = board;
      _playing = true;
      _selected = null;
    });
  }

  Future<void> _place(int node) async {
    if (_mobile.solved ||
        _mobile.weightAt(node) == _selected ||
        !_mobile.setWeight(node, _selected)) {
      return;
    }
    setState(() => _selected = null);
    if (!_mobile.solved) {
      _course.completion.editAccepted();
      _course.save(_level, [
        for (var i = 0; i < _mobile.weights.length; i++) _mobile.weightAt(i),
      ]);
      return;
    }
    final advance = await _course.win(context);
    if (!mounted) return;
    if (advance) {
      _begin(restore: false);
    } else {
      setState(() {});
    }
  }

  String get _rule =>
      '${L.t('mobileBalancePlaceRule')} ${L.t('mobileBalanceTorqueRule')}';

  void _lesson() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LessonPlayerScreen(
          title: L.t('mobileBalance'),
          rule: _rule,
          steps: [
            LessonStep(text: L.t('mobileBalanceLessonEmpty')),
            LessonStep(text: L.t('mobileBalanceLessonFull')),
          ],
          board: (_, side, shown) => _diagram(
            MobileBalance(
              const [4, 6, 10],
              const {0: (left: 1, right: 2, leftArm: 3, rightArm: 2)},
              shown == 0 ? const {0: 10, 1: 4} : const {0: 10, 1: 4, 2: 6},
            ),
            interactive: false,
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _course.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_playing) {
      return GameShell(
        title: L.t('mobileBalance'),
        allowPause: false,
        onLesson: _lesson,
        setupLadder: _course.ladder,
        onSetupLevelChanged: () => setState(() {}),
        startAction: GameStartAction(
          key: const Key('mobile-balance-start'),
          onTap: _begin,
        ),
        field: (_, height) => SetupScroll(
          height: height,
          onStart: null,
          shellOwnsStart: true,
          children: [
            GameSetupLead.ranked(
              slug: 'mobile_balance',
              icon: Icons.balance,
              art: PuzzleCoverArt.path('119'),
              ladder: _course.ladder,
              onPick: (level) =>
                  setState(() => _course.ladder.selectForSetup(level)),
            ),
            Text(_rule, textAlign: TextAlign.center),
          ],
        ),
      );
    }
    return GameShell(
      title: L.t('mobileBalance'),
      hud: [spatialLevelHud(_level - 1, _course.ladder.maxLevel)],
      onLesson: _lesson,
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: () => _begin(restore: false),
        ),
      ],
      toolbar: _mobile.solved ? _course.completion.guestResult(context) : null,
      field: (context, _) => CenteredGameField.list(
        padding: const EdgeInsets.all(16),
        children: [
          Text(L.t('mobileBalancePlaceRule'), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(L.t('mobileBalanceTorqueRule'), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: _diagram(_mobile),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final value in _mobile.weights)
                ChoiceChip(
                  key: ValueKey('mobile-stock-$value'),
                  selected: value == _selected,
                  showCheckmark: false,
                  label: SizedBox(
                    width: 33,
                    height: 32,
                    child: _massFace(
                      GamePlaySurface.boardOf(context),
                      value,
                      highlighted: value == _selected,
                    ),
                  ),
                  onSelected: !_mobile.solved && _mobile.isUnused(value)
                      ? (selected) =>
                            setState(() => _selected = selected ? value : null)
                      : null,
                ),
            ],
          ),
          if (_mobile.solved) Text(L.t('mobileBalanceSolved')),
        ],
      ),
    );
  }

  Widget _diagram(
    MobileBalance board, {
    bool interactive = true,
  }) => LayoutBuilder(
    builder: (context, bounds) {
      final width = bounds.maxWidth;
      const step = 74.0;
      final positions = <int, Offset>{};
      // Allocate horizontal space by subtree size so deep branches don't
      // squeeze their terminal taps against the board edge.
      int leaves(int node) {
        final lever = board.levers[node];
        return lever == null ? 1 : leaves(lever.left) + leaves(lever.right);
      }

      void allocate(int node, double lo, double hi, int row) {
        final lever = board.levers[node];
        if (lever == null) {
          positions[node] = Offset((lo + hi) / 2, 22 + row * step);
          return;
        }
        final leftLeaves = leaves(lever.left);
        final split =
            lo + (hi - lo) * leftLeaves / (leftLeaves + leaves(lever.right));
        allocate(lever.left, lo, split, row + 1);
        allocate(lever.right, split, hi, row + 1);
        positions[node] = Offset(
          (positions[lever.left]!.dx + positions[lever.right]!.dx) / 2,
          22 + row * step,
        );
      }

      allocate(0, 0, width, 0);
      final colors = GamePlaySurface.boardOf(context);
      final height =
          positions.values.map((p) => p.dy).reduce((a, b) => a > b ? a : b) +
          28;
      return SizedBox(
        width: width,
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _LeverLines(positions, board, colors),
              ),
            ),
            for (final entry in board.levers.entries)
              for (final (child, arm) in [
                (entry.value.left, entry.value.leftArm),
                (entry.value.right, entry.value.rightArm),
              ])
                Positioned(
                  left:
                      (positions[entry.key]!.dx + positions[child]!.dx) / 2 -
                      10,
                  top: positions[entry.key]!.dy + 35,
                  width: 20,
                  child: Text(
                    '$arm',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.onCell,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            for (final entry in positions.entries)
              Positioned(
                left: entry.value.dx - 22,
                top: entry.value.dy - 22,
                child: _weight(
                  board,
                  entry.key,
                  colors,
                  interactive: interactive,
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _weight(
    MobileBalance board,
    int node,
    GameColors colors, {
    required bool interactive,
  }) {
    final fixed = board.given.containsKey(node);
    final value = board.weightAt(node);
    return Semantics(
      button: interactive && !fixed,
      label: L.f('mobileBalanceWeight', {'n': '${node + 1}'}),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey(
            interactive ? 'mobile-weight-$node' : 'mobile-demo-$node',
          ),
          borderRadius: BorderRadius.circular(8),
          onTap: !interactive || fixed || board.solved
              ? null
              : () => _place(node),
          child: SizedBox(
            width: 44,
            height: 44,
            child: _massFace(colors, value, highlighted: fixed),
          ),
        ),
      ),
    );
  }
}

Widget _massFace(GameColors colors, int? value, {required bool highlighted}) =>
    CustomPaint(
      painter: _MassShape(colors, value != null, highlighted),
      child: value == null
          ? const SizedBox.expand()
          : Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Center(
                child: Text(
                  '$value',
                  style: TextStyle(
                    color: colors.onCell,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
    );

class _MassShape extends CustomPainter {
  const _MassShape(this.colors, this.filled, this.highlighted);

  final GameColors colors;
  final bool filled, highlighted;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rim = highlighted ? colors.selected : colors.boardLineStrong;
    final mass = Path()
      ..addPolygon([
        Offset(w * .31, h * .24),
        Offset(w * .69, h * .24),
        Offset(w * .91, h * .86),
        Offset(w * .84, h * .94),
        Offset(w * .16, h * .94),
        Offset(w * .09, h * .86),
      ], true);
    final hatch = Rect.fromLTWH(w * .36, h * .04, w * .28, h * .24);
    final pen = Paint()
      ..color = rim
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawOval(hatch, pen);
    if (filled) {
      canvas.drawPath(
        mass,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(colors.cell, colors.reward, .30)!,
              Color.lerp(colors.cell, colors.reward, .68)!,
            ],
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(mass, pen);
    } else {
      canvas.drawPath(mass, Paint()..color = colors.cell);
      canvas.drawPath(mass, pen..color = colors.boardLine);
      canvas.drawCircle(
        Offset(w / 2, h * .60),
        h * .045,
        Paint()..color = colors.notesInk,
      );
    }
  }

  @override
  bool shouldRepaint(_MassShape old) =>
      old.colors != colors ||
      old.filled != filled ||
      old.highlighted != highlighted;
}

class _LeverLines extends CustomPainter {
  _LeverLines(this.positions, this.mobile, this.colors)
    : states = {
        for (final node in mobile.levers.keys) node: mobile.leverCorrect(node),
      };

  final Map<int, Offset> positions;
  final MobileBalance mobile;
  final GameColors colors;
  final Map<int, bool?> states;

  @override
  void paint(Canvas canvas, Size size) {
    for (final entry in mobile.levers.entries) {
      final pivot = positions[entry.key]!;
      final left = positions[entry.value.left]!;
      final right = positions[entry.value.right]!;
      final beam = pivot.dy + 34;
      final paint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.5
        ..color = switch (states[entry.key]) {
          true => colors.correct,
          false => colors.wrong,
          null => colors.boardLineStrong,
        };
      canvas.drawLine(pivot, Offset(pivot.dx, beam), paint);
      canvas.drawLine(
        Offset(left.dx, beam),
        Offset(right.dx, beam),
        paint..strokeWidth = 5,
      );
      canvas.drawLine(
        Offset(left.dx, beam - 1.5),
        Offset(right.dx, beam - 1.5),
        Paint()
          ..color = colors.cell.withValues(alpha: .58)
          ..strokeWidth = 1,
      );
      paint.strokeWidth = 1.5;
      canvas.drawLine(Offset(left.dx, beam), left, paint);
      canvas.drawLine(Offset(right.dx, beam), right, paint);
    }
  }

  @override
  bool shouldRepaint(_LeverLines oldDelegate) => true;
}
