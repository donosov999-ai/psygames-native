import 'dart:async';
import 'dart:math';

import 'package:bishop/bishop.dart' as bishop;
import 'package:flutter/material.dart';

import '../../shell/puzzle_cover_art.dart';

import '../chess_diogen/board.dart';
import '../chess_diogen/chain_challenge_screen.dart';
import '../chess_diogen/screen.dart';
import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../chess_mate_bank/screen.dart';
import '../chess_common/trail_tape.dart';
import '../../shell/game_clock.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/session_report.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../chess_common/board.dart';
import '../chess_common/board_frame.dart';
import '../scholars_mate/screen.dart'
    show scholarsPieces, scholarsSquareIndex, scholarsSquareName;
import 'corpus.dart';
import 'game.dart';
import 'ladder.dart';
import 'lesson.dart';

/// Ключи экрана — списком, чтобы сборщик словаря их видел.
const findMoveScreenKeys = <String>[
  'findMove',
  'findMoveDesc',
  'findMoveSeek',
  'findMoveNewThemes',
  'findMoveThemesOpen',
  'findMoveClean',
];

/// Трудность в отчёте словом — как у остальных игр раздела.
String findMoveDifficulty(int level) => level <= 8
    ? 'easy'
    : level <= 16
    ? 'medium'
    : 'hard';

/// ЭКРАН «НАЙДИ ХОД» на общем каркасе.
///
/// Тонкий, как «Детский мат»: всё, что засчитывается, — в `game.dart` и закрыто
/// пробами без пикселей; здесь настройка, показ, касания и итог.
///
/// 🔴 ЧАСЫ СТОЯТ, ПОКА ИГРА НЕ НА ЭКРАНЕ. Пауза, правила и разбор открываются
/// поверх партии; тик останавливает часы, как только маршрут партии перестал
/// быть верхним, — иначе минута в паузе засчиталась бы промахом по времени.
class FindMoveScreen extends StatefulWidget {
  const FindMoveScreen({
    super.key,
    required this.state,
    this.corpus,
    this.clock,
    this.seed,
  });

  final SharedState state;

  /// Пробы подают корпус сами (ассет 430 КБ).
  final FindMoveCorpus? corpus;

  /// Пробы: поддельные игровые часы, мс.
  final int Function()? clock;

  /// Пробы: повторимый подход.
  final int? seed;

  @override
  State<FindMoveScreen> createState() => _FindMoveScreenState();
}

enum _Phase { config, playing, done }

class _FindMoveScreenState extends State<FindMoveScreen>
    with WidgetsBindingObserver, AuthoredAttempt<FindMoveScreen> {
  ChessTrailTape? _tape;
  late final _answerFeedback = AnswerFeedback(widget.state);
  late final LevelLadder _ladder = LevelLadder(
    gameId: 'find_move',
    store: SharedLevelStore(widget.state),
    maxLevel: findMoveLevels,
  );
  GameTimer? _ticker;
  FindMoveCorpus? _corpus;
  String? _error;
  _Phase _phase = _Phase.config;
  bool _settled = false;
  bool _counted = false;
  FindMoveRun? _run;
  int _runLevel = 1;
  FindMoveResult? _last;
  int _starts = 0;
  (int, String)? _setupPosition;

  // Игровые часы: стоят под паузой, разбором и в фоне (lib/shell/game_clock.dart).
  int _raw() => widget.clock?.call() ?? gameNow();
  int _pausedTotal = 0;
  int? _pausedSince;
  int _now() {
    final since = _pausedSince;
    return _raw() - _pausedTotal - (since == null ? 0 : _raw() - since);
  }

  late final SessionLaunch _sessionLaunch;

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _sessionLaunch = SessionLaunch.capture();
    _boot();
  }

  Future<void> _boot() async {
    try {
      await _ladder.load();
      final corpus = widget.corpus ?? await FindMoveCorpus.load();
      if (!mounted) return;
      setState(() => _corpus = corpus);
      if (GamePreset.autostart) _start(restore: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = "${L.t('findMove')}: $e");
    }
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    _ticker?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  int _seed(int level) {
    final wallMs =
        DateTime.now().millisecondsSinceEpoch; // wall-clock: зерно подхода
    return widget.seed ?? wallMs % 100000 + _starts;
  }

  bool _starter(int level) =>
      level == 1 &&
      (GamePreset.isTransit && GamePreset.flag('chessAuthoredStarter') ||
          !GamePreset.autostart && !GamePreset.isTransit && GamePreset.flag('chessStartPilot'));

  void _start({bool restore = false}) {
    final corpus = _corpus;
    if (corpus == null) return;
    final level = _ladder.level;
    final deck = findMoveDeckFor(corpus, level, seed: _seed(level));
    _starts++;
    if (deck.isEmpty) return;
    final runDeck = _starter(level) ? findMoveStarterDeck(corpus, deck) : deck;
    _pausedTotal = 0;
    _pausedSince = null;
    _tape = hasAuthoredAttempt ? ChessTrailTape(_now) : null;
    setState(() {
      _run = FindMoveRun(level: level, deck: runDeck, now: _tape?.now ?? _now);
      if (restore) _restoreTape(_run!);
      _runLevel = level;
      _phase = _Phase.playing;
    });
    _ticker?.cancel();
    _ticker = gameInterval(const Duration(milliseconds: 100), _tick);
  }

  @override
  Map<String, Object?>? authoredSnapshot() =>
      _phase == _Phase.playing && _run?.finished == false ? _tape?.snapshot() : null;

  void _restoreTape(FindMoveRun run) {
    final square = RegExp(r'^[a-h][1-8]$');
    _tape?.restore(savedAuthoredAttempt, (name, value) {
      if (name == 'tick') run.tick();
      if (name == 'hint') run.takeHint();
      if (name == 'tap' && value is String && square.hasMatch(value)) run.tap(value);
      if (name == 'promote' && value is String && run.promotion.contains(value)) run.play(value);
    });
  }

  void _move(FindMoveRun run, VoidCallback action, [String? name, Object? value]) {
    final before = run.verdict;
    setState(action);
    if (name != null) {
      _tape?.record(name, value);
      saveAuthoredAttempt();
    }
    final verdict = run.verdict;
    if (before == null && verdict != null) {
      unawaited(_answerFeedback.show('answer', verdict.ok ? 'answer' : null, right: verdict.ok));
    }
  }

  void _tick() {
    if (!mounted) return;
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    if (!onTop) {
      _pausedSince ??= _raw();
      return;
    }
    final since = _pausedSince;
    if (since != null) {
      _pausedTotal += _raw() - since;
      _pausedSince = null;
    }
    final run = _run;
    if (run == null) return;
    final before = (run.step, run.verdict, run.finished);
    run.tick();
    if (before != (run.step, run.verdict, run.finished)) {
      _tape?.record('tick');
      saveAuthoredAttempt();
    }
    if (run.finished) {
      clearAuthoredAttempt();
      _ticker?.cancel();
      _complete(run.result!);
      return;
    }
    setState(() {});
  }

  Future<void> _complete(FindMoveResult r) async {
    final level = _runLevel;
    if (!r.touched && !hasAuthoredAttempt) {
      // Подход без единого касания не считается: назад в настройку.
      setState(() => _phase = _Phase.config);
      return;
    }
    final seconds = (r.attempts.fold<int>(0, (s, a) => s + a.ms) / 1000)
        .round();
    final details = <String, Object?>{
      'level': level,
      'solved': r.solved,
      'clean': r.clean,
      'hints': r.hints,
      'median_ms': r.medianMs,
      'themes': [for (final a in r.attempts) a.puzzle.themeName],
      'puzzles': [for (final a in r.attempts) a.puzzle.id],
    };
    setState(() {
      _last = r;
      _settled = false;
      _counted = false;
      _phase = _Phase.done;
    });
    final args = (
      score: r.solved,
      timeSeconds: seconds,
      errors: r.total - r.solved,
      mode: 'levels',
      difficulty: findMoveDifficulty(level),
    );
    var counted = false;
    if (r.clean >= findMovePassClean) {
      counted = await _ladder.win(
        score: args.score,
        timeSeconds: args.timeSeconds,
        errors: args.errors,
        mode: args.mode,
        difficulty: args.difficulty,
        details: details,
      );
    } else if (r.solved <= findMoveFailAtMost) {
      await _ladder.fail(
        score: args.score,
        timeSeconds: args.timeSeconds,
        errors: args.errors,
        mode: args.mode,
        difficulty: args.difficulty,
        details: details,
      );
    } else {
      await SessionReport.send(
        launch: _sessionLaunch,
        gameType: 'find_move',
        score: args.score,
        timeSeconds: args.timeSeconds,
        errors: args.errors,
        mode: args.mode,
        difficulty: args.difficulty,
        details: details,
      );
    }
    if (mounted && _phase == _Phase.done && identical(_last, r)) {
      setState(() {
        _counted = counted;
        _settled = true;
      });
    }
  }

  /// 🔴 РАЗБОР — ДО ПАРТИИ И ДАЖЕ ДО КОРПУСА: кнопка стоит сразу, а разбор сам
  /// дожидается данных. Задачи — те же, что раздаст «Начать» на этой ступени.
  Future<void> _openLesson() async {
    final corpus = _corpus ?? await FindMoveCorpus.load();
    if (!mounted) return;
    final level = _phase == _Phase.playing ? _runLevel : _ladder.level;
    // В пилоте разбор показывает отдельную позицию, которой нет в партии.
    // Обычный разбор своего подхода по-прежнему делает его учебным.
    final starterExample = _phase == _Phase.config && _starter(level);
    final steps = findMoveLessonFromDeck(
      starterExample
          ? [findMoveStarterExample]
          : findMoveDeckFor(
              corpus,
              level,
              seed: widget.seed ?? level * 131 + _starts,
            ),
    );
    if (steps.isEmpty) return;
    if (!starterExample) LessonUsed.mark();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('findMove'),
          steps: steps,
          board: (context, side, shown) {
            final frame =
                steps[shown.clamp(0, steps.length - 1)].payload
                    as FindMoveLessonFrame;
            return Center(
              child: FindMoveLessonBoard(frame: frame, side: side),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final corpus = _corpus;
    if (corpus == null) {
      return GameShell(
        profilePlaySurface: true,
        title: L.t('findMove'),
        onLesson: _openLesson,
        field: (context, h) => Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Text(_error!),
        ),
      );
    }
    final run = _run;
    final playing = _phase == _Phase.playing && run != null;
    final home = showPersonalGameHome(_phase == _Phase.config);
    return GameShell(
      profilePlaySurface: true,
      allowPause: !home,
      startAction: home ? GameStartAction(key: const Key('fm-start'), onTap: _start) : null,
      title: L.t('findMove'),
      onLesson: _openLesson,
      hud: [
        if (!GamePreset.isPreset)
          HudItem(
            label: L.t('label_level_short'),
            value: '${playing ? _runLevel : _ladder.level}',
            icon: Icons.flag_outlined,
          ),
        if (playing)
          HudItem(
            label: L.t('hud_correct'),
            value:
                '${run.attempts.where((a) => a.correct).length}/${run.attempts.length}',
            icon: Icons.check_circle_outline,
          ),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: switch (_phase) {
          _Phase.config => _config(home),
          _Phase.playing => run == null ? const SizedBox.shrink() : _play(run, h),
          _Phase.done => _result(),
        },
      ),
      auxRow: playing ? _aux(run) : null,
      pauseActions: [
        if (playing)
          PauseAction(
            label: L.t('restart'),
            icon: Icons.refresh,
            onPressed: _start,
          ),
      ],
    );
  }

  Widget? _setupField(int level) {
    var position = _setupPosition;
    if (position == null || position.$1 != level) {
      final puzzle = findMoveDeckFor(
        _corpus!,
        level,
        seed: ChessSetupField.exampleSeed(level),
      ).firstOrNull;
      if (puzzle == null) return null;
      // Capture the position as the player sees it, after the opponent move,
      // but never draw the actual timed round or show the correct move.
      position = _setupPosition = (level, findMovePosition(puzzle, 0).fen);
    }
    final fen = position.$2;
    final white = fen.split(' ')[1] == 'w';
    return ChessSetupField(
      key: const Key('fm-setup-field'),
      child: ChessBoardView(
        pieces: scholarsPieces(fen, whiteBottom: white),
        side: ChessSetupField.side,
        keyPrefix: 'fm-setup',
        whiteBottom: white,
      ),
    );
  }

  Widget _config(bool home) {
    final level = _ladder.level;
    final step = findMoveStep(level);
    final names = [for (final t in step.themes) L.t(findMoveThemeKeys[t])];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!GamePreset.autostart && !GamePreset.isTransit) ...[
            OutlinedButton(
              key: const Key('chess-diogen-chain-challenge'),
              onPressed: () => openChainChallenge(context, widget.state),
              child: PuzzleCoverLabel('044-max', chainChallengeTitle()),
            ),
            OutlinedButton(
              key: const Key('chess-diogen-chain'),
              onPressed: () => openChessDiogen(context, widget.state, ChessDiogen.chain),
              child: PuzzleCoverLabel('044-lesson', chessDiogenTitle(ChessDiogen.chain)),
            ),
          ],
          if (home)
            GameSetupLead.ranked(
              slug: 'find-move', icon: Icons.gps_fixed, ladder: _ladder,
              preview: _setupField(level),
              previewHeight: ChessSetupField.height,
              onPick: (level) => setState(() => _ladder.selectForSetup(level)),
            ),
          if (!GamePreset.isPreset && !GamePreset.isWarmup && !GamePreset.isTransit)
            OutlinedButton(
              key: const Key('fm-mate-bank'),
              onPressed: () => openMateBank(context, widget.state, MateBank.advanced),
              child: Text(mateBankTitle(MateBank.advanced)),
            ),
          Text(
            L.t('findMoveDesc'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Text(
            step.themeShown
                ? L.t('findMoveNewThemes')
                : L.t('findMoveThemesOpen'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Text(names.join(' · '), key: const Key('fm-themes')),
          const SizedBox(height: 16),
          if (!home) FilledButton(
            key: const Key('fm-start'),
            onPressed: _start,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(L.t('start')),
          ),
        ],
      ),
    );
  }

  /*
   * «Подсказка» — в нижнем тулбаре каркаса, а не кнопкой под доской (стандарт игрового экрана,
   * Денис 31.10; CHATS_RULES.md §1в). Условие прежнее; до него — неактивная кнопка, ряд не прыгает.
   */
  AuxBar _aux(FindMoveRun run) => AuxBar(children: [
        AuxAction(
          key: const Key('fm-hint'),
          icon: Icons.lightbulb_outline,
          label: L.t('btn_hint'),
          onPressed: run.verdict == null && run.secondsLeft <= findMoveSeconds / 2 && !(run.hintSquare != null) ? () => _move(run, run.takeHint, 'hint') : null,
        ),
      ]);

  Widget _play(FindMoveRun run, double fieldHeight) {
    final scheme = Theme.of(context).colorScheme;
    final p = run.puzzle;
    final white = run.whiteBottom;
    final theme = L.t(findMoveThemeKeys[p.theme]);
    final left = run.secondsLeft;
    final verdict = run.verdict;
    int? at(String? sq) =>
        sq == null ? null : scholarsSquareIndex(sq, whiteBottom: white);
    final last = run.lastMove;
    String verdictText() {
      if (verdict == null) return ' ';
      if (verdict.ok) return '✓ $theme';
      return '✕ ${verdict.best ?? ''} · $theme';
    }

    return LayoutBuilder(
      builder: (context, box) {
        // Сторона доски — от высоты поля за вычетом строк вопроса, времени,
        // превращения/подсказки и вердикта; и не шире поля.
        final side = min(
          box.maxWidth - 16,
          fieldHeight - 150 + ChessBoardFrame.labels,
        ).clamp(120.0, 520.0);
        return CenteredGameField.list(
          children: [
            Text(
              run.themeShown ? theme : L.t('findMoveSeek'),
              key: const Key('fm-question'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: side,
              child: LinearProgressIndicator(
                key: const Key('fm-time'),
                value: (left / findMoveSeconds).clamp(0.0, 1.0),
                minHeight: 8,
                color: left < findMoveSeconds * 0.25
                    ? scheme.error
                    : scheme.primary,
              ),
            ),
            Text(
              '${left.toStringAsFixed(0)} ${L.t('secShort')} · ${run.step + 1}/${run.deck.length}',
              key: const Key('fm-count'),
            ),
            const SizedBox(height: 6),
            ChessBoardView(
              pieces: scholarsPieces(run.fen, whiteBottom: white),
              side: side,
              keyPrefix: 'fm',
              // Вердикт называет ход записью («Rc8#») — без подписей полей его не найти глазами.
              whiteBottom: white,
              onTapSquare: (i) => _move(
                run,
                () => run.tap(scholarsSquareName(i, whiteBottom: white)),
                'tap',
                scholarsSquareName(i, whiteBottom: white),
              ),
              selected: at(run.selected),
              targets: {for (final t in run.targets) ?at(t)},
              hinted: at(run.hintSquare),
              outlines: {
                if (last != null) ...{
                  at(last.substring(0, 2))!: const Color(0xFFE0A800),
                  at(last.substring(2, 4))!: const Color(0xFFE0A800),
                },
              },
            ),
            const SizedBox(height: 8),
            if (run.promotion.isNotEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final uci in run.promotion)
                    IconButton(
                      key: Key('fm-promote-${uci.substring(4)}'),
                      iconSize: 40,
                      onPressed: () => _move(run, () => run.play(uci), 'promote', uci),
                      icon: ChessPieceImage(
                        type: uci.substring(4).toUpperCase(),
                        white: white,
                        size: 40,
                      ),
                    ),
                ],
              )
            else if (verdict == null && left <= findMoveSeconds / 2 && run.hintSquare != null)
              Text(L.t('hintUsed'), key: const Key('fm-hint-used')),
            Text(
              verdictText(),
              key: const Key('fm-verdict'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: verdict == null
                    ? null
                    : verdict.ok
                    ? Colors.green.shade700
                    : scheme.error,
              ),
            ),
          ],
        );
      },
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующую ступень. Ступень
  /// взята — по чистым решениям; в пресете ступень задана снаружи — без номера.
  Widget _result() {
    final r = _last;
    if (r == null) return const SizedBox.shrink();
    final up = r.clean >= findMovePassClean && !GamePreset.isPreset;
    return LevelResult.rankedRound(
      passed: up,
      playedLevel: _runLevel,
      ladder: _ladder,
      countedWin: _counted,
      settled: _settled,
      personal: up || r.solved <= findMoveFailAtMost,
      reportTitle: L.t('done'),
      score: '${L.t('hud_correct')}: ${r.solved}/${r.total}',
      details: Text(
        L.f('findMoveClean', {'n': '${r.clean}'}),
        key: const Key('fm-clean'),
        textAlign: TextAlign.center,
      ),
      next: _start,
      settings: () => setState(() => _phase = _Phase.config),
    );
  }
}

/// Доска шага разбора — та же доска партии, с ходом шага.
class FindMoveLessonBoard extends StatelessWidget {
  const FindMoveLessonBoard({
    super.key,
    required this.frame,
    required this.side,
  });

  final FindMoveLessonFrame frame;
  final double side;

  @override
  Widget build(BuildContext context) {
    final white = frame.whiteBottom;
    int? at(String? sq) =>
        sq == null ? null : scholarsSquareIndex(sq, whiteBottom: white);
    return ChessBoardView(
      pieces: scholarsPieces(frame.fen, whiteBottom: white),
      side: side,
      keyPrefix: 'fml',
      whiteBottom: white,
      selected: at(frame.from),
      targets: {?at(frame.to)},
    );
  }
}
