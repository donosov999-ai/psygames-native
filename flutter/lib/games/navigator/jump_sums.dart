import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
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
    final theme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: side,
      child: GridView.builder(
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: board.size,
          crossAxisSpacing: 4,
          mainAxisSpacing: 4,
        ),
        itemCount: board.values.length,
        itemBuilder: (_, cell) {
          final here = path.lastOrNull == cell, seen = path.contains(cell);
          final available = destinations.contains(cell);
          final enabled = available && onPick != null;
          final ink = enabled
              ? theme.onPrimaryContainer
              : here
              ? theme.onPrimary
              : seen
              ? theme.onSecondaryContainer
              : theme.onSurface;
          return OutlinedButton(
            key: ValueKey('jump-sums-$cell'),
            onPressed: available && onPick != null ? () => onPick!(cell) : null,
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              backgroundColor: theme.primaryContainer,
              disabledBackgroundColor: here
                  ? theme.primary
                  : seen
                  ? theme.secondaryContainer
                  : theme.surface,
              foregroundColor: ink,
              disabledForegroundColor: ink,
              side: BorderSide(
                color: available ? theme.primary : theme.outlineVariant,
                width: available ? 2 : 1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              board.values[cell],
              style: TextStyle(fontWeight: FontWeight.bold, color: ink),
            ),
          );
        },
      ),
    );
  }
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
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);

  JumpSumsBoard get _board => jumpSumsBoards[_index!];

  int get _score =>
      _path.fold(0, (sum, cell) => sum + int.parse(_board.values[cell]));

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
    if (mounted) _start(_ladder.level - 1);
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
    if (_score == _board.target) return;
    setState(() => _path.add(cell));
    _completion.editAccepted();
    if (_score != _board.target) return;
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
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
    return GameShell(
      title: L.t('navigatorJumpSums'),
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
        final destinations = _path.isEmpty
            ? {for (var i = 0; i < board.values.length; i++) i}
            : jumpSumsDestinations(
                board.size,
                _path.last,
                _path.length,
              ).toSet();
        return LayoutBuilder(
          builder: (context, constraints) {
            final side = math.max(
              0.0,
              math.min(constraints.maxWidth - 8, height - 166),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      L.t('navigatorJumpSumsRules'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${L.t('navigatorJumpSumsScore')} $_score/${board.target} · '
                    '${L.t('level')} ${_index! + 1}/${jumpSumsBoards.length}',
                  ),
                  if (!won && _path.isNotEmpty)
                    Text(
                      destinations.isEmpty
                          ? L.t('navigatorJumpSumsDeadEnd')
                          : '${L.t('navigatorJumpSumsNext')} ${_path.length}',
                    ),
                  const SizedBox(height: 6),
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
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _path.isEmpty || won
                      ? null
                      : () => setState(() => _path.removeLast()),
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
