import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import '../../shell/shared_state.dart';
import 'levels.dart';
import 'roads.dart';
import 'trail_plan.dart';

String sudokuTrailOrderKey(String profile) =>
    '${SharedState.prefix}sudoku_trail_order_$profile';

class SudokuTrailProfile {
  const SudokuTrailProfile._(
    this.levels,
    this._profile,
    this._previous,
    this._order,
  );

  final SudokuLevels levels;
  final String _profile;
  String get profile => _profile;
  final String? _previous;
  final String _order;

  /// Preview is read-only. Pin the order before a real attempt can advance it.
  Future<bool> remember(SharedState state) async {
    if (state.activeProfile != _profile) return false;
    final key = sudokuTrailOrderKey(_profile);
    final latest = state.get(key);
    if (latest == _order) return true;
    if (latest != _previous) return false;
    await state.set(key, _order);
    return state.activeProfile == _profile;
  }
}

/// Only the unplayed suffix is allowed to follow a new catalog.
Future<SudokuTrailProfile?> openSudokuTrail(
  SharedState state,
  SudokuLevels legacy, {
  AssetBundle? bundle,
}) async {
  final profile = state.activeProfile;
  final key = sudokuTrailOrderKey(profile);
  final saved = state.get(key);
  final authored = SudokuTrailPlan.decode(
    await (bundle ?? rootBundle).loadString(SudokuTrailPlan.asset),
  );
  final previous = saved == null
      ? legacy.legacyOrder()
      : (jsonDecode(saved) as List)
            .map(
              (row) => SudokuTrailStep.fromJson(
                (row as Map).cast<String, Object?>(),
              ),
            )
            .toList();
  final earned = await SudokuRoadStore(
    state,
    defaultSudokuRoad,
    profile: profile,
  ).readStars('sudoku');
  final reached = [
    for (final road in SudokuRoad.values)
      effectiveRoadLevel(state, profile, road),
    ...earned.keys,
  ].reduce(max);
  final order = authored.orderForProfile(
    previousOrder: previous,
    reached: reached,
  );
  final levels = legacy.withTrailOrder(order);
  final encoded = jsonEncode(order.map((step) => step.toJson()).toList());
  if (state.activeProfile != profile) return null;
  return SudokuTrailProfile._(levels, profile, saved, encoded);
}
