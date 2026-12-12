import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/puzzle_solution_preview.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/module_strings.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/trail_checkpoint.dart';
import 'board.dart';
import 'level_bank.dart';
import 'model.dart';

/// Экран «Соедини точки» на общем каркасе — пилотная игра переезда на Flutter.
class DotsConnectScreen extends StatefulWidget {
  const DotsConnectScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<DotsConnectScreen> createState() => _DotsConnectScreenState();
}

class _DotsConnectScreenState extends State<DotsConnectScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  SpatialTrailCheckpoint? _trailCheckpoint;
  DotsLevelSet? _set;
  late LevelLadder _ladder;

  /// Уровень партии: из адреса (шаг зарядки по правилу «освоенный −20 %», вызов дня) важнее
  /// сохранённого — как в вебе (`num('level', lvl.level)`). Сторож параметров #273, задача 3e685a46.
  int get _playLevel => GamePreset.num('level', _ladder.level);
  DotsGame? _game;
  DotsGame? _solutionPreview;
  bool _won = false;
  bool? _countedWin;
  int? _playedAt;

  /// Текст партии — из словаря модуля веба (`assets/l10n/dots-connect.json`): «Покрытие» есть
  /// только у этой игры, в общем словаре его нет.
  ModuleStrings? _strings;

  @override
  void initState() {
    super.initState();
    _trailCheckpoint = SpatialTrailCheckpoint.capture(widget.state);
    _ladder = LevelLadder(gameId: 'dots_connect', store: SharedLevelStore(widget.state));
    _boot();
  }

  Future<void> _boot() async {
    final set = await loadDotsLevelBank();
    await _ladder.load();
    final strings = await ModuleStrings.load('dots-connect');
    if (!mounted) return;
    setState(() {
      _strings = strings;
      _set = set;
      final board = set.byLevel(_playLevel);
      final snapshot = _trailCheckpoint?.read();
      final resumed = DotsGame.fromCheckpoint(board, snapshot);
      if (resumed == null) _trailCheckpoint?.clear();
      if (resumed != null && snapshot?['lesson'] == true) LessonUsed.mark();
      _game = resumed ?? DotsGame(board);
    });
  }

  void _restart() => setState(() {
        LessonUsed.reset();
        _ladder.startIndependentAttempt();
        _trailCheckpoint?.clear();
        _countedWin = null;
        _playedAt = null;
        _game = DotsGame(_set!.byLevel(_playLevel));
        _solutionPreview = null;
        _won = false;
      });

  Future<void> _finish(DotsGame game, Future<void> feedback) async {
    final counted = await _ladder.win();
    await feedback;
    if (mounted && identical(game, _game) && _won) {
      setState(() => _countedWin = counted);
    }
  }

  void _showSolution() {
    final level = _game?.level;
    if (_won || _solutionPreview != null || level == null || level.solution.isEmpty) return;
    final preview = DotsGame(level);
    for (final e in level.solution.entries) {
      preview.drawPath(e.key, e.value);
    }
    _ladder.showSolutionForReview();
    _saveTrail(assisted: true);
    setState(() => _solutionPreview = preview);
  }

  void _check() {
    final game = _game;
    if (_solutionPreview != null || game == null || _won) return;
    if (game.isWon) {
      _trailCheckpoint?.clear();
      setState(() {
        _playedAt = _playLevel;
        _won = true;
      });
      unawaited(_finish(game, _answerFeedback.show('answer', 'answer')));
    } else {
      _saveTrail();
    }
  }

  void _saveTrail({bool assisted = false}) {
    final game = _game;
    if (game != null && !game.isWon) {
      _trailCheckpoint?.write(game.checkpoint(), assisted: assisted);
    }
  }

  /// ⚠️ Название одной строкой: второй литерал — второе место переводить.
  /// Подписи каркаса — из общего с вебом словаря (`L.t`): зашитый текст знал бы один язык из двенадцати.
  String get _title => L.t('dotsConnect');

  /*
   * 🔴 РАЗБОР БЕРЁТ ГОТОВОЕ РЕШЕНИЕ, А НЕ ИЩЕТ СВОЁ.
   *
   * Уровень везёт `solution` — путь каждой пары, посчитанный генератором. Гонять
   * по нему поиск значило бы решать заново задачу, ответ на которую лежит рядом,
   * и рисковать тем, что поиск найдёт ДРУГОЙ путь — не тот, по которому уровень
   * задуман. Шаг разбора = одна пара: её путь появляется целиком.
   */
  Future<void> _openLesson() async {
    final lvl = _game?.level;
    if (lvl == null || lvl.solution.isEmpty) return;
    final order = lvl.pairs.map((p) => p.id).where(lvl.solution.containsKey).toList();
    final steps = [for (final id in order) LessonStep(payload: id)];
    if (steps.isEmpty) return;
    LessonUsed.mark();
    _saveTrail();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: _title,
        steps: steps,
        board: (context, side, shown) {
          // Доска строится с нуля и получает пути первых `shown` пар: так человек
          // видит ровно то, что уже разобрано, и ничего сверх.
          final g = DotsGame(lvl);
          for (var i = 0; i < shown && i < order.length; i++) {
            g.drawPath(order[i], lvl.solution[order[i]]!);
          }
          return DotsBoard(level: lvl, game: g, fieldHeight: side, onChanged: () {});
        },
      ),
    ));
  }

  @override
  void dispose() {
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final set = _set;
    final game = _game;
    final strings = _strings;
    if (set == null || game == null || strings == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final level = game.level;
    final preview = _solutionPreview;
    final canShowSolution = !_won && preview == null && level.solution.isNotEmpty;
    return GameShell(
      title: _title,
      // Разбор — из ЭТАЛОННОГО решения уровня: генератор посчитал его, когда
      // собирал уровень, и искать заново нечего.
      onLesson: level.solution.isEmpty ? null : _openLesson,
      hud: [
        HudItem(label: L.t('level'), value: '${_playedAt ?? _playLevel}', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        HudItem(
            label: strings.t('hudCoverage'),
            value: '${(preview ?? game).filledCells}/${level.playableCells}',
            icon: Icons.grid_4x4),
      ],
      // Victory is recorded before presenting Next; the shared shell owns the trail.
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _countedWin != null
          ? SizedBox(
              height: h,
              child: LevelResult.recordedWin(
                counted: _countedWin!,
                playedLevel: _playedAt!,
                ladder: _ladder,
                score: '${strings.t('hudCoverage')}: ${game.filledCells}/${level.playableCells}',
                details: SizedBox(
                  height: h * 0.45,
                  child: IgnorePointer(
                    child: DotsBoard(level: level, game: game, fieldHeight: h * 0.45, onChanged: () {}),
                  ),
                ),
                next: _restart,
              ),
            )
          : preview != null
          ? SizedBox(
              height: h,
              child: PuzzleSolutionPreview(
                board: (height) => DotsBoard(
                  level: level,
                  game: preview,
                  fieldHeight: height,
                  onChanged: () {},
                ),
                onRetry: _restart,
              ),
            )
          : IgnorePointer(ignoring: _won, child: DotsBoard(
              level: level,
              game: game,
              fieldHeight: h,
              onChanged: _check,
            )),
        ),
      auxRow: AuxBar(children: [
        AuxAction(
          icon: Icons.undo,
          label: L.t('btn_undo'),
          onPressed: _won || preview != null || game.paths.isEmpty
              ? null
              : () => setState(() => game.clearPath(game.paths.keys.last)),
        ),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _restart),
        AuxAction(
          icon: Icons.lightbulb_outline,
          label: L.t('puzzleShowSolution'),
          tint: const Color(0xFFB45309),
          onPressed: canShowSolution ? _showSolution : null,
        ),
      ]),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _restart),
        if (canShowSolution)
          PauseAction(label: L.t('puzzleShowSolution'), icon: Icons.lightbulb_outline, onPressed: _showSolution),
      ],
    );
  }
}
