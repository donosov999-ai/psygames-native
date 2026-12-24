import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../shell/game_preset.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/credit_service.dart';
import '../../shell/trail/progress.dart';
import 'trail_source_credit.dart';

const sortingCreditHub = 'sorting_hub_trail';
const sortingTrailAsset = 'assets/levels/sorting-trail-candidate.json';

final _services = Expando<Future<TrailCreditService>>();
final _catalogs = <String, Map<String, Object?>>{};

TrailSourceKey _key(SortingStockRef source) => (
  gameId: source.gameId,
  modeId: source.modeId,
  sourceLevelId: '${source.sourceLevelId}',
  difficultyVersion: 'sorting-stock-v1',
  variantKey: source.sourceVersion,
);

Future<Map<String, Object?>> _catalog(String asset) async =>
    _catalogs[asset] ??= await rootBundle.loadStructuredData(
      asset,
      (raw) async => (jsonDecode(raw) as Map).cast<String, Object?>(),
    );

Future<void> _loadBank(SortingTrailBank bank) async {
  await _catalog('assets/levels/${bank.asset}');
  if (bank.personalAsset case final own?) await _catalog('assets/levels/$own');
}

/// Источник уровня, если в личной лестнице стоит та же доска, что и в тропе.
TrailSourceKey? _sharedSource(SortingTrailBank bank, int level) {
  final source = _source(bank, level);
  final own = bank.personalAsset;
  if (own == null || source == null) return source;
  return source == _source(bank, level, asset: own) ? source : null;
}

TrailSourceKey? _source(SortingTrailBank bank, int level, {String? asset}) {
  final catalog = _catalogs['assets/levels/${asset ?? bank.asset}'];
  if (catalog == null) return null;
  final reference = bank.stockRef(
    actualMode: bank.modeId,
    catalog: catalog,
    level: level,
    fingerprint: sortingBoardFingerprint,
  );
  return reference == null ? null : _key(reference);
}

Future<TrailCreditService> sortingCreditService(SharedState state) =>
    _services[state] ??= _register(state);

Future<TrailCreditService> _register(SharedState state) async {
  try {
    final index = await _catalog(sortingTrailAsset);
    final tasks = <TrailTask>[];
    final allowed = <TrailSourceKey>{};
    // Доска личной лестницы другая: шаг помнит свои звёзды, но лестнице их не пишет.
    final trailOnly = <TrailSourceKey>{};
    for (final row in (index['steps'] as List).cast<Map<String, Object?>>()) {
      final candidate = SortingTrailSourceCredit.fromTask(row);
      TrailSourceKey? source;
      if (candidate != null) {
        final bank = SortingTrailBank.values.firstWhere(
          (bank) => bank.gameId == candidate.source.gameId,
        );
        // Goods stores one star map for all of its sets and layouts.
        // Do not write a narrow Mix win into a different personal board.
        if (bank != SortingTrailBank.goods) {
          await _loadBank(bank);
          final actual = _source(bank, candidate.source.sourceLevelId);
          if (actual == _key(candidate.source)) {
            source = actual;
            allowed.add(actual!);
            if (_sharedSource(bank, candidate.source.sourceLevelId) == null) trailOnly.add(actual);
          }
        }
      }
      tasks.add((id: row['taskId'] as String, source: source));
    }
    return TrailCreditService.of(state)..register(
      hub: sortingCreditHub,
      tasks: tasks,
      applySourceCredit: (profile, source, earned) async {
        if (!allowed.contains(source)) {
          throw StateError('Unknown sorting source');
        }
        if (trailOnly.contains(source)) return;
        final store = SharedLevelStore(state, profile: profile);
        final level = int.parse(source.sourceLevelId);
        final stars = await store.readStars(source.gameId);
        if ((stars[level] ?? 0) < earned) {
          await store.writeStars(source.gameId, {...stars, level: earned});
        }
      },
    );
  } catch (_) {
    _services[state] = null;
    rethrow;
  }
}

SortingVictory? captureSortingVictory(
  BuildContext context, {
  required SharedState state,
  required String profile,
  required SortingTrailBank? bank,
  required int actualLevel,
}) {
  if (bank == null ||
      bank == SortingTrailBank.goods ||
      GamePreset.isPreset ||
      GamePreset.isWarmup) {
    return null;
  }
  final guest = LevelTransition.guestWinOf(context);
  final ordinary = !GamePreset.isTransit;
  if (guest == null && !ordinary) return null;
  return (result) async {
    if (result.level != actualLevel || state.activeProfile != profile) return;
    final source = guest != null ? _source(bank, actualLevel) : _sharedSource(bank, actualLevel);
    if (source == null || state.activeProfile != profile || !context.mounted) {
      return;
    }
    if (guest != null) {
      guest(source, result);
    } else {
      await TrailCreditService.of(state).recordSourceVictory(
        profile: profile,
        source: source,
        stars: result.stars,
      );
    }
  };
}

typedef SortingVictory = Future<void> Function(SavedLevelWin);

/// Advance only through consecutive verified steps without touching an
/// existing personal snapshot or jumping over an uncleared board.
Future<void> recoverSortingPersonalLevel(
  SharedState state,
  String profile,
  SortingTrailBank? bank,
  LevelLadder ladder,
) async {
  if (bank == null || GamePreset.isWarmup) return;
  try {
    // Load and validate the source with the board, never during the result.
    // A guest or an unfinished personal round still needs this identity.
    await _loadBank(bank);
    if (GamePreset.isPreset ||
        GamePreset.isTransit ||
        ladder.isReplay ||
        state.get('psygames_resume_${bank.gameId}_${SharedState.progressProfile(profile)}') != null) {
      return;
    }
    final service = await sortingCreditService(state);
    await service.recover(sortingCreditHub, profile);
    final original = ladder.level;
    var level = original;
    while (level < ladder.maxLevel) {
      final source = _sharedSource(bank, level);
      if (source == null || !service.hasSourceVictory(profile, source)) break;
      level++;
    }
    if (level != original && state.activeProfile == profile) {
      await ladder.setLevel(level);
    }
  } catch (error) {
    debugPrint('Sorting credit not ready: ${error.runtimeType}');
  }
}
