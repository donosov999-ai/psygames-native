import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import 'geometry.dart';
import 'types.dart';

const jumpSumsRoute = '/games/navigator-jump-sums';
const jumpSumsLevelKey = 'navigator_jump_sums';

typedef JumpSumsBoard = ({int size, String values, int target});

const jumpSumsBoards = <JumpSumsBoard>[
  (size: 3, values: '624359178', target: 21),
  (size: 3, values: '437851296', target: 22),
  (size: 3, values: '528139647', target: 24),
  (size: 4, values: '2964517358246183', target: 27),
  (size: 4, values: '4169782835143265', target: 31),
  (size: 5, values: '6283941527863419534768215', target: 39),
  (size: 5, values: '3953284464748973375392248', target: 38),
  (size: 5, values: '8662777486511458743518358', target: 38),
  (size: 5, values: '5154315256743183596987837', target: 39),
  (size: 6, values: '581364536377284828535467665544587877', target: 45),
  (size: 6, values: '332552763966287261811672983378776352', target: 47),
  (size: 6, values: '773117632259634715455772554828961497', target: 48),
  (size: 6, values: '594128315828761979678784791933884839', target: 52),
  (
    size: 7,
    values: '4638371429932765756383853681176824898412231372726',
    target: 49,
  ),
  (
    size: 7,
    values: '7538647597651166743742944151541974396712334525871',
    target: 50,
  ),
  (
    size: 7,
    values: '6888215264698373162693174436231328593474914579162',
    target: 52,
  ),
  (
    size: 7,
    values: '1129123676554967327888311167664398225611195376247',
    target: 54,
  ),
  (
    size: 8,
    values: '4519263169229262846939281111978493556518956198276773555213934111',
    target: 57,
  ),
  (
    size: 8,
    values: '3391193547443769311471627716633856349243535838579124472457915746',
    target: 59,
  ),
  (
    size: 8,
    values: '9792365465776432785118724594863221531265182968861542838257856297',
    target: 63,
  ),
];

Iterable<int> jumpSumsDestinations(int size, int from, int length) sync* {
  for (final direction in Cardinal.values) {
    var cell = GridCell(from % size, from ~/ size);
    for (var step = 0; step < length; step++) {
      cell = moveCell(cell, direction);
    }
    if (isCellInside(cell, size)) yield cell.y * size + cell.x;
  }
}

class JumpSumsScreen extends StatefulWidget {
  const JumpSumsScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<JumpSumsScreen> createState() => _JumpSumsScreenState();
}

class JumpSumsField extends StatelessWidget {
  const JumpSumsField({
    super.key,
    required this.board,
    required this.path,
    required this.side,
    required this.destinations,
    this.onPick,
  });

  final JumpSumsBoard board;
  final List<int> path;
  final double side;
  final Set<int> destinations;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    const gap = 3.0;
    final tile = (side - (board.size - 1) * gap) / board.size;
    if (tile <= 0) return const SizedBox.shrink();
    return SizedBox.square(
      dimension: side,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: CustomPaint(
          foregroundPainter: _JumpTrace(
            board.size,
            tile,
            gap,
            List.of(path),
            colors.link,
          ),
          child: GridView.builder(
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: board.size,
              crossAxisSpacing: gap,
              mainAxisSpacing: gap,
            ),
            itemCount: board.values.length,
            itemBuilder: (_, cell) {
              final here = path.lastOrNull == cell;
              final order = path.lastIndexOf(cell);
              final available = destinations.contains(cell);
              final destination = path.isNotEmpty && available;
              final ink = here ? colors.onStrong : colors.onCell;
              final shape = RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(math.min(10, tile * .19)),
                side: BorderSide(
                  color: destination ? colors.link : colors.boardLine,
                  width: destination ? 2 : 1,
                ),
              );
              return Material(
                key: ValueKey('jump-sums-tile-$cell'),
                shape: shape,
                color: here
                    ? colors.selected
                    : order >= 0 || destination
                    ? Color.lerp(
                        colors.cell,
                        colors.link,
                        order >= 0 ? .20 : .10,
                      )
                    : colors.cell,
                child: InkWell(
                  key: ValueKey('jump-sums-$cell'),
                  onTap: available && onPick != null
                      ? () => onPick!(cell)
                      : null,
                  customBorder: shape,
                  child: Stack(
                    alignment: Alignment.center,
                    fit: StackFit.expand,
                    children: [
                      Center(
                        child: Text(
                          board.values[cell],
                          key: ValueKey('jump-sums-value-$cell'),
                          style: TextStyle(
                            fontSize: (tile * .39).clamp(10, 36).toDouble(),
                            fontWeight: FontWeight.w800,
                            height: 1,
                            color: ink,
                          ),
                        ),
                      ),
                      if (order >= 0)
                        PositionedDirectional(
                          end: tile * .085,
                          top: tile * .065,
                          child: Text(
                            '${order + 1}',
                            key: ValueKey('jump-sums-landing-$cell'),
                            style: TextStyle(
                              color: ink,
                              fontSize: (tile * .22).clamp(8, 16).toDouble(),
                              height: 1,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A dashed flight goes through cells without turning them into landings.
/// Leave a break around every numeral, including on dense boards.
class _JumpTrace extends CustomPainter {
  const _JumpTrace(this.size, this.tile, this.gap, this.path, this.ink);
  final int size;
  final double tile, gap;
  final List<int> path;
  final Color ink;

  @override
  void paint(Canvas canvas, Size bounds) {
    final step = tile + gap;
    Offset center(int cell) => Offset(
      (cell % size) * step + tile / 2,
      (cell ~/ size) * step + tile / 2,
    );
    for (var i = 1; i < path.length; i++) {
      final a = center(path[i - 1]), b = center(path[i]);
      final travel = b - a;
      final count = (travel.distance / step).round();
      final axis = travel / travel.distance;
      final latest = i == path.length - 1;
      final paint = Paint()
        ..color = ink.withValues(alpha: latest ? .94 : .52)
        ..strokeWidth = (tile * (latest ? .049 : .033)).clamp(1.2, 4).toDouble()
        ..strokeCap = StrokeCap.round;
      for (var k = 0; k < count; k++) {
        final base = a + axis * (step * k);
        canvas.drawLine(
          base + axis * (step * .29),
          base + axis * (step * .69),
          paint,
        );
      }
      if (latest) {
        final tip = b - axis * (step * .31);
        final normal = Offset(-axis.dy, axis.dx);
        final back = tip - axis * (tile * .105);
        canvas.drawLine(tip, back + normal * (tile * .071), paint);
        canvas.drawLine(tip, back - normal * (tile * .071), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_JumpTrace old) =>
      old.size != size ||
      old.tile != tile ||
      old.gap != gap ||
      old.ink != ink ||
      !listEquals(old.path, path);
}

NativeSpatialLesson _jumpLesson() {
  const board = (size: 4, values: '2438519362571347', target: 21);
  SpatialLessonFrame frame(String explanation, List<int> path) => (
    explanation: explanation,
    field: (_, side) => Center(
      child: JumpSumsField(
        board: board,
        path: path,
        side: side,
        destinations: jumpSumsDestinations(
          board.size,
          path.last,
          path.length,
        ).toSet(),
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialJumpLessonOne'), [0]),
    frame(L.t('spatialJumpLessonTwo'), [0, 1]),
    frame(L.t('spatialJumpLessonSum'), [0, 1, 3, 15]),
  ]);
}

class _JumpSumsScreenState extends State<JumpSumsScreen> {
  late final _ladder = LevelLadder(
    gameId: jumpSumsLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: jumpSumsBoards.length,
  );
  final _path = <int>[];
  int? _index;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );

  JumpSumsBoard get _board => jumpSumsBoards[_index!];

  int get _score =>
      _path.fold(0, (sum, cell) => sum + int.parse(_board.values[cell]));

  Set<int> get _destinations => _path.isEmpty
      ? {for (var i = 0; i < _board.values.length; i++) i}
      : jumpSumsDestinations(_board.size, _path.last, _path.length).toSet();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_completion.playingLevel - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = index;
      _path.clear();
      _settled = false;
    });
  }

  Future<void> _play(int cell) async {
    if (_score == _board.target || !_destinations.contains(cell)) return;
    setState(() => _path.add(cell));
    if (_score != _board.target) {
      _completion.editAccepted();
      return;
    }
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    route: jumpSumsRoute,
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('navigatorJumpSumsRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: _jumpLesson,
  );

  GameShell _game(BuildContext context) {
    final ready = _index != null;
    final won = ready && _score == _board.target;
    final title = L.t('navigatorJumpSums');
    return GameShell(
      title: title,
      onRules: () => showGameRules(
        context,
        title: title,
        ruleKey: 'navigatorJumpSumsRules',
      ),
      hud: ready
          ? [
              spatialLevelHud(_index!, jumpSumsBoards.length),
              HudItem(
                key: const ValueKey('jump-sums-score'),
                label: L.t('navigatorJumpSumsScore'),
                value: '$_score/${_board.target}',
                widthSample: '88/88',
                icon: Icons.add_circle_outline,
              ),
            ]
          : const [],
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      toolbar: _settled
          ? _completion.inlineResult(
              context,
              playNext: () => _start(_ladder.level - 1),
            )
          : null,
      field: (context, height) {
        if (!ready) return const Center(child: CircularProgressIndicator());
        final board = _board;
        final destinations = _destinations;
        return LayoutBuilder(
          builder: (context, constraints) {
            final side = math.max(
              0.0,
              math.min(constraints.maxWidth - 20, height - 93),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!won) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        _path.isEmpty
                            ? L.t('navigatorJumpSumsPickStart')
                            : destinations.isEmpty
                            ? L.t('navigatorJumpSumsDeadEnd')
                            : '${L.t('navigatorJumpSumsNext')} · ${_path.length}',
                        key: const ValueKey('jump-sums-cue'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  JumpSumsField(
                    board: board,
                    path: _path,
                    side: side,
                    destinations: won ? const {} : destinations,
                    onPick: won ? null : _play,
                  ),
                ],
              ),
            );
          },
        );
      },
      auxRow: ready
          ? AuxBar(
              children: [
                AuxAction(
                  key: const ValueKey('jump-sums-undo'),
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _path.isEmpty || won
                      ? null
                      : () {
                          setState(() => _path.removeLast());
                          _completion.editAccepted();
                        },
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: won && !_settled ? null : () => _start(_index!),
                ),
              ],
            )
          : null,
    );
  }
}
