import 'dart:math' as math;

import 'answer_feedback.dart';
import 'arcade_announcer.dart';
import 'attention_presentation.dart';
import 'aurora_glass.dart';
import 'aux_action.dart';
import 'aurora_scope.dart';
import 'design_template.dart';
import 'direction_pad.dart';
import 'crystal_palette.dart';
import 'first_entry_rules.dart';
import 'game_clock.dart';
import 'game_colors.dart';
import 'feedback_fab.dart';
import 'favorites.dart';
import 'game_about.dart';
import 'game_hud.dart';
import 'game_pet.dart';
import 'game_rules.dart';
import 'game_screen_mode.dart';
import 'l10n.dart';
import 'level_rules.dart';
import 'package:flutter/material.dart';
import 'level_ladder.dart';
import 'level_access.dart';
import 'level_map.dart';
import 'restart_scope.dart';
import 'game_preset.dart';
import 'puzzle_cover_art.dart';
import 'warmup_owner.dart';
import 'warmup_progress.dart';
import 'warmup_step_bridge.dart';
import 'lesson.dart';
import 'game_time_strip.dart';

export 'centered_game_field.dart' show CenteredGameField;
export 'game_hud.dart' show HudItem, HudMeaning, HudPriority;

/// Present only in a manual pre-game phase. A null callback keeps it visibly
/// disabled while preparing; an absent action does not reserve space.
class GameStartAction {
  const GameStartAction({
    required this.onTap,
    this.key = const Key('game-start'),
    this.label,
    this.announceRound = true,
  });

  final VoidCallback? onTap;
  final Key key;
  final String? label;
  /// Asynchronous launchers can defer this to the real, ready game route.
  final bool announceRound;
}

class _GameToolbarSlot extends InheritedWidget {
  const _GameToolbarSlot({required super.child});

  @override
  bool updateShouldNotify(_GameToolbarSlot oldWidget) => false;
}

/// Каркас игрового экрана — перенос GameShell из React-версии PsyGames.
///
/// Порядок сверху вниз закреплён решениями Дениса и не меняется играми:
///   шапка (назад, название, правила) → полоса счётчиков → ПОЛЕ →
///   ряд служебных значков под полем → липкий низ (клавиатура, ответ игрока).
///
/// Поле получает ВСЮ оставшуюся высоту и отдаёт её игре числом (`fieldHeight`):
/// доска считается от этого числа, а не от окна. В React-версии на этом
/// обожглись дважды — доска вылезала за экран, а ряд цифр уходил под кнопки.
class GameShell extends StatelessWidget {
  /// Inline outcomes must reserve the controls below their toolbar anchor.
  static bool inToolbar(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_GameToolbarSlot>() != null;

  const GameShell({
    super.key,
    required this.title,
    required this.field,
    this.hud = const [],
    this.hudTrailing,
    this.timeProgress,
    this.auxRow,
    this.suiteSwitch,
    this.toolbar,
    this.startAction,
    this.favoriteParams,
    this.allowFavorite = true,
    this.skipAction,
    this.setupLadder,
    this.onSetupLevelChanged,
    this.onBack,
    this.onRules,
    this.onLesson,
    this.pauseActions = const [],
    this.directionControls,
    this.pauseSettings,
    this.profilePlaySurface = false,
    this.levelMap = true,
    this.intermission = false,
    this.suppressAnswerCue = false,
    this.allowPause = true,
    this.playLevel,
    this.levelRule,
    this.fieldOnly = false,
    this.fieldOnlyPauseBottom = false,
    this.auroraTransparentField = false,
    this.fieldBackground,
    this.attentionPlayfield = false,
    this.attentionPlayfieldMaxSize,
    this.auroraJewelPause = true,
    this.practice,
  });

  final String title;

  /// Null uses the shared scoring flag. Games with their own durable attempt
  /// state (Sudoku) supply it explicitly, including after restoration.
  final bool? practice;

  /// A brief view between rounds with only the normal Back control.
  final bool intermission;
  /// A game may supply continuous artwork under the existing shared chrome.
  final Decoration? fieldBackground;
  final bool attentionPlayfield;
  /// Opt-in maximum size for a compact, centered attention card.
  final Size? attentionPlayfieldMaxSize;
  final bool suppressAnswerCue;
  final bool allowPause;

  /// Игра получает высоту поля и рисует доску под неё.
  final Widget Function(BuildContext context, double fieldHeight) field;

  /// Счётчики: уровень, ошибки, время.
  final List<HudItem> hud;

  /// Fixed HUD slot for game-specific presentation of shared answer feedback.
  final Widget? hudTrailing;

  /// Optional progress of this attempt's clock, rendered once below the HUD.
  final GameTimeProgress? timeProgress;

  /// Ряд служебных значков ПОД полем (AuxBar).
  final Widget? auxRow;

  /// Плашки «Режим» набора игр ([SuiteSwitch]) — НАД полем, только пока игра на экране настройки
  /// (экран отдаёт `null` в партии). Место одно на все игры наборов: шапку и HUD не трогают, поле
  /// получает оставшуюся высоту числом. Без слота игра набора из развилки не открывалась (BART,
  /// Iowa, Simon… — замер 02.10, отчёт 13.11).
  final Widget? suiteSwitch;

  /// Липкий низ: клавиатура цифр, варианты ответа.
  final Widget? toolbar;

  /// The game decides when it is ready to start; the shell owns the button.
  final GameStartAction? startAction;
  final Map<String, String> Function()? favoriteParams;
  final bool allowFavorite;

  /// Optional skip action for adaptive trails. The shell renders it next to the
  /// start button so the control is in one place across all trail setup screens.
  final VoidCallback? skipAction;

  /// Only present while this game is on its genuine pre-start screen.
  final LevelLadder? setupLadder;
  final VoidCallback? onSetupLevelChanged;

  final VoidCallback? onBack;
  final VoidCallback? onRules;

  /*
   * 🔴 РАЗБОР ПО ШАГАМ — КНОПКА В КАРКАСЕ, А НЕ В 38 ЭКРАНАХ.
   *
   * Решение Дениса 24.09.2026: «решатель и учитель вообще должны быть в каждом
   * упражнении… кнопку решателя и учителя не забудь поставить в игры». Поставить
   * её по одной в каждый экран — это тридцать восемь мест разойтись: где-то
   * значок другой, где-то её забудут вовсе. Поэтому место у кнопки одно, рядом с
   * «Правилами», и выглядит она везде одинаково.
   *
   * Игра передаёт сюда только «что делать по нажатию». Нет разбора у игры — нет и
   * кнопки: объяснять отсутствие того, чего не видно, незачем.
   */
  final VoidCallback? onLesson;

  VoidCallback? _lessonOf(BuildContext context) =>
      onLesson ??
      context.dependOnInheritedWidgetOfExactType<GameLessonScope>()?.open;

  /// Пункты меню паузы: те же служебные действия плюс выход.
  final List<PauseAction> pauseActions;

  /// Optional settings for games with on-screen directional input.
  final DirectionControlsPreference? directionControls;

  /// Optional game-local choices in the shared Settings section of Pause.
  final Widget? pauseSettings;

  /// Use the profile surface behind the board. Independent of input: a game
  /// played entirely by touch can share the same backdrop.
  final bool profilePlaySurface;

  /// Карта уровней каркаса в паузе (общая для всех игр с лестницей). `false` — у партии сейчас нет
  /// лестницы (режим «Свободно», малыши, пилот), хотя объект лестницы у экрана есть.
  final bool levelMap;

  /// Как раздать выбранный на карте уровень, если простого перезапуска экрана мало: игры с
  /// сохранённой доской («Судоку» и семья) спрашивают «Заново?» и раздают доску сами. Не задано —
  /// [LevelLadder.pick] и перезапуск экрана, как «Уровень проще / сложнее».
  final Future<void> Function(int level)? playLevel;

  /*
   * 🔴 ПРАВИЛО УРОВНЯ — ТОЖЕ ДЕЛО КАРКАСА (задача e371fd3a).
   *
   * Экран сообщает только «какая игра, какой уровень, спокойный ли момент». Что за
   * правило на этом уровне, показывал ли человек его раньше и когда открыть карточку —
   * решает каркас по таблице `assets/level_rules.json` (см. `level_rules.dart`). Нет
   * правила на уровне — нет и значка в шапке.
   */
  final LevelRuleSpot? levelRule;

  /*
   * 🔴 ТОЛЬКО ПОЛЕ — решение Дениса для «Гимнастики для глаз» (задача a72e77a1):
   * «во всех режимах игровое поле занимает весь экран; во время занятия видна
   * только жёлтая круглая кнопка паузы сбоку, остальные действия — в меню паузы».
   * Шапки, счётчиков и ряда значков нет: глаза заняты точкой, и любая надпись
   * рядом с ней — помеха. Счётчики и действия — в меню паузы, как обычно.
   * По умолчанию выключено: остальные экраны каркаса не меняются.
   */
  final bool fieldOnly;

  /*
   * ПАУЗА ВНИЗУ В РЕЖИМЕ [fieldOnly] — решение Дениса для «Числового забега» (11.11.2026): «раннер
   * запускается в полноэкранном режиме, внизу можно оставить только кнопку паузы, и то без тулбара —
   * просто плавающую»; «паузу двигать в центр не просил — оставить на прежнем месте, слева». Пауза —
   * внизу слева, где она стоит в нижнем ряду «Авроры»; та же золотая сфера. По умолчанию — сверху справа, как было.
   */
  final bool fieldOnlyPauseBottom;

  /// «Аврора», по выбору игры: поле и клавиатура без своей подложки — за ними фон рамки (боке,
  /// в светлой — переливы PrismaLoop). Пилот Codex 31.10 — Судоку; остальные игры сохраняют свой
  /// фон, пока их контраст не проверен отдельно.
  final bool auroraTransparentField;

  /// «Аврора»: «Пауза» — нарисованный камень пилота. С 31.10 — у всех игр (стандарт игрового экрана:
  /// нижний тулбар один на все игры); `false` — только для пробы старого вида.
  final bool auroraJewelPause;

  /// Отступ справа сверху, который в режиме [fieldOnly] занимает кнопка паузы.
  static const fieldOnlyPauseClear = 72.0;

  /// Жёлтая круглая пауза — одна на fieldOnly и нижний ряд «Авроры».
  static const pauseYellow = Color(0xFFFBBF24);
  static const onPauseYellow = Color(0xFF201500);

  /// Главная кнопка паузы «Авроры» — оранжевая, как на листе 15, а не акцент профиля:
  /// решение Дениса 29.10 15:03 («оранжевая»). Оттенок снят с листа (≈ 248,168,72) и равен
  /// оранжевому «Авроры» в `GameColors.aurora` (берётся оттуда, без второго литерала —
  /// храповик цветов); на листе он один в обеих темах. Текст на нём тёмный, как на листе.
  static final auroraAction = GameColors.aurora(Brightness.dark).highlight;

  /*
   * 🔴 ЧТО НА ЭКРАНЕ — В ОТЧЁТ (задача 75348e44, 08.10.2026).
   *
   * Отзыв из нативной игры нёс маршрут и параметры адреса, но не живое состояние партии:
   * уровень, ошибки, время. Ни один из 116 экранов его не публиковал. Каркас знает всё это сам —
   * заголовок и счётчики шапки, — поэтому снимок делает он, одной правкой на все экраны.
   * Режим с развилки приходит хвостом маршрута (`?mode=…`), его здесь не дублируем.
   * Читает [GameExit.feedback] в `hybrid_app.dart` → поле `game_state` отчёта.
   */
  static Map<String, Object?>? feedbackState;

  Map<String, Object?> _feedbackState() => {
        'title': title,
        'practice': practice ?? LessonUsed.inRound,
        if (levelRule != null) 'level': levelRule!.level,
        if (hud.isNotEmpty) 'hud': {for (final h in hud) h.label: h.value},
      };

  bool get _stableAttention => attentionPlayfield && !GamePreset.isWarmup;

  Widget _gameBody(Widget field) => _stableAttention
      ? AttentionRoundBody(
          field: KeyedSubtree(key: const Key('game-field'), child: field),
          toolbar: toolbar == null ? null : _GameToolbarSlot(child: toolbar!),
        )
      : field;

  Widget _progressSlot(BuildContext context) {
    final progress = _headerProgress(context);
    return _stableAttention
        ? SizedBox(height: GameProgressRail.height, child: progress)
        : progress;
  }

  /// Поле игры; при плашках набора — под ними, с остатком высоты.
  Widget _fieldArea() {
    Widget game() => LayoutBuilder(builder: (context, c) {
      final board = field(context, c.maxHeight);
      if (!_stableAttention) {
        return board;
      }
      return AttentionPlayfield(maxSize: attentionPlayfieldMaxSize, child: board);
    });
    final plates = suiteSwitch;
    final ladder = setupLadder;
    final trail = ladder != null &&
        GamePreset.flag('hubLevelSetup') &&
        !GamePreset.autostart &&
        !GamePreset.isTransit;
    if (plates == null && !trail) return game();
    return Column(children: [
      if (plates != null)
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: plates),
      Expanded(child: game()),
      if (trail)
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 4),
          child: LadderSetupTrail(
            ladder: ladder,
            current: ladder.level,
            onPick: (n) {
              ladder.selectForSetup(n);
              onSetupLevelChanged?.call();
            },
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: GameScreenMode.changes,
        builder: (context, _, _) => _build(context),
      );

  /// Игра этого экрана для [GameScreenMode]; `null` — адрес неизвестен (проба без оболочки).
  static String? get _screenId => GameScreenMode.idOf(GameRules.currentRoute);

  /// Режим переключается только во время самой игры: экран настроек, перерыв и шаг
  /// зарядки всегда стандартные.
  bool _canSwitchScreen(BuildContext context) =>
      _screenId != null && startAction == null && !intermission && WarmupSkipScope.of(context) == null;

  /// Полный экран сейчас: выбор человека для этой игры, иначе умолчание игры ([fieldOnly]).
  bool _fullscreen(BuildContext context) =>
      _canSwitchScreen(context) ? (GameScreenMode.choice(_screenId) ?? fieldOnly) : fieldOnly;

  VoidCallback? _fullscreenToggle(BuildContext context) {
    if (!_canSwitchScreen(context)) return null;
    final id = _screenId!;
    final full = _fullscreen(context);
    return () => GameScreenMode.set(id, fullscreen: !full);
  }

  /*
   * 🔴 ДВА РЕЖИМА ЭКРАНА У КАЖДОЙ ИГРЫ (решение Дениса 06.12.2026, [GameScreenMode]).
   * Игра, объявившая «живу без шапки» ([fieldOnly]), в полном экране идёт прежним путём
   * «только поле». Остальные в полном экране теряют шапку и показатели, но держат свои
   * кнопки внизу: без них в судоку не поставить цифру. Урок и возврат — в паузе.
   */
  Widget _build(BuildContext context) {
    feedbackState = _feedbackState();
    final warmupSkip = WarmupSkipScope.of(context);
    GameScreenMode.ensureLoaded().ignore();
    final full = _fullscreen(context);
    final fieldOnlyNow = fieldOnly && full;
    final immersive = !fieldOnly && full;
    // «Об игре» в паузе берёт таблицу из ассета — загрузить заранее, к нажатию паузы она готова.
    GameAboutData.ensureLoaded().ignore();
    if (fieldOnlyNow && fieldOnlyPauseBottom) {
      // Поле до краёв экрана (раннер: дорога под строкой статуса и полоской «домой»), пауза — в
      // безопасной зоне. Отступы для своих надписей игра берёт из MediaQuery.paddingOf.
      final content = Stack(children: [
        Positioned.fill(
          child: LayoutBuilder(
            key: const Key('game-field'),
            builder: (context, c) => field(context, c.maxHeight),
          ),
        ),
        SafeArea(child: Stack(children: [
          Positioned(top: 8, left: 12, child: _practiceHud(fieldOnly: true)),
          _positionFieldOnlyFooter(context, warmupSkip),
        ])),
      ]);
      return Scaffold(
        body: _withFeedback(_withAnswerFeedback(
          _withFullscreenWarmupProgress(context, content),
        )),
      );
    }
    if (fieldOnlyNow) {
      final content = SafeArea(
        child: Stack(children: [
          Positioned.fill(
            child: LayoutBuilder(
              key: const Key('game-field'),
              builder: (context, c) => field(context, c.maxHeight),
            ),
          ),
          Positioned(top: 8, left: 12, child: _practiceHud(fieldOnly: true)),
          if (warmupSkip != null)
            _positionFieldOnlyFooter(context, warmupSkip)
          else
            Positioned(top: 8, right: 12, child: _fieldOnlyPause(context)),
        ]),
      );
      return Scaffold(
        body: _withFeedback(_withAnswerFeedback(
          _withFullscreenWarmupProgress(context, content),
        )),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final spot = levelRule;
    final ruleKey = spot == null ? null : LevelRules.activeKey(spot.gameId, spot.level);
    final hasRule = spot != null && ruleKey != null && LevelRules.hasText(spot.gameId, ruleKey);
    final frame = auroraFrameOf(context);
    if (frame != null) {
      final body = _auroraBody(
        context,
        frame,
        _AuroraHeader(
          title: title,
          onBack: () => _leave(context),
          onRules: intermission ? null : onRules ?? _rulesByRoute(context),
          onLesson: intermission ? null : _lessonOf(context),
          onLevelMap: _levelMapEntry(context),
          onFeedback: intermission ? null : GameExit.feedback,
          onFullscreen: _fullscreenToggle(context),
          levelRuleTitle: hasRule ? L.t(LevelRules.textKey(spot.gameId, ruleKey, 'title')) : null,
          onLevelRule: hasRule ? () => showLevelRule(context, spot.gameId, ruleKey) : null,
        ),
        immersive: immersive,
      );
      final dark = frame.brightness == Brightness.dark;
      final profileColor = profilePlaySurface
          ? frame.extension<CrystalPalette>()?.tabBackground(dark)
          : null;
      return Scaffold(
        backgroundColor: profileColor ?? auroraToken('background', dark: dark),
        // Тот же фон, что у паузы (стандарт: стекло и золото на глубоком синем).
        body: _withAnswerFeedback(DecoratedBox(
          decoration: fieldBackground ?? (profileColor == null
              ? AuroraGlass.backdrop(dark, lightPilot: auroraTransparentField || profilePlaySurface)
              : BoxDecoration(color: profileColor)),
          child: SafeArea(child: _withFirstRules(context, spot == null ? body : LevelRuleWatcher(spot: spot, child: body))),
        )),
      );
    }
    final body = Column(
          children: [
            if (!immersive) _Header(
              title: title,
              // Кнопка в шапке есть ВСЕГДА: раздел уточняет, куда вести, но не
              // решает, можно ли уйти. См. `_leave`.
              onBack: () => _leave(context),
              /*
               * 🔴 СПРАВКА ЕСТЬ У КАЖДОЙ ИГРЫ, И ЭКРАН ЕЁ НЕ ПЕРЕДАЁТ.
               *
               * Заводить кнопку в каждый из полусотни перенесённых экранов —
               * полсотни мест её забыть. Так уже вышло с выходом: `onBack`
               * передавал ОДИН экран из тридцати восьми. Поэтому правило каркас
               * спрашивает сам, по адресу открытой игры (`GameRules`), а экран
               * может уточнить своё — тогда берётся его.
               */
              onRules: intermission ? null : onRules ?? _rulesByRoute(context),
              onLesson: intermission ? null : _lessonOf(context),
              onLevelMap: _levelMapEntry(context),
              onPause: allowPause && !intermission && warmupSkip == null ? () => _pause(context) : null,
              // Отзыв из игры — значком в шапке, а не только пунктом паузы (задача e780e5b0):
              // нативная игра закрывает плавающую веб-кнопку, и 2.56.11 не давал написать вовсе.
              onFeedback: intermission ? null : GameExit.feedback,
              onFullscreen: _fullscreenToggle(context),
              levelRuleTitle: hasRule ? L.t(LevelRules.textKey(spot.gameId, ruleKey, 'title')) : null,
              onLevelRule: hasRule ? () => showLevelRule(context, spot.gameId, ruleKey) : null,
            ),
            if (!immersive) _practiceHud(),
            _progressSlot(context),
            Expanded(
              // Ключ нужен пробам: по нему меряется, вписалась ли доска в поле.
              // Без него проверить это снаружи нечем — `Wrap` и `Stack` о
              // переполнении молчат и просто рисуют поверх нижних полос.
              key: _stableAttention ? null : const Key('game-field'),
              // 🔴 Высота поля отдаётся игре числом. Игра НЕ считает доску от окна:
              // окно не знает про шапку, счётчики, ряд значков и липкий низ.
              child: _gameBody(_fieldArea()),
            ),
            ?auxRow,
            if (!_stableAttention && toolbar != null)
              Container(
                width: double.infinity,
                color: fieldBackground == null ? scheme.surface : Colors.transparent,
                child: _GameToolbarSlot(child: toolbar!),
              ),
            if (startAction != null || skipAction != null)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (skipAction case final skip?)
                      _GameSkipTile(onTap: skip)
                    else
                      const SizedBox.shrink(),
                    if (_favoriteAction() case final favorite?)
                      Expanded(child: Center(child: favorite)),
                    if (startAction case final action?)
                      _GameStartTile(action: action)
                    else
                      const SizedBox.shrink(),
                  ],
                ),
              ),
            if (warmupSkip case final skip?)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 4),
                  child: _classicWarmupControls(context, skip),
                ),
              ),
          ],
        );
    // 🔴 ОДИН ЖУК bugFX НА ЭКРАН (канон §bugFX, решение Дениса 04.11): в игре — кнопкой в шапке,
    // как в «Авроре»; плавающая здесь была второй (Classic — шаблон по умолчанию). Плавающая
    // остаётся только у экрана «только поле», где шапки нет.
    // Полный экран у обычной игры: шапки нет — пауза плавает над полем справа сверху.
    final classicBody = immersive
        ? Stack(children: [
            Positioned.fill(child: body),
            Positioned(top: 8, right: 12, child: _fieldOnlyPause(context)),
          ])
        : body;
    return Scaffold(
      body: _withAnswerFeedback(DecoratedBox(
        decoration: fieldBackground ?? const BoxDecoration(),
        child: SafeArea(
          child: _withFirstRules(context, spot == null ? classicBody : LevelRuleWatcher(spot: spot, child: classicBody)),
        ),
      )),
    );
  }

  /// Точный обычный вход текущей игры для звезды избранного — без служебных
  /// параметров шага (зарядка, автостарт, транзит тропы). Пусто — закладке нечего
  /// держать: нет адреса или хранилища, либо это шаг зарядки (запрет остаётся).
  ({String route, Map<String, String> params})? _favoriteSpec() {
    final state = PetHost.state;
    if (!allowFavorite || state == null || GamePreset.isWarmup) return null;
    final explicit = favoriteParams?.call();
    final spec = favoriteEntry(GameRules.currentRoute, explicit ?? GamePreset.params);
    // Keep an explicit standalone shortcut (SRS's saved language pair),
    // never the automatic start inherited from a trail's guest launch.
    if (spec != null && !GamePreset.isTransit && explicit?['auto'] == '1') {
      spec.params['auto'] = '1';
    }
    return spec;
  }

  Widget? _favoriteAction() {
    // На предстартовом каркасе звезда живёт в нижнем ряду рядом с «Начать»;
    // в запущенной партии — пунктом паузы (`_pause`), без двух одинаковых кнопок.
    if (startAction == null) return null;
    final spec = _favoriteSpec();
    if (spec == null) return null;
    final state = PetHost.state!;
    final route = spec.route;
    final params = spec.params;
    final store = FavoritesStore(state);
    return ValueListenableBuilder<int>(
      valueListenable: state.writes,
      builder: (context, _, _) {
        final saved = store.contains(route, params);
        return AuxAction(
          key: const Key('game-favorite'),
          icon: saved ? Icons.star_rounded : Icons.star_outline_rounded,
          label: saved ? L.t('favoriteRemove') : L.t('favoriteAdd'),
          active: saved,
          onPressed: () => store.toggle(route, params),
        );
      },
    );
  }

  Widget _headerProgress(BuildContext context) {
    if (intermission) return const SizedBox.shrink();
    final step = WarmupSkipScope.stepInfoOf(context);
    if (step == null) {
      final time = timeProgress;
      return time != null && time.totalMs > 0
          ? GameTimeStrip(key: const Key('game-time-strip'), progress: time)
          : const SizedBox.shrink();
    }
    // Inside a workout this slot belongs to the whole route, including timed
    // exercises. A game's own countdown can still be shown in its HUD.
    return ValueListenableBuilder<WarmupStepInfo?>(
      valueListenable: step,
      builder: (context, info, _) {
        final progress = info?.progress;
        // Keep the field stable while the host resolves its current playlist.
        if (progress == null) return const SizedBox(height: GameProgressRail.height);
        return WarmupProgressStrip(
          key: const Key('warmup-position'),
          progress: progress,
        );
      },
    );
  }

  Widget _withFullscreenWarmupProgress(BuildContext context, Widget content) {
    if (intermission || WarmupSkipScope.stepInfoOf(context) == null) {
      return content;
    }
    // Reserve a strip above the field rather than drawing over the game's
    // own readouts. SafeArea consumes the status inset once; the content
    // still owns its bottom safe area and the footer stays in place.
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          ColoredBox(
            color: Theme.of(context).colorScheme.surface,
            child: _headerProgress(context),
          ),
          Expanded(child: content),
        ],
      ),
    );
  }

  Widget _positionFieldOnlyFooter(BuildContext context, VoidCallback? skip) {
    if (skip == null) return Positioned(left: 16, bottom: 10, child: _fieldOnlyPause(context));
    final frame = auroraFrameOf(context);
    return Positioned(
      left: 0, right: 0, bottom: 0,
      child: Align(
        alignment: Alignment.bottomLeft,
        child: frame == null
            ? Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: _classicWarmupControls(context, skip),
              )
            : Theme(data: frame, child: _AuroraGameBar(
                onPause: () => _pause(context),
                onSkip: skip,
                jewelPause: auroraJewelPause,
                controlsOnly: true,
              )),
      ),
    );
  }

  Widget _classicWarmupControls(BuildContext context, VoidCallback skip) {
    Widget tile(Key key, IconData icon, String label, VoidCallback action) =>
        Semantics(
          key: key, button: true, label: label, onTap: action,
          child: ExcludeSemantics(child: InkWell(
            borderRadius: BorderRadius.circular(22), onTap: action,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 44, height: 44,
                  decoration: const BoxDecoration(color: pauseYellow, shape: BoxShape.circle),
                  child: Icon(icon, color: onPauseYellow),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          )),
        );
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
        SizedBox(width: 68, child: tile(const Key('warmup-footer-pause'), Icons.pause_rounded, L.t('teachPause'), () => _pause(context))),
        SizedBox(width: 72, child: tile(const Key('warmup-skip-step'), Icons.skip_next_rounded, L.t('skip'), skip)),
      ]),
    );
  }

  /// Круглая пауза режима [fieldOnly]: в «Авроре» — золотая сфера нижнего ряда, иначе — жёлтый круг.
  Widget _fieldOnlyPause(BuildContext context) {
    final aurora = auroraFrameOf(context) != null;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: L.t('gamePauseOpen'),
      child: Material(
        key: const Key('field-only-pause'),
        color: aurora ? Colors.transparent : pauseYellow,
        shape: const CircleBorder(),
        elevation: aurora ? 0 : 3,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _pause(context),
          child: SizedBox(
            width: aurora ? 60 : 52,
            height: aurora ? 60 : 52,
            child: aurora
                ? Image.asset('assets/aurora_game_chrome/sudoku_buttons/${dark ? 'dark' : 'light'}_pause.webp')
                : const Icon(Icons.pause, size: 28, color: onPauseYellow),
          ),
        ),
      ),
    );
  }

  /// HUD с учётом вида запуска: на ступени тропы уровень игры — шаг тропы.
  List<HudItem> get _effectiveHud => hudItemsForLaunch(hud,
      trailPosition: GamePreset.isTransit ? GamePreset.num('ladderLevel', 0) : 0);

  Widget _practiceHud({bool fieldOnly = false}) => ValueListenableBuilder<bool>(
    valueListenable: LessonUsed.changes,
    builder: (context, sharedPractice, _) {
      final isPractice = practice ?? sharedPractice;
      final items = <HudItem>[
        if (!fieldOnly) ..._effectiveHud,
        if (isPractice) HudItem(
          label: L.t('sudokuPracticeOnly'),
          value: L.t('sudokuPracticeBadge'),
          icon: Icons.school_outlined,
        ),
      ];
      return items.isEmpty && hudTrailing == null
          ? const SizedBox.shrink()
          : GameHud(
              items: items,
              trailing: fieldOnly ? null : hudTrailing,
              stableHeight: _stableAttention && !fieldOnly,
            );
    },
  );

  Widget _withAnswerFeedback(Widget body) =>
      intermission || suppressAnswerCue ? body : AnswerFeedbackOverlay(child: body);

  Widget _withFeedback(Widget body) {
    // HybridApp уже публикует общую память здесь; отдельного хранилища нет.
    final state = PetHost.state;
    final open = GameExit.feedback;
    if (state == null || open == null) return body;
    return Stack(fit: StackFit.expand, children: [
      body,
      FeedbackFab(state: state, onOpen: open),
    ]);
  }

  /*
   * 🔴 ИЗ ИГРЫ ОБЯЗАН БЫТЬ ВЫХОД, И ОТВЕЧАЕТ ЗА ЭТО КАРКАС.
   *
   * Найдено живьём 23.09.2026, Денис на iPhone: «даже выйти сейчас нельзя из игры».
   * В листе паузы было «Начать заново», «Отменить ход», «Продолжить» — и всё.
   * Свайп от края нативный экран тоже не закрывает.
   *
   * Замер по коду: экранов на каркасе 38, `onBack` передаёт ОДИН. Тридцать семь
   * разделов не сговаривались — их одинаково не заставили: поле было
   * необязательным, и каркас молча рисовал шапку без кнопки.
   *
   * Поэтому выход берёт на себя каркас: `onBack`, если раздел его дал, иначе
   * `Navigator.maybePop` — то самое, что делает системный жест. Раздел может
   * уточнить поведение, но не может его ОТМЕНИТЬ, и это верно: экран без выхода
   * — не экран, а ловушка.
   */
  /// Правило при первом входе в игру ([FirstEntryRules]).
  Widget _withFirstRules(BuildContext context, Widget child) {
    final state = PetHost.state;
    final spot = levelRule;
    final shown = [for (final h in _effectiveHud) if (h.label == L.t('level')) h.value.split('/').first.trim()];
    return FirstEntryRules(
      state: state,
      open: intermission ? null : onRules ?? _rulesByRoute(context, intro: true),
      hudLevel: shown.isEmpty ? null : int.tryParse(shown.first),
      home: startAction != null,
      blocked: spot != null && LevelRules.cardDue(spot.state, spot.gameId, spot.level),
      child: child,
    );
  }

  /// Справка по адресу открытой игры; null — правила для неё нет.
  /// [intro] — только суть, для окна первого входа.
  VoidCallback? _rulesByRoute(BuildContext context, {bool intro = false}) {
    final text = GameRuleText.of(context);
    if (text != null) {
      return () => showGameRules(context, title: title, ruleText: text, intro: intro);
    }
    final key = GameRules.fullKeyFor(GameRules.currentRoute);
    if (key == null) return null;
    return () => showGameRules(context, title: title, ruleKey: key, intro: intro);
  }

  /// Выйти из игры тем же путём, что «‹» шапки: изнутри поля (итог уровня [LevelResult] и т. п.).
  static void leaveFrom(BuildContext context) {
    final shell = context.findAncestorWidgetOfExactType<GameShell>();
    if (shell != null) {
      shell._leave(context);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _leave(BuildContext context) {
    if (onBack != null) {
      onBack!();
      return;
    }
    Navigator.of(context).maybePop();
  }

  /// Тема рамки в «Авроре»: от [AuroraGameScope] (поле может остаться классическим) или
  /// сама тема экрана; null — Classic, рамка прежняя.
  static ThemeData? auroraFrameOf(BuildContext context) {
    final frame = AuroraFrame.of(context);
    if (frame != null) return frame;
    final theme = Theme.of(context);
    return theme.extension<UiTemplateTheme>()?.template == UiTemplate.aurora ? theme : null;
  }

  /*
   * «АВРОРА» (листы 15 и 32, LAYOUT_CORRECTIONS п. 1 и 3, задача 045be21d).
   *
   * Шапка «‹ Название» в одну строку, справа значки — те же действия, что в Classic.
   * Пауза уходит из шапки вниз: жёлтая круглая слева в нижнем ряду игры, справа от неё
   * служебные значки игры (AuxBar); клавиатура игры — над этим рядом, как на листе 32.
   * Рамка — в теме [frame], поле и клавиатура — в своей (классической, пока маршрут
   * не в [auroraReadyRoutes]), поэтому у поля и свой фон.
   */
  Widget _auroraBody(BuildContext context, ThemeData frame, Widget header, {bool immersive = false}) {
    Widget chrome(Widget w) => Theme(data: frame, child: w);
    final transparent = auroraTransparentField || profilePlaySurface || fieldBackground != null;
    final skip = WarmupSkipScope.of(context);
    final column = Column(children: [
      if (!immersive) chrome(header),
      if (!immersive && (hud.isNotEmpty || hudTrailing != null))
        chrome(GameHud(
          items: _effectiveHud,
          aurora: true,
          trailing: hudTrailing,
          stableHeight: _stableAttention,
        )),
      chrome(_progressSlot(context)),
      Expanded(
        key: _stableAttention ? null : const Key('game-field'),
        child: Material(
          color: transparent ? Colors.transparent : Theme.of(context).scaffoldBackgroundColor,
          child: _gameBody(_fieldArea()),
        ),
      ),
      if (!_stableAttention && toolbar != null)
        Container(
            width: double.infinity,
            color: transparent ? Colors.transparent : Theme.of(context).colorScheme.surface,
            child: _GameToolbarSlot(child: toolbar!)),
      if (!intermission && (allowPause || skip != null || skipAction != null || auxRow != null || startAction != null))
        chrome(_AuroraGameBar(
        onPause: () => _pause(context),
        showPause: allowPause,
        onSkip: skip ?? skipAction,
        aux: auxRow,
        favorite: _favoriteAction(),
        jewelPause: auroraJewelPause,
        start: startAction,
        stableActionGeometry: _stableAttention,
      )),
    ]);
    // Полный экран без своей паузы внизу: пауза плавает над полем — иначе из игры не выйти.
    if (!immersive || allowPause) return column;
    return Stack(children: [
      Positioned.fill(child: column),
      Positioned(top: 8, right: 12, child: _fieldOnlyPause(context)),
    ]);
  }

  /// Свой «Заново» у игры уже есть: значок обновления или подпись перезапуска.
  static bool _isRestart(PauseAction a) =>
      a.icon == Icons.refresh ||
      a.icon == Icons.replay ||
      a.label == L.t('restart') ||
      a.label == 'Начать заново' ||
      a.label == 'Новая партия';

  /*
   * 🔴 «УРОВЕНЬ ПРОЩЕ / СЛОЖНЕЕ» — В ПАУЗЕ КАЖДОЙ ИГРЫ С ЛЕСТНИЦЕЙ (задача 654b5a60, как веб с 10.09).
   * «Проще» — с уровня > 1; «сложнее» — пока уровень ниже достигнутого (выше достигнутого не прыгаем,
   * его зарабатывают). Выбор сохраняется ([LevelLadder.pick]) и партия раздаётся заново тем же
   * путём, что «Заново» ([RestartScope]). В зарядке и пресете уровень задан снаружи — пунктов нет.
   */
  /*
   * 🔴 «КАРТА УРОВНЕЙ» — ТРОПИНКА ВЕБА В ПАУЗЕ КАЖДОЙ ИГРЫ С ЛЕСТНИЦЕЙ (задача 8e90ac74, 11.11.2026).
   * В вебе `LevelProgressMap` стоял у 76 игр, в нативе карта осталась у трёх «Судоку». Каркас знает
   * лестницу открытой игры — значит, одна правка здесь возвращает тропинку всем, без правки экранов.
   * Пройденный узел = [LevelLadder.pick] + раздача заново, как «проще/сложнее»; игра с сохранённой
   * доской отдаёт свою раздачу ([playLevel]). СВОЕЙ карты у игры нет — только данные ([LevelLadder]:
   * уровень, достигнутое, [LevelLadder.lastLevel], звёзды). Правило: APP_CHROME_DESIGN_STANDARD_REF.md.
   */
  PauseAction? _levelMapAction(BuildContext context, LevelLadder ladder, VoidCallback? restart) {
    // Раздать выбранный уровень нечем — ни своей раздачи игры, ни перезапуска экрана: пункта нет.
    if (!levelMap || ladder.best <= 1 || (playLevel == null && restart == null)) return null;
    return PauseAction(
      label: L.t('levelMap'),
      icon: Icons.map_outlined,
      group: 'levels',
      onPressed: () => _openLevelMap(context, ladder, restart),
    );
  }

  /// Открыть карту и раздать выбранный уровень — общий путь пункта паузы и входа в шапке.
  Future<void> _openLevelMap(BuildContext context, LevelLadder ladder, VoidCallback? restart) async {
    final stars = await ladder.stars();
    if (!context.mounted) return;
    final window = LevelAccess.window(
      best: ladder.best, maxLevel: ladder.maxLevel, lastLevel: ladder.lastLevel,
    );
    final picked = await showLevelMap(
      context,
      current: ladder.level,
      best: ladder.best,
      last: window.last,
      stars: stars,
      open: window.open,
      sectors: ladder.sectors,
    );
    if (picked == null || !context.mounted) return;
    if (!LevelAccess.unlocked(picked, best: ladder.best, last: window.last)) return;
    final play = playLevel;
    if (play != null) return play(picked);
    await ladder.pick(picked);
    restart?.call();
  }

  /*
   * 🔴 «КАРТА УРОВНЕЙ» НА ЭКРАНЕ НАСТРОЙКИ ДО СТАРТА — ОДНОЙ ТОЧКОЙ КАРКАСА (задача 15686620, 13.11.2026).
   * В вебе `LevelProgressMap` стоял прямо в настройках; во Flutter карта была только в паузе партии, а
   * до старта пауза человеку не нужна. Каркас не знает, на какой фазе экран («Начать» или партия), и не
   * должен знать: вход в шапке (меню справки «Авроры», кнопка классики) доступен всегда, а пока карта
   * открыта, часы партии стоят ([holdGame]); закрыл без выбора — игра цела. Условия те же, что у пункта
   * паузы: у игры есть лестница, достигнуто выше 1, есть чем раздать выбранный уровень, не зарядка.
   */
  VoidCallback? _levelMapEntry(BuildContext context) {
    final ladder = LevelLadder.current;
    return ladder == null ? null : _openMapAction(context, ladder);
  }

  /// The victory screen uses exactly the same map and replay action as the
  /// header and pause menu. It must not bypass mode or ladder restrictions.
  static bool permitsVictoryTrail(BuildContext context) =>
      context.findAncestorWidgetOfExactType<GameShell>()?.levelMap ?? true;

  static Future<void> Function()? levelMapForVictory(
    BuildContext context,
    LevelLadder ladder,
  ) {
    if (!identical(LevelLadder.current, ladder)) return null;
    final shell = context.findAncestorWidgetOfExactType<GameShell>();
    return shell?._openMapAction(context, ladder);
  }

  Future<void> Function()? _openMapAction(
    BuildContext context,
    LevelLadder ladder,
  ) {
    if (!levelMap || GamePreset.isPreset || GamePreset.isWarmup) return null;
    final restart = RestartScope.of(context);
    if (_levelMapAction(context, ladder, restart) == null) return null;
    return () async {
      final release = holdGame();
      try {
        await _openLevelMap(context, ladder, restart);
      } finally {
        release();
      }
    };
  }

  List<PauseAction> _levelActions(BuildContext context, VoidCallback? restart) {
    final ladder = LevelLadder.current;
    // Партия не по лестнице (`levelMap: false` — «Свободно», режимы, малыши, свободная «Бездна») —
    // ни карты, ни «проще / сложнее»: выбор двигал бы лестницу, по которой эта партия не идёт.
    if (ladder == null || !levelMap || GamePreset.isPreset || GamePreset.isWarmup) return const [];
    final map = _levelMapAction(context, ladder, restart);
    // Раздать выбранный уровень: своей раздачей игры ([playLevel] — экран без пересоздания, «Пауза»,
    // «Судоку»), как карта; нет её — выбор и «Заново» через [RestartScope].
    final play = playLevel;
    final Future<void> Function(int)? go = play ??
        (restart == null
            ? null
            : (int n) async {
                await ladder.pick(n);
                restart();
              });
    if (go == null) return [?map];
    return [
      ?map,
      if (ladder.level > 1)
        PauseAction(
          label: L.t('pauseEasier'),
          icon: Icons.south_rounded,
          onPressed: () => go(ladder.level - 1),
          // «Аврора»: в панели «Уровни · Сложность» рядом с уровнями игры, не отдельной строкой.
          group: 'levels',
        ),
      if (ladder.level < ladder.best)
        PauseAction(
          label: L.t('pauseHarder'),
          icon: Icons.north_rounded,
          onPressed: () => go(math.min(ladder.best, ladder.level + 1)),
          group: 'levels',
        ),
    ];
  }

  void _pause(BuildContext context) {
    // 🔴 «ЗАНОВО» У КАЖДОЙ ИГРЫ (задача 1e21b974): нет своего — каркас добавляет пункт,
    // который пересоздаёт экран через RestartScope (проигрыш не пишется). Замер 01.10:
    // своего «Заново» не было у 43 экранов из 86.
    final restart = RestartScope.of(context);
    final ownedWarmup = GamePreset.isWarmup && WarmupOwner.fromQuery(GamePreset.params) != null;
    final actions = [
      if (restart != null && (ownedWarmup || !pauseActions.any(_isRestart)))
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: restart),
      ...pauseActions.where((a) => !(restart != null && ownedWarmup && _isRestart(a))),
      ..._levelActions(context, restart),
      // «В избранное» в запущенной партии — вторичным пунктом паузы, не забирая
      // основное управление. На предстартовом каркасе звезда уже в нижнем ряду,
      // дубль не нужен. Доска и состояние движка не меняются.
      if (startAction == null)
        if (_favoriteSpec() case final favorite?)
          PauseAction(
            key: const Key('pause-favorite'),
            label: FavoritesStore(PetHost.state!).contains(favorite.route, favorite.params)
                ? L.t('favoriteRemove')
                : L.t('favoriteAdd'),
            icon: FavoritesStore(PetHost.state!).contains(favorite.route, favorite.params)
                ? Icons.star_rounded
                : Icons.star_outline_rounded,
            onPressed: () =>
                FavoritesStore(PetHost.state!).toggle(favorite.route, favorite.params),
          ),
      // Полный экран: шапки с шапочкой нет — урок и возврат к каркасу живут в паузе
      // (решение Дениса 06.12.2026). Правила пауза показывает и так.
      if (_fullscreen(context)) ...[
        if (_lessonOf(context) case final lesson? when !intermission)
          PauseAction(
            key: const Key('game-lesson'),
            label: L.t('teachButton'),
            icon: Icons.school_outlined,
            onPressed: lesson,
          ),
        if (_fullscreenToggle(context) case final toStandard?)
          PauseAction(
            key: const Key('game-screen-standard'),
            label: L.t('screenStandard'),
            icon: Icons.fullscreen_exit_rounded,
            onPressed: toStandard,
          ),
      ],
    ];
    final resolvedRule = GameRuleText.of(context);
    final ruleKey = GameRules.fullKeyFor(GameRules.currentRoute);
    Navigator.of(context).push(MaterialPageRoute<void>(
      // Пауза — страница ПОВЕРХ игры: пока она видна, часы и таймеры партии стоят
      // (game_clock.dart, задача 430d1299). Без этого игра под паузой жила дальше.
      builder: (_) => GameHoldScope(
        child: _PauseScreen(
          title: title,
          ruleText: resolvedRule ?? (ruleKey == null ? null : L.t(ruleKey)),
          about: GameAboutData.of(LevelLadder.current?.gameId),
          hud: _effectiveHud,
          actions: actions,
          directionControls: directionControls,
          pauseSettings: pauseSettings,
          onLeave: () => _leave(context),
          frame: auroraFrameOf(context),
        ),
      ),
    ));
  }
}

/// 🔴 «НА ГЛАВНУЮ» — ЭТО НЕ ТО ЖЕ, ЧТО «ВЫЙТИ ИЗ УПРАЖНЕНИЯ».
///
/// В веб-версии в паузе ДВА разных ухода (`GameShell.tsx:1343-1345`): шаг назад — в
/// развилку раздела, откуда человек пришёл, и уход на самую главную минуя развилки.
/// Нативный экран сам про главную ничего не знает — её показывает веб-половина внутри
/// оболочки. Поэтому оболочка вешает сюда свой обработчик, а каркас его только зовёт.
class GameExit {
  /// Ставит [HybridApp]; пусто — значит главной нет (настольная проба), и пункт не рисуем.
  static VoidCallback? home;
  /// Opens the shared feedback form without leaving/restarting the game.
  static VoidCallback? feedback;
}

/// Пауза во весь экран — как в веб-версии, а не лист снизу.
///
/// 📍 Образец прислал Денис 23.09.2026 кадром: счётчики сверху, «Продолжить игру»
/// главной кнопкой, ниже служебные пункты, и ДВА ухода в конце. Лист снизу на три
/// пункта, который стоял здесь до этого, не давал ни выхода, ни счётчиков.
class _PauseScreen extends StatelessWidget {
  const _PauseScreen({
    required this.title,
    this.ruleText,
    this.about,
    required this.hud,
    required this.actions,
    this.directionControls,
    this.pauseSettings,
    required this.onLeave,
    this.frame,
  });

  final String title;
  final String? ruleText;

  /// «Об игре» (описание и польза) — общий блок каркаса, задача 3a365b5d; нет данных — нет блока.
  final GameAboutData? about;

  final List<HudItem> hud;
  final List<PauseAction> actions;
  final DirectionControlsPreference? directionControls;
  final Widget? pauseSettings;
  final VoidCallback onLeave;

  bool get _hasGameSettings => directionControls != null || pauseSettings != null;

  Widget _gameSettings() => ExpansionTile(
        key: const Key('pause-game-settings'),
        leading: const Icon(Icons.settings_outlined),
        title: Text(L.t('settings')),
        children: [
          if (directionControls case final input?) input.checkbox(),
          if (pauseSettings case final settings?)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
              child: settings,
            ),
        ],
      );

  /// Тема «Авроры» — пауза по листу 15; null — Classic.
  final ThemeData? frame;

  @override
  Widget build(BuildContext context) {
    final f = frame;
    if (f != null) return Theme(data: f, child: Builder(builder: _aurora));
    final scheme = Theme.of(context).colorScheme;
    Widget button(String label, IconData icon, VoidCallback onTap, {bool primary = false, Key? key, String? coverId}) {
      final child = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (coverId != null)
            PuzzleCover(coverId)
          else
            Icon(icon, size: 22, color: primary ? scheme.onPrimary : scheme.onSurface),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: primary ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
          ),
        ],
      );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: SizedBox(
          width: double.infinity,
          height: 58,
          child: Material(
            key: key,
            color: primary ? scheme.primary : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(29),
            child: InkWell(borderRadius: BorderRadius.circular(29), onTap: onTap, child: Center(child: child)),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 28),
              // Счётчики те же, что в шапке игры: человек видит, на чём остановился.
              if (hud.isNotEmpty)
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final h in hud)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Text(h.label, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                            Text(h.value,
                                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 28),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                      // «Продолжить» и «Отзыв» — над блоком правил (задача e780e5b0): блок до 280 px
                      // уводил отзыв за нижний край, и найти его можно было только прокруткой.
                      button(L.t('exitConfirmStay'), Icons.play_arrow,
                          () => Navigator.of(context).pop(),
                          primary: true, key: const Key('pause-resume')),
                      if (_hasGameSettings) _gameSettings(),
                      if (GameExit.feedback != null)
                        button(L.t('feedbackFabLabel'), Icons.bug_report_outlined,
                            GameExit.feedback!, key: const Key('pause-feedback')),
                      if (ruleText != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: SizedBox(
                            height: (MediaQuery.sizeOf(context).height * .35).clamp(100.0, 280.0),
                            child: SingleChildScrollView(
                              key: const Key('pause-rules'),
                              child: Text(ruleText!, style: const TextStyle(fontSize: 16, height: 1.35)),
                            ),
                          ),
                        ),
                      if (about != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: GameAbout.of(about!, keyPrefix: 'pause-game-about'),
                        ),
                      for (final a in actions)
                        button(a.label, a.icon, () {
                          Navigator.of(context).pop();
                          a.onPressed();
                        }, key: a.key, coverId: a.coverId),
                      // Шаг назад: туда, откуда пришли, — в развилку раздела.
                      button(L.t('pauseExitGame'), Icons.exit_to_app, () {
                        Navigator.of(context).pop();
                        onLeave();
                      }, key: const Key('pause-leave')),
                      // И на самую главную, минуя развилки, — если оболочка её знает.
                      if (GameExit.home != null)
                        button(L.t('goHome'), Icons.home, () {
                          Navigator.of(context).pop();
                          GameExit.home!();
                        }, key: const Key('pause-home')),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on _PauseScreen {
  /*
   * Пауза «Авроры» — реф Codex 30.10 `pause-grouped-levels-v4`, палитра и размеры сняты с него
   * ([ChromePalette], экран 390 pt): поля 18; шапка 70 — Синапс в фиолетовом кольце, «<игра> ·
   * Пауза» крупно по центру, ✕ в золотом кольце; «Правила» 66 — значок в золотом квадрате,
   * заголовок и первая фраза, свёрнуты; ряд 64 — «Заново» слева, «Продолжить» (жёлтый глянец)
   * справа; пункты игры строками 56; «Сообщить о проблеме»; два ухода 58 рядом; промежутки 11.
   * Набор пунктов тот же, что в Classic: каркас не выдумывает действий, «Заново» — тот же пункт
   * игры с тем же подтверждением (`leaveWith`).
   */
  Widget _aurora(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final p = ChromePalette.of(dark);
    const gap = 11.0;

    void leaveWith(VoidCallback go) {
      Navigator.of(context).pop();
      go();
    }

    Widget pressable({required Widget child, Key? key, required VoidCallback onTap, required BoxDecoration decoration, required double height}) =>
        Container(
          key: key,
          decoration: decoration,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: ConstrainedBox(constraints: BoxConstraints(minHeight: height), child: child),
            ),
          ),
        );

    Widget centered(String text, IconData icon, Color fg, double size, {bool chevron = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: size + 9, color: fg),
            const SizedBox(width: 8),
            // Уменьшается, а не режется: половина ряда на 390 pt.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(text, maxLines: 1, style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: fg)),
              ),
            ),
            if (chevron) Icon(Icons.chevron_right_rounded, size: size + 8, color: fg),
          ]),
        );

    Widget row(String title, IconData icon, VoidCallback onTap, {Key? key, String? coverId}) => Padding(
          padding: const EdgeInsets.only(top: gap),
          child: pressable(
            key: key,
            onTap: onTap,
            height: 56,
            decoration: AuroraGlass.panel(dark, radius: 18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                if (coverId != null)
                  PuzzleCover(coverId, size: 34)
                else
                  Icon(icon, size: 28, color: p.text),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(title,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.text)),
                ),
                Icon(Icons.chevron_right_rounded, size: 30, color: p.text),
              ]),
            ),
          ),
        );

    final restart = actions.where(GameShell._isRestart).firstOrNull;
    final others = [for (final a in actions) if (!identical(a, restart)) a];
    final levels = [for (final a in others) if (a.group == 'levels') a];
    final rest = [for (final a in others) if (a.group != 'levels') a];

    // Выбор из нескольких (пункты игры со значком-кружком: дорога сложности Судоку и т. п.) — рядом
    // сегментов по три, выбранный подсвечен (реф: «Полегче · Обычная · Пожёстче»); прочие — строками.
    // Те же пункты и обработчики игры, каркас только раскладывает.
    List<Widget> laid(List<PauseAction> list) => [
          for (final group in _groupChoices(list))
            if (group.length > 1 && _isChoice(group.first))
              for (var i = 0; i < group.length; i += 3)
                Padding(
                  padding: const EdgeInsets.only(top: gap),
                  child: Row(children: [
                    for (var k = i; k < i + 3; k++) ...[
                      if (k > i) const SizedBox(width: 8),
                      Expanded(
                        child: k < group.length
                            ? _choiceSegment(group[k], dark, () => leaveWith(group[k].onPressed))
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ]),
                )
            else
              for (final a in group)
                row(a.label, a.icon, () => leaveWith(a.onPressed), key: a.key, coverId: a.coverId),
        ];

    return Scaffold(
      backgroundColor: p.background,
      body: Container(
        key: const Key('pause-aurora-bg'),
        // На весь экран: тело Scaffold получает нежёсткие размеры, и без expand подложка
        // ужималась до высоты пунктов — ниже них шла ровная заливка (замер 2.56.52, Корректура).
        constraints: const BoxConstraints.expand(),
        decoration: AuroraGlass.backdrop(dark),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                key: const Key('pause-card'),
                constraints: const BoxConstraints(minHeight: 70),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                decoration: AuroraGlass.panel(dark, radius: 22),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    // Синапс — настоящий питомец в фиолетовом кольце; нет питомца — жёлтая пауза.
                    Container(
                      width: 48,
                      height: 48,
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.ringFill,
                        border: Border.all(color: p.petRing, width: 2.5),
                        boxShadow: [BoxShadow(color: p.petRing.withValues(alpha: 0.5), blurRadius: 12)],
                      ),
                      child: ClipOval(
                        child: Center(
                          child: PetHost.ready
                              ? GamePet(state: PetHost.state!, origin: PetHost.origin!, size: 40)
                              : Icon(Icons.pause_rounded, size: 26, color: p.primaryBottom),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text.rich(
                            TextSpan(children: [TextSpan(text: title), const TextSpan(text: ' · '), TextSpan(text: L.t('teachPause'))]),
                            maxLines: 1,
                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.text),
                          ),
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: L.t('exitConfirmStay'),
                      excludeSemantics: true,
                      child: InkResponse(
                        key: const Key('pause-close'),
                        onTap: () => Navigator.of(context).pop(),
                        radius: 26,
                        // Реф: в тёмной — золотой ✕ в кольце, в светлой — тёмный ✕ на золотой заливке.
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: AuroraGlass.ring(dark, active: dark ? null : p.primaryBottom),
                          child: Icon(Icons.close_rounded, color: dark ? p.gold : p.onPrimary, size: 30),
                        ),
                      ),
                    ),
                  ]),
                  if (hud.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _HudRow(items: hud, aurora: true, padding: EdgeInsets.zero),
                  ],
                ]),
              ),
              if (ruleText != null)
                Padding(
                  padding: const EdgeInsets.only(top: gap),
                  child: _AuroraPauseRules(text: ruleText!, dark: dark),
                ),
              if (about != null)
                Padding(
                  padding: const EdgeInsets.only(top: gap),
                  child: GameAbout.of(about!, aurora: dark, keyPrefix: 'pause-game-about'),
                ),
              const SizedBox(height: gap),
              // «Заново» слева, «Продолжить» справа — одним рядом (требование Дениса 30.10).
              Row(children: [
                if (restart != null) ...[
                  Expanded(
                    child: pressable(
                      key: const Key('pause-restart'),
                      onTap: () => leaveWith(restart.onPressed),
                      height: 64,
                      decoration: AuroraGlass.panel(dark, radius: 18),
                      child: centered(restart.label, restart.icon, p.text, 17),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: pressable(
                    key: const Key('pause-resume'),
                    onTap: () => Navigator.of(context).pop(),
                    height: 64,
                    decoration: AuroraGlass.primary(dark),
                    child: centered(L.t('exitConfirmStay'), Icons.play_arrow_rounded, p.onPrimary, 19),
                  ),
                ),
              ]),
              if (_hasGameSettings)
                Padding(
                  padding: EdgeInsets.only(top: gap),
                  child: DecoratedBox(
                    decoration: AuroraGlass.panel(dark, radius: 18),
                    child: _gameSettings(),
                  ),
                ),
              // «Уровни · Сложность» — пункты игры с `group: 'levels'` одной раскрытой панелью (реф
              // pause-grouped-levels-v4, пилот Codex 31.10): уровни, генератор, дорога сложности рядом,
              // но режимы не сливаются — каждый пункт остаётся своим действием игры.
              if (levels.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: gap),
                  child: Container(
                    key: const Key('pause-level-group'),
                    decoration: AuroraGlass.panel(dark, radius: 18),
                    child: Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        initiallyExpanded: true,
                        iconColor: p.text,
                        collapsedIconColor: p.text,
                        leading: Icon(Icons.bar_chart_rounded, color: p.gold, size: 28),
                        title: Text('${L.t('sudokuModeLevels')} · ${L.t('difficultyLabel')}',
                            style: TextStyle(color: p.text, fontSize: 18, fontWeight: FontWeight.w800)),
                        childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                        children: laid(levels),
                      ),
                    ),
                  ),
                ),
              ...laid(rest),
              if (GameExit.feedback != null)
                row(L.t('feedbackFabLabel'), Icons.bug_report_outlined, GameExit.feedback!, key: const Key('pause-feedback')),
              const SizedBox(height: gap),
              Row(children: [
                Expanded(
                  child: pressable(
                    key: const Key('pause-leave'),
                    onTap: () => leaveWith(onLeave),
                    height: 58,
                    decoration: AuroraGlass.panel(dark, radius: 18),
                    child: centered(L.t('pauseExitGame'), Icons.sports_esports_outlined, p.text, 16, chevron: true),
                  ),
                ),
                if (GameExit.home != null) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: pressable(
                      key: const Key('pause-home'),
                      onTap: () => leaveWith(GameExit.home!),
                      height: 58,
                      decoration: AuroraGlass.panel(dark, radius: 18),
                      child: centered(L.t('goHome'), Icons.home_outlined, p.text, 16, chevron: true),
                    ),
                  ),
                ],
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Пункт выбора «один из нескольких»: игра рисует его кружком (отмеченный — выбран).
bool _isChoice(PauseAction a) => a.icon == Icons.radio_button_checked || a.icon == Icons.radio_button_unchecked;

/// Подряд идущие пункты выбора — одной группой, остальные — по одному.
List<List<PauseAction>> _groupChoices(List<PauseAction> actions) {
  final out = <List<PauseAction>>[];
  for (final a in actions) {
    if (_isChoice(a) && out.isNotEmpty && _isChoice(out.last.first)) {
      out.last.add(a);
    } else {
      out.add([a]);
    }
  }
  return out;
}

/// Сегмент выбора в паузе: кружок сверху, подпись под ним; выбранный — золотая кромка и ореол.
Widget _choiceSegment(PauseAction a, bool dark, VoidCallback onTap) {
  final p = ChromePalette.of(dark);
  final on = a.icon == Icons.radio_button_checked;
  return Semantics(
    button: true,
    selected: on,
    label: a.label,
    excludeSemantics: true,
    onTap: onTap,
    child: Container(
      decoration: on
          ? AuroraGlass.panel(dark, radius: 16).copyWith(
              border: Border.all(color: p.goldSoft, width: 2.2),
              boxShadow: [BoxShadow(color: p.gold.withValues(alpha: 0.6), blurRadius: 18)],
            )
          : AuroraGlass.panel(dark, radius: 16, glow: false),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(a.icon, size: 26, color: on ? p.gold : p.text),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(a.label, maxLines: 1, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
                ),
              ]),
            ),
          ),
        ),
      ),
    ),
  );
}

/// «Правила» в паузе «Авроры» (реф): значок в золотом квадрате, заголовок, первая фраза; свёрнуты,
/// по нажатию раскрываются целиком.
class _AuroraPauseRules extends StatefulWidget {
  const _AuroraPauseRules({required this.text, required this.dark});
  final String text;
  final bool dark;

  @override
  State<_AuroraPauseRules> createState() => _AuroraPauseRulesState();
}

class _AuroraPauseRulesState extends State<_AuroraPauseRules> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final p = ChromePalette.of(widget.dark);
    final first = widget.text.split(RegExp(r'(?<=[.!?])\s')).first;
    return Container(
      constraints: const BoxConstraints(minHeight: 66),
      decoration: AuroraGlass.panel(widget.dark, radius: 18),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const Key('pause-rules-toggle'),
          borderRadius: BorderRadius.circular(18),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: p.gold.withValues(alpha: widget.dark ? 0.2 : 0.35),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: p.gold, width: 1.5),
                  ),
                  child: Icon(Icons.menu_book_rounded, color: widget.dark ? p.gold : p.text, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(L.t('btn_rules'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text)),
                    if (!_open)
                      Text(first, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, color: p.textSecondary)),
                  ]),
                ),
                Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 30, color: p.text),
              ]),
              if (_open) ...[
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: (MediaQuery.sizeOf(context).height * .4).clamp(120.0, 320.0)),
                  child: SingleChildScrollView(
                    key: const Key('pause-rules'),
                    child: Text(widget.text, style: TextStyle(fontSize: 15.5, height: 1.4, color: p.text)),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class PauseAction {
  const PauseAction({required this.label, required this.icon, required this.onPressed, this.group, this.key, this.coverId});
  final String label;

  /// Ключ строки в паузе — для проб (например, `game-lesson` в полном экране).
  final Key? key;
  final IconData icon;
  final String? coverId;
  final VoidCallback onPressed;

  /// Смысловая группа в паузе «Авроры»: `levels` — панель «Уровни · Сложность» (уровни, генератор,
  /// дорога сложности). Без группы — отдельной строкой. В Classic не влияет.
  final String? group;
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    this.onBack,
    this.onRules,
    this.onLesson,
    this.onLevelMap,
    this.onPause,
    this.onLevelRule,
    this.levelRuleTitle,
    this.onFeedback,
    this.onFullscreen,
  });
  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onRules;
  final VoidCallback? onLesson;
  final VoidCallback? onLevelMap;
  final VoidCallback? onFullscreen;
  final VoidCallback? onPause;
  final VoidCallback? onLevelRule;
  final String? levelRuleTitle;
  final VoidCallback? onFeedback;

  // На узком окне кнопки шапки компактнее: с отзывом их бывает до шести плюс питомец,
  // и на 320 px ряд обычных 48-px кнопок не помещается.
  @override
  Widget build(BuildContext context) {
    final groupedHelp = onLesson != null && onRules != null &&
        context.getInheritedWidgetOfExactType<GameLessonScope>() != null;
    return IconButtonTheme(
      data: IconButtonThemeData(
          style: IconButton.styleFrom(
              visualDensity: MediaQuery.sizeOf(context).width < 380 ? VisualDensity.compact : null)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
        child: Row(
          children: [
            if (onPause != null) IconButton(
              onPressed: onPause,
              icon: const Icon(Icons.pause),
              tooltip: L.t('teachPause'),
            ),
            Expanded(
              child: Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            // Питомец в шапке — как в веб-половине. Его нет, пока оболочка не
            // назвала адрес раздачи: кадры лежат во вложенной веб-сборке.
            if (PetHost.ready)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: _GameHeaderPet(size: GamePet.headerSize),
              ),
            if (onLevelRule != null)
              IconButton(
                key: const Key('game-level-rule'),
                onPressed: onLevelRule,
                icon: const Icon(Icons.new_releases_outlined),
                tooltip: levelRuleTitle,
              ),
            if (groupedHelp)
              _AuroraHelpMenu(
                onLesson: onLesson!,
                onRules: onRules!,
                onLevelMap: onLevelMap,
                aurora: false,
              ),
            if (!groupedHelp && onLesson != null)
              IconButton(
                key: const Key('game-lesson'),
                onPressed: onLesson,
                icon: const Icon(Icons.school_outlined, size: 32),
                tooltip: L.t('teachButton'),
              ),
            if (!groupedHelp && onRules != null)
              IconButton(onPressed: onRules, icon: const Icon(Icons.help_outline, size: 30), tooltip: L.t('btn_rules')),
            if (!groupedHelp && onLevelMap != null)
              IconButton(
                key: const Key('game-level-map'),
                onPressed: onLevelMap,
                icon: const Icon(Icons.map_outlined),
                tooltip: L.t('levelMap'),
              ),
            if (onFullscreen != null)
              IconButton(
                key: const Key('game-fullscreen'),
                onPressed: onFullscreen,
                icon: const Icon(Icons.fullscreen_rounded),
                tooltip: L.t('screenFullscreen'),
              ),
            if (onFeedback != null)
              GameHeaderBug(onPressed: onFeedback!),
            if (onBack != null)
              IconButton(key: const Key('game-back'), onPressed: onBack, icon: const Icon(Icons.arrow_back), tooltip: L.t('back')),
          ],
        ),
      ));
  }
}

class _GameHeaderPet extends StatelessWidget {
  const _GameHeaderPet({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => GamePet(
    state: PetHost.state!,
    origin: PetHost.origin!,
    size: size,
    focusFace: true,
    framelessFace: true,
  );
}

/// The floating report control keeps its own look. Only the game header uses
/// a larger red glyph without a visual caption.
class GameHeaderBug extends StatelessWidget {
  const GameHeaderBug({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final state = PetHost.state;
    final button = _gameHeaderIcon(
      key: const Key('game-feedback'),
      icon: Icons.bug_report,
      color: FabRules.color,
      glyphSize: 42,
      label: L.t('feedbackFabLabel'),
      onPressed: onPressed,
    );
    if (state == null) return button;
    return ValueListenableBuilder<int>(
      valueListenable: state.writes,
      child: button,
      builder: (context, _, child) => state.get(FabRules.visibleKey) == '0'
          ? const SizedBox.shrink()
          : child!,
    );
  }
}

Widget _gameHeaderIcon({
  Key? key,
  required IconData icon,
  required Color color,
  required double glyphSize,
  required String label,
  required VoidCallback onPressed,
}) => Semantics(
  button: true,
  label: label,
  onTap: onPressed,
  excludeSemantics: true,
  child: IconButton(
    key: key,
    tooltip: label,
    onPressed: onPressed,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 48, height: 48),
    style: IconButton.styleFrom(
      fixedSize: const Size.square(48),
      visualDensity: VisualDensity.standard,
    ),
    icon: Icon(icon, size: glyphSize, color: color),
  ),
);

class _HudRow extends StatelessWidget {
  const _HudRow({
    required this.items,
    this.aurora = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
  });
  final List<HudItem> items;

  /// «Аврора»: фишки на поверхности рамки с обводкой, текст — токены рамки.
  final bool aurora;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = aurora ? ChromePalette.of(dark).text : null;
    return Padding(
      padding: padding,
      child: Wrap(
        alignment: aurora ? WrapAlignment.center : WrapAlignment.start,
        spacing: aurora ? 12 : 8,
        runSpacing: 4,
        children: [
          for (final i in items)
            Container(
              // Реф: пилюли ~28 pt с золотым ободком, цифра крупно и жирно.
              padding: aurora ? const EdgeInsets.symmetric(horizontal: 16, vertical: 5) : const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: aurora
                  ? AuroraGlass.panel(dark, radius: 16, glow: false)
                  : BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(14)),
              child: Semantics(
                label: '${i.label}: ${i.value}',
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (i.icon != null) ...[Icon(i.icon, size: aurora ? 17 : 14, color: ink), SizedBox(width: aurora ? 8 : 4)],
                  Text(i.value, style: TextStyle(fontWeight: aurora ? FontWeight.w800 : FontWeight.w700, fontSize: aurora ? 17 : null, color: ink)),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

/// Шапка «Авроры» — LAYOUT_CORRECTIONS п. 1: одна строка 56 pt, «‹» слева от названия,
/// название в одну строку, справа Синапс и значки. Паузы здесь нет — она в нижнем ряду.
class _AuroraHeader extends StatelessWidget {
  const _AuroraHeader({
    required this.title,
    required this.onBack,
    this.onRules,
    this.onLesson,
    this.onLevelMap,
    this.onLevelRule,
    this.levelRuleTitle,
    this.onFeedback,
    this.onFullscreen,
  });
  final String title;
  final VoidCallback? onFullscreen;
  final VoidCallback onBack;
  final VoidCallback? onRules;
  final VoidCallback? onLesson;
  final VoidCallback? onLevelMap;
  final VoidCallback? onLevelRule;
  final String? levelRuleTitle;
  final VoidCallback? onFeedback;


  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final p = ChromePalette.of(dark);
    final m = ChromeMetrics.of(context);
    Widget action(IconData icon, String label, VoidCallback onPressed,
        {Key? key, double glyphSize = 26}) => _gameHeaderIcon(
      key: key, icon: icon, color: p.text, glyphSize: glyphSize,
      label: label, onPressed: onPressed,
    );
    return Container(
      key: const Key('game-header-aurora'),
      margin: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      height: m.headerHeight,
      decoration: AuroraGlass.chrome(dark, radius: 22),
      child: Row(children: [
        action(Icons.chevron_left_rounded, L.t('back'), onBack, key: const Key('game-back'), glyphSize: 32),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(title,
                  key: const Key('game-title'),
                  maxLines: 1,
                  style: TextStyle(fontSize: m.titleSize, fontWeight: FontWeight.w800, color: p.text)),
            ),
          ),
        ),
        if (PetHost.ready) const _GameHeaderPet(size: 46),
        if (onLevelRule != null)
          action(Icons.new_releases_outlined, levelRuleTitle ?? '', onLevelRule!,
              key: const Key('game-level-rule')),
        // The adapter still supplies the lesson, rules and level map independently.
        if (onLesson != null && onRules != null)
          _AuroraHelpMenu(onLesson: onLesson!, onRules: onRules!, onLevelMap: onLevelMap)
        else ...[
          if (onLesson != null)
            action(Icons.school_outlined, L.t('teachButton'), onLesson!,
                key: const Key('game-lesson'), glyphSize: 34),
          if (onRules != null)
            action(Icons.school_outlined, L.t('btn_rules'), onRules!, glyphSize: 34),
          if (onLevelMap != null)
            action(Icons.map_outlined, L.t('levelMap'), onLevelMap!,
                key: const Key('game-level-map')),
        ],
        if (onFullscreen != null)
          action(Icons.fullscreen_rounded, L.t('screenFullscreen'), onFullscreen!,
              key: const Key('game-fullscreen'), glyphSize: 30),
        if (onFeedback != null) GameHeaderBug(onPressed: onFeedback!),
      ]),
    );
  }
}

/// Supplies a lesson from a course wrapper without replacing the game shell.
class GameLessonScope extends InheritedWidget {
  const GameLessonScope({super.key, required this.open, required super.child});

  final VoidCallback open;

  @override
  bool updateShouldNotify(GameLessonScope oldWidget) => open != oldWidget.open;
}

/// One academic-cap button for learning, rules and (when available) the map.
class _AuroraHelpMenu extends StatelessWidget {
  const _AuroraHelpMenu({
    required this.onLesson,
    required this.onRules,
    this.onLevelMap,
    this.aurora = true,
  });
  final VoidCallback onLesson;
  final VoidCallback onRules;
  final bool aurora;

  /// «Карта уровней» — третий пункт: у игры с лестницей вход на карту есть и до старта (задача 15686620).
  final VoidCallback? onLevelMap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final p = ChromePalette.of(dark);
    PopupMenuItem<VoidCallback> item(String key, IconData icon, String label, VoidCallback go) => PopupMenuItem(
          key: Key(key),
          value: go,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: aurora ? Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: AuroraGlass.panel(dark, radius: 14, glow: false),
            child: Row(children: [
              Icon(icon, color: p.text, size: 24),
              const SizedBox(width: 12),
              Flexible(child: Text(label, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.text))),
            ]),
          ) : ListTile(leading: Icon(icon), title: Text(label)),
        );
    return PopupMenuButton<VoidCallback>(
      key: const Key('game-help-menu'),
      tooltip: onLevelMap == null
          ? '${L.t('teachButton')} · ${L.t('btn_rules')}'
          : '${L.t('teachButton')} · ${L.t('btn_rules')} · ${L.t('levelMap')}',
      color: aurora ? p.glass : null,
      elevation: 8,
      shadowColor: aurora ? p.gold.withValues(alpha: 0.5) : null,
      shape: aurora ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: p.gold, width: 1.5)) : null,
      position: PopupMenuPosition.under,
      onSelected: (go) => go(),
      itemBuilder: (_) => [
        item('game-lesson', Icons.school_outlined, L.t('teachButton'), onLesson),
        item('game-rules', Icons.help_outline, L.t('btn_rules'), onRules),
        if (onLevelMap != null) item('game-level-map', Icons.map_outlined, L.t('levelMap'), onLevelMap!),
      ],
      icon: aurora ? null : const Icon(Icons.school_outlined),
      child: !aurora ? null : SizedBox.square(
        dimension: 48,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.school_outlined, size: 33, color: p.text),
          Icon(Icons.keyboard_arrow_down_rounded, size: 13, color: p.text),
        ]),
      ),
    );
  }
}

/// Нижний ряд игры в «Авроре» — реф sudoku-even-toolbar-v4: стеклянная панель во всю ширину,
/// «Пауза» занимает фиксированный левый слот; кнопки игры делят место справа.
/// подписи под кругами. Пятивкладочной панели оболочки поверх игры нет.
class _AuroraGameBar extends StatelessWidget {
  const _AuroraGameBar({required this.onPause, this.onSkip, this.aux, this.favorite, this.jewelPause = false, this.start, this.showPause = true, this.controlsOnly = false, this.stableActionGeometry = false});
  final VoidCallback onPause;
  final VoidCallback? onSkip;
  final Widget? aux;
  final Widget? favorite;
  final bool jewelPause;
  final GameStartAction? start;
  final bool showPause;
  final bool controlsOnly;
  final bool stableActionGeometry;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final p = ChromePalette.of(dark);
    final m = ChromeMetrics.of(context);
    // Theme/locale font metrics must not shift the common hit targets,
    // including when a single breathing step temporarily switches theme.
    final captionHeight = onSkip == null && !stableActionGeometry ? null
        : MediaQuery.textScalerOf(context).scale(m.barLabel) * 1.4;
    final pause = Semantics(
      button: true,
      label: L.t('gamePauseOpen'),
      excludeSemantics: true,
      onTap: onPause,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPause,
        // Круг — по ширине колонки (до 62, пилот Codex); у игры с набором камней — нарисованная пауза.
        child: LayoutBuilder(builder: (context, box) {
          final size = box.maxWidth.isFinite ? m.circleFor(box.maxWidth) : m.barCircle;
          final hit = Material(
            type: MaterialType.transparency,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPause,
              child: SizedBox(
                width: size,
                height: size,
                child: jewelPause
                    ? Image.asset('assets/aurora_game_chrome/sudoku_buttons/${dark ? 'dark' : 'light'}_pause.webp')
                    : Icon(Icons.pause_rounded, size: size * 0.56, color: p.onPrimary),
              ),
            ),
          );
          final finish = jewelPause ? null : AuroraGlass.pause(dark);
          const pauseKey = Key('game-pause');
          return Column(mainAxisSize: MainAxisSize.min, children: [
            if (captionHeight != null && finish != null)
              DecoratedBox(key: pauseKey, decoration: finish, child: hit)
            else
              Container(key: pauseKey, decoration: finish, child: hit),
            SizedBox(height: m.compact ? 3 : 5),
            SizedBox(
              height: captionHeight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(L.t('teachPause'), maxLines: 1, style: TextStyle(fontSize: m.barLabel, height: 1.1, color: p.text)),
              ),
            ),
          ]);
        }),
      ),
    );
    // Кнопки игры из её AuxBar — в те же равные колонки, что и пауза (реф: пять равных колонок).
    final items = aux is AuxBar ? (aux! as AuxBar).auroraChildren
        : aux == null && onSkip != null ? const <Widget>[] : null;
    final skip = onSkip == null ? null : _warmupSkipTile(onSkip!, captionHeight!);
    final play = start == null ? null : _GameStartTile(action: start!, aurora: true);
    return Container(
      key: const Key('game-bar-aurora'),
      margin: const EdgeInsets.fromLTRB(8, 2, 8, 4),
      padding: m.barPadding,
      decoration: AuroraGlass.chrome(dark, radius: 24),
      child: LayoutBuilder(builder: (context, box) {
        final actionWidth = m.compact ? 56.0 : 68.0;
        if (!showPause && play != null && aux == null) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SizedBox(width: 72, child: favorite),
              Expanded(child: Center(child: SizedBox(width: 72, child: play))),
              SizedBox(width: 72, child: skip),
            ],
          );
        }
        if (skip != null) {
          final actions = <Widget>[
            ...?items,
            if (items == null) ?aux,
            ?favorite,
          ];
          final available = box.maxWidth - (showPause ? actionWidth : 0);
          final scroll = (actions.length + 1) * actionWidth > available;
          Widget tile(Widget child) => SizedBox(
            width: actionWidth,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Center(child: child),
            ),
          );
          return Row(
            key: items == null ? null : const Key('aux-bar-aurora'),
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (showPause) SizedBox(width: actionWidth, child: pause),
              if (scroll)
                Expanded(
                  child: SingleChildScrollView(
                    key: const Key('trail-actions-scroll'),
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [...actions.map(tile), tile(skip)],
                    ),
                  ),
                )
              else ...[
                for (final action in actions)
                  Expanded(child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Center(child: action),
                  )),
                if (actions.isEmpty) const Spacer(),
                tile(skip),
              ],
            ],
          );
        }
        return Row(
          key: items == null ? null : const Key('aux-bar-aurora'),
          mainAxisSize: controlsOnly ? MainAxisSize.min : MainAxisSize.max,
          textDirection: TextDirection.ltr,
          // A taller game action can increase the row upwards. In a workout
          // the common controls must still anchor to the same bottom edge.
          crossAxisAlignment: skip == null ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            if (showPause || skip != null) SizedBox(width: actionWidth, child: pause),
            if (skip != null) SizedBox(width: actionWidth, child: skip),
            if (items != null) ...[
              for (final c in items)
                Expanded(child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Center(child: c),
                )),
              if (favorite != null) Expanded(child: Center(child: favorite)),
              if (play != null) Expanded(child: Center(child: play)),
            ] else ...[
              Expanded(child: aux ?? const SizedBox.shrink()),
              if (favorite != null) SizedBox(width: 72, child: favorite),
              if (play != null) SizedBox(width: 72, child: play),
            ],
          ],
        );
      }),
    );
  }
}

Widget _warmupSkipTile(VoidCallback skip, double captionHeight) => AuxAction(
  key: const Key('warmup-skip-step'),
  icon: Icons.skip_next_rounded,
  label: L.t('skip'),
  onPressed: skip,
  auroraCaptionHeight: captionHeight,
);

/// A fixed-size skip jewel, visually distinct from the start and pause jewels.
class _GameSkipTile extends StatelessWidget {
  const _GameSkipTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ChromePalette.of(theme.brightness == Brightness.dark);
    final metrics = ChromeMetrics.of(context);
    final foreground = palette.text;
    return Semantics(
      key: const Key('game-skip-action'),
      button: true,
      label: L.t('skip'),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: LayoutBuilder(builder: (context, box) {
            final size = GameShell.auroraFrameOf(context) != null && box.maxWidth.isFinite
                ? metrics.circleFor(box.maxWidth)
                : 48.0;
            return Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                key: const Key('game-skip-face'),
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.colorScheme.surfaceContainerHighest,
                  border: Border.all(color: palette.goldSoft, width: 1.5),
                ),
                child: Icon(Icons.skip_next_rounded, size: size * 0.5, color: foreground),
              ),
              SizedBox(height: metrics.compact ? 3 : 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(L.t('skip'), maxLines: 1, style: TextStyle(
                  color: foreground,
                  fontSize: metrics.barLabel,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                )),
              ),
            ]);
          }),
        ),
      ),
    );
  }
}

/// A fixed-size play jewel, visually distinct from the yellow Pause jewel.
/// Keep the caption off the glossy surface in both themes.
class _GameStartTile extends StatelessWidget {
  const _GameStartTile({required this.action, this.aurora = false});

  final GameStartAction action;
  final bool aurora;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ChromePalette.of(theme.brightness == Brightness.dark);
    final metrics = ChromeMetrics.of(context);
    final label = action.label ?? L.t('start');
    final start = action.onTap;
    final enabled = start != null;
    void started() {
      final route = ModalRoute.of(context);
      if (action.announceRound && route != null && route.isCurrent && !GamePreset.isWarmup &&
          !GamePreset.isTransit && !LessonUsed.inRound) {
        ArcadeAnnouncerHost.of(context)?.start(route);
      }
      start?.call();
    }
    final foreground = aurora ? palette.text : theme.colorScheme.onSurface;
    return Semantics(
      key: action.key,
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? started : null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: enabled ? started : null,
          borderRadius: BorderRadius.circular(12),
          child: LayoutBuilder(builder: (context, box) {
            final size = aurora && box.maxWidth.isFinite
                ? metrics.circleFor(box.maxWidth)
                : 48.0;
            return Column(mainAxisSize: MainAxisSize.min, children: [
              Opacity(
                opacity: enabled ? 1 : 0.55,
                child: Container(
                  key: const Key('game-start-face'),
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: GameColors.startFace,
                    ),
                    border: Border.all(
                      color: aurora ? palette.goldSoft : GameColors.startRim,
                      width: aurora ? 2 : 1,
                    ),
                    boxShadow: const [
                      BoxShadow(color: GameColors.startShadow, offset: Offset(0, 2), blurRadius: 5),
                    ],
                  ),
                  child: Icon(Icons.play_arrow_rounded, size: size * 0.56, color: Colors.white),
                ),
              ),
              SizedBox(height: metrics.compact ? 3 : 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, maxLines: 1, style: TextStyle(
                  color: foreground,
                  fontSize: metrics.barLabel,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                )),
              ),
            ]);
          }),
        ),
      ),
    );
  }
}
