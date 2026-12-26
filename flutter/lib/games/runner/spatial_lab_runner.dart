import 'dart:convert';

import 'package:flutter/services.dart';

import '../spatial_lab/board.dart';
import '../spatial_lab/deal.dart';
import '../spatial_lab/net.dart';
import '../spatial_lab/netslide.dart' show sourceAt;
import '../spatial_lab/twiddle.dart' show BankEntry;
import 'pilot_run.dart';
import 'reactive_lane_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Selection names the real board target. A crossing then submits exactly one
/// original command: turn a block/pipe, or shift a complete row/column.
class SpatialLabRunner extends ReactiveLaneRun {
  SpatialLabRunner(this.mode, this.seed, {this.banks = LabBanks.empty})
    : super(772 + mode.index) {
    restart();
  }

  final LabMode mode;
  final int seed;
  final LabBanks banks;
  late Deal deal;
  late int selection;
  Set<int> connected = const {};
  int leaks = 0;
  bool _won = false;

  LabTask get task => deal.task!;
  Board get board => deal.state.present;
  int get moves => deal.state.past.length;
  bool get pipes => isNetwork(mode);
  bool get shifts => isShift(mode);
  static const blank = '—';
  static const rotateArrows = ['↶', blank, '↷'];
  static const shiftArrows = ['←', '↑', '↓', '→'];

  bool get canEditBoard => phase == RunnerPhase.running && aimedGate == null;
  bool get canUndo => canEditBoard && deal.state.past.isNotEmpty;
  bool get canRedo => canEditBoard && deal.state.future.isNotEmpty;

  @override
  int get possible => board.cells.length;
  @override
  int get goal => possible;
  @override
  int get score => pipes
      ? connected.length
      : board.cells.indexed
            .where((entry) => entry.$1 == entry.$2.id && entry.$2.turns == 0)
            .length;
  @override
  double get progress => (score / possible).clamp(0.0, _won ? 1.0 : .95);
  @override
  bool get inputUnlocked => true;
  @override
  double get stationGap => 11;

  /// The original source derives the starting selection from its guide and
  /// locks fixed pipes. The guide does not auto-submit any move.
  @override
  void resetBoard() {
    resetClock();
    deal = createDeal(mode, seed, level: 1, banks: banks);
    selection = deal.selection;
    _refresh();
  }

  void _refresh() {
    _won = labWon(mode, board);
    if (pipes) {
      final water = network(board, sourceAt(board));
      connected = water.connected;
      leaks = water.leaks;
    }
  }

  int targetFor(int cell) {
    if (mode != LabMode.twiddle) return cell;
    final r = (cell ~/ board.width).clamp(0, board.height - 2);
    final c = (cell % board.width).clamp(0, board.width - 2);
    return board.at(r, c);
  }

  bool maySelect(int cell) =>
      cell >= 0 && cell < possible && !task.locked.contains(targetFor(cell));

  void selectCell(int cell) {
    if (canEditBoard && maySelect(cell)) selection = targetFor(cell);
  }

  bool highlights(int cell) {
    if (mode != LabMode.twiddle) return cell == selection;
    final r = cell ~/ board.width - selection ~/ board.width;
    final c = cell % board.width - selection % board.width;
    return r >= 0 && r < 2 && c >= 0 && c < 2;
  }

  Command? commandFor(int lane) {
    if (task.locked.contains(selection)) return null;
    final row = selection ~/ board.width;
    final col = selection % board.width;
    if (shifts) {
      return switch (lane) {
        0 => Command.line(CommandKind.row, row, amount: -1),
        1 => Command.line(CommandKind.column, col, amount: -1),
        2 => Command.line(CommandKind.column, col),
        3 => Command.line(CommandKind.row, row),
        _ => null,
      };
    }
    if (lane != 0 && lane != 2) return null;
    final amount = lane == 0 ? -1 : 1;
    return mode == LabMode.net
        ? Command.tile(selection, amount: amount)
        : Command.block(row: row, col: col, amount: amount);
  }

  @override
  RunnerQuestion nextStation() =>
      RunnerQuestion('', shifts ? shiftArrows : rotateArrows, -1);

  @override
  bool canAim(int lane) => super.canAim(lane) && commandFor(lane) != null;
  @override
  bool tick(double seconds) => true;

  @override
  RoadStatus? submitGate(int lane) {
    final move = commandFor(lane);
    if (move == null) return null;
    deal.state.commit(move);
    _refresh();
    if (!_won) emitCue(RunnerCueKind.boardMove);
    return _won ? finish(true) : null;
  }

  void undo() {
    if (!canUndo) return;
    deal.state.undo();
    _refresh();
  }

  void redo() {
    if (!canRedo) return;
    deal.state.redo();
    _refresh();
  }

  static Future<SpatialLabRunner> load(LabMode mode, int seed) async {
    // Only the two numeric modes have an authored distance bank.
    Future<List<BankEntry>> read(String name) async => BankEntry.parse(
      jsonDecode(
        await rootBundle.loadString(
          'assets/spatial/$name-bank.json',
          cache: false,
        ),
      ) as List,
    );
    final banks = switch (mode) {
      LabMode.twiddle => LabBanks(
        twiddle: await read('twiddle'),
        sixteen: const [],
      ),
      LabMode.sixteen => LabBanks(
        twiddle: const [],
        sixteen: await read('sixteen'),
      ),
      _ => LabBanks.empty,
    };
    return SpatialLabRunner(mode, seed, banks: banks);
  }
}
