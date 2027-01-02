import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/l10n.dart';
import '../../shell/puzzle_pieces.dart';
import '../../shell/shared_state.dart';
import '../sorting_hub/order_course.dart';
import 'model.dart';
import 'registry.dart';

part 'field.dart';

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

String _flowerLabel(int type) => switch (type) {
  0 => L.t('workshopFlowerA'),
  1 => L.t('cosName_accent_rose'),
  _ => L.t('workshopTwig'),
};
