import 'dart:convert';
import 'dart:math';

import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../cats/expert_boards.dart';
import '../cats/ladder.dart';
import '../cats/upper_level_seeds.dart';
import '../puzzles/engine.dart';
import '../puzzles/ladder.dart';
import '../puzzles/size_ladder.dart';
import 'levels.dart';
import 'modes.dart';
import 'trail_plan.dart';

/// Structurally matches the shell's TrailSourceKey. The adapter can land
/// independently of the shared trail ledger.
typedef SudokuTrailSourceKey = ({
  String gameId,
  String modeId,
  String sourceLevelId,
  String difficultyVersion,
  String variantKey,
});

class SudokuTrailBinding {
  const SudokuTrailBinding({
    required this.step,
    required this.definition,
    this.progressId,
    this.trailOnlyReason,
  });

  final SudokuTrailStep step;
  final SudokuTrailSourceKey definition;
  final String? progressId;
  final String? trailOnlyReason;

  /// The released map used this tuple as its identity. Display position is
  /// intentionally absent, including for the two aliases of the intro track.
  String get taskId => step.taskId;
  SudokuTrailSourceKey? get source => progressId == null ? null : definition;

  ({String id, SudokuTrailSourceKey? source}) get task =>
      (id: taskId, source: source);

  Map<String, Object?> toJson() => {
    'id': taskId,
    'route': step.route,
    'trailTrack': step.track.name,
    'gameId': definition.gameId,
    'modeId': definition.modeId,
    'sourceLevelId': definition.sourceLevelId,
    'difficultyVersion': definition.difficultyVersion,
    'variantKey': definition.variantKey,
    'credit': source == null ? 'trailOnly' : 'shared',
    if (progressId != null) 'progressId': progressId,
    if (trailOnlyReason != null) 'reason': trailOnlyReason,
  };
}

/// Resolves published rows using the same catalogs as the playable screens.
/// Position and player data are outside this inventory.
class SudokuTrailSources {
  SudokuTrailSources._(this._sudoku, this._sideModes, this._tatham);

  static Future<SudokuTrailSources> load(TathamEngine engine) async {
    final sudoku = await SudokuLevels.load();
    final side = await SideModes.load();
    await PuzzleModes.load();
    return SudokuTrailSources._(sudoku, side, engine);
  }

  final SudokuLevels _sudoku;
  final SideModes _sideModes;
  final TathamEngine _tatham;
  final _regular = <String, List<PuzzleStep>>{};

  static int get catsLevels =>
      max(
        catsExpertFirstLevel + catsExpertBoards.length,
        catsUpperFirstLevel + catsUpperSeeds.length,
      ) -
      1;

  List<PuzzleStep> _regularPuzzleSteps(PuzzleMode mode) =>
      _regular.putIfAbsent(mode.engineName, () {
        final index = _tatham.indexOf(mode.engineName);
        if (index < 0) {
          throw StateError('Missing Tatham game: ${mode.engineName}');
        }
        return resolveSteps(mode, _tatham, index);
      });

  int regularLevels(String route) {
    final uri = Uri.parse(route);
    final mode = uri.queryParameters['mode'];
    return switch (uri.path) {
      SudokuTrailPlan.sudoku =>
        mode == null
            ? _sudoku.lastLevel
            : _sideModes.authoredSteps(sideModeFrom(mode)!),
      '/games/cats' => catsLevels,
      '/games/puzzles' => _regularPuzzleSteps(PuzzleModes.all[mode]!).length,
      _ => throw FormatException('Unknown Sudoku trail source: $route'),
    };
  }

  /// Catalog for the shared generator. The hub is free to leave authored
  /// levels out of its opening; this inventory only reports what can play.
  List<SudokuTrailBinding> regularCatalog(String route) {
    final count = regularLevels(route);
    return List.unmodifiable([
      for (var level = 1; level <= count; level++)
        describe(SudokuTrailStep(route, level)),
    ]);
  }

  SudokuTrailBinding describe(SudokuTrailStep step) {
    final uri = Uri.parse(step.route);
    final mode = uri.queryParameters['mode'];
    return switch (uri.path) {
      SudokuTrailPlan.sudoku =>
        mode == null ? _hostBoard(step) : _sideBoard(step, sideModeFrom(mode)!),
      '/games/cats' => _catsBoard(step),
      '/games/puzzles' => _puzzleBoard(step, PuzzleModes.all[mode]!),
      _ => throw FormatException('Unknown Sudoku trail source: ${step.route}'),
    };
  }

  SudokuTrailBinding _hostBoard(SudokuTrailStep step) {
    RangeError.checkValueInInterval(step.level, 1, _sudoku.lastLevel);
    final cfg = _sudoku.config(step.level);
    return _binding(
      step,
      gameId: 'sudoku',
      modeId: 'host-ladder',
      version: 'sudoku-ladder-20261008',
      variant: [
        cfg.variant,
        cfg.n,
        cfg.br,
        cfg.bc,
        cfg.lives,
        cfg.hintMax,
        if (cfg.fromBank)
          for (final shift in [-1, 0, 1])
            _sudoku.bankRating(step.level, shift: shift),
      ],
      trailOnly: 'hostLadderNoSeparateEquivalent',
    );
  }

  SudokuTrailBinding _sideBoard(SudokuTrailStep step, SideMode mode) {
    if (mode != SideMode.killer &&
        mode != SideMode.towers &&
        mode != SideMode.unequal) {
      throw FormatException('Unpublished side-mode source: ${step.route}');
    }
    final name = sideModeName(mode);
    final id = 'sudoku_$name';
    if (step.track == SudokuTrailTrack.intro) {
      RangeError.checkValueInInterval(step.level, 1, sudokuGrowthSteps);
      final size = sudokuSizeAt(step.level);
      if (_sideModes.sizesFor(mode).length != sudokuGrowthSteps ||
          !_sideModes.sizesFor(mode).contains(size)) {
        throw FormatException('Size ladder cannot open ${step.identity}');
      }
      return _binding(
        step,
        gameId: 'sudoku',
        modeId: '$name/intro',
        version: 'sudoku-size-banks-v1',
        variant: [
          size,
          mode == SideMode.towers ? SideModes.towerAsset : SideModes.sizesAsset,
          for (final board in _sideModes.sizedBoardsFor(mode, size))
            _sideDefinition(board),
        ],
        progressId: sudokuGrowthId(mode),
      );
    }
    if (step.track != SudokuTrailTrack.regular) {
      throw FormatException('Invalid native Sudoku track: ${step.identity}');
    }
    final boards = _sideModes.boardsFor(mode, step.level);
    if (step.level < 1 || boards == 0) {
      throw FormatException('Missing native Sudoku board: ${step.identity}');
    }
    return _binding(
      step,
      gameId: 'sudoku',
      modeId: '$name/regular',
      version: 'sudoku-mode-banks-20261210',
      variant: [
        for (var index = 0; index < boards; index++)
          if (_sideModes.boardAt(mode, step.level, index) case final board?)
            _sideDefinition(board),
      ],
      progressId: id,
    );
  }

  List<Object> _sideDefinition(SideBoard board) => [
    board.n,
    board.br,
    board.bc,
    board.puzzle,
    board.solution,
    board.geometryJson,
  ];

  SudokuTrailBinding _catsBoard(SudokuTrailStep step) {
    if (step.track == SudokuTrailTrack.intro) {
      RangeError.checkValueInInterval(step.level, 1, catsSizeLadderLength);
      return _binding(
        step,
        gameId: 'cats',
        modeId: 'sizes',
        version: 'cats-size-v1',
        variant: [step.level + 3, catsSizeSeedsAt(step.level)],
        progressId: catsSizeLadderId,
      );
    }
    if (step.track != SudokuTrailTrack.regular) {
      throw FormatException('Invalid Meowdoku track: ${step.identity}');
    }
    RangeError.checkValueInInterval(step.level, 1, catsLevels);
    final upperIndex = step.level - catsUpperFirstLevel;
    final expertIndex = step.level - catsExpertFirstLevel;
    final cfg = catsLevel(step.level);
    final Object parameters;
    final String version;
    if (upperIndex >= 0 && upperIndex < catsUpperSeeds.length) {
      final (cost, variants) = catsUpperSeeds[upperIndex];
      version = 'cats50-v1';
      parameters = [
        cost,
        for (final (size, seed) in variants) [size, seed],
      ];
    } else if (expertIndex >= 0) {
      version = 'cats-expert-v1';
      parameters = [
        for (final (layout, answer) in catsExpertBoards[expertIndex])
          [layout, answer],
      ];
    } else {
      version = 'cats-window-v1';
      parameters = [cfg.n, cfg.balance, cfg.tier, cfg.minCost, cfg.maxCost];
    }
    return _binding(
      step,
      gameId: 'cats',
      modeId: 'regular',
      version: version,
      variant: parameters,
      progressId: 'cats',
    );
  }

  SudokuTrailBinding _puzzleBoard(SudokuTrailStep step, PuzzleMode mode) {
    return describeTatham(
      step,
      mode,
      regular: step.track == SudokuTrailTrack.regular
          ? _regularPuzzleSteps(mode)
          : const [],
    );
  }

  /// The fixed intro and counting catalogues don't need a live engine to
  /// establish the expected identity of a guest task.
  static SudokuTrailBinding describeTatham(
    SudokuTrailStep step,
    PuzzleMode mode, {
    List<PuzzleStep> regular = const [],
  }) {
    final name = mode.engineName;
    final track = step.track;
    final isRegular = track == SudokuTrailTrack.regular;
    final sizes = puzzleSizeLadder(name);
    final catalog = switch (track) {
      SudokuTrailTrack.regular => regular,
      SudokuTrailTrack.intro => sizes,
      SudokuTrailTrack.counting => sudokuCountingTrailSteps(name),
    };
    RangeError.checkValueInInterval(step.level, 1, catalog.length);
    final board = catalog[step.level - 1];
    // Match the deal, not its position. An ambiguous match cannot be credited.
    final introMatch = track == SudokuTrailTrack.counting && board.seed != null
        ? sizes.indexed
              .where((entry) => entry.$2.previewKey == board.previewKey)
              .singleOrNull
        : null;
    final shared = track != SudokuTrailTrack.counting || introMatch != null;
    return _binding(
      step,
      gameId: 'puzzles',
      modeId:
          '$name/${isRegular
              ? 'regular'
              : shared
              ? 'intro'
              : 'counting'}',
      version: 'tatham-preset-v1',
      variant: [board.params, board.seed],
      sourceLevel: introMatch == null ? null : introMatch.$1 + 1,
      progressId: !shared
          ? null
          : isRegular
          ? mode.levelKey
          : puzzleSizeLevelKey(mode.levelKey),
      trailOnly: shared ? null : 'countingBoardHasNoStandaloneEquivalent',
    );
  }

  static SudokuTrailBinding _binding(
    SudokuTrailStep step, {
    required String gameId,
    required String modeId,
    required String version,
    required Object variant,
    int? sourceLevel,
    String? progressId,
    String? trailOnly,
  }) => SudokuTrailBinding(
    step: step,
    definition: (
      gameId: gameId,
      modeId: modeId,
      sourceLevelId: '${sourceLevel ?? step.level}',
      difficultyVersion: version,
      variantKey: jsonEncode(variant),
    ),
    progressId: progressId,
    trailOnlyReason: trailOnly,
  );
}

/// Proof for a freshly opened, seeded introductory puzzle. A preset's name or
/// level alone doesn't prove the deal opened by the engine.
SudokuTrailSourceKey? tathamIntroSource(
  PuzzleMode mode,
  String params,
  int? seed,
) {
  if (seed == null) return null;
  final matched = puzzleSizeLadder(mode.engineName).indexed
      .where((entry) => entry.$2.params == params && entry.$2.seed == seed)
      .singleOrNull;
  if (matched == null) return null;
  return SudokuTrailSources.describeTatham(
    SudokuTrailStep('/games/puzzles', matched.$1 + 1, SudokuTrailTrack.intro),
    mode,
  ).source;
}

/// Source-side endpoint for the shell ledger. It accepts only exact verified
/// definitions. Cursor, resume data, statistics and rewards are separate.
class SudokuTrailSourceProgress {
  SudokuTrailSourceProgress(this.state, Iterable<SudokuTrailBinding> bindings)
    : _bindings = {for (final binding in bindings) ?binding.source: binding};

  final SharedState state;
  final Map<SudokuTrailSourceKey, SudokuTrailBinding> _bindings;

  int starsFor(String profile, SudokuTrailSourceKey source) {
    final binding = _bindings[source];
    if (binding == null) return 0;
    final stars = decodeLevelStars(state.get(_starsKey(profile, binding)));
    return (stars[int.parse(source.sourceLevelId)] ?? 0).clamp(0, 3);
  }

  Future<void> applySourceCredit(
    String profile,
    SudokuTrailSourceKey source,
    int stars,
  ) async {
    final binding = _bindings[source];
    if (profile.isEmpty || binding == null || stars < 1 || stars > 3) {
      throw ArgumentError('Unverified Sudoku trail credit: $source');
    }
    final key = _starsKey(profile, binding);
    final existing = decodeLevelStars(state.get(key));
    final level = int.parse(source.sourceLevelId);
    if ((existing[level] ?? 0) >= stars) return;
    await state.set(key, encodeLevelStars({...existing, level: stars}));
  }

  String _starsKey(String profile, SudokuTrailBinding binding) =>
      '${SharedState.prefix}${binding.progressId}_stars_$profile';
}
