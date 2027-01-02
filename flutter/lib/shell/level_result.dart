// ИТОГ УРОВНЯ — ОДИН НА ВСЕ ИГРЫ, С АВТОПЕРЕХОДОМ (задача e90a53d5, 13.11.2026).
//
// Денис 13.11 (кадр «Фонемы: пары» — пустой экран «Уровень 3 пройден! · Дальше сразу · Пропустить»):
// «должна же во всех играх автопереход быть… это для каждого отдельно или общая проблема?». Замер по
// main: 55 игр рисовали свой экран итога с кнопкой «Следующий»/«Дальше сразу», автоперехода — ни у одной.
// По канону «элемент большинства игр — один компонент каркаса» итог живёт здесь, игра отдаёт ДАННЫЕ:
// исход, сыгранный уровень, строку счёта, свои подробности (разбор ответов и т. п.) и два колбэка —
// «дальше» (у игры это её старт партии: после победы лестница уже на следующем уровне, после провала —
// на том же) и «настройки».
//
// Поведение: пройдено — через [winDelay] сама стартует следующая партия, провал — через [failDelay]
// «Ещё раз»; тап по итогу — сразу. «Настройки» и «Выйти» останавливают отсчёт. В зарядке и пресете
// автоперехода нет: следующий шаг ведёт мост зарядки, а не игра. Вид — «Аврора» ([GameResultPanel])
// или классика, как у итога «Паузы».
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:synapse_pet/synapse_pet.dart' show SynapseBubble;

import 'aurora_scope.dart';
import 'arcade_announcer.dart';
import 'chrome_art.dart';
import 'game_clock.dart';
import 'game_colors.dart';
import 'game_outcome_adapter.dart';
import 'game_pet.dart';
import 'game_preset.dart';
import 'game_shell.dart';
import 'pet_cat.dart';
import 'l10n.dart';
import 'leaderboard_panel.dart';
import 'game_sound_family.dart';
import 'level_ladder.dart';
import 'level_map.dart';
import 'lesson.dart';
import 'reward_effects.dart';
import 'shared_state.dart';
import '../synapse/synapse_feed.dart';
import 'trail_result_control.dart';
import 'ui_kit/aurora_button.dart';
import 'ui_kit/game_result.dart';
import 'ui_kit/outcome_plate.dart';
import 'warmup_owner.dart';
import 'warmup_step_bridge.dart';

export 'game_outcome_adapter.dart';
export 'ui_kit/game_result.dart' show VictoryReviewBoard;

class LevelResultNotice extends StatelessWidget {
  const LevelResultNotice({super.key, required this.unavailable});

  final LevelResultUnavailable unavailable;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          unavailable.message,
          key: const Key('level-result-unavailable'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (unavailable.detail case final detail?)
          Text(detail, textAlign: TextAlign.center),
      ],
    ),
  );
}

class LevelResult extends StatefulWidget {
  /// Older undoable boards submit when the player confirms or the grace
  /// window ends. Even in that flow the shell owns the same confirmed-win
  /// overlay, sparks, trail, Back behavior and continuation as rankedRound.
  static Future<bool> presentSavedBoardWin(
    BuildContext context,
    LevelLadder ladder, {
    required bool counted,
    String? score,
  }) async {
    // The scored trail owns the continuation after a confirmed guest win.
    // Letting the board advance here can save a new, unfinished attempt in
    // the same task slot before the host finishes closing the route.
    if (authoredBoardWin(context, ladder) != null) return false;
    if (!counted ||
        !effects ||
        GamePreset.isWarmup ||
        GamePreset.isTransit ||
        !GameShell.permitsVictoryTrail(context)) {
      return true;
    }
    final win = ladder.lastSavedWin;
    if (win == null) return true;
    final unlock = ladder.lastUnlock;
    final origin = ModalRoute.of(context);
    if (origin?.isCurrent == false) return false;
    if (identical(_presentedByBoard[ladder], win)) return true;
    _presentedByBoard[ladder] = win;
    final theme = GameShell.auroraFrameOf(context) ?? Theme.of(context);
    final completed = await showGeneralDialog<bool>(
      context: context,
      useRootNavigator: false,
      barrierColor: Colors.transparent,
      transitionDuration: Duration.zero,
      pageBuilder: (routeContext, _, _) {
        final result = LevelResult.adapt(LevelOutcomeAdapter(
          layout: unlock == null ? GameOutcomeLayout.screen : GameOutcomeLayout.inline,
          passed: true,
          playedLevel: win.level,
          earnedStars: win.stars,
          advanceLadder: ladder,
          score: score,
          nextLabel: unlock != null
              ? null
              : L.t(ladder.level == win.level ? 'retry' : 'exitConfirmStay'),
          leave: () => Navigator.of(routeContext).pop(false),
          playNext: () => Navigator.of(routeContext).pop(true),
        ));
        return Theme(
          data: theme,
          child: unlock == null
              ? Scaffold(body: SafeArea(child: result))
              : Material(
                  type: MaterialType.transparency,
                  child: SafeArea(
                    child: Center(child: result),
                  ),
                ),
        );
      },
    );
    if (!context.mounted || origin?.isCurrent == false) return false;
    if (completed == false) GameShell.leaveFrom(context);
    return completed == true && identical(ladder.lastSavedWin, win);
  }

  static final _presentedByBoard = Expando<SavedLevelWin>('board-victory');

  static SavedLevelWin? authoredBoardWin(BuildContext context, LevelLadder ladder) =>
      GamePreset.isTransit && context.getInheritedWidgetOfExactType<TrailResultControl>() != null
          ? ladder.lastGuestWin
          : null;

  /// Board footer before confirmation, or the shared result after the host
  /// has received a verified victory. The host still owns its Next button.
  factory LevelResult.pendingBoard({
    String? score,
    Key? titleKey,
    Key? confirmKey,
    VoidCallback? confirm,
    bool showAction = true,
    SavedLevelWin? authoredWin,
  }) => LevelResult.adapt(ReportOutcomeAdapter(
    layout: GameOutcomeLayout.inline,
    title: L.t('done'),
    hideWhenCovered: true,
    titleKey: titleKey,
    score: score,
    goalMet: authoredWin == null ? null : true,
    awardStars: authoredWin?.stars,
    action: showAction ? GameResultAction(
      key: authoredWin != null ? const Key('level-result-next') : confirmKey,
      icon: authoredWin != null ? Icons.arrow_forward_rounded : Icons.arrow_forward,
      label: L.t(authoredWin != null ? 'nextLabel' : 'exitConfirmStay'),
      onTap: confirm,
    ) : null,
  ));

  const LevelResult({
    super.key,
    required this.passed,
    this.onNext,
    this.nextUnavailable,
    this.nextLabel,
    this.level,
    this.score,
    this.metric,
    this.details,
    this.onSettings,
    this.auto = true,
  }) : report = null,
       keepReviewControls = false,
       onLeave = null,
       titleKey = null,
       nextKey = null,
       settingsKey = null,
       settingsLabel = null,
       waitForWin = false,
       requireCertifiedAdvance = false,
       advanceLadder = null,
       recordedJourney = null,
       earnedStars = null,
       starsKey = null,
       celebrate = true,
       layout = GameOutcomeLayout.screen,
       assert((onNext == null) != (nextUnavailable == null));

  const LevelResult._({
    super.key,
    required this.passed,
    this.onNext,
    this.nextUnavailable,
    this.nextLabel,
    this.level,
    this.score,
    this.metric,
    this.details,
    this.onSettings,
    this.onLeave,
    this.auto = true,
    this.titleKey,
    this.nextKey,
    this.settingsKey,
    this.settingsLabel,
    this.report,
    this.keepReviewControls = false,
    this.waitForWin = false,
    this.requireCertifiedAdvance = false,
    this.advanceLadder,
    this.recordedJourney,
    this.earnedStars,
    this.starsKey,
    this.celebrate = true,
    this.layout = GameOutcomeLayout.screen,
  });

  factory LevelResult.adapt(GameOutcomeAdapter adapter, {Key? key}) =>
      switch (adapter) {
        LevelOutcomeAdapter a => LevelResult._(
          key: key,
          passed: a.passed,
          level: a.playedLevel,
          score: a.score,
          metric: a.metric,
          details: a.details,
          onNext: a.playNext,
          nextUnavailable: a.unavailable,
          nextLabel: a.nextLabel,
          nextKey: a.nextKey,
          titleKey: a.titleKey,
          onSettings: a.settings,
          onLeave: a.leave,
          settingsKey: a.settingsKey,
          settingsLabel: a.settingsLabel,
          auto: a.auto && a.passed,
          keepReviewControls: a.keepReviewControls,
          waitForWin: a.waitForWin,
          requireCertifiedAdvance:
              a.recordedJourney != null || a.earnedStars != null ||
              (a.advanceLadder != null && a.playedLevel != null),
          advanceLadder: a.advanceLadder,
          recordedJourney: a.recordedJourney,
          earnedStars: a.earnedStars,
          starsKey: a.starsKey,
          celebrate: a.celebrate,
          layout: a.layout,
        ),
        ReportOutcomeAdapter a => LevelResult._(
          key: key,
          passed: false,
          score: a.score,
          metric: a.metric,
          details: a.details,
          report: a,
          titleKey: a.titleKey,
          auto: false,
          layout: a.layout,
          keepReviewControls: a.keepReviewControls,
        ),
      };

  /// For board games that save the player's win on the last move. A round
  /// with help or owned by another flow may never announce a personal unlock.
  factory LevelResult.recordedWin({
    Key? key,
    required bool counted,
    required int playedLevel,
    required LevelLadder ladder,
    required VoidCallback next,
    String? score,
    Widget? details,
  }) {
    final owned = GamePreset.isWarmup || GamePreset.isTransit;
    return LevelResult.adapt(
      counted && !owned
          ? LevelOutcomeAdapter(
              passed: true,
              playedLevel: playedLevel,
              advanceLadder: ladder,
              score: score,
              details: details,
              playNext: next,
            )
          : ReportOutcomeAdapter(
              title: L.t('done'),
              goalMet: owned ? true : null,
              score: score,
              details: details,
              action: owned
                  ? null
                  : GameResultAction(
                      label: L.t('retry'),
                      icon: Icons.replay,
                      onTap: next,
                    ),
            ),
      key: key,
    );
  }

  /// Complete a round against its own ladder. A correct answer and a recorded
  /// personal win are different events; neither pending writes nor an owned
  /// workout may start the level journey.
  factory LevelResult.rankedRound({
    Key? key,
    required bool passed,
    required bool countedWin,
    required int playedLevel,
    required LevelLadder ladder,
    required VoidCallback next,
    bool settled = true,
    bool personal = true,
    bool celebrate = true,
    bool keepReviewControls = false,
    GameOutcomeLayout layout = GameOutcomeLayout.screen,
    String? reportTitle,
    String? score,
    OutcomeMetric? metric,
    Widget? details,
    Key? titleKey,
    Key? nextKey,
    String? nextLabel,
    VoidCallback? settings,
    Key? settingsKey,
    String? settingsLabel,
  }) {
    final owned = GamePreset.isWarmup || GamePreset.isTransit;
    final ranked = settled && personal && !owned && (!passed || countedWin);
    if (ranked) {
      return LevelResult.adapt(
        LevelOutcomeAdapter(
          passed: passed,
          layout: layout,
          playedLevel: playedLevel,
          advanceLadder: ladder,
          celebrate: celebrate,
          keepReviewControls: keepReviewControls,
          playNext: next,
          score: score,
          metric: metric,
          details: details,
          titleKey: titleKey,
          nextKey: nextKey,
          nextLabel: nextLabel,
          settings: settings,
          settingsKey: settingsKey,
          settingsLabel: settingsLabel,
        ),
        key: key,
      );
    }

    return LevelResult.adapt(
      ReportOutcomeAdapter(
        title: reportTitle ?? (passed || !settled ? L.t('done') : L.t('sameLevelRetry')),
        goalMet: settled ? passed : null,
        layout: layout,
        keepReviewControls: keepReviewControls,
        score: score,
        metric: metric,
        details: details,
        titleKey: titleKey,
        action: settled ? GameResultAction(
          key: nextKey ?? const Key('level-result-next'),
          label: nextLabel ?? (owned && passed ? L.t('nextLabel') : L.t('retry')),
          icon: Icons.replay,
          onTap: next,
        ) : null,
        moreActions: [
          if (settled && !owned && settings != null)
            GameResultAction(
              key: settingsKey ?? const Key('level-result-settings'),
              label: settingsLabel ?? L.t('settings'),
              icon: Icons.tune_rounded,
              onTap: settings,
            ),
        ],
      ),
      key: key,
    );
  }

  final ReportOutcomeAdapter? report;
  final bool requireCertifiedAdvance;
  final Key? titleKey;
  final Key? nextKey;
  final Key? settingsKey;
  final String? settingsLabel;
  final bool waitForWin;
  final LevelLadder? advanceLadder;
  final RecordedLevelJourney? recordedJourney;
  final int? earnedStars;
  final Key? starsKey;
  final bool celebrate;
  final GameOutcomeLayout layout;

  /// Уровень пройден (иначе — «Ещё раз» на том же).
  final bool passed;

  /// Сыгранный уровень — для заголовка «Уровень N пройден!» и звёзд. Нет лестницы — `null`.
  final int? level;

  /// Счёт партии строкой, как его пишет игра («Верно: 9 / 10 · Ошибок: 1»).
  final String? score;
  final OutcomeMetric? metric;

  /// Своё у игры под счётом: разбор ответов, рекорд, подсказка. Не кнопки «Дальше» — их рисует каркас.
  final Widget? details;

  /// Старт следующей партии: после победы — следующий уровень, после провала — тот же.
  final VoidCallback? onNext;

  /// No playable next round. Do not show a button, make the card tappable,
  /// or run the countdown in this state.
  final LevelResultUnavailable? nextUnavailable;

  /// Optional label for a game that knows the actual destination level.
  final String? nextLabel;

  /// Вернуться к настройке игры. `null` — у игры её нет, кнопки нет.
  final VoidCallback? onSettings;
  final VoidCallback? onLeave;

  /// Игра может отключить автопереход (например, итог серии, где «дальше» уводит из игры).
  final bool auto;
  final bool keepReviewControls;

  /// Задержка автоперехода после победы и после провала.
  static const winDelay = Duration(milliseconds: 1500);
  static const failDelay = Duration(milliseconds: 2500);

  /// Пробы игр смотрят на итог дольше задержки и не ждут, что партия начнётся сама: общая настройка проб
  /// (`test/flutter_test_config.dart`) выключает автопереход, проба каркаса включает обратно.
  static bool autoAdvance = true;

  /// Короткий эффект на поле до итога и переход по карте. Пробы игр не
  /// загружают движение (`flutter_test_config.dart`).
  static bool effects = true;

  @override
  State<LevelResult> createState() => _LevelResultState();
}

class _LevelResultState extends State<LevelResult>
    with TickerProviderStateMixin {
  bool get _inlinePlay => widget.layout == GameOutcomeLayout.inline;
  Duration get _resultDuration =>
      _canTravel && (_inlinePlay || _recordedUnlock?.from == widget.level)
        ? VictoryTrailTiming.result
        : (widget.passed ? LevelResult.winDelay : LevelResult.failDelay);
  late final AnimationController _countdown = AnimationController(
    vsync: this,
    duration: _resultDuration,
  );
  bool _gone = false;
  bool _manualAfterMap = false;
  bool _mapOpen = false;
  bool _resultRouteCurrent = true;
  bool _ownedWarmupFrame = false;
  bool _announcedOutcome = false;
  bool _outcomeCueScheduled = false;
  bool _celebrationShown = false;
  bool _celebrating = false;
  late final AnimationController _celebration = AnimationController(
    vsync: this, duration: VictoryTrailTiming.celebration,
  )..addStatusListener((status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() => _celebrating = false);
    }
  });
  late final VoidCallback _stopListeningToHold;
  final _victoryPortal = OverlayPortalController()..show();
  LevelLadder? get _advanceLadder =>
      widget.advanceLadder ??
      (widget.earnedStars != null || widget.recordedJourney != null
          ? null
          : LevelLadder.current);
  ({int from, int to, int stars})? get _recordedUnlock =>
      widget.recordedJourney?.unlock ?? _advanceLadder?.lastUnlock;
  bool get _canTravel =>
      LevelResult.effects &&
      widget.passed &&
      !_pendingWin &&
      widget.level != null &&
      widget.onNext != null &&
      !_ownedWarmupFrame &&
      !GamePreset.isWarmup &&
      !GamePreset.isTransit;

  ({int from, int to, int stars})? get _unlock {
    final unlock = _recordedUnlock;
    return _canTravel &&
            unlock?.from == widget.level &&
            (widget.recordedJourney != null || GameShell.permitsVictoryTrail(context))
        ? unlock
        : null;
  }

  bool _winReady(LevelResult result) {
    if (!result.waitForWin) return true;
    return result.earnedStars != null ||
        result.recordedJourney != null ||
        (GamePreset.isTransit && result.level != null &&
            _advanceLadder?.lastGuestWin?.level == result.level) ||
        (result.level != null &&
            _advanceLadder?.lastSavedWin?.level == result.level);
  }

  bool get _pendingWin => widget.passed && !_winReady(widget);

  bool get _rankedVictory =>
      widget.report == null && widget.passed && !_pendingWin && widget.level != null;

  bool get _hostedTrailVictory => GamePreset.isTransit &&
      context.getInheritedWidgetOfExactType<TrailResultControl>() != null &&
      (_guestAwardedStars != null ||
          (widget.report?.goalMet == true && widget.report?.awardStars != null));

  void _startCelebration() {
    final confirmed = _hostedTrailVictory || (_rankedVictory &&
        (widget.earnedStars != null || widget.recordedJourney != null ||
            _advanceLadder?.lastSavedWin?.level == widget.level));
    if (_celebrationShown || !confirmed || !widget.celebrate ||
        !LevelResult.effects || _ownedWarmupFrame || GamePreset.isWarmup ||
        !_resultRouteCurrent) {
      return;
    }
    _celebrationShown = true;
    if (reducedRewardMotion(context)) return;
    _celebrating = true;
    if (!isGameHeld()) _celebration.forward(from: 0);
  }

  int? get _guestAwardedStars {
    if (!GamePreset.isTransit ||
        (!widget.passed && widget.report?.goalMet != true)) {
      return null;
    }
    final award = _advanceLadder?.lastGuestWin;
    return award != null && (widget.level == null || award.level == widget.level)
        ? award.stars : null;
  }

  bool get _canAnnounce =>
      !_ownedWarmupFrame && !GamePreset.isWarmup && !LessonUsed.inRound &&
      (widget.report?.announceLoss ?? !GamePreset.isTransit);

  bool get _readyToAnnounce =>
      _canAnnounce && (!widget.passed || (widget.celebrate && !_pendingWin));

  void _scheduleOutcomeCue() {
    if (_announcedOutcome || _outcomeCueScheduled || !_readyToAnnounce) {
      return;
    }
    _outcomeCueScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _outcomeCueScheduled = false;
      if (!mounted || _gone || !_readyToAnnounce) return;
      final route = ModalRoute.of(context);
      if (route == null || !route.isCurrent) return;
      _announcedOutcome = true;
      final announcer = ArcadeAnnouncerHost.of(context);
      final ladder = _advanceLadder;
      if (!widget.passed) {
        announcer?.lose(ladder?.gameId, route: route);
        return;
      }
      final saved = ladder?.lastSavedWin;
      GameSoundScope.victoryOnce();
      announcer?.win(
        route,
        widget.level,
        perfect: widget.level != null && saved?.level == widget.level &&
            saved?.errors == 0,
      );
    });
  }

  bool _allowsAuto(LevelResult result) =>
      result.onNext != null &&
      _winReady(result) &&
      result.auto &&
      LevelResult.autoAdvance &&
      !_ownedWarmupFrame &&
      !GamePreset.isWarmup &&
      (!result.requireCertifiedAdvance || !GamePreset.isTransit) &&
      (!result.requireCertifiedAdvance ||
          _recordedUnlock?.from == result.level);

  bool get _auto =>
      !_manualAfterMap &&
      ((_inlinePlay && _unlock != null) || _allowsAuto(widget));
  bool get _warmup => _ownedWarmupFrame ||
      (GamePreset.isWarmup &&
      WarmupOwner.fromQuery(GamePreset.params) != null &&
      WarmupSkipScope.of(context) != null);

  @override
  void initState() {
    super.initState();
    _countdown.addStatusListener((s) {
      if (s == AnimationStatus.completed) _go(widget.onNext);
    });
    LevelLadder.lastWin.addListener(_onWinRecorded);
    _stopListeningToHold = onGameHold((held) {
      if (held) {
        _countdown.stop();
        if (_celebrating) _celebration.stop();
      } else {
        if (_celebrating && _resultRouteCurrent) _celebration.forward();
        _resumeCountdown();
      }
    });
    _resumeCountdown();
  }

  @override
  void didUpdateWidget(covariant LevelResult oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.level != oldWidget.level || widget.passed != oldWidget.passed) {
      _announcedOutcome = false;
      _asked = false;
      _words = null;
      if (_celebrating) _celebration.reset();
      _celebrating = false;
      _celebrationShown = false;
    }
    if (oldWidget.report?.action?.onTap == null &&
        widget.report?.action?.onTap != null) {
      _gone = false;
    }
    if (oldWidget.onNext != null && widget.onNext == null) {
      _countdown.stop();
      _gone = false;
    } else if (oldWidget.onNext == null && widget.onNext != null) {
      _gone = false;
      _countdown.reset();
    }
    _resumeCountdown();
    _startCelebration();
    _scheduleOutcomeCue();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    final owned = WarmupSkipScope.continuationOf(context) != null;
    final changed = _resultRouteCurrent != current || _ownedWarmupFrame != owned;
    _resultRouteCurrent = current;
    _ownedWarmupFrame = owned;
    if (current && !owned) {
      _startCelebration();
      if (_celebrating && !isGameHeld() && !_celebration.isAnimating) {
        _celebration.forward();
      }
      _scheduleOutcomeCue();
    } else if (_celebrating) {
      _celebration.stop();
    }
    if (!changed) return;
    if (current && !_gone && _unlock != null && _countdown.isCompleted) {
      _countdown.reset();
    }
    _resumeCountdown();
  }

  void _onWinRecorded() {
    if (!mounted ||
        (!widget.waitForWin &&
            !_canTravel &&
            !widget.requireCertifiedAdvance)) {
      return;
    }
    _resumeCountdown();
    _scheduleOutcomeCue();
    setState(_startCelebration);
  }

  void _resumeCountdown() {
    _countdown.duration = _resultDuration;
    if (!_auto || isGameHeld() || !_resultRouteCurrent) {
      _countdown.stop();
    } else if (!_gone && !_countdown.isAnimating && _countdown.value < 1) {
      _countdown.forward();
    }
  }

  @override
  void dispose() {
    _celebration.dispose();
    _stopListeningToHold();
    LevelLadder.lastWin.removeListener(_onWinRecorded);
    _countdown.dispose();
    super.dispose();
  }

  /// Один уход с итога: автопереход, тап и кнопка не срабатывают дважды.
  void _go(VoidCallback? action) {
    if (_gone || _mapOpen || action == null || !mounted) return;
    final route = ModalRoute.of(context);
    if (route?.isCurrent == false) return;
    _gone = true;
    _countdown.stop();
    if (route != null && _canAnnounce && !widget.passed &&
        identical(action, widget.onNext)) {
      ArcadeAnnouncerHost.of(context)?.retry(route, widget.level ?? _advanceLadder?.level);
    } else if (route != null && !identical(action, widget.onNext)) {
      ArcadeAnnouncerHost.of(context)?.abandon(route);
    }
    final ladder = _advanceLadder;
    final unlock = _unlock;
    final journey = widget.recordedJourney;
    if (journey != null &&
        identical(action, widget.onNext) &&
        unlock != null &&
        !_manualAfterMap) {
      unawaited(_advanceRecorded(journey));
      return;
    }
    if (ladder != null &&
        identical(action, widget.onNext) &&
        unlock != null &&
        !_manualAfterMap) {
      unawaited(_advance(ladder, unlock));
      return;
    }
    action();
  }

  Future<void> _advanceRecorded(RecordedLevelJourney journey) async {
    final arrived = await presentLevelJourney(
      context,
      unlock: journey.unlock,
      best: journey.to,
      last: journey.last,
      stars: journey.stars,
    );
    if (!mounted) return;
    if (arrived && _unlock == journey.unlock) {
      widget.onNext?.call();
    } else {
      setState(() {
        _gone = false;
        _manualAfterMap = true;
      });
    }
  }

  Future<void> _advance(
    LevelLadder ladder,
    ({int from, int to, int stars}) unlock,
  ) async {
    final mayContinue = await presentLevelAdvance(context, ladder);
    if (!mounted) return;
    if (mayContinue && _unlock == unlock && widget.onNext != null) {
      widget.onNext!.call();
    } else {
      setState(() {
        _gone = false;
        _manualAfterMap = true;
      });
    }
  }

  Future<void> _openMap(Future<void> Function() open) async {
    if (_gone || _mapOpen) return;
    _countdown.stop();
    setState(() {
      _manualAfterMap = true;
      _mapOpen = true;
    });
    try {
      await open();
    } finally {
      if (mounted) setState(() => _mapOpen = false);
    }
  }

  Widget _trail({bool compact = false}) {
    if (!widget.passed || _pendingWin || widget.level == null || GamePreset.isWarmup) {
      return const SizedBox.shrink();
    }
    if (widget.requireCertifiedAdvance && _recordedUnlock?.from != widget.level) {
      return const SizedBox.shrink();
    }
    final journey = widget.recordedJourney;
    if (journey != null) {
      final pick = journey.onPick;
      if (pick == null) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.only(top: compact ? 0 : 8),
        child: VictoryLevelTrail(
          played: journey.from,
          current: journey.to,
          openMap: () => _openMap(() async {
            final level = await showLevelMap(
              context, current: journey.to, best: journey.to,
              last: journey.last, stars: journey.stars,
            );
            if (mounted && level != null) pick(level);
          }),
        ),
      );
    }
    return ValueListenableBuilder<({String gameId, int level, int stars})?>(
      valueListenable: LevelLadder.lastWin,
      builder: (_, win, _) {
        final ladder = _advanceLadder;
        if (win == null ||
            ladder == null ||
            ladder.gameId != win.gameId ||
            win.level != widget.level) {
          return const SizedBox.shrink();
        }
        // The overlay body unmounts while the map is open. Keep the replay
        // action on the still-mounted game route, not that transient body.
        final open = GameShell.levelMapForVictory(context, ladder);
        if (open == null) return const SizedBox.shrink();
        return Padding(
          padding: EdgeInsets.only(top: compact ? 0 : 8),
          child: VictoryLevelTrail(
            played: win.level,
            current: ladder.level,
            openMap: () => _openMap(open),
          ),
        );
      },
    );
  }

  /// Рекорд и место в таблице — у игр, подключённых к [rankGames]; у остальных пусто.
  Widget _rank() {
    final ladder = _advanceLadder;
    final level = widget.level;
    if (!widget.passed || ladder == null || level == null || _warmup || GamePreset.isTransit) {
      return const SizedBox.shrink();
    }
    return RankLevelResultCard(ladder: ladder, level: level, open: (show) => unawaited(_openMap(show)));
  }

  String get _title {
    if (GamePreset.isTransit && !GamePreset.isWarmup) {
      final passed = widget.report == null
          ? (_pendingWin ? null : widget.passed)
          : widget.report!.goalMet;
      if (passed == false) return L.t('outcomeLevelMissed');
      if (passed == true) {
        final level = GamePreset.num('ladderLevel', widget.level ?? 0);
        if (level > 0) return L.t('levelDone').replaceAll('{n}', '$level');
      }
    }
    if (widget.report case final report?) return report.title;
    if (_pendingWin) return L.t('done');
    // Historical locale key: the text must not promise the same level,
    // since an exercise can lower the difficulty after repeated attempts.
    if (!widget.passed) return L.t('sameLevelRetry');
    final n = widget.level;
    return n == null ? L.t('done') : L.t('levelDone').replaceAll('{n}', '$n');
  }

  bool? get _warmupGoal => widget.report == null
      ? (_pendingWin ? null : widget.passed)
      : widget.report!.goalMet;

  String get _warmupTitle => switch (_warmupGoal) {
    true => L.t('outcomeGoalMet'),
    false => L.t('outcomeGoalMissed'),
    null => L.t('outcomeStepCompleted'),
  };

  String get _primaryLabel =>
      _pendingWin ? L.t('exitConfirmStay') : widget.nextLabel ??
      (widget.passed
          ? (widget.level == null ||
                    (widget.requireCertifiedAdvance &&
                        _recordedUnlock?.from != widget.level)
                ? L.t('nextLabel')
                : '${L.t('nextLabel')} · ${L.t('label_level_short')} ${widget.level! + 1}')
          : L.t('retry'));

  /// Звёзды ЭТОЙ партии — из последней засчитанной победы на экране ([LevelLadder.lastWin]). Итог может
  /// открыться раньше, чем игра засчитает победу (у «Шульте» — так): строка подписана и появится, когда
  /// победа записана. Незачётная попытка звёзд не показывает; самостоятельная
  /// переигровка может заработать звёзды без открытия нового уровня.
  Widget _starsRow(Color color, {double size = 34}) {
    if (_pendingWin) return const SizedBox.shrink();
    final report = widget.report;
    final journey = widget.recordedJourney;
    final guestStars = _guestAwardedStars;
    if ((journey?.earnedStars ?? widget.earnedStars ?? report?.awardStars ??
        guestStars) case final award?) {
      return Center(
        child: LevelAwardStars(
          key: journey?.starsKey ?? widget.starsKey ?? report?.starsKey ??
              (widget.earnedStars == null && guestStars == null
                  ? null : const Key('level-result-stars')),
          earned: award,
          color: color,
          size: size,
        ),
      );
    }
    if (!widget.passed || widget.level == null) return const SizedBox.shrink();
    return ValueListenableBuilder<({String gameId, int level, int stars})?>(
      valueListenable: LevelLadder.lastWin,
      builder: (_, last, _) {
        if (last == null ||
            (widget.advanceLadder != null &&
                last.gameId != widget.advanceLadder!.gameId) ||
            last.level != widget.level) {
          return const SizedBox.shrink();
        }
        return Center(
          child: LevelAwardStars(
            key: const Key('level-result-stars'),
            earned: last.stars,
            color: color,
            size: size,
          ),
        );
      },
    );
  }

  /// Статичный знак итога: эффект на поле заканчивается до показа награды.
  Widget _badge(double size, Color won, Color lost) {
    if (_pendingWin) return Icon(Icons.hourglass_top, size: size, color: lost);
    if (_hostedTrailVictory) return _winBadge(size, won);
    if (widget.report case final report?) {
      return Icon(
        report.icon,
        size: size,
        color: report.awardStars == null ? lost : won,
      );
    }
    if (!widget.passed) {
      final state = PetHost.state;
      final origin = PetHost.origin;
      final fallback = Icon(
        Icons.replay_circle_filled_rounded,
        size: size,
        color: lost,
      );
      if (state == null || origin == null || !GamePet.enabled(state)) {
        return fallback;
      }
      if (GamePet.skin(state) == 'cat') {
        // Он говорит с человеком, поэтому виден так же крупно, как в победе.
        final side = math.min(size * 1.9, MediaQuery.sizeOf(context).height * .16);
        return SizedBox.square(
          key: const Key('level-result-retry-synapse'),
          dimension: side,
          child: PetCatBody(state: state, motion: 'sad', size: side),
        );
      }
      final url = GamePet.retryFrameUrl(origin, state);
      return SizedBox.square(
        key: const Key('level-result-retry-synapse'),
        dimension: size,
        child: PetHost.retryingImage(
          origin,
          url,
          (key) => Image.network(
            url,
            key: key,
            fit: BoxFit.contain,
            frameBuilder: (_, child, frame, synchronous) =>
                frame != null || synchronous ? child : fallback,
            errorBuilder: (_, _, _) => fallback,
          ),
        ),
      );
    }
    return _winBadge(size, won);
  }

  /// Память питомца, если в окне победы стоит кот.
  SharedState? get _winCat {
    final state = PetHost.state;
    return state != null && GamePet.enabled(state) && GamePet.skin(state) == 'cat'
        ? state
        : null;
  }

  /// Победа: Синапс со своим видом радуется, кубок рядом. Питомец выключен или не кот — один кубок.
  Widget _winBadge(double size, Color won) {
    Icon trophy(double side) => Icon(
      Icons.emoji_events_rounded,
      key: const Key('level-result-trophy'),
      size: side,
      color: won,
    );
    final state = _winCat;
    if (state == null) return trophy(size);
    // На невысоком экране кот меньше: карточка не должна накрыть показатели.
    final side = math.min(size * 1.9, MediaQuery.sizeOf(context).height * .16);
    final cat = SizedBox.square(
      key: const Key('level-result-win-synapse'),
      dimension: side,
      child: PetCatBody(state: state, motion: 'happy', size: side),
    );
    // Кот по оси звёзд, кубок у его лап: ширина симметрична.
    final cup = size * .7;
    return SizedBox(
      width: side + cup * 1.4,
      height: side,
      child: Stack(
        alignment: Alignment.center,
        children: [cat, PositionedDirectional(end: 0, bottom: 0, child: trophy(cup))],
      ),
    );
  }

  /// Что кот сказал об ЭТОМ итоге: спрашиваем один раз, пересборка окна фразу не меняет.
  String? _words;
  bool _asked = false;

  void _askSynapse(SharedState state) {
    if (_asked) return;
    _asked = true;
    unawaited(
      SynapseFeed.wordsAfterGame(state, won: widget.passed).then((line) {
        if (mounted) setState(() => _words = line);
      }).catchError((Object _) {}),
    );
  }

  Widget _bubble(BuildContext context) {
    final words = _words;
    // Место занято сразу: кнопки не прыгают под пальцем, когда фраза появится.
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: MediaQuery.textScalerOf(context).scale(48) + 20),
      child: words == null
          ? null
          : Align(
              alignment: Alignment.topCenter,
              widthFactor: 1,
              heightFactor: 1,
              child: SynapseBubble(key: const Key('level-result-synapse-words'), text: words),
            ),
    );
  }

  Widget? _encouragement(BuildContext context) {
    // Синапс говорит после каждой партии, а не только когда записан новый уровень.
    final state = PetHost.state;
    if (!_pendingWin && !GamePreset.isWarmup && !GamePreset.isTransit && SynapseFeed.canTalk(state)) {
      _askSynapse(state!);
      return Padding(padding: const EdgeInsets.only(top: 6), child: Center(child: _bubble(context)));
    }
    if (widget.report != null ||
        _pendingWin ||
        widget.level == null ||
        GamePreset.isWarmup ||
        GamePreset.isTransit) {
      return null;
    }
    final win = LevelLadder.lastWin.value;
    if (widget.passed && widget.recordedJourney == null && widget.earnedStars == null &&
        (win == null ||
            win.level != widget.level ||
            win.gameId != _advanceLadder?.gameId)) {
      return null;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        widget.passed ? L.t('levelResultPraise') : L.t('levelResultSupport'),
        key: const Key('level-result-encouragement'),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }

  Widget _progress(Color color) => _auto
      ? AnimatedBuilder(
          animation: _countdown,
          builder: (_, _) => LinearProgressIndicator(
            key: const Key('level-result-countdown'),
            value: _countdown.value,
            minHeight: 4,
            color: color,
            backgroundColor: color.withValues(alpha: 0.18),
          ),
        )
      : const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    if (_warmup) {
      return KeyedSubtree(
        key: const Key('level-result'),
        child: Center(child: _warmupResult(context)),
      );
    }
    final defeated = widget.report?.goalMet == false ||
        (widget.report == null && !widget.passed);
    if (_inlinePlay) {
      if (_rankedVictory || _hostedTrailVictory) {
        return OverlayPortal.overlayChildLayoutBuilder(
          controller: _victoryPortal,
          overlayChildBuilder: _inlineWinStage,
          child: const SizedBox(width: double.infinity, height: 1),
        );
      }
      if (widget.report?.hideWhenCovered == true) {
        return Visibility(
          key: const Key('level-pending-board-visibility'),
          visible: _resultRouteCurrent,
          maintainAnimation: true,
          maintainState: true,
          maintainSize: true,
          child: _inline(context),
        );
      }
      if (defeated) {
        return OverlayPortal(
          controller: _victoryPortal,
          overlayChildBuilder: _centeredDefeat,
          // OverlayPortal attaches accessibility to this anchor. A zero-sized
          // anchor drops it from the Android tree, even when the card is visible.
          child: const SizedBox(width: double.infinity, height: 1),
        );
      }
      return _inline(context);
    }
    final review = widget.details;
    final field = review is VictoryReviewBoard
        ? review.animationField ?? review.child
        : null;
    if (!_resultRouteCurrent && (_rankedVictory || _hostedTrailVictory)) {
      // The walk is a separate, partially transparent route. Do not let the
      // finished result show through it as a second on-screen reward.
      return field ?? const SizedBox.shrink();
    }
    if (_celebrating) return _victoryEffect(background: field);
    final frame = AuroraFrame.of(context);
    final body = frame != null || ChromeArt.aurora(context)
        ? Theme(
            data: frame ?? Theme.of(context),
            child: Builder(builder: _aurora),
          )
        : _classic(context);
    // Тап по итогу — сразу дальше (кнопки забирают свой тап сами).
    return GestureDetector(
      key: const Key('level-result'),
      behavior: HitTestBehavior.translucent,
      onTap: _warmup || widget.onNext == null || !_winReady(widget)
          ? null
          : () => _goPrimary(widget.onNext),
      child: defeated ? Center(child: body) : body,
    );
  }

  Widget _inlineWinStage(BuildContext context, OverlayChildLayoutInfo info) {
    if (!_resultRouteCurrent) return const SizedBox.shrink();
    if (_celebrating) return Positioned.fill(child: _victoryEffect());
    // A toolbar result uses the real dock position, not a phone-specific
    // footer height. Dialogs for standalone saved boards use the safe area.
    final dockInset = GameShell.inToolbar(this.context)
        ? (info.overlaySize.height - info.childPaintTransform.getTranslation().y)
            .clamp(0.0, info.overlaySize.height)
        : 0.0;
    return Positioned.fill(
      child: Stack(
        children: [
          const Positioned.fill(child: ModalBarrier(color: ChromePilot.resultScrim)),
          Positioned.fill(
            bottom: dockInset,
            child: SafeArea(
              bottom: dockInset == 0,
              child: Center(
                child: ConstrainedBox(
                  key: const Key('level-victory-overlay'),
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Theme(
                      data: AuroraFrame.of(context) ?? Theme.of(context),
                      child: Builder(
                        builder: (context) => _aurora(context, overlay: true),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _victoryEffect({Widget? background}) => Stack(
    key: const Key('level-victory-celebration'),
    fit: StackFit.passthrough,
    alignment: Alignment.center,
    children: [
      if (background != null) IgnorePointer(child: Center(child: background)),
      // Радость собирается, пока летят искры: в карточке кот стоит с первого кадра.
      if (_winCat case final state?)
        Offstage(child: PetCatBody(state: state, motion: 'happy', size: 1, still: true)),
      const Center(
        child: SizedBox(
          width: 248,
          height: 160,
          child: VictorySparks(key: Key('level-result-sparks'), enabled: true),
        ),
      ),
    ],
  );

  Widget _centeredDefeat(BuildContext context) => Positioned.fill(
    child: Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            ignoring: widget.keepReviewControls,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: () {},
              child: const ColoredBox(color: ChromePilot.resultScrim),
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 350),
                child: Theme(
                  data: AuroraFrame.of(context) ?? Theme.of(context),
                  child: Builder(builder: (cardContext) => SingleChildScrollView(
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      explicitChildNodes: true,
                      child: _inline(cardContext, centered: true),
                    ),
                  )),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _warmupResult(BuildContext context) {
    final step = WarmupSkipScope.stepInfoOf(context);
    final continuation = WarmupSkipScope.continuationOf(context);
    Widget render(WarmupStepInfo? current, VoidCallback? advance) {
      final ready = current != null && current.total > 0;
      return GameResultPanel(
        key: const Key('warmup-shared-outcome'),
        won: _warmupGoal == true,
        title: _warmupTitle,
        titleKey: widget.titleKey ?? const Key('level-result-title'),
        kicker: ready ? L.f('outcomeStepNumber', {
          'n': '${current.idx + 1}', 'total': '${current.total}',
        }) : null,
        showHero: widget.report?.awardStars != null,
        hero: widget.report?.awardStars == null
            ? null
            : _starsRow(GameColors.of(context).reward),
        subtitle: widget.metric == null ? widget.score : null,
        metric: widget.metric,
        stats: [
          ...?widget.report?.stats,
          if (continuation?.walletCredit case final credit? when credit > 0)
            GameResultStat(
              icon: Icons.shopping_bag_outlined,
              label: L.t('outcomeWallet'),
              value: '+$credit',
            ),
        ],
        board: widget.details,
        primary: continuation == null ? null : GameResultAction(
          key: const Key('warmup-result-continue'),
          label: continuation.finalStep || (ready && current.idx + 1 >= current.total)
              ? L.t('outcomeToSummary')
              : L.t('nextLabel'),
          icon: Icons.arrow_forward_rounded,
          onTap: advance,
        ),
        // The shell header and bottom pause/skip controls are unchanged.
        pair: continuation == null ? [_exitAction(context)] : const [],
      );
    }
    Widget fromStep(WarmupStepInfo? current) => continuation == null
        ? render(current, null)
        : ValueListenableBuilder<VoidCallback?>(
            valueListenable: continuation,
            builder: (_, advance, _) => render(current, advance),
          );
    if (step == null) return fromStep(null);
    return ValueListenableBuilder<WarmupStepInfo?>(
      valueListenable: step,
      builder: (_, current, _) => fromStep(current),
    );
  }

  /// Solved boards and undoable games keep their field; presentation and
  /// primary navigation still go through the same adapter and countdown.
  Widget _inline(BuildContext context, {bool centered = false}) => OutcomePlate(
    key: Key(centered ? 'game-outcome-centered-defeat' : 'game-outcome-inline'),
    success: (widget.passed && !_pendingWin) || _guestAwardedStars != null,
    padding: centered
        ? const EdgeInsets.all(20)
        : const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    profileGlass: centered && ChromeArt.aurora(context),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (LevelResult.effects &&
            widget.passed &&
            _unlock == null &&
            !_manualAfterMap &&
            (widget.earnedStars != null ||
                _advanceLadder?.lastSavedWin?.level == widget.level) &&
            widget.level != null)
          _badge(42, GameColors.of(context).reward, GameColors.of(context).muted),
        if (_unlock == null || _manualAfterMap)
          if (!centered && !widget.passed && widget.report == null)
            Row(
              children: [
                _badge(
                  32,
                  GameColors.of(context).reward,
                  GameColors.of(context).muted,
                ),
                const SizedBox(width: 8),
                Expanded(child: _inlineTitle(context)),
              ],
            )
          else ...[
            // Поражение: кот рядом, фраза под ним — его слова.
            if (centered && !widget.passed && widget.report == null && _winCat != null)
              _badge(48, GameColors.of(context).reward, GameColors.of(context).muted),
            _inlineTitle(context, emphasized: centered),
          ],
        if (centered) const SizedBox(height: 10),
        if (_unlock == null || _manualAfterMap)
          if (widget.score case final score?)
            Text(
              score,
              key: const Key('level-result-score'),
              textAlign: TextAlign.center,
            ),
        if (widget.passed && (_unlock == null || _manualAfterMap))
          _starsRow(GameColors.of(context).reward),
        if (widget.metric case final metric?)
          OutcomeFigure(metric: metric, success: widget.passed),
        if (!widget.passed && widget.report == null && widget.details == null)
          ?_encouragement(context),
        ?widget.details,
        if (widget.nextUnavailable case final unavailable?)
          LevelResultNotice(unavailable: unavailable),
        if (centered) ...[
          const SizedBox(height: 16),
          if (_primaryAction() case final action?)
            _centeredResultAction(context, action, primary: true),
          const SizedBox(height: 8),
          for (final action in widget.report?.moreActions ?? <GameResultAction>[])
            _centeredResultAction(context, action),
          _centeredResultAction(context, _exitAction(context)),
        ] else Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (_unlock == null || _manualAfterMap) _trail(compact: true),
            if (_unlock == null || _manualAfterMap)
              if (_primaryAction() case final action?)
                if (widget.passed && widget.advanceLadder?.gameId == 'sudoku')
                  TextButton(
                    key: action.key,
                    onPressed: action.onTap,
                    child: Text(L.t('exitConfirmStay')),
                  )
                else
                  _classicAction(action, primary: true),
            if (!widget.passed && widget.report == null && !_warmup)
              _classicAction(_exitAction(context), primary: false),
            if (_skipAction() case final action?)
              _classicAction(action, primary: false),
            for (final action
                in widget.report?.moreActions ?? <GameResultAction>[])
              _classicAction(action, primary: false),
          ],
        ),
        if (_auto && _unlock == null)
          _progress(Theme.of(context).colorScheme.primary),
      ],
    ),
  );

  Widget _centeredResultAction(
    BuildContext context,
    GameResultAction action, {
    bool primary = false,
  }) => SizedBox(
      width: double.infinity,
      child: AuroraButton(
        key: action.key,
        icon: action.icon,
        label: action.label,
        onTap: action.onTap,
        primary: primary,
        wrapLabel: true,
        profileGlass: ChromeArt.aurora(context),
      ),
    );

  Widget _inlineTitle(BuildContext context, {bool emphasized = false}) => Text(
    !widget.passed && widget.report == null && widget.level != null
        ? L.t('outcomeLevelMissed')
        : _title,
    key: widget.titleKey ?? const Key('level-result-title'),
    textAlign: TextAlign.center,
    style: emphasized
        ? Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)
        : Theme.of(context).textTheme.titleSmall,
  );

  Widget _aurora(BuildContext context, {bool overlay = false}) => LayoutBuilder(
    builder: (context, box) => _auroraPanel(
      context, overlay: overlay, compact: box.maxHeight < 510,
    ),
  );

  Widget _auroraPanel(
    BuildContext context, {
    required bool overlay,
    required bool compact,
  }) {
    final roles = GameColors.aurora(Theme.of(context).brightness);
    return GameResultPanel(
      transparent: overlay,
      won: (widget.passed && !_pendingWin) || widget.report?.awardStars != null ||
          _guestAwardedStars != null,
      profileGlass: widget.report?.goalMet == false ||
          (widget.report == null && !widget.passed),
      title: _title,
      titleKey: widget.titleKey ?? (overlay ? const Key('level-result-title') : null),
      subtitle: widget.score,
      metric: widget.metric,
      stats: widget.report?.stats ?? const [],
      hero: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _badge(compact ? 48 : 72, roles.reward, roles.muted),
          _starsRow(roles.reward, size: compact ? 27 : 34),
        ],
      ),
      board: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.details is! VictoryReviewBoard) ?_encouragement(context),
          _trail(),
          _rank(),
          ?widget.details,
          if (widget.nextUnavailable case final unavailable?)
            LevelResultNotice(unavailable: unavailable),
          if (_auto) ...[const SizedBox(height: 10), _progress(roles.selected)],
        ],
      ),
      primary: _primaryAction(),
      pair: [
        if (!_warmup && widget.onSettings != null)
          GameResultAction(
            key: widget.settingsKey ?? const Key('level-result-settings'),
            label: widget.settingsLabel ?? L.t('settings'),
            icon: Icons.tune_rounded,
            onTap: () => _go(widget.onSettings),
          ),
        ?_skipAction(),
        _exitAction(context),
      ],
      extra: widget.report?.moreActions ?? const [],
    );
  }

  GameResultAction? _primaryAction() {
    // A saved warmup result belongs to the series controller, not the game's
    // next level. There is a distinct Skip action if a result was not saved.
    if (_warmup) return null;
    if (widget.report case final report?) {
      if (report.action case final action?) return _oneShot(action, primary: true);
      final continueTrail = TrailResultControl.primaryOf(context);
      if (report.goalMet case final bool passed when continueTrail != null) {
        return _oneShot(GameResultAction(
          key: const Key('level-result-next'),
          label: L.t(passed ? 'nextLabel' : 'retry'),
          icon: passed ? Icons.arrow_forward_rounded : Icons.replay,
          onTap: continueTrail,
        ), primary: true);
      }
      return null;
    }
    if (widget.onNext == null) return null;
    return GameResultAction(
      key: widget.nextKey ?? const Key('level-result-next'),
      label: _primaryLabel,
      icon: widget.passed ? Icons.arrow_forward_rounded : Icons.replay,
      trailing: widget.passed,
      onTap: _winReady(widget) ? () => _goPrimary(widget.onNext) : null,
    );
  }

  void _goPrimary(VoidCallback? action) =>
      _go(TrailResultControl.primaryOf(context) ?? action);

  GameResultAction _oneShot(GameResultAction action, {bool primary = false}) =>
      GameResultAction(
        key: action.key,
        label: action.label,
        icon: action.icon,
        trailing: action.trailing,
        onTap: action.onTap == null
            ? null
            : () => primary ? _goPrimary(action.onTap) : _go(action.onTap),
      );

  GameResultAction? _skipAction() {
    final skip = TrailResultControl.skipOf(context);
    if (skip == null) return null;
    return _oneShot(GameResultAction(
      key: const Key('level-result-skip'),
      label: L.t('skip'),
      icon: Icons.skip_next,
      onTap: skip,
    ));
  }

  GameResultAction _exitAction(BuildContext context) => _oneShot(
    widget.report?.exit ??
        GameResultAction(
          key: const Key('level-result-leave'),
          label: L.t('pauseExitGame'),
          icon: Icons.exit_to_app,
          onTap: widget.onLeave ?? () => GameShell.leaveFrom(context),
        ),
  );

  Widget _classicAction(GameResultAction action, {required bool primary}) =>
      primary
      ? FilledButton.icon(
          key: action.key,
          onPressed: action.onTap,
          style: FilledButton.styleFrom(
            backgroundColor: AuroraButton.action,
            foregroundColor: AuroraButton.onAction,
          ),
          icon: Icon(action.icon),
          label: Text(action.label),
        )
      : OutlinedButton.icon(
          key: action.key,
          onPressed: action.onTap,
          icon: Icon(action.icon),
          label: Text(action.label),
        );

  Widget _classic(BuildContext context) {
    final theme = Theme.of(context);
    final roles = GameColors.of(context);
    final exit = _exitAction(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: OutcomePlate(
          success: (widget.passed && !_pendingWin) || _guestAwardedStars != null,
          child: ResultSections(
          content: [
            Center(child: _badge(64, roles.reward, roles.muted)),
            _starsRow(roles.reward),
            const SizedBox(height: 8),
            Text(
              _title,
              key: widget.titleKey ?? const Key('level-result-title'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            if (widget.score != null) ...[
              const SizedBox(height: 8),
              Text(
                widget.score!,
                key: const Key('level-result-score'),
                textAlign: TextAlign.center,
              ),
            ],
            if (widget.metric case final metric?)
              OutcomeFigure(metric: metric, success: widget.passed),
            ?_encouragement(context),
            _trail(),
            _rank(),
            if (widget.report case final report? when report.stats.isNotEmpty)
              _classicStats(report.stats, roles.reward),
            if (widget.details != null) ...[
              const SizedBox(height: 12),
              widget.details!,
            ],
            const SizedBox(height: 20),
            if (widget.nextUnavailable case final unavailable?)
              LevelResultNotice(unavailable: unavailable),
            if (_auto) ...[
              _progress(theme.colorScheme.primary),
              const SizedBox(height: 10),
            ],
          ],
          primary: switch (_primaryAction()) {
            final action? => _classicAction(action, primary: true),
            null => null,
          },
          secondary: [
            for (final action
                in widget.report?.moreActions ?? <GameResultAction>[])
              _classicAction(action, primary: false),
            if (_skipAction() case final action?)
              _classicAction(action, primary: false),
            const SizedBox(height: 6),
            Row(
              children: [
                if (!_warmup && widget.onSettings != null)
                  Expanded(
                    child: TextButton.icon(
                      key:
                          widget.settingsKey ??
                          const Key('level-result-settings'),
                      onPressed: () => _go(widget.onSettings),
                      icon: const Icon(Icons.tune_rounded),
                      label: Text(widget.settingsLabel ?? L.t('settings')),
                    ),
                  ),
                Expanded(
                  child: TextButton.icon(
                    key: exit.key,
                    onPressed: exit.onTap,
                    icon: Icon(exit.icon),
                    label: Text(exit.label, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
          ],
          ),
        ),
      ),
    );
  }

  Widget _classicStats(List<GameResultStat> stats, Color reward) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 12,
    runSpacing: 8,
    children: [
      for (final stat in stats)
        SizedBox(
          key: stat.key,
          width: 140,
          child: Column(
            children: [
              Icon(stat.icon, color: stat.iconColor ?? reward),
              Text(stat.value, textAlign: TextAlign.center),
              Text(stat.label, textAlign: TextAlign.center),
            ],
          ),
        ),
    ],
  );
}
