import 'dart:math';

import '../../shell/preset_cap.dart';

const int proofMaxLevel = 15;

/// Уровень: размер поля, время и порог доли найденных.
class ProofLevel {
  const ProofLevel({
    required this.rows,
    required this.cols,
    required this.timeLimitSec,
    required this.minFoundPct,
  });

  final int rows;
  final int cols;

  /// Лимит времени: считается от ЧИСЛА КЛЕТОК и темпа сканирования, а не задан
  /// числом. Темп растёт с уровнем: 1,0 → 0,45 секунды на клетку.
  final int timeLimitSec;

  /// Какую долю целей надо найти, чтобы уровень был взят: 0,8 → 0,9 → 1,0.
  final double minFoundPct;

  int get cells => rows * cols;

  /// УСЛОВИЕ, ПРИ КОТОРОМ СНЯТА МЕРА, — В САМУ ПАРТИЮ.
  Map<String, Object?> get condition => {
    'rows': rows,
    'cols': cols,
    'timeLimitSec': timeLimitSec,
    'minFoundPct': minFoundPct,
  };

  static ProofLevel of(int level) {
    // Поле растёт тремя ступенями: 8×8 → 12×10 → 16×12.
    final rows = level <= 5
        ? 7 + level
        : (level <= 10 ? 4 + level : min(16, 1 + level));
    final cols = level <= 5 ? 8 : (level <= 10 ? 10 : 12);
    final perCellSec = max(0.45, 1.0 - (level - 1) * 0.04);
    return ProofLevel(
      rows: rows,
      cols: cols,
      timeLimitSec: (rows * cols * perCellSec).round(),
      minFoundPct: level <= 5 ? 0.8 : (level <= 10 ? 0.9 : 1.0),
    );
  }

  /// Шаг зарядки — как у веба (`startGame`, ветка `isPreset`): размер из шага, но не выше
  /// освоенного больше чем на ступень (`capPresetByLevel`), и БЕЗ ЛИМИТА ВРЕМЕНИ — сценарий
  /// зарядки рассчитан по времени всей связки. Поле разбирается целиком: порога нет.
  /// Без размера в шаге веб берёт 14×12 (`num('rows', 14)`, `num('cols', 12)`).
  static ProofLevel preset(
    int level, {
    required int wantRows,
    required int wantCols,
  }) {
    final at = ProofLevel.of(level);
    return ProofLevel(
      rows: capPresetByLevel(
        want: wantRows,
        atLevel: at.rows,
        atTop: at.rows >= 16,
      ),
      cols: capPresetByLevel(
        want: wantCols,
        atLevel: at.cols,
        atTop: at.cols >= 12,
      ),
      timeLimitSec: 0,
      minFoundPct: 1,
    );
  }
}
