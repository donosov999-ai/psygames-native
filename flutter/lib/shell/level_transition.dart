/// СТУПЕНЬ-ПЕРЕХОД: ступень одной лестницы играется в ДРУГОЙ игре (задача 4e3d3443).
///
/// 📍 ПОВОД. Лестница «Судоку» (и не только она) ставит на часть ступеней чужую игру:
/// «Кошек», сетку Тэтхэма, босса. До этого файла такой ступени не было как механизма:
/// экран мог только открыть чужой маршрут, а узнать, прошёл ли человек, и вернуть его
/// назад было нечем: `SessionReport` исхода не несёт, а `Navigator.push` вернёт
/// то, что экран положит в `pop`, и у каждого экрана своё.
///
/// КАК. Итог берётся там, где его знают все нативные игры, — у [LevelLadder]
/// (`win`/`fail`, слушатель [LevelLadder.onOutcome]). Порядок:
///   1. настройки чужого экрана: `auto=1` (сразу в партию), `lvl` (заданный уровень),
///      `ladderGame`/`ladderLevel` (чья ступень; см. [GamePreset.isTransit]);
///   2. чужая игра открывается в [RestartScope], как из оболочки, и играется ОБЫЧНОЙ
///      партией — её лестница стоит, сохранённый уровень не меняется;
///   3. первый итог — и через [closeDelay] человек сам возвращается на ступень;
///   4. лестница-хозяин получает итог без второй партии в статистику и без
///      повторного сигнала слушателям: их уже отправила чужая игра.
///
/// Правила итога: пройдено — +1; провал — как провал хозяина; разбор подсмотрен или
/// человек ушёл до итога — хозяин не двигается ни вверх, ни вниз. Ступень, которая не
/// держит ([LadderTransit.blocks] = `false`, боссы плана v4), — +1 при любом возврате.
///
/// Итог отдают [LevelLadder.win]/[LevelLadder.fail], а экран без своей лестницы —
/// [LevelLadder.reportOutcome] («Бездна»). Экран, не сделавший ни того ни другого,
/// ступенью быть не может: итог не придёт, и держащая ступень не сдвинется никогда
/// (`test/level_transition_targets_test.dart` сторожит цели плана).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'arcade_announcer.dart';
import 'game_preset.dart';
import 'game_rules.dart';
import 'level_ladder.dart';
import 'level_map.dart';
import 'restart_scope.dart';
import 'shared_state.dart';
import 'trail/credit_service.dart';
import 'trail/progress.dart';
import 'trail_board_morph.dart';
import 'trail_result_control.dart';
import 'warmup_step_bridge.dart';

/// A source proof is reported by the game that actually played the board.
/// It is scoped to one launched guest route, never a global outcome listener.
typedef GuestTrailWin = void Function(
  TrailSourceKey source,
  SavedLevelWin outcome,
);

class _GuestTrailWinScope extends InheritedWidget {
  const _GuestTrailWinScope(this.report, {required super.child});

  final GuestTrailWin report;

  @override
  bool updateShouldNotify(_GuestTrailWinScope oldWidget) => false;
}

/// Ступень лестницы, которая играется в чужой игре.
class LadderTransit {
  const LadderTransit({
    required this.game,
    this.gameLevel,
    this.taskId,
    this.boss = false,
    this.blocks = true,
    this.announce = true,
    this.sudokuCountingTrail = false,
    this.sudokuTrailIntro = false,
  });

  /// Адрес чужой игры, как его пишет лестница: `/games/cats`, `/games/puzzles?mode=Towers`.
  final String game;

  /// Уровень, на котором чужая игра открывается; `null` — на её собственном уровне
  /// у этого человека (сохранённый уровень и тогда не меняется).
  final int? gameLevel;

  /// Stable authored identity. Unlike the host position, it survives map edits.
  final String? taskId;

  /// Ступень-босс: экран хозяина пишет «Босс повержен / устоял».
  final bool boss;

  /// `false` — ступень не держит: +1 при любом возврате (босс по плану v4: «прошёл —
  /// награда, проиграл — следующий уровень всё равно открыт»). У «Самурая» и «Фрактала»
  /// проигрыша нет вовсе — партия кончается победой или уходом, — поэтому уход тоже +1.
  final bool blocks;
  final bool announce;

  /// Game levels index the curated Sudoku Counting block on this journey.
  final bool sudokuCountingTrail;
  final bool sudokuTrailIntro;

  /// Ступень-игра из данных лестницы (`ladder-80-204.json`, раздел sudoku-levels):
  /// `{"kind": "game", "game": "/games/puzzles?mode=Towers", "blockStep": 2}`.
  ///
  /// Уровень — `gameLevel`, а без него `blockStep`: блок из 4 ступеней входит в новое
  /// правило с его ступеней 1→4 (LEVELS_PLAN v4, «как вход в новое правило»).
  /// Не та форма — `null`, ступень играется своей игрой.
  static LadderTransit? levelOf(Object? row) {
    if (row is! Map || row['kind'] != 'game') return null;
    final game = row['game'];
    if (game is! String || !game.startsWith('/')) return null;
    return LadderTransit(
      game: game,
      gameLevel: _level(row['gameLevel']) ?? _level(row['blockStep']) ?? 1,
      taskId: row['trailTaskId'] as String?,
      sudokuCountingTrail: row['sudokuCountingTrail'] == true || row['track'] == 'counting',
      sudokuTrailIntro: row['track'] == 'intro',
    );
  }

  /// Босс той же строки: `{"boss": true, "bossGame": "/games/sudoku-samurai", "bossBlocks": false}`.
  /// Уровень — `bossLevel`; нет — босс на собственном уровне человека в той игре.
  static LadderTransit? bossOf(Object? row) {
    if (row is! Map || row['boss'] != true) return null;
    final game = row['bossGame'];
    if (game is! String || !game.startsWith('/')) return null;
    return LadderTransit(game: game, gameLevel: _level(row['bossLevel']), boss: true, blocks: row['bossBlocks'] == true);
  }

  static int? _level(Object? v) => v is num && v >= 1 ? v.toInt() : null;
}

enum TransitOutcome {
  /// Чужая партия выиграна — хозяин +1.
  passed,

  /// The win was saved; Back from the journey cancels automatic continuation.
  passedAndPaused,

  /// Чужая партия проиграна — хозяин записал провал (у нестрогой ступени — +1, см. [LadderTransit.blocks]).
  failed,

  /// Партия шла с разбором — не засчитывается никем.
  lesson,

  /// Человек ушёл до итога — ничего не записано.
  left,

  /// Игры нет в этой сборке — ступень играется своей игрой.
  unavailable,

  /// Игрок нажал «Пропустить» в адаптивной тропе.
  skipped,
}

class LevelTransition {
  LevelTransition._();
  static int _run = 0;

  /// Как построить экран по адресу. Ставит `HybridApp` (`routeOf` → `native`, хвост `?mode=`
  /// разбирается там же, где у перехвата страницы):
  /// оболочка знает все экраны, а этот файл импортировать её не должен — его зовут сами
  /// экраны, и круг «экран → оболочка → экран» здесь не нужен.
  static Widget Function(SharedState)? Function(String url) resolve = (_) => null;

  /// Сколько держать экран итога чужой игры перед возвратом: человек должен увидеть,
  /// чем кончилась партия, а не вылететь на ступень посреди анимации.
  static Duration closeDelay = const Duration(milliseconds: 1600);

  /// The hybrid shell buffers the report until this guest returns. A retry
  /// starts a fresh report window even though the enclosing workout owner stays.
  static void Function(String attempt)? workoutGuestStarted;

  static GuestTrailWin? guestWinOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_GuestTrailWinScope>()?.report;

  /// Сыграть ступень [step] лестницы [host]. Возвращается, когда человек снова на ступени.
  /// An authored guest can supply its fixed board explicitly via [buildGuest];
  /// the route still identifies the game to navigation, results and audio.
  static Future<TransitOutcome> play(
    BuildContext context, {
    required SharedState state,
    required LevelLadder host,
    required LadderTransit step,
    Widget Function(SharedState)? buildGuest,
    TrailGuestCredit? credit,
    VoidCallback? skipAction,
    TrailBoardMorph? boardMorph,
    String? morphSuccessor,
  }) async {
    // A requested retry owns a fresh guest route and outcome token. It never
    // lets the previous attempt's delayed close pop the new round.
    final spokenAttempt = Object();
    var retry = false;
    while (context.mounted) {
      final outcome = await _playOnce(
        context,
        state: state,
        host: host,
        step: step,
        buildGuest: buildGuest,
        credit: credit,
        spokenAttempt: spokenAttempt,
        retry: retry,
        skipAction: skipAction,
        boardMorph: boardMorph,
        morphSuccessor: morphSuccessor,
      );
      if (outcome != null) return outcome;
      retry = true;
    }
    return TransitOutcome.left;
  }

  /// Null only when the player explicitly requests another attempt.
  static Future<TransitOutcome?> _playOnce(
    BuildContext context, {
    required SharedState state,
    required LevelLadder host,
    required LadderTransit step,
    Widget Function(SharedState)? buildGuest,
    TrailGuestCredit? credit,
    required Object spokenAttempt,
    required bool retry,
    VoidCallback? skipAction,
    TrailBoardMorph? boardMorph,
    String? morphSuccessor,
  }) async {
    final build = buildGuest ?? resolve(step.game);
    if (build == null) return TransitOutcome.unavailable;
    final navigator = Navigator.of(context);

    final hostPreset = GamePreset.params;
    final hostRoute = GameRules.currentRoute;
    final hostPage = ModalRoute.of(context);
    final profile = state.activeProfile;
    final playedLevel = host.level;
    // Guest ladders intentionally suppress their own victory effects. Only a
    // scored journey step can celebrate an unlock belonging to the host.
    final workoutJourney = GamePreset.isWarmup &&
        hostPreset['workoutTrail'] == '1' && step.taskId != null;
    final scoredJourney = step.blocks && !step.boss &&
        (!GamePreset.isWarmup || workoutJourney) && !GamePreset.isTransit;
    // Босс хозяину уровень не засчитывает, но это такая же партия с итогом.
    final voice = (scoredJourney || step.boss) && step.announce &&
            !GamePreset.isWarmup && !GamePreset.isTransit
        ? ArcadeAnnouncerHost.of(context)
        : null;
    final q = step.game.indexOf('?');
    final run = '${++_run}';
    final workoutAttempt = workoutJourney ? hostPreset['wuAttempt'] : null;
    if (workoutAttempt != null) workoutGuestStarted?.call(workoutAttempt);
    GamePreset.set({
      // Хвост адреса — как у `_openNative`: экран режима читает его оттуда же.
      if (q >= 0) ...Uri.splitQueryString(step.game.substring(q + 1)),
      'auto': '1',
      if (step.gameLevel != null) 'lvl': '${step.gameLevel}',
      if (step.sudokuCountingTrail) 'sudokuCountingTrail': '1',
      if (step.sudokuTrailIntro) 'sudokuTrailIntro': '1',
      'ladderGame': host.gameId,
      'ladderLevel': '${host.level}',
      'ladderRun': run,
      'trailTask': ?step.taskId,
      'workoutAttempt': ?workoutAttempt,
      if (workoutJourney && hostPreset['quiet'] == '1') 'workoutQuiet': '1',
      if (workoutJourney && hostPreset['calm'] == '1') 'calm': '1',
    });
    GameRules.currentRoute = step.game;

    final expectedSource = credit?.task.source;
    ConfirmedTrailVictory? confirmed;
    bool? passed;
    var lesson = false;
    var retryRequested = false;
    var skipped = false;
    var returnedByShell = false;
    Timer? closeTimer;
    late final PageRoute<void> route;
    final path = Uri.parse(step.game).path;
    final surface = GlobalKey<TrailBoardSurfaceState>();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final morph = reduceMotion ? null : boardMorph;
    final arriving = morph?.awaits(path) == true;
    if (morph != null && !arriving) morph.cancel();
    var morphing = false;
    void handBack() {
      if (!route.isActive) return;
      closeTimer?.cancel();
      // A guest may use a dialog for its result.
      navigator.popUntil((r) => r == route);
      if (route.isCurrent) {
        returnedByShell = true;
        navigator.pop();
      }
    }

    final fixedTrail = scoredJourney && step.taskId != null;
    Widget buildRoute(BuildContext context) {
      Widget guest = RestartScope(builder: (_) => build(state));
      if (morph != null) {
        guest = TrailBoardSurface(
          key: surface,
          path: path,
          morph: morph,
          child: guest,
        );
      }
      if (fixedTrail) {
        void skipCurrent() {
          if (!route.isActive || returnedByShell ||
              state.activeProfile != profile) {
            return;
          }
          skipAction?.call();
          skipped = true;
          handBack();
        }

        if (skipAction != null) {
          guest = WarmupSkipScope(onSkip: skipCurrent, child: guest);
        }
        guest = TrailResultControl(
          primary: () {
            if (!route.isActive || passed == null || returnedByShell ||
                state.activeProfile != profile) {
              return null;
            }
            return () {
              retryRequested = passed == false && !lesson;
              handBack();
            };
          },
          skip: skipAction == null
              ? () => null
              : () {
                  if (!route.isActive || returnedByShell ||
                      state.activeProfile != profile) {
                    return null;
                  }
                  return skipCurrent;
                },
          child: guest,
        );
      }
      if (!scoredJourney ||
          credit == null ||
          step.taskId != credit.task.id ||
          expectedSource == null) {
        return guest;
      }
      return _GuestTrailWinScope((source, result) {
        if (passed != null ||
            confirmed != null ||
            !route.isActive ||
            state.activeProfile != profile ||
            source != expectedSource ||
            (step.gameLevel != null && result.level != step.gameLevel)) {
          return;
        }
        confirmed = ConfirmedTrailVictory(
          profile: profile,
          origin: TrailVictoryOrigin.trail,
          stars: result.stars,
          taskId: credit.task.id,
          source: source,
        );
      }, child: guest);
    }
    route = morph == null
        ? MaterialPageRoute<void>(builder: buildRoute)
        : PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (context, _, _) => buildRoute(context),
          );
    String? guestGameId;
    int? guestStars;
    final previous = LevelLadder.onOutcome;
    void onOutcome(bool p, bool l) {
      if (passed != null || !route.isActive || state.activeProfile != profile ||
          GamePreset.str('ladderRun') != run) {
        return;
      }
      passed = p;
      lesson = l;
      final result = LevelLadder.reportingOutcome;
      guestGameId = result?.gameId ?? LevelLadder.current?.gameId;
      guestStars = result?.stars;
      final overlay = navigator.overlay;
      if (p && !l && route.isCurrent && morph != null &&
          morphSuccessor != null && overlay != null) {
        morphing = morph.begin(
          overlay, surface.currentState, morphSuccessor,
          Theme.of(context).scaffoldBackgroundColor,
        );
      }
      closeTimer = Timer(morphing ? Duration.zero : closeDelay, handBack);
    }
    LevelLadder.onOutcome = onOutcome;
    try {
      final pushed = navigator.push(route);
      if (retry && voice != null) {
        unawaited(voice.waitForCurrentCue().then((_) {
          if (route.isCurrent && state.activeProfile == profile &&
              GamePreset.str('ladderRun') == run) {
            voice.retry(spokenAttempt, playedLevel);
          }
        }));
      }
      await pushed;
    } finally {
      if ((arriving && !morphing) || !returnedByShell) morph?.cancel();
      closeTimer?.cancel();
      if (identical(LevelLadder.onOutcome, onOutcome)) {
        LevelLadder.onOutcome = previous;
      }
      GamePreset.set(hostPreset);
      GameRules.currentRoute = hostRoute;
    }

    if (state.activeProfile != profile) return TransitOutcome.left;
    if (skipped) return TransitOutcome.skipped;
    final outcome = passed == null
        ? TransitOutcome.left
        : lesson
            ? TransitOutcome.lesson
            : passed!
                ? TransitOutcome.passed
                : TransitOutcome.failed;
    bool canPresent() => scoredJourney && !workoutJourney && returnedByShell &&
        state.activeProfile == profile && hostPage?.isCurrent != false;
    if (step.boss && context.mounted && returnedByShell &&
        hostPage?.isCurrent != false) {
      if (outcome == TransitOutcome.passed) {
        voice?.win(spokenAttempt, playedLevel);
      } else if (outcome == TransitOutcome.failed) {
        voice?.lose(guestGameId, route: spokenAttempt);
      }
    }
    if ((!workoutJourney && !step.blocks) || outcome == TransitOutcome.passed) {
      final proof = state.activeProfile == profile ? confirmed : null;
      if (proof != null && outcome == TransitOutcome.passed) {
        try {
          await credit!.record(proof);
        } catch (error) {
          // Preserve the original result. The ledger will retry pending writes.
          debugPrint('[LevelTransition] Could not deliver trail credit: ${error.runtimeType}');
        }
      }
      final saved = await host.win(
        report: false, emitOutcome: false,
        stars: scoredJourney ? proof?.stars ?? guestStars : null,
      );
      if (outcome == TransitOutcome.passed && scoredJourney && !returnedByShell) {
        return TransitOutcome.passedAndPaused;
      }
      if (context.mounted && saved && canPresent() &&
          host.lastSavedWin?.level == playedLevel) {
        voice?.win(
          spokenAttempt,
          playedLevel,
          trail: playedLevel < (host.lastLevel ?? host.maxLevel),
        );
        if (!morphing) {
          final arrived = await presentLevelAdvance(context, host);
          if (!arrived) return TransitOutcome.passedAndPaused;
        }
      }
    } else if (outcome == TransitOutcome.failed) {
      // A scored trail is a fixed sequence, not a personal adaptive ladder.
      // The guest already reported the defeat; keep the same trail step even
      // after several losses. Non-trail transits retain their existing policy.
      await host.fail(
        report: false,
        emitOutcome: false,
        advance: !fixedTrail,
      );
      if (context.mounted && canPresent()) voice?.lose(guestGameId, route: spokenAttempt);
      if (retryRequested && context.mounted && (workoutJourney || canPresent())) return null;
    }
    return outcome;
  }
}
