/// РЕЖИМЫ КЛАССИЧЕСКОЙ ДОСКИ: «Небоскрёбы», «Неравенства», «Киллер» и «Свободно».
///
/// 🔴 «КИЛЛЕР» И «СВОБОДНО» ВЕРНУЛИСЬ 01.10.2026 (задача 55b97845). На веб-экране это два из
/// пяти режимов переключателя; нативный экран перехватил `/games/sudoku`, и до них в
/// приложении стало не дойти. «Киллер» — 12 ступеней `KILLER_LADDER` (классическая доска +
/// суммы поверх), счётчик — ключ веба `psygames_sudoku_killer_step_<профиль>`. «Свободно» —
/// без прогресса: «ступень» = выбранный пресет (1–3 — 6×6 лёгкая/средняя/сложная, 4–6 — 9×9, 7–9 — 4×4, 10–12 — 8×8).
///
/// 🔴 ЭТО НЕ ОТДЕЛЬНЫЕ ИГРЫ, А РЕЖИМЫ ТОГО ЖЕ ЭКРАНА. В вебе они открываются адресом
/// `/games/sudoku?mode=towers` и `?mode=unequal`: та же доска, но правило другое, своя
/// мини-лестница на двенадцать ступеней и свой счётчик. Пока нативный экран их не умел,
/// две карточки развилки «Судоку» тянули человека обратно в веб-половину — ровно то,
/// от чего мы уходим (решение Дениса 23.09: «больше не хочу видеть веб-экраны»).
///
/// Доски возятся данными: выгружены тем же сборщиком, что у веб-экрана
/// (`sideBoardForStep`), в `assets/levels/sudoku-modes.json`.
///
/// ⚠️ СЧЁТЧИК СТУПЕНИ — ПОД ТЕМ ЖЕ КЛЮЧОМ, ЧТО В ВЕБЕ: `psygames_sudoku_<режим>_step_<профиль>`
/// (app/games/sudoku.tsx:818 и :1340). Разойдутся имена — человек, прошедший пять
/// ступеней небоскрёбов в вебе, начнёт нативно с первой, и это будет выглядеть как
/// потерянный прогресс.
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show AssetManifest, rootBundle;

import '../../shell/shared_state.dart';
import '../../shell/soft_entry.dart';
import 'rules.dart';

/// Режим доски. `null` у экрана — обычная лестница.
enum SideMode {
  towers, unequal, killer, free, classic, animals,
  // Варианты лестницы отдельными режимами (решение Дениса 30.12.2026). Имя = имя варианта
  // в данных; в лестнице эти ступени остаются на своих местах.
  diagonal, hyper, jigsaw, argyle, antiking, antiknight,
  nonconsec, evenodd, kropki, xv, thermo, arrow,
  palindrome, renban, whisper, between, lockout, regionsum,
  sandwich, xsums, littlekiller, cipher, fog, chaos,
  thermoknight, thermocage, killerdiag, sandparity, doublers, negators,
  schrodinger,
}

/// Режимы-варианты, от простых правил к двойным.
final sudokuVariantModes = List<SideMode>.unmodifiable(
  SideMode.values.skip(SideMode.diagonal.index),
);

bool isVariantMode(SideMode? mode) => mode != null && mode.index >= SideMode.diagonal.index;

String sideModeName(SideMode m) => m.name;

SideMode? sideModeFrom(String? s) => switch (s) {
      'towers' => SideMode.towers,
      'unequal' => SideMode.unequal,
      'killer' => SideMode.killer,
      'free' => SideMode.free,
      'classic' => SideMode.classic,
      'junior-size' => SideMode.animals,
      _ => sudokuVariantModes.where((mode) => mode.name == s).firstOrNull,
    };

/// Ступеней в мини-лестнице небоскрёбов и неравенств — двенадцать, как в вебе.
const sideSteps = 12;

/// Размерные дорожки классики и зверей содержат шесть ступеней.
int sideStepsOf(SideMode m) => switch (m) {
      SideMode.classic || SideMode.animals => 6,
      _ => sideSteps,
    };

/// Ключи сложностей «Свободно» зовутся из пресета, а не литералом — список для
/// `tools/embed-l10n.mjs` (без него сборщик словаря их не увидит).
const freeDifficultyKeys = <String>['easy', 'medium', 'hard'];

/// Пресет «Свободно» по номеру: размер и ключ сложности словаря.
({int size, String difficulty}) freePreset(int step) {
  final i = step.clamp(1, sideSteps) - 1;
  return (size: const [6, 9, 4, 8][i ~/ 3], difficulty: freeDifficultyKeys[i % 3]);
}

/// Доска режима: задание, решение и его подсказки.
class SideBoard {
  const SideBoard({
    required this.step,
    required this.n,
    required this.br,
    required this.bc,
    required this.puzzle,
    required this.solution,
    required this.geometry,
    this.geometryJson = const {},
    this.tier,
  });

  final int step;

  /// ⚠️ РАЗМЕР У РЕЖИМОВ РАЗНЫЙ, И ЭТО НЕ МЕЛОЧЬ. Небоскрёбы собираются 6×6 (блок 2×3),
  /// неравенства — 9×9 (блок 3×3): замер выгрузки, строки досок 36 и 81 символ. Экран,
  /// считающий девятку у обоих, нарисовал бы небоскрёбам пустые клетки.
  final int n;
  final int br;
  final int bc;
  final List<List<int>> puzzle;
  final List<List<int>> solution;

  /// Подсказки по краям (небоскрёбы), знаки между клетками (неравенства) или клетки-суммы
  /// (киллер).
  final BoardGeometry geometry;

  /// Та же геометрия в форме выгрузки — для снимка незаконченной партии (resume.dart).
  final Map<String, Object?> geometryJson;
  final int? tier;
}

const sudokuGrowthFirstSize = 4;
const sudokuGrowthLastSize = 9;
const sudokuGrowthSteps = sudokuGrowthLastSize - sudokuGrowthFirstSize + 1;

int sudokuSizeAt(int step) => sudokuGrowthFirstSize + step - 1;
String sudokuGrowthId(SideMode mode) => 'sudoku_${mode.name}_growth';

String sudokuSizeTrackKey(SideMode mode, String profile) =>
    SharedState.gamePreferenceKey('sudoku_${mode.name}_track');

bool prefersSudokuGrowth(SharedState state, SideMode mode) {
  final profile = state.activeProfile;
  if (state.get(regularAfterIntroKey(state, 'sudoku_${mode.name}')) == '1' &&
      state.get(sudokuSizeTrackKey(mode, profile)) != 'growth') {
    return false;
  }
  return switch (state.get(sudokuSizeTrackKey(mode, profile))) {
    'growth' => true,
    'legacy' => false,
    _ => state.get('${SharedState.prefix}sudoku_${mode.name}_step_${SharedState.progressProfile(profile)}') == null &&
        state.get('${SharedState.prefix}resume_sudoku_${mode.name}_${SharedState.progressProfile(profile)}') == null,
  };
}

/// Доски режимов — данными.
class SideModes {
  SideModes._(this._boards, this._sizedBoards);

  /// Готовые доски одного режима (`variant_boards.dart`).
  SideModes.of(this._boards) : _sizedBoards = const {};

  /// режим → ступень → доски
  final Map<String, Map<int, List<SideBoard>>> _boards;

  final Map<SideMode, Map<int, List<SideBoard>>> _sizedBoards;

  static const asset = 'assets/levels/sudoku-modes.json';
  static const towerAsset = 'assets/levels/sudoku-towers-sizes.json';

  static const sizesAsset = 'assets/levels/sudoku-size-tracks.json';

  Iterable<int> sizesFor(SideMode mode) => _sizedBoards[mode]?.keys ?? const [];

  Iterable<SideBoard> sizedBoardsFor(SideMode mode, int size) sync* {
    yield* _sizedBoards[mode]?[size] ?? const <SideBoard>[];
  }

  SideBoard? sizedBoard(SideMode mode, int size, {required int seed, int step = 1}) {
    final pool = _sizedBoards[mode]?[size];
    if (pool == null || pool.isEmpty) return null;
    return _withStep(pool[Random(seed).nextInt(pool.length)], step);
  }

  static SideBoard _withStep(SideBoard board, int step) {
    if (board.step == step) return board;
    return SideBoard(
      step: step,
      n: board.n,
      br: board.br,
      bc: board.bc,
      puzzle: board.puzzle,
      solution: board.solution,
      geometry: board.geometry,
      geometryJson: board.geometryJson,
    );
  }

  static Future<SideModes> load() async {
    var has = false;
    var hasTowerSizes = false;
    var hasOtherSizes = false;
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets();
      has = assets.contains(asset);
      hasTowerSizes = assets.contains(towerAsset);
      hasOtherSizes = assets.contains(sizesAsset);
    } catch (_) {
      has = false;
    }
    final out = <String, Map<int, List<SideBoard>>>{};
    if (has) {
      final json = jsonDecode(await rootBundle.loadString(asset)) as Map<String, Object?>;
      for (final e in (json['modes'] as Map).cast<String, Object?>().entries) {
        final byStep = <int, List<SideBoard>>{};
        for (final row in (e.value as List).cast<Map<String, Object?>>()) {
          final step = (row['step'] as num).toInt();
          final side = _sideOf(row['puzzle'] as String);
          (byStep[step] ??= <SideBoard>[]).add(SideBoard(
            step: step,
            n: side,
            br: side == 9 ? 3 : 2,
            bc: side == 9 ? 3 : side ~/ 2,
            puzzle: _parse(row['puzzle'] as String),
            solution: _parse(row['solution'] as String),
            tier: (row['tier'] as num?)?.toInt(),
            geometryJson: {
              for (final k in const ['towers', 'unequal', 'cages'])
                if (row[k] != null) k: row[k],
            },
            geometry: BoardGeometry(
              towers: row['towers'] == null
                  ? null
                  : TowersMap.fromJson((row['towers'] as Map).cast<String, Object?>()),
              unequal: row['unequal'] == null
                  ? null
                  : UnequalMap.fromJson((row['unequal'] as Map).cast<String, Object?>()),
              cages: CageMap.fromJson(row['cages']),
            ),
          ));
        }
        out[e.key] = byStep;
      }
    }
    final sized = <SideMode, Map<int, List<SideBoard>>>{};
    Map<int, List<SideBoard>> readSizes(Map<String, dynamic> sizes) => {
      for (final entry in sizes.entries)
        int.parse(entry.key): [
          for (final row in (entry.value['boards'] as List).cast<Map<String, dynamic>>())
            _readSizedBoard(int.parse(entry.key), entry.value as Map<String, dynamic>, row),
        ],
    };
    if (hasTowerSizes) {
      sized[SideMode.towers] = readSizes(
        jsonDecode(await rootBundle.loadString(towerAsset)) as Map<String, dynamic>,
      );
    }
    if (hasOtherSizes) {
      final modes = jsonDecode(await rootBundle.loadString(sizesAsset)) as Map<String, dynamic>;
      for (final entry in modes.entries) {
        final mode = sideModeFrom(entry.key);
        if (mode != null) sized[mode] = readSizes(entry.value as Map<String, dynamic>);
      }
      if (sized[SideMode.classic] case final classic?) {
        sized[SideMode.free] = classic;
        sized[SideMode.animals] = classic;
        final steps = {
          for (final entry in classic.entries)
            entry.key - sudokuGrowthFirstSize + 1: [
              for (final board in entry.value) _withStep(board, entry.key - sudokuGrowthFirstSize + 1),
            ],
        };
        out[SideMode.classic.name] = steps;
        out[SideMode.animals.name] = steps;
      }
    }
    return SideModes._(out, sized);
  }

  static SideBoard _readSizedBoard(
    int size,
    Map<String, dynamic> data,
    Map<String, dynamic> row,
  ) {
    final geometry = (row['geometry'] as Map<String, dynamic>?) ??
        <String, Object?>{'towers': row['towers']};
    return SideBoard(
      step: 1,
      n: size,
      br: data['br'] as int,
      bc: data['bc'] as int,
      puzzle: _parse(row['puzzle'] as String),
      solution: _parse(row['solution'] as String),
      geometry: BoardGeometry.fromJson(geometry),
      geometryJson: geometry,
    );
  }

  /// Сторона доски — из длины строки: 36 символов это 6×6, 81 — 9×9.
  static int _sideOf(String s) => sqrt(s.length).round();

  static List<List<int>> _parse(String s) {
    final n = _sideOf(s);
    return [
      for (var r = 0; r < n; r++) [for (var c = 0; c < n; c++) int.parse(s[r * n + c])],
    ];
  }

  int boardsFor(SideMode mode, int step) => _boards[sideModeName(mode)]?[step]?.length ?? 0;

  /// A missing board breaks the authored ladder; stages past it are not playable.
  int authoredSteps(SideMode mode) {
    var last = 0;
    while (boardsFor(mode, last + 1) > 0) {
      last++;
    }
    return last;
  }

  /// Доска ступени ПО НОМЕРУ — пробы обязаны проверить каждую, а не ту, что выпала.
  SideBoard? boardAt(SideMode mode, int step, int index) {
    final pool = _boards[sideModeName(mode)]?[step];
    if (pool == null || index < 0 || index >= pool.length) return null;
    return pool[index];
  }

  /// Доска ступени. Одно зерно — одна и та же доска.
  SideBoard? boardFor(SideMode mode, int step, {int seed = 0}) {
    final last = authoredSteps(mode);
    if (last == 0) return null;
    final pool = _boards[sideModeName(mode)]?[step.clamp(1, last)];
    if (pool == null || pool.isEmpty) return null;
    final rnd = Random(seed == 0 ? DateTime.now().microsecondsSinceEpoch : seed);
    return pool[rnd.nextInt(pool.length)];
  }
}

/// Счётчик ступени режима — ТОТ ЖЕ ключ, что пишет веб-половина.
class SideProgress {
  SideProgress(this.state, this.mode, {String? profile, this.sizeGrowth = false, this.regularSteps})
      : _profile = profile;   // ignore: prefer_initializing_formals — поле приватное, параметр именованный

  final SharedState state;
  final SideMode mode;
  final String? _profile;
  final bool sizeGrowth;
  final int? regularSteps;

  String get profile => _profile ?? state.activeProfile;

  String get gameId => sizeGrowth ? sudokuGrowthId(mode) : 'sudoku_${sideModeName(mode)}';
  /// У режимов-вариантов ключ общий с картой уровней каркаса: окно семьи и дорожка читают его сами.
  String get key => isVariantMode(mode)
      ? '${SharedState.prefix}${gameId}_level_${SharedState.progressProfile(profile)}'
      : '${SharedState.prefix}${gameId}_step_${SharedState.progressProfile(profile)}';
  int get last => sizeGrowth ? sudokuGrowthSteps : regularSteps ?? sideStepsOf(mode);

  int get step {
    final raw = state.get(key);
    final n = int.tryParse(raw ?? '') ?? 1;
    return n.clamp(1, last);
  }

  /// Прошёл ступень — следующая. Выше последней лестница не идёт: там её конец,
  /// и упираться в потолок молча нельзя, поэтому число держится на последней.
  /// У «Свободно» прогресса нет: ступень — выбор человека, победа его не меняет.
  void win() {
    if (mode == SideMode.free) return;
    final next = (step + 1).clamp(1, last);
    state.set(key, '$next');
  }

  /// Выбор пресета «Свободно» (и любой ступени режима) — тем же ключом.
  void choose(int step) => state.set(key, '${step.clamp(1, last)}');
}
