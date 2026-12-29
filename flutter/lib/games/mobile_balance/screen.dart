import 'package:flutter/material.dart';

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
                  selected: value == _selected,
                  label: Text('$value'),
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
      final colors = Theme.of(context).colorScheme;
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
                  child: Text('$arm', textAlign: TextAlign.center),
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
    ColorScheme colors, {
    required bool interactive,
  }) {
    final fixed = board.given.containsKey(node);
    final value = board.weightAt(node);
    return Semantics(
      button: interactive && !fixed,
      label: L.f('mobileBalanceWeight', {'n': '${node + 1}'}),
      child: Material(
        color: fixed
            ? colors.tertiaryContainer
            : value != null
            ? colors.primaryContainer
            : colors.surfaceContainerHighest,
        shape: CircleBorder(side: BorderSide(color: colors.outline)),
        child: InkWell(
          key: ValueKey(
            interactive ? 'mobile-weight-$node' : 'mobile-demo-$node',
          ),
          customBorder: const CircleBorder(),
          onTap: !interactive || fixed || board.solved
              ? null
              : () => _place(node),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(child: Text(value?.toString() ?? '·')),
          ),
        ),
      ),
    );
  }
}

class _LeverLines extends CustomPainter {
  _LeverLines(this.positions, this.mobile, this.colors)
    : states = {
        for (final node in mobile.levers.keys) node: mobile.leverCorrect(node),
      };

  final Map<int, Offset> positions;
  final MobileBalance mobile;
  final ColorScheme colors;
  final Map<int, bool?> states;

  @override
  void paint(Canvas canvas, Size size) {
    for (final entry in mobile.levers.entries) {
      final pivot = positions[entry.key]!;
      final left = positions[entry.value.left]!;
      final right = positions[entry.value.right]!;
      final beam = pivot.dy + 34;
      final paint = Paint()
        ..strokeWidth = 2
        ..color = switch (states[entry.key]) {
          true => colors.primary,
          false => colors.error,
          null => colors.outline,
        };
      canvas.drawLine(pivot, Offset(pivot.dx, beam), paint);
      canvas.drawLine(Offset(left.dx, beam), Offset(right.dx, beam), paint);
      canvas.drawLine(Offset(left.dx, beam), left, paint);
      canvas.drawLine(Offset(right.dx, beam), right, paint);
    }
  }

  @override
  bool shouldRepaint(_LeverLines oldDelegate) => true;
}
