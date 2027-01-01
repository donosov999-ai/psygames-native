import 'package:flutter/material.dart';

/// Printed signs and physical pole colours, shared by both Magnets modes.
/// The saturated fills keep white glyphs legible on light and night boards.
abstract final class MagnetPolePalette {
  static const positive = Color(0xFFA72C40);
  static const negative = Color(0xFF235D99);
  static const neutral = Color(0xFF4E5B6B);
  static const signInk = Color(0xFFFCFDFF);
  static const conflictSignInk = Color(0xFFFFD978);
  static const exclusionInk = Color(0xFF57426F);

  static Color? charge(int value) => switch (value) {
    1 => positive,
    2 => negative,
    _ => null,
  };
}

/// Gem tones are shared by the three available shapes and their placed copies.
abstract final class MagicPuzzlePalette {
  static const _gems = [
    Color(0xFF8248C9),
    Color(0xFF0089AA),
    Color(0xFFD18417),
  ];

  static Color gem(int kind) => _gems[kind % _gems.length];

  static Color fill(GameColors roles, int kind, {required bool placed}) =>
      Color.lerp(roles.cell, gem(kind), placed ? .39 : .19)!;

  static Color stroke(GameColors roles, int kind) =>
      Color.lerp(roles.onCell, gem(kind), .68)!;
}

/// «Чемпионатные петли»: белый и чёрный знак — условие задачи, а не тема,
/// поэтому жемчужины одинаковы в светлой и тёмной «Авроре».
abstract final class WorldLoopPalette {
  static const pearlLight = Color(0xFFF7F4EA);
  static const pearlDark = Color(0xFF20262C);
  static const pearlRimOnLight = Color(0xFF3A444D);
  static const pearlRimOnDark = Color(0xFFC9D3DA);
  static const ice = Color(0xFF6DB9E8);
  static const fire = Color(0xFFE4793A);
  static const water = Color(0xFF3E86C9);
  static const energy = Color(0xFFD9A92B);
  static const miasma = Color(0xFF7F9E3C);
  static const dawn = Color(0xFFE08AA0);
  static const metal = Color(0xFF8494A3);
  static const violet = Color(0xFF9478C8);
}

/// Wood, block pieces and the contrasting clearing guide.
abstract final class BlockMaterialPalette {
  static const classicPieces = [
    Color(0xFF278DAD),
    Color(0xFF8C5DC1),
    Color(0xFF478B45),
    Color(0xFFC36538),
    Color(0xFFB14F74),
    Color(0xFF4D6AB8),
  ];
  static const challengePieces = [
    Color(0xFF297C91),
    Color(0xFF946096),
    Color(0xFFB66744),
  ];
  static const boardWood = Color(0xFFC8874B);
  static const warmTargetLight = Color(0xFFE3A368);
  static const warmTargetDark = Color(0xFFB06B3E);
  static const clearInkOnDark = Color(0xFF80EFCD);
  static const clearInkOnLight = Color(0xFF126850);
}

/// Categorical sand and number-piece tints.
abstract final class FallingPiecePalette {
  static const sand = [
    Color(0xFF18C6E7),
    Color(0xFFFFC348),
    Color(0xFFA97AF1),
    Color(0xFFF35F85),
  ];
  static const numbers = [
    Color(0xFF296A8B),
    Color(0xFF8970B8),
    Color(0xFFAE604A),
    Color(0xFF357969),
  ];
}

/// Number tile tints blended with the active scheme surface.
abstract final class NumberTilePalette {
  static const chains = [
    Color(0xff549e90),
    Color(0xffc89152),
    Color(0xff6e85d4),
    Color(0xffbd7596),
    Color(0xff879d58),
    Color(0xff9481c1),
    Color(0xff518ba9),
  ];
  static const slide = [
    Color(0xff4ca997),
    Color(0xff7799cc),
    Color(0xffb58bd2),
    Color(0xffda9b62),
    Color(0xffc2798e),
    Color(0xff97a94f),
  ];
  static const slideMax = Color(0xffd7ad58);
}

/// Alternate fills distinguish touching solution regions.
abstract final class RegionMarkPalette {
  static const distinct = [
    Color(0xFF26CFE7),
    Color(0xFFFF971F),
    Color(0xFFAE74FF),
    Color(0xFF7ADB43),
    Color(0xFFFA4296),
    Color(0xFF6798FF),
    Color(0xFFFFCC19),
    Color(0xFF22D4A0),
  ];
}

/// Graphite, laser and print materials shared by the stencil and its illustrations.
abstract final class StencilMaterialPalette {
  static const illustrationOpacity = Color(0x92000000);
  static const cutBacking = Color(0xFF12181D);
  static const laser = Color(0xFFFF7B36);
  static const laserCore = Color(0xFFFFF5D3);
  static const copper = Color(0xFFC77C4D);
  static const startMark = Color(0xFFFFD687);
  static const shadow = Color(0xFF151B20);
  static const plateEdge = Color(0xFF384149);
  static const faceLight = Color(0xFF9DA7AE);
  static const faceMid = Color(0xFF737E86);
  static const faceDark = Color(0xFF555F66);
  static const bevel = Color(0xFFAEBAC2);
  static const groove = Color(0xFF434C53);
  static const rim = Color(0xFFD0D8DD);
  static const brushLight = Color(0x1DDAE3E9);
  static const brushDark = Color(0x16242E37);
  static const engraving = Color(0xFF694332);
  static const laserHaloCore = Color(0xCFFF9A40);
  static const laserHalo = Color(0x8CFF481D);
  static const clearHalo = Color(0x00FF481D);
  static const markerOutline = Color(0xFFA4B3BC);
  static const kitePaperOnLight = Color(0xFF6943B8);
  static const kitePaperOnDark = Color(0xFFD2B9FF);
  static const letterPaperOnLight = Color(0xFF166D69);
  static const letterPaperOnDark = Color(0xFF7FE0CD);
  static const foxPaperOnLight = Color(0xFFA44521);
  static const foxPaperOnDark = Color(0xFFFFAE75);
  static const lighthousePaperOnLight = Color(0xFF9C493A);
  static const lighthousePaperOnDark = Color(0xFFFFAE99);
  static const anchorPaperOnLight = Color(0xFF395DB0);
  static const anchorPaperOnDark = Color(0xFFABC3FF);
  static const paperBoatPaperOnLight = Color(0xFF186F89);
  static const paperBoatPaperOnDark = Color(0xFF89DDEA);
  static const whalePaperOnLight = Color(0xFF28669D);
  static const whalePaperOnDark = Color(0xFF90CDFF);
  static const cottagePaperOnLight = Color(0xFFAA533A);
  static const cottagePaperOnDark = Color(0xFFFFBA94);
  static const starPaperOnLight = Color(0xFF805514);
  static const starPaperOnDark = Color(0xFFFFD274);
  static const hourglassPaperOnLight = Color(0xFF82592D);
  static const hourglassPaperOnDark = Color(0xFFF5CD92);
  static const fishPaperOnLight = Color(0xFF9D4620);
  static const fishPaperOnDark = Color(0xFFFFB582);
  static const tentPaperOnLight = Color(0xFF376C4B);
  static const tentPaperOnDark = Color(0xFFABDDB1);
  static const butterflyPaperOnLight = Color(0xFF894B9B);
  static const butterflyPaperOnDark = Color(0xFFEBB4FC);
  static const snowflakePaperOnLight = Color(0xFF33618D);
  static const snowflakePaperOnDark = Color(0xFF9ED5FF);
  static const sailboatPaperOnLight = Color(0xFF186F89);
  static const sailboatPaperOnDark = Color(0xFF89DDEA);
  static const shieldPaperOnLight = Color(0xFF6654A2);
  static const shieldPaperOnDark = Color(0xFFC6BBFF);
  static const flowerPaperOnLight = Color(0xFF9A4367);
  static const flowerPaperOnDark = Color(0xFFFBB1CD);
  static const owlPaperOnLight = Color(0xFF854B27);
  static const owlPaperOnDark = Color(0xFFFFB97A);
  static const mushroomPaperOnLight = Color(0xFFA52D44);
  static const mushroomPaperOnDark = Color(0xFFFF93A6);
  static const balloonPaperOnLight = Color(0xFF355DAB);
  static const balloonPaperOnDark = Color(0xFF9CC4FF);
  static const rabbitPaperOnLight = Color(0xFF80508F);
  static const rabbitPaperOnDark = Color(0xFFEDBAF3);
  static const guitarPaperOnLight = Color(0xFFA96B24);
  static const guitarPaperOnDark = Color(0xFFFFC478);
  static const turtlePaperOnLight = Color(0xFF1B795F);
  static const turtlePaperOnDark = Color(0xFF8AE4B4);
  static const kettlePaperOnLight = Color(0xFF287FA2);
  static const kettlePaperOnDark = Color(0xFF92DCEF);
  static const trainPaperOnLight = Color(0xFF9E4C31);
  static const trainPaperOnDark = Color(0xFFFFAA83);
  static const paperDetail1 = Color(0xFFE6A333);
  static const paperDetail2 = Color(0xFFE6A333);
  static const paperDetail3 = Color(0xFFDF9B22);
  static const paperDetail4 = Color(0xFFE6A637);
  static const paperDetail5 = Color(0xEBD9B887);
  static const paperDetail6 = Color(0xFF342921);
  static const paperDetail7 = Color(0xFFE7A64C);
  static const paperDetail8 = Color(0xFFF5CD91);
  static const paperDetail9 = Color(0xAAF8E6D4);
  static const paperDetail10 = Color(0xFFE3A358);
  static const paperDetail11 = Color(0x3DC2EAFE);
  static const paperDetail12 = Color(0xAEEBD7F0);
  static const paperDetail13 = Color(0xB04C2A26);
  static const paperDetail14 = Color(0xADEDD7AA);
  static const paperDetail15 = Color(0x63D7F1FC);
  static const paperDetail16 = Color(0xFFB48A5E);
  static const paperDetail17 = Color(0xFFB48A5E);
  static const paperDetail18 = Color(0xB1C1DCE7);
}

/// Fixed materials for the warehouse puzzle skin. Cargo colours identify the
/// pieces; they are independent of the shell theme and feedback colours.
abstract final class WarehousePuzzlePalette {
  static const rail = [Color(0xFF8B949D), Color(0xFF313942), Color(0xFF68727D)];
  static const wall = [Color(0xFF59616B), Color(0xFF282D33)];
  static const exit = [Color(0xFF245336), Color(0xFF10291D)];
  static const floor = [Color(0xFF353940), Color(0xFF23262C)];
  static const exitMark = Color(0xFF92F199);
  static const shadow = Color(0xDD090909);
  static const container = [Color(0xFF43A8DF), Color(0xFF0A497A)];
  static const crate = [Color(0xFFE4AD65), Color(0xFF915126)];
  static const containerGroove = Color(0x88092B48);
  static const containerGrooveLight = Color(0x8871C8F1);
  static const cargoSymbol = Color(0xFFEAF5FC);
  static const crateBrace = Color(0xFF80512D);
  static const crateBraceLight = Color(0xFFC58D51);
  static const containerEdge = Color(0xFF123B50);
  static const crateEdge = Color(0xFF654022);
  static const containerEdgeLight = Color(0xFF65B2D8);
  static const crateEdgeLight = Color(0xFFE5B77B);
  static const boltShadow = Color(0xFF58442C);
  static const bolt = Color(0xFFDDD0B1);
  static const selected = Color(0xFFFFCF67);
}

/// Fixed accents matching the stone, pit and crate sprites.
abstract final class StonePuzzlePalette {
  static const joint = Color(0x825F472A);
  static const deepPit = Color(0xFF14100E);
  static const pit = Color(0xFF483729);
  static const pitSlope = Color(0xFF281F19);
  static const pitEdge = Color(0xFF806249);
  static const target = Color(0xFF4A751F);
  static const delivered = Color(0xFF3D761F);
  static const check = Color(0xFFF6FFE9);
  static const cargoLabel = Color(0xFFFFF1CB);
  static const selection = Color(0xFFD99824);
}

/// Fixed categorical colors for memory stimuli. These convey task content,
/// not success or failure, so they do not change with the skin.
abstract final class MemoryStimulusPalette {
  static const categories = <Color>[
    Color(0xFF1460D2),
    Color(0xFFDA2929),
    Color(0xFF138347),
    Color(0xFFE0AE00),
    Color(0xFF8A3DBA),
    Color(0xFFE66B00),
  ];
  static const secondaryMarker = Color(0xFF9A5A00);
}

/// Fixed marks for the word-guessing game; they carry letter state rather than
/// the shell's generic success/failure feedback.
abstract final class GuessGamePalette {
  static const exact = Color(0xFF0F8C83);
  static const present = Color(0xFF7A5BD0);
}

/// Fixed card-stock, ink and suit colours. The deck is a game stimulus and does
/// not change with the selected shell theme.
abstract final class SolitairePalette {
  static const hint = Color(0xFFB45309);
  static const red = Color(0xFFC62839);
  static const black = Color(0xFF1E2230);
  static const glow = Color(0xFFFFC233);
  static const shadow = Color(0x33000000);
  static const back = [Color(0xFF5B3FC4), Color(0xFF2A1B6E)];
  static const backEdge = Color(0x55FFFFFF);
  static const face = Color(0xFFFFFDF7);
}

/// 🎨 СМЫСЛОВЫЕ ЦВЕТА ИГР — ОДИН ИСТОЧНИК НА ВСЁ ПРИЛОЖЕНИЕ (дизайн «Аврора», план 28.10.2026, задача ed1cc06d).
///
/// Игра не пишет `Color(0xFF22C55E)` для «верно» — она берёт `GameColors.of(context).correct`. Тогда смена
/// дизайна (Classic → «Аврора») перекрашивает все игры сразу и одинаково, а не каждый раздел по-своему.
/// Нужна новая роль — задача каркасу (psygames-shell-claude-mac), не литерал в игре: литералы держит
/// храповик `test/design/hardcoded_colors_ratchet_test.dart`. Цвета стимулов (Струп, фишки, фигуры SET) — не
/// роли: это правила игры, они остаются в игре и стоят в белом списке храповика.
///
/// РОЛИ (заявки разделов 28.10: опись `aurora_v1/inventory/sudoku.md` §«Заявка», `search-counting.md` §4).
///   · исход: `correct`, `wrong`, `warning`; подложка и цифра ошибки — `wrongFill`, `wrongInk`;
///     подложка других ролей — сама роль с прозрачностью 0.2 (правило `flutter/DESIGN_SYSTEM.md`, своих
///     «светлых» оттенков не заводить);
///   · выбор: `selected`, `highlight`, `onStrong` (текст и обводка на насыщенной заливке роли или стимула);
///   · доска: `cell`, `cellAlt` (заданная, недоступная, вход), `boardLine`, `boardLineStrong` (граница блока,
///     рамка поля), `onCell` (заданная цифра и основной текст клетки), `inkPlaced` (ход игрока), `notesInk`;
///   · поле стимулов: `stimulusField` — одинаково тёмная подложка в обеих темах, чтобы цвета стимулов читались
///     одинаково;
///   · прочее: `hint` (подсказка, «Показать решение»), `link` (связь клеток: вход фрактала, портал «Бездны»),
///     `reward` (звёзды ступени), `muted` (недоступное, обводки знаков).
///
/// CLASSIC. Цвета исхода и выбора — одни на всё приложение: самые частые у игр (`#22C55E` — 67 мест,
/// `#EF4444` — 39) и лаванда бренда у выбора («Судоку» — главный её пользователь). У 9 игр со своими оттенками
/// (`#F43F5E`, `#DC2626`, `#16A34A`…) оттенок сдвинется — это намеренно: одни «верно» и «ошибка» на всё
/// приложение и есть цель «Авроры» (в журнале расхождений Classic — «намеренно, роль»). Доска в Classic
/// берётся из `ColorScheme`, как сегодня, — у полей судоку не сдвигается ни пиксель.
///
/// «АВРОРА». Токены `PROJECT_REF.md` «Точное оформление шаблона Аврора» (accent `#FFA34C`, success, danger,
/// info, surface…). Это начальные значения: контраст мерится на реальных компонентах при приёмке (≥ 4,5:1 для
/// цифр на клетке), правка — здесь, в одном месте. Регистрирует их тема шаблона «Аврора»
/// (`ThemeData.extensions`); тема без расширения — Classic, поэтому поле игры, ещё не перенесённое на
/// «Аврору» (обёртка classic-темы), остаётся прежним.
@immutable
class GameColors extends ThemeExtension<GameColors> {
  // Изумрудная грань общей круглой кнопки «Начать».
  static const startFace = [
    Color(0xFF0F725F),
    Color(0xFF084839),
    Color(0xFF062E28),
  ];
  static const startRim = Color(0xFF1F8C76);
  static const startShadow = Color(0x46043126);

  /// Таблица рекордов: медали первых трёх мест и выбранная вкладка.
  static const rankGold = Color(0xFFE0A100);
  static const rankSilver = Color(0xFF8C97A6);
  static const rankBronze = Color(0xFFB8733A);
  static const rankTab = Color(0xFFFFD54A);
  static const onRankTab = Color(0xFF2B2100);

  /// A snake stimulus, independent of the win and error colors.
  static Color snakeTrail(Brightness brightness) =>
      brightness == Brightness.dark
      ? const Color(0xFF9BDC70)
      : const Color(0xFF306D27);

  /// A player's position on a scale: warm badge and high-contrast digits,
  /// with a pin that stands out from the field in either theme. This is not
  /// a success, warning, or crystal-selection color.
  static ({Color fill, Color ink, Color pin}) positionMarker(
    Brightness brightness,
  ) => (
    fill: const Color(0xFFF1CD94),
    ink: const Color(0xFF38240F),
    pin: brightness == Brightness.dark
        ? const Color(0xFFE0AA65)
        : const Color(0xFF8A591F),
  );

  /// Shared crystal board surfaces. Individual games still own stimulus colors.
  static GameColors crystalBoard(GameColors base, Brightness brightness) =>
      brightness == Brightness.dark
      ? base.copyWith(
          cell: const Color(0xFF061E32),
          cellAlt: const Color(0xFF0A2C42),
          boardLine: const Color(0xFF315E73),
          boardLineStrong: const Color(0xFFFFD77D),
        )
      : base.copyWith(
          cell: const Color(0xFFFFFAF1),
          cellAlt: const Color(0xFFF3E9D7),
          boardLine: const Color(0xFFC0B6A5),
          boardLineStrong: const Color(0xFF9A6200),
        );

  static GameColors sudokuGlass(GameColors base, Brightness brightness) =>
      crystalBoard(base, brightness);

  const GameColors({
    required this.correct,
    required this.wrong,
    required this.warning,
    required this.wrongFill,
    required this.wrongInk,
    required this.selected,
    required this.highlight,
    required this.onStrong,
    required this.cell,
    required this.cellAlt,
    required this.boardLine,
    required this.boardLineStrong,
    required this.onCell,
    required this.inkPlaced,
    required this.notesInk,
    required this.stimulusField,
    required this.hint,
    required this.link,
    required this.reward,
    required this.muted,
  });

  /// Верный ответ, попадание, решённая клетка.
  final Color correct;

  /// Ошибка, промах, неверная клетка (рамка, значок).
  final Color wrong;

  /// Почти промах, время на исходе, предупреждение.
  final Color warning;

  /// Фон неверной клетки.
  final Color wrongFill;

  /// Цифра или текст «неверно» на `wrongFill`.
  final Color wrongInk;

  /// Выбранный элемент, курсор, активная клетка.
  final Color selected;

  /// Совпадения, найденное, цель, линия выбранной клетки.
  final Color highlight;

  /// Текст и обводка на насыщенной заливке (`selected`, `correct`, стимул).
  final Color onStrong;

  /// Фон клетки и плитки поля.
  final Color cell;

  /// Заданная, недоступная или особая клетка (вход фрактала), глубина стопки.
  final Color cellAlt;

  /// Тонкая линия между клетками.
  final Color boardLine;

  /// Граница блока и рамка поля.
  final Color boardLineStrong;

  /// Заданная цифра и основной текст на клетке.
  final Color onCell;

  /// Цифра и отметка игрока.
  final Color inkPlaced;

  /// Заметки карандашом.
  final Color notesInk;

  /// Подложка под цветные стимулы — одинаковая в обеих темах.
  final Color stimulusField;

  /// Кнопка «Подсказка», «Показать решение».
  final Color hint;

  /// Связь клеток: вход фрактала, портал «Бездны».
  final Color link;

  /// Награда: звёзды пройденной ступени.
  final Color reward;

  /// Приглушённое: недоступное, обводки знаков, точки призрака.
  final Color muted;

  /// Classic: роли исхода и выбора — постоянные, доска — из `ColorScheme` (как игры рисуют её сегодня).
  static GameColors classicFor(ColorScheme s) => GameColors(
    correct: const Color(0xFF22C55E),
    wrong: const Color(0xFFEF4444),
    warning: const Color(0xFFF59E0B),
    wrongFill: const Color(0xFFFECACA),
    wrongInk: const Color(0xFFB91C1C),
    selected: const Color(0xFF5B4FD1),
    highlight: const Color(0xFF7F7FD5),
    onStrong: const Color(0xFFFFFFFF),
    cell: s.surface,
    cellAlt: s.surfaceContainerHighest,
    boardLine: s.outlineVariant,
    boardLineStrong: s.onSurface,
    onCell: s.onSurface,
    inkPlaced: s.primary,
    notesInk: s.onSurfaceVariant,
    stimulusField: const Color(0xFF1F2937),
    hint: const Color(0xFFB45309),
    link: const Color(0xFFA89FDB),
    reward: const Color(0xFFEF9F27),
    muted: const Color(0xFF94A3B8),
  );

  /// «Аврора», тёмная тема.
  static const auroraDark = GameColors(
    correct: Color(0xFF53D4AF),
    wrong: Color(0xFFFF7986),
    warning: Color(0xFFFFD27A),
    wrongFill: Color(0xFF4A2433),
    wrongInk: Color(0xFFFF7986),
    selected: Color(0xFF70CFEA),
    highlight: Color(0xFFFFA34C),
    onStrong: Color(0xFF152A38),
    cell: Color(0xFF102734),
    cellAlt: Color(0xFF173442),
    boardLine: Color(0xFF345564),
    boardLineStrong: Color(0xFFB7CAD6),
    onCell: Color(0xFFF4F7FA),
    inkPlaced: Color(0xFF70CFEA),
    notesInk: Color(0xFFB7CAD6),
    stimulusField: Color(0xFF071823),
    hint: Color(0xFFFFA34C),
    link: Color(0xFF70CFEA),
    reward: Color(0xFFFFA34C),
    muted: Color(0xFF526577),
  );

  /// «Аврора», светлая тема. Поле стимулов — то же тёмное, что в тёмной теме (лист 23). Акцент `#FFA34C` на белой
  /// клетке даёт 1,98:1 — кольцо найденного не видно; поэтому подсветка и награда здесь — тот же тон темнее,
  /// `#B85C00` (4,6:1 на белом, белая цифра на нём — тоже 4,6:1).
  static const auroraLight = GameColors(
    correct: Color(0xFF087C63),
    wrong: Color(0xFFB82742),
    warning: Color(0xFF8A6D00),
    wrongFill: Color(0xFFFBE3E7),
    wrongInk: Color(0xFFB82742),
    selected: Color(0xFF096B85),
    highlight: Color(0xFFB85C00),
    onStrong: Color(0xFFFFFFFF),
    cell: Color(0xFFFFFFFF),
    cellAlt: Color(0xFFEFF5FA),
    boardLine: Color(0xFFCEDDE8),
    boardLineStrong: Color(0xFF526577),
    onCell: Color(0xFF152A38),
    inkPlaced: Color(0xFF096B85),
    notesInk: Color(0xFF526577),
    stimulusField: Color(0xFF071823),
    hint: Color(0xFF9A5B00),
    link: Color(0xFF096B85),
    reward: Color(0xFFB85C00),
    muted: Color(0xFF8A9BAA),
  );

  /// Набор «Авроры» под яркость темы — для регистрации в `ThemeData.extensions` шаблона.
  static GameColors aurora(Brightness b) =>
      b == Brightness.dark ? auroraDark : auroraLight;

  static GameColors of(BuildContext context) {
    final t = Theme.of(context);
    return t.extension<GameColors>() ?? classicFor(t.colorScheme);
  }

  @override
  GameColors copyWith({
    Color? correct,
    Color? wrong,
    Color? warning,
    Color? wrongFill,
    Color? wrongInk,
    Color? selected,
    Color? highlight,
    Color? onStrong,
    Color? cell,
    Color? cellAlt,
    Color? boardLine,
    Color? boardLineStrong,
    Color? onCell,
    Color? inkPlaced,
    Color? notesInk,
    Color? stimulusField,
    Color? hint,
    Color? link,
    Color? reward,
    Color? muted,
  }) => GameColors(
    correct: correct ?? this.correct,
    wrong: wrong ?? this.wrong,
    warning: warning ?? this.warning,
    wrongFill: wrongFill ?? this.wrongFill,
    wrongInk: wrongInk ?? this.wrongInk,
    selected: selected ?? this.selected,
    highlight: highlight ?? this.highlight,
    onStrong: onStrong ?? this.onStrong,
    cell: cell ?? this.cell,
    cellAlt: cellAlt ?? this.cellAlt,
    boardLine: boardLine ?? this.boardLine,
    boardLineStrong: boardLineStrong ?? this.boardLineStrong,
    onCell: onCell ?? this.onCell,
    inkPlaced: inkPlaced ?? this.inkPlaced,
    notesInk: notesInk ?? this.notesInk,
    stimulusField: stimulusField ?? this.stimulusField,
    hint: hint ?? this.hint,
    link: link ?? this.link,
    reward: reward ?? this.reward,
    muted: muted ?? this.muted,
  );

  /// Все роли по имени — для проб (контраст, полнота) и журнала расхождений.
  Map<String, Color> get roles => {
    'correct': correct,
    'wrong': wrong,
    'warning': warning,
    'wrongFill': wrongFill,
    'wrongInk': wrongInk,
    'selected': selected,
    'highlight': highlight,
    'onStrong': onStrong,
    'cell': cell,
    'cellAlt': cellAlt,
    'boardLine': boardLine,
    'boardLineStrong': boardLineStrong,
    'onCell': onCell,
    'inkPlaced': inkPlaced,
    'notesInk': notesInk,
    'stimulusField': stimulusField,
    'hint': hint,
    'link': link,
    'reward': reward,
    'muted': muted,
  };

  @override
  GameColors lerp(ThemeExtension<GameColors>? other, double t) {
    if (other is! GameColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return GameColors(
      correct: l(correct, other.correct),
      wrong: l(wrong, other.wrong),
      warning: l(warning, other.warning),
      wrongFill: l(wrongFill, other.wrongFill),
      wrongInk: l(wrongInk, other.wrongInk),
      selected: l(selected, other.selected),
      highlight: l(highlight, other.highlight),
      onStrong: l(onStrong, other.onStrong),
      cell: l(cell, other.cell),
      cellAlt: l(cellAlt, other.cellAlt),
      boardLine: l(boardLine, other.boardLine),
      boardLineStrong: l(boardLineStrong, other.boardLineStrong),
      onCell: l(onCell, other.onCell),
      inkPlaced: l(inkPlaced, other.inkPlaced),
      notesInk: l(notesInk, other.notesInk),
      stimulusField: l(stimulusField, other.stimulusField),
      hint: l(hint, other.hint),
      link: l(link, other.link),
      reward: l(reward, other.reward),
      muted: l(muted, other.muted),
    );
  }
}

/*
 * 🔴 ПАЛИТРА ИГРОВОЙ РАМКИ — СНЯТА С РЕФА CODEX 30.10 ПО ПИКСЕЛЯМ, А НЕ ПОДОГНАНА ПОД ТОКЕНЫ.
 *
 * Денис 30.10: «ты вообще собрал в другой палитре и другой вид по форме и виду и геометрии… да
 * похуй на аврору, повтори сначала». Первая версия стандарта брала цвета «Авроры» (бирюзовое
 * стекло, тусклое золото) — вышла другая картинка. Здесь — замер рефов
 * `pause-grouped-levels-v4`, `sudoku-even-toolbar-v4`, `header-help-dropdown-v1`:
 * тёмная — фон #0A2031, стекло #0F2D44, кромка — тонкая яркая #F4DD40…#FBF8A1, «Продолжить»
 * #FBE45B→#FDBB34; светлая — стекло #FDFBE8, кромка #FCDA79…#FEBB3B, «Продолжить» #FDEF76→#FEC542.
 * Шапка, тулбар, кнопки игры и пауза берут цвета только отсюда (`game_chrome.dart`).
 */
@immutable
class ChromePalette {
  const ChromePalette({
    required this.background,
    required this.glow,
    required this.glass,
    required this.glassTop,
    required this.gold,
    required this.goldSoft,
    required this.primaryTop,
    required this.primaryBottom,
    required this.onPrimary,
    required this.text,
    required this.textSecondary,
    required this.ringFill,
    required this.ringFillTop,
    required this.petRing,
  });

  final Color background;
  final Color glow;
  final Color glass;
  final Color glassTop;
  final Color gold;
  final Color goldSoft;
  final Color primaryTop;
  final Color primaryBottom;
  final Color onPrimary;
  final Color text;
  final Color textSecondary;
  final Color ringFill;
  final Color ringFillTop;
  final Color petRing;

  static const dark = ChromePalette(
    background: Color(0xFF0A2031),
    glow: Color(0xFF1C5E9E),
    glass: Color(0xFF0F2D44),
    glassTop: Color(0xFF17405F),
    gold: Color(0xFFFFD77D),
    goldSoft: Color(0xFFFBF8A1),
    primaryTop: Color(0xFFFBE45B),
    primaryBottom: Color(0xFFFDBB34),
    onPrimary: Color(0xFF1A1200),
    text: Color(0xFFF5F5F7),
    textSecondary: Color(0xFFA9BCD0),
    ringFill: Color(0xFF0B2740),
    ringFillTop: Color(0xFF1F4E74),
    petRing: Color(0xFFA06BFF),
  );

  static const light = ChromePalette(
    background: Color(0xFFFFF9EE),
    glow: Color(0xFFFDE5A8),
    glass: Color(0xFFFDFBE8),
    glassTop: Color(0xFFFFFFFF),
    gold: Color(0xFFFFB620),
    goldSoft: Color(0xFFFCDA79),
    primaryTop: Color(0xFFFDEF76),
    primaryBottom: Color(0xFFFEC542),
    onPrimary: Color(0xFF2A1C00),
    text: Color(0xFF151A2D),
    textSecondary: Color(0xFF5C657A),
    ringFill: Color(0xFFFFFBF0),
    ringFillTop: Color(0xFFFFFFFF),
    petRing: Color(0xFFA06BFF),
  );

  static ChromePalette of(bool dark) =>
      dark ? ChromePalette.dark : ChromePalette.light;
}

/*
 * 🔴 ЦВЕТА ПИЛОТА CODEX «СТЕКЛО И КАМНИ» (31.10) — выбор Дениса: «красиво, чего тебе не удавалось».
 * Источник: `~/Documents/TeamOps/psygames-design/codex-game-chrome-handoff-20261031/source/flutter/
 * lib/shell/aurora_glass.dart`. Литералы — здесь, в источнике цветов, а не в `aurora_glass.dart`:
 * храповик цветов не даёт заводить их в файлах рамки.
 */
class ChromePilot {
  ChromePilot._();

  static const resultScrim = Color(0x330B1724);
  static const resultDaySurface = Color(0xFFFFFBF3);
  static const resultDayReward = Color(0xFF995300);
  static const resultNightReward = Color(0xFFFFCF74);

  /// Already approved jewel/tab/effect shades, centralized unchanged (01.11).
  /// Decorative roles only: never a stimulus, score or game-result signal.
  static const jewelStar = Color(0xFFFFC85B);
  static const selectedSkin = Color(0xFFFFCF78);
  static const controlGold = Color(0xFFFFBE58);

  /// Шапка раздела (выбор Дениса 01.01.2027): белое на цвете раздела, кнопка «играть».
  static const hubPlay = Color(0xFF0E6B4C);
  static const hubSoftText = Color(0xF2FFFFFF);
  static const hubLine = Color(0x40FFFFFF);
  static const hubTrack = Color(0x33FFFFFF);
  static const hubOutline = Color(0x99FFFFFF);
  static const onGoldAction = Color(0xFF201300);
  static const headerGlint = Color(0x22FFF3C4);
  static const materializationGold = Color(0xFFFFD77E);
  static const timeMorning = Color(0xFFE8A1BA);
  static const timeDay = Color(0xFFFFC85B);
  static const timeEvening = Color(0xFFD44B72);
  static const timeNight = Color(0xFFAA7DEA);
  static const programSeamDark = Color(0xFF082450);
  static const programSeamLight = Color(0xFFFFF5E3);
  static const materializationGlowDark = Color(0xFF75DFFF);
  static const materializationGlowLight = Color(0xFF3075B5);
  static const victorySparkGlint = Color(0xFFFFDF7B);
  static const victorySparkPlayfulGlint = Color(0xFFFFEFAC);
  static const victorySparkEdge = Color(0xFF9B5514);
  static const victorySparkRay = Color(0xFFD68A1C);

  /// Fixed high-contrast ink and backplates for text over Aurora artwork.
  static const readableInk = Color(0xFFFFF7EB);
  static const readableSecondaryInk = Color(0xFFF5E7D6);
  static const readableMatteEdge = Color(0x00150E10);
  static const readableMatteCenter = Color(0xBF150E10);
  static const workoutCaptionBackplate = Color(0xFF252133);

  /// Fallback ink and translucent backing for the shared five-tab chrome.
  /// Profile crystal ink takes precedence when an explicit palette is active.
  static const navLightInk = Color(0xFFFFF7EC);
  static const navDarkInk = Color(0xFF141927);
  static const navDarkBacking = Color(0x73000000);
  static const navLightBacking = Color(0x78FFFFFF);

  /// Подложка шапки и нижнего ряда (поверх картинки `*_chrome_glass`).
  static const chromeDark = [
    Color(0xF04A7482),
    Color(0xF01A4157),
    Color(0xF0082135),
    Color(0xF0193C4C),
  ];
  static const chromeLight = [
    Color(0xFFFDF9F0),
    Color(0xFFF4E9D7),
    Color(0xFFE9DCC8),
    Color(0xFFFBF5E9),
  ];

  /// Панели паузы и меню.
  static const panelDark = [
    Color(0xEB5B8493),
    Color(0xF01B455D),
    Color(0xF0071B2D),
    Color(0xF00A2C46),
  ];
  static const panelLight = [
    Color(0xFFFFFFF9),
    Color(0xFFFAF3E7),
    Color(0xFFE9DDC9),
    Color(0xFFFFF9EB),
  ];

  /// Фон под картинкой боке (тёмная) и кремовый (светлая).
  static const backdropDark = [
    Color(0xFF164A6B),
    Color(0xFF061B2C),
    Color(0xFF03121E),
  ];
  static const backdropLight = [
    Color(0xFFFFFCF4),
    Color(0xFFF5ECD9),
    Color(0xFFE9DAC0),
  ];

  /// Круглая кнопка в светлой теме (в тёмной — картинка `dark_round_button`).
  static const ringLight = [
    Color(0xFFFFFFFF),
    Color(0xFFF8EFDF),
    Color(0xFFDFCFB8),
  ];

  /// Заливка стекла одним цветом.
  static const fillDark = Color(0xE8092339);
  static const fillLight = Color(0xF5FFF9EB);

  /// Тень подложки рамки.
  static const shadow = Color(0x60000000);
}

/*
 * 🍬 ПАЛИТРА «КОНФЕТ» ИГРОВОГО HUD — UI-референс «Числового забега» v1.0 (06.11.2026,
 * `~/Downloads/Number_Run_UI_Reference_RU.pdf`, `UI_Tokens.json`): табло и капсулы — navy с
 * золотым кантом, прибавление — blue, вычитание — red, действие и преобразование (×2) — violet,
 * память — teal, локальная сумма — amber, подтверждение — success. Денис 11.11.2026: «реф картинки
 * кодекса». Палитра — предмет набора дизайна (лежит здесь, в единственном месте литералов), а не
 * цвета одной игры: её могут брать и другие HUD.
 */
class CandyPalette {
  const CandyPalette._();
  static const navy = Color(0xFF18356B);
  static const ink = Color(0xFF172B4D);
  static const muted = Color(0xFF65718D);
  static const ivory = Color(0xFFFFF5E8);
  static const surface = Color(0xFFFFFAF3);
  static const violet = Color(0xFF7A36E8);
  static const violetPressed = Color(0xFF5E28B8);
  static const blue = Color(0xFF1464E8);
  static const red = Color(0xFFD82B49);
  static const teal = Color(0xFF087C78);
  static const amber = Color(0xFFE99A18);
  static const success = Color(0xFF17856B);
  static const mint = Color(0xFF39D9BC);
  static const gold = Color(0xFFEAC47A);
  static const sky = Color(0xFF35C7DF);
  static const disabledSurface = Color(0xFFE5E6EC);
  static const disabledText = Color(0xFF778197);
}
