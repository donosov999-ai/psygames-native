import 'dart:math' as math;

import 'archive_exercises.dart';

enum ChampionshipCountMode {
  flash('/games/math-sprint?mode=flash-sum', 'flash_sum'),
  weekday('/games/calendar-weekday', 'calendar_weekday'),
  roots('/games/math-sprint?mode=decimal-roots', 'decimal_roots'),
  signed('/games/math-sprint?mode=signed-expressions', 'signed_expressions'),
  digits('/games/math-sprint?mode=digit-filter', 'digit_filter'),
  fractionCompare.archive(ArchiveExerciseKind.fractions),
  largestResult.archive(ArchiveExerciseKind.largest),
  closestDenominator.archive(ArchiveExerciseKind.denominator),
  fractionSum.archive(ArchiveExerciseKind.numerator),
  productRoot.archive(ArchiveExerciseKind.factorRoot),
  divisionRemainder.archive(ArchiveExerciseKind.remainder),
  productCheck.archive(ArchiveExerciseKind.verify);

  const ChampionshipCountMode(this._route, this._gameId) : exercise = null;
  const ChampionshipCountMode.archive(this.exercise)
    : _route = null,
      _gameId = null;

  final String? _route;
  final String? _gameId;
  final ArchiveExerciseKind? exercise;

  String get route => _route ?? '/games/math-sprint?mode=${exercise!.mode}';
  String get gameId => _gameId ?? exercise!.progressId;
  int get levelCount => switch (this) {
    ChampionshipCountMode.roots || ChampionshipCountMode.digits => 24,
    _ => championshipCountLevels,
  };
}

const championshipCountLevels = 12;

// Original exercises. Only the length changes between flash groups.
const flashRounds = [
  [3, 7, 2],
  [4, 8, 7],
  [6, 1, 5],
  [9, 6, 3],
  [5, 8, 1, 6],
  [2, 7, 9, 5],
  [9, 1, 4, 8],
  [8, 3, 6, 7],
  [3, 8, 6, 9, 4],
  [7, 2, 8, 5, 6],
  [9, 5, 3, 8, 2],
  [6, 9, 4, 7, 5],
];

const _dates = [
  (2027, 1, 2),
  (2027, 1, 4),
  (2027, 1, 7),
  (2027, 1, 9),
  (2027, 2, 1),
  (2027, 3, 1),
  (2026, 12, 31),
  (2027, 1, 1),
  (2028, 2, 29),
  (2000, 2, 29),
  (1900, 3, 1),
  (2100, 3, 1),
];

DateTime championshipDate(int level) {
  final (year, month, day) = _dates[level - 1];
  return DateTime.utc(year, month, day);
}

const _calendarAnchors = [
  (2027, 1, 1),
  (2027, 1, 1),
  (2027, 1, 1),
  (2027, 1, 1),
  (2027, 1, 29),
  (2027, 2, 26),
  (2026, 12, 28),
  (2026, 12, 28),
  (2028, 2, 28),
  (2000, 2, 28),
  (1900, 2, 28),
  (2100, 2, 28),
];

DateTime championshipAnchor(int level) {
  final (year, month, day) = _calendarAnchors[level - 1];
  return DateTime.utc(year, month, day);
}

const _roots = [2, 5, 7, 10, 13, 19, 28, 35, 48, 63, 75, 97];

// Values precomputed to avoid rounding differences between targets.
const _rootHundredths = [
  141,
  224,
  265,
  316,
  361,
  436,
  529,
  592,
  693,
  794,
  866,
  985,
];

const _reciprocalRadicands = [
  146,
  173,
  212,
  265,
  317,
  378,
  415,
  486,
  590,
  663,
  752,
  861,
];

const _signed = [
  (7, 2, 9),
  (4, 3, 8),
  (6, 1, 9),
  (8, 4, 7),
  (12, 7, 9),
  (14, 5, 12),
  (9, 8, 3),
  (16, 9, 11),
  (24, 12, 16),
  (19, 17, 8),
  (32, 19, 15),
  (26, 13, 20),
];

const _filters = [
  (10, 19, 4),
  (20, 29, 7),
  (30, 39, 9),
  (40, 49, 12),
  (10, 29, 5),
  (20, 49, 8),
  (30, 59, 9),
  (40, 69, 12),
  (10, 59, 7),
  (20, 79, 11),
  (30, 89, 13),
  (40, 99, 15),
];

const _pairFilters = [
  (1020, 1039, 7),
  (1120, 1159, 11),
  (1200, 1249, 10),
  (1280, 1329, 12),
  (1400, 1479, 13),
  (1570, 1649, 16),
  (2110, 2229, 12),
  (2340, 2459, 15),
  (3060, 3219, 13),
  (4150, 4329, 14),
  (5430, 5669, 20),
  (6870, 7119, 21),
];

bool matchesDigitFilter(int value, int sum) =>
    value ~/ 10 + value % 10 == sum && value ~/ 10 != value % 10;

bool matchesDigitPairFilter(int value, int sum) {
  final digits = [
    value ~/ 1000,
    value ~/ 100 % 10,
    value ~/ 10 % 10,
    value % 10,
  ];
  return digits.toSet().length == 3 && digits.reduce((a, b) => a + b) == sum;
}

String isoDay(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String championshipPrompt(ChampionshipCountMode mode, int level) {
  final index = level - 1;
  return switch (mode) {
    ChampionshipCountMode.flash => '${flashRounds[index].length}',
    ChampionshipCountMode.weekday => isoDay(championshipDate(level)),
    ChampionshipCountMode.roots =>
      index < _roots.length
          ? '√${_roots[index]}'
          : '1000 / √${_reciprocalRadicands[index - _roots.length]}',
    ChampionshipCountMode.signed => switch (_signed[index]) {
      (final a, final b, final c) => '$a − ($b + $c)',
    },
    ChampionshipCountMode.digits => switch (index < _filters.length
        ? _filters[index]
        : _pairFilters[index - _filters.length]) {
      (final start, final end, final sum) => '$start–$end · Σ = $sum',
    },
    _ => archiveExercise(mode.exercise!, level).prompt,
  };
}

int championshipAnswer(ChampionshipCountMode mode, int level) {
  final index = level - 1;
  return switch (mode) {
    ChampionshipCountMode.flash => flashRounds[index].fold(
      0,
      (total, value) => total + value,
    ),
    ChampionshipCountMode.weekday => championshipDate(level).weekday,
    ChampionshipCountMode.roots =>
      index < _rootHundredths.length
          ? _rootHundredths[index]
          : (100000 /
                    math.sqrt(
                      _reciprocalRadicands[index - _rootHundredths.length],
                    ))
                .round(),
    ChampionshipCountMode.signed => switch (_signed[index]) {
      (final a, final b, final c) => a - b - c,
    },
    ChampionshipCountMode.digits => _filterAnswer(index),
    _ => archiveExercise(mode.exercise!, level).answer,
  };
}

int _filterAnswer(int index) {
  final pairs = index >= _filters.length;
  final (start, end, sum) = pairs
      ? _pairFilters[index - _filters.length]
      : _filters[index];
  final matches = pairs ? matchesDigitPairFilter : matchesDigitFilter;
  return [
    for (var value = start; value <= end; value++)
      if (matches(value, sum)) value,
  ].length;
}

int? parseChampionshipAnswer(ChampionshipCountMode mode, String draft) {
  if (mode != ChampionshipCountMode.roots) return int.tryParse(draft);
  final fixed = RegExp(r'^(\d{1,2})\.(\d\d)$').firstMatch(draft);
  if (fixed == null) return null;
  return int.parse(fixed[1]!) * 100 + int.parse(fixed[2]!);
}

/// A root is a complete attempt at exactly two decimal places. For integer
/// input, a wrong value may still be a prefix, so only an exact match is
/// automatically graded. The keypad's completion action grades other drafts.
int? completedChampionshipNumber(
  ChampionshipCountMode mode,
  int level,
  String draft,
) {
  final answer = parseChampionshipAnswer(mode, draft);
  return answer == null ||
          (mode != ChampionshipCountMode.roots &&
              answer != championshipAnswer(mode, level))
      ? null
      : answer;
}
