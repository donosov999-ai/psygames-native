import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/answer_controls.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/shared_state.dart';
import '../sorting_hub/order_course.dart';
import 'model.dart';
import 'registry.dart';

Widget workshopScreen(SharedState state, WorkshopMode mode) =>
    SortingOrderCourse<WorkshopBoard>(
      state: state,
      id: mode.id,
      title: L.t(mode.titleKey),
      rule: L.t(mode.ruleKey),
      levels: mode.levels,
      move: (board, action) => board.play(action),
      solved: (board) => board.won,
      solution: (board) => board.solve() ?? const [],
      explain: (board, action) =>
          L.f('workshopLessonMove', {'move': _actionLabel(board, action)}),
      field: _WorkshopField.new,
    );

class WorkshopPreview extends StatelessWidget {
  const WorkshopPreview(this.mode, {super.key});

  final WorkshopMode mode;

  @override
  Widget build(BuildContext context) =>
      OrderBoardPreview(child: _WorkshopField(mode.levels.first, null));
}

String _id(int index) => String.fromCharCode(65 + index);

String _pair((int, int) value) => '${value.$1} · ${value.$2}';

String _actionLabel(WorkshopBoard board, int action) => switch (board) {
  NeighborSwap() => switch (action) {
    0 => L.t('a11yLeft'),
    1 => L.t('workshopSwap'),
    _ => L.t('a11yRight'),
  },
  TwoEnds() => action == 0 ? L.t('workshopAddLeft') : L.t('workshopAddRight'),
  TwoCriteria(:final cards) => '${_id(action)}  ${_pair(cards[action])}',
  Intersections() => action == 0 ? L.t('workshopOutside') : board.label(action),
  IntersectionEvidence() =>
    action == 0 ? L.t('workshopOutside') : board.label(action),
  Seating() => _id(action),
  Kits(:final recipes) => '${_id(action)}  ${_resources(recipes[action])}',
  ParkingStacks() || WeightBins() => '№ ${action + 1}',
  Preferences(:final scores, :final order) =>
    order.length == scores.length
        ? _id(action)
        : '${_id(action)}  ${scores[order.length][action] == 0 ? '×' : '★ ${scores[order.length][action]}'}',
  FirstFit(:final blocks) => '${_id(action)}  ·  ${blocks[action]}',
  Dispatch() => '${_id(action)}  ${_pair(board.times(action))}',
  CoinCycle(:final slots) =>
    action == slots.length ? L.t('workshopUseBuffer') : '№ ${action + 1}',
  QueueMerge() || RunScore() => '№ ${action + 1}',
  DominoChain() => '${_id(action ~/ 2)}  ${_pair(board.oriented(action))}',
  CrewSchedule() => L.f('workshopDay', {'n': '${action + 1}'}),
  DecisionSort() => '№ ${action + 1}',
  ConditionalKit() => _flowerLabel(action),
  CrewIntervals(:final shifts) =>
    '${_id(action)}  ${shifts[action].$1}–${shifts[action].$2}',
  Subsequence() => action == 0 ? L.t('skip') : L.t('workshopBeadTake'),
  RailTransfer() =>
    action.isEven
        ? L.f('workshopRailOut', {'n': '${action ~/ 2 + 1}'})
        : L.f('workshopRailIn', {'n': '${action ~/ 2 + 1}'}),
};

String _resources(List<int> values) =>
    [for (final (i, value) in values.indexed) '${_id(i)} × $value']
        .join('    ');

bool _used(WorkshopBoard board, int action) => switch (board) {
  TwoCriteria(:final order) ||
  Seating(:final order) ||
  Preferences(:final order) => order.contains(action),
  Kits() => board.included(action),
  FirstFit() => board.placed(action),
  Dispatch() => board.sent(action),
  RunScore(:final changed) => changed.contains(action),
  CrewIntervals() => board.used(action),
  DominoChain() => board.used(action) || board.duplicateSide(action),
  _ => false,
};

class _WorkshopField extends StatelessWidget {
  const _WorkshopField(this.board, this.onAction);

  final WorkshopBoard board;
  final ValueChanged<int>? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final aurora = GameShell.auroraFrameOf(context) != null;
    final actionStyle = aurora
        ? answerControlStyle(
            context,
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ).copyWith(minimumSize: const WidgetStatePropertyAll(Size(44, 44)))
        : OutlinedButton.styleFrom(
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          );
    Widget action(int i) {
      final key = ValueKey('workshop-action-$i');
      final trigger = onAction == null || _used(board, i)
          ? null
          : () => onAction!(i);
      final label = Text(_actionLabel(board, i));
      return aurora
          ? FilledButton(
              key: key,
              onPressed: trigger,
              style: actionStyle,
              child: label,
            )
          : OutlinedButton(
              key: key,
              onPressed: trigger,
              style: actionStyle,
              child: label,
            );
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ..._field(theme),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < board.actionCount; i++) action(i),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _field(ThemeData theme) => switch (board) {
    final NeighborSwap puzzle => [
      Text(L.t('workshopPointer'), style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      LayoutBuilder(
        builder: (context, bounds) {
          final count = puzzle.row.length;
          final size = ((bounds.maxWidth - (count - 1) * 4) / count).clamp(
            30.0,
            72.0,
          );
          return _Tokens([
            for (final (i, value) in puzzle.row.indexed)
              SizedBox.square(
                key: ValueKey('workshop-neighbor-tile-$i'),
                dimension: size,
                child: _Tile(
                  '$value',
                  emphasized: true,
                  highlighted: i == puzzle.cursor || i == puzzle.cursor + 1,
                ),
              ),
          ]);
        },
      ),
    ],
    final TwoEnds puzzle => [
      _Caption(L.t('workshopTubeGoal'), puzzle.goal.join('  ·  ')),
      const SizedBox(height: 8),
      _Tokens([for (final value in puzzle.tube) _Tile('$value', round: true)]),
      const SizedBox(height: 8),
      _Caption(
        L.t('workshopIncoming'),
        puzzle.feed.skip(puzzle.index).join('  ·  '),
      ),
    ],
    final TwoCriteria puzzle => [
      Text(L.t('workshopPrimarySecondary')),
      const SizedBox(height: 8),
      _Tokens([
        for (var i = 0; i < puzzle.cards.length; i++)
          _Tile(
            i < puzzle.order.length
                ? _pair(puzzle.cards[puzzle.order[i]])
                : '·',
          ),
      ]),
    ],
    final Intersections puzzle => [
      _Caption(
        L.t('workshopFeatures'),
        puzzle.won ? '✓' : puzzle.label(puzzle.items[puzzle.index]).nonEmpty,
      ),
      const SizedBox(height: 6),
      _Caption(
        L.t('workshopClassified'),
        '${puzzle.index} / ${puzzle.items.length}',
      ),
    ],
    final IntersectionEvidence puzzle => [
      for (final (i, group) in puzzle.groups.indexed)
        _Caption(_id(i), group.join(' · ')),
      _Caption(
        L.t('workshopClassifyItem'),
        puzzle.won ? '✓' : '${puzzle.items[puzzle.index]}',
      ),
    ],
    final Seating puzzle => [
      _SeatingRing(puzzle),
      _Caption(
        L.t('workshopAllowedPairs'),
        puzzle.links
            .map((edge) => '${_id(edge.$1)}–${_id(edge.$2)}')
            .join(' · '),
      ),
    ],
    final Kits puzzle => [
      _Caption(L.t('workshopSupply'), _resources(puzzle.remaining)),
      const SizedBox(height: 8),
      _Caption(
        L.t('workshopKitsGoal'),
        '${puzzle.completed} / ${puzzle.target}',
      ),
    ],
    final ParkingStacks puzzle => [
      _Caption(
        puzzle.arriving ? L.t('workshopArrivals') : L.t('workshopDepartures'),
        puzzle.arriving
            ? List.generate(
                puzzle.departure.length - puzzle.arrived,
                (i) => _id(i + puzzle.arrived),
              ).join('  →  ')
            : puzzle.departure.skip(puzzle.departed).map(_id).join('  →  '),
      ),
      const SizedBox(height: 8),
      _Tokens([
        for (final (i, stack) in puzzle.stacks.indexed)
          _StackLane(i, stack, puzzle.capacity[i]),
      ]),
    ],
    final WeightBins puzzle => [
      _Caption(
        L.t('workshopIncomingWeight'),
        puzzle.weights.skip(puzzle.index).join('  →  '),
      ),
      const SizedBox(height: 8),
      _Tokens([
        for (final (i, load) in puzzle.loads.indexed)
          _Tile(
            '№ ${i + 1}\n$load / ${puzzle.capacity}',
            highlighted: load > 0,
          ),
      ]),
      const SizedBox(height: 8),
      _Caption(L.t('workshopBinLimit'), '${puzzle.used} / ${puzzle.limit}'),
    ],
    final Preferences puzzle => [
      _Caption(
        L.t('workshopRecipient'),
        puzzle.order.length < puzzle.scores.length
            ? '№ ${puzzle.order.length + 1}'
            : '·',
      ),
      const SizedBox(height: 6),
      _Tokens([
        for (final id in puzzle.order) _Tile(_id(id), highlighted: true),
      ]),
      _Caption(L.t('workshopPointsGoal'), '${puzzle.score} / ${puzzle.target}'),
    ],
    final FirstFit puzzle => [
      for (final (i, width) in puzzle.widths.indexed)
        _GapLane(i, width, puzzle.slots[i], puzzle.blocks),
    ],
    final CoinCycle puzzle => [
      _Caption(L.t('workshopSlots'), ''),
      const SizedBox(height: 6),
      _Tokens([
        for (final (i, value) in puzzle.slots.indexed)
          _Tile('${i + 1}\n${value ?? '·'}', highlighted: value == i + 1),
      ]),
      const SizedBox(height: 8),
      _Caption(L.t('workshopBuffer'), '${puzzle.buffer ?? '·'}'),
    ],
    final QueueMerge puzzle => [
      _Caption(L.t('workshopOutputOrder'), puzzle.target.join('  →  ')),
      _Caption(
        L.t('workshopOutput'),
        puzzle.target.take(puzzle.emitted).join('  →  '),
      ),
      for (final (i, lane) in puzzle.rows.indexed)
        _Caption('№ ${i + 1}', lane.skip(puzzle.taken(i)).join('  →  ')),
    ],
    final RunScore puzzle => [
      _Tokens([
        for (final (i, value) in puzzle.row.indexed)
          _Tile(
            '${i + 1}\n${_id(value - 1)}',
            highlighted: puzzle.changed.contains(i),
          ),
      ]),
      _Caption(
        L.t('workshopReplacement'),
        puzzle.replacements
            .skip(puzzle.changed.length)
            .map((value) => _id(value - 1))
            .join('  →  '),
      ),
      _Caption(L.t('workshopPointsGoal'), '${puzzle.score} / ${puzzle.target}'),
    ],
    final RailTransfer puzzle => [
      _Caption(L.t('workshopFirstDepotGoal'), puzzle.target.join('  ·  ')),
      _Caption(L.t('workshopMainLine'), '←  ${puzzle.rail.join('  ·  ')}'),
      for (final (i, lane) in puzzle.depots.indexed)
        _Caption('№ ${i + 1}', lane.join('  ·  ')),
    ],
    final DominoChain puzzle => [
      _Caption(L.t('workshopDominoChain'), ''),
      _Tokens([
        for (final action in puzzle.order)
          _Tile(_pair(puzzle.oriented(action))),
      ]),
    ],
    final CrewSchedule puzzle => [
      _Caption(
        L.t('workshopCrewLimit'),
        'A × ${puzzle.capacityA} · B × ${puzzle.capacityB}',
      ),
      for (final (i, work) in puzzle.jobs.indexed)
        _Caption(
          '${_id(i)} · ${work.days} · A × ${work.crewA} · B × ${work.crewB}'
          "${work.after == null ? '' : " · ${L.f('workshopAfterJob', {'job': _id(work.after!)})}"}",
          i < puzzle.starts.length
              ? '${puzzle.starts[i] + 1}–${puzzle.starts[i] + work.days}'
              : i == puzzle.starts.length
              ? L.t('workshopSelectDay')
              : '',
        ),
      _Caption(L.t('workshopDeadline'), '${puzzle.deadline}'),
    ],
    final CrewIntervals puzzle => [
      _Caption(L.t('workshopShiftsGoal'), '${puzzle.count} / ${puzzle.target}'),
      _Tokens([
        for (final (i, shift) in puzzle.shifts.indexed)
          if (puzzle.used(i))
            _Tile('${shift.$1}–${shift.$2}', highlighted: true),
      ]),
    ],
    final DecisionSort puzzle => [
      _Caption(
        L.t('workshopFeatures'),
        puzzle.won ? '✓' : puzzle.label(puzzle.items[puzzle.index]).nonEmpty,
      ),
      for (final rule in _decisionPaths(puzzle.rules, const []))
        Text(rule, textAlign: TextAlign.center),
      _Caption(
        L.t('workshopClassified'),
        '${puzzle.index} / ${puzzle.items.length}',
      ),
    ],
    final ConditionalKit puzzle => [
      _Caption(
        L.t('workshopBouquetSize'),
        '${puzzle.order.length} / ${puzzle.total}',
      ),
      _Caption(
        L.t('workshopSupply'),
        [
          for (final (i, stock) in puzzle.stock.indexed)
            '${_flowerLabel(i)} × ${stock - puzzle.countOf(i)}',
        ].join('  ·  '),
      ),
      Text(
        L.f('workshopFlowerCounts', {
          'a': '${puzzle.minimumA}',
          'b': '${puzzle.minimumB}',
        }),
      ),
      _Tokens([
        for (final item in puzzle.order)
          _Tile(_flowerLabel(item), highlighted: true),
      ]),
    ],
    final Subsequence puzzle => [
      _Caption(
        puzzle.increasing
            ? L.t('workshopIncreasing')
            : L.t('workshopDecreasing'),
        puzzle.queue.skip(puzzle.index).join('  →  '),
      ),
      _Tokens([
        for (final bead in puzzle.selected)
          _Tile('$bead', round: true, highlighted: true),
      ]),
      _Caption(
        puzzle.byLength ? L.t('workshopBeadCount') : L.t('workshopBeadSum'),
        '${puzzle.score} / ${puzzle.target}',
      ),
    ],
    final Dispatch puzzle => [
      _Caption(L.t('workshopQueueCutoff'), '${puzzle.cutoff}'),
      const SizedBox(height: 6),
      for (final (i, lane) in puzzle.lanes.indexed)
        _Caption(
          '№ ${i + 1}   ·   ${puzzle.loads[i]}',
          lane.map(_id).join(' → '),
        ),
      const SizedBox(height: 8),
      _Caption(
        L.t('workshopDispatchGoal'),
        '${puzzle.makespan}  ›  ${puzzle.goal}',
      ),
      Text(L.t('workshopWorkerTimes'), textAlign: TextAlign.center),
    ],
  };
}

String _flowerLabel(int type) => switch (type) {
  0 => L.t('workshopFlowerA'),
  1 => L.t('cosName_accent_rose'),
  _ => L.t('workshopTwig'),
};

Iterable<String> _decisionPaths(SortRule tree, List<String> steps) sync* {
  switch (tree) {
    case SortLeaf(:final zone):
      yield "${steps.join(' → ')}   →   № ${zone + 1}";
    case SortBranch(:final trait, :final yes, :final no):
      yield* _decisionPaths(yes, [...steps, '${_id(trait)} ✓']);
      yield* _decisionPaths(no, [...steps, '${_id(trait)} ×']);
  }
}

extension on String {
  String get nonEmpty => isEmpty ? '∅' : this;
}

class _Caption extends StatelessWidget {
  const _Caption(this.label, this.value);

  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Column(
      children: [
        Text(label, textAlign: TextAlign.center),
        if (value.isNotEmpty)
          Text(
            value,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
      ],
    ),
  );
}

class _Tokens extends StatelessWidget {
  const _Tokens(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 4,
    runSpacing: 4,
    children: children,
  );
}

class _Tile extends StatelessWidget {
  const _Tile(
    this.label, {
    this.highlighted = false,
    this.round = false,
    this.emphasized = false,
  });

  final String label;
  final bool highlighted, round, emphasized;

  @override
  Widget build(BuildContext context) {
    final palette = GamePlaySurface.boardOf(context);
    final shape = round ? 24.0 : 10.0;
    return Container(
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 5),
      decoration: BoxDecoration(
        color: highlighted ? palette.selected : palette.cell,
        border: Border.all(color: palette.boardLine),
        borderRadius: BorderRadius.circular(shape),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: emphasized
              ? Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: highlighted ? palette.onStrong : palette.onCell,
                  fontWeight: FontWeight.bold,
                )
              : TextStyle(color: palette.onCell),
        ),
      ),
    );
  }
}

class _StackLane extends StatelessWidget {
  const _StackLane(this.index, this.vehicles, this.capacity);

  final int index, capacity;
  final List<int> vehicles;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 52,
    child: Column(
      children: [
        Text('№ ${index + 1}  ↑'),
        for (var i = capacity - 1; i >= 0; i--)
          _Tile(i < vehicles.length ? _id(vehicles[i]) : '·'),
      ],
    ),
  );
}

class _GapLane extends StatelessWidget {
  const _GapLane(this.index, this.width, this.items, this.sizes);

  final int index, width;
  final List<int> items, sizes;

  @override
  Widget build(BuildContext context) {
    final spare = width - items.fold<int>(0, (total, id) => total + sizes[id]);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(width: 25, child: Text('${index + 1}.')),
          for (final id in items)
            Expanded(flex: sizes[id], child: _Tile(_id(id), highlighted: true)),
          if (spare > 0) Expanded(flex: spare, child: _Tile('$spare')),
        ],
      ),
    );
  }
}

class _SeatingRing extends StatelessWidget {
  const _SeatingRing(this.board);

  final Seating board;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 154,
    child: Stack(
      alignment: Alignment.center,
      children: [
        const Icon(Icons.table_restaurant_outlined, size: 30),
        for (var i = 0; i < board.count; i++)
          Transform.translate(
            offset: Offset(
              53 * math.sin(i * 2 * math.pi / board.count),
              -53 * math.cos(i * 2 * math.pi / board.count),
            ),
            child: SizedBox.square(
              dimension: 34,
              child: _Tile(
                i < board.order.length ? _id(board.order[i]) : '·',
                round: true,
                highlighted: i == 0,
              ),
            ),
          ),
      ],
    ),
  );
}
