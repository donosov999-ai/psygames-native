import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/puzzle_solution_preview.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../spatial_hub/trail_checkpoint.dart';
import 'board.dart';
import 'model.dart';

/// Экран «Одна линия» — второй экран пилота на том же каркасе.
///
/// Он собран, чтобы получить число «сколько стоит экран, когда каркас уже есть»:
/// шапка, счётчики, ряд значков, липкий низ и лестница уровней взяты готовыми,
/// свои здесь только доска и три действия.
class OneLineScreen extends StatefulWidget {
  const OneLineScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<OneLineScreen> createState() => _OneLineScreenState();
}

class _OneLineScreenState extends State<OneLineScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  SpatialTrailCheckpoint? _trailCheckpoint;
  OneLineLevelSet? _set;
  late LevelLadder _ladder;

  /// Уровень партии: из адреса (шаг зарядки по правилу «освоенный −20 %», вызов дня) важнее
  /// сохранённого — как в вебе (`num('level', lvl.level)`). Сторож параметров #273, задача 3e685a46.
  int get _playLevel => GamePreset.num('level', _ladder.level).clamp(1, _set!.levels.length);
  OneLineGame? _game;
  OneLineGame? _solutionPreview;
  bool _won = false;
  int _deal = 0;
  bool _setupOpen = false;
  bool _settled = false;
  bool _countedWin = false;
  bool _claimed = false;

  @override
  void initState() {
    super.initState();
    _trailCheckpoint = SpatialTrailCheckpoint.capture(widget.state);
    _boot();
  }

  Future<void> _boot() async {
    final set = OneLineLevelSet.fromJsonString(await rootBundle.loadString('assets/levels/one_line.json'));
    if (!mounted) return;
    _ladder = LevelLadder(
      gameId: 'one_line', store: SharedLevelStore(widget.state), maxLevel: set.levels.length,
    );
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _set = set;
      _setupOpen = showPersonalGameHome(true);
      if (!_setupOpen) _dealAt(_playLevel, restore: true);
    });
  }

  void _dealAt(int level, {bool restore = false}) {
    LessonUsed.reset();
    _ladder.startIndependentAttempt();
    _ladder.restoreAttemptLevel(level);
    _answerFeedback.clear();
    _deal += 1;
    final board = _set!.byLevel(level);
    final snapshot = restore ? _trailCheckpoint?.read() : null;
    final resumed = OneLineGame.fromCheckpoint(board, snapshot);
    if (resumed == null) _trailCheckpoint?.clear();
    if (resumed != null && snapshot?['lesson'] == true) LessonUsed.mark();
    _game = resumed ?? OneLineGame(board);
    _solutionPreview = null;
    _setupOpen = false;
    _won = false;
    _claimed = false;
    _settled = false;
    _countedWin = false;
  }

  void _restart() => setState(() => _dealAt(_game!.level.level));

  void _saveTrail({bool assisted = false}) {
    final game = _game;
    if (game != null && !game.isWon) {
      _trailCheckpoint?.write(game.checkpoint(), assisted: assisted);
    }
  }

  void _next() {
    if (!_won || !_settled) return;
    final played = _game!.level.level;
    final unlock = _ladder.lastUnlock;
    setState(() => _dealAt(_countedWin && unlock?.from == played ? unlock!.to : played));
  }

  void _showSetup() => setState(() {
    _setupOpen = true;
    if (_won) _game = null;
  });

  void _showSolution() {
    final level = _game?.level;
    if (_won || _solutionPreview != null || level == null ||
        level.solutionVertexIds.isEmpty || level.solutionEdgeIds.isEmpty) {
      return;
    }
    final preview = OneLineGame(level);
    preview.startAt(level.solutionVertexIds.first);
    for (final id in level.solutionEdgeIds) {
      preview.walk(id);
    }
    _ladder.showSolutionForReview();
    _saveTrail(assisted: true);
    setState(() => _solutionPreview = preview);
  }

  Future<void> _check() async {
    if (_solutionPreview != null || _claimed || isGameHeld()) return;
    if (!_game!.isWon) {
      _saveTrail();
      return;
    }
    _trailCheckpoint?.clear();
    final deal = _deal;
    _claimed = true;
    unawaited(_answerFeedback.show('answer', 'answer'));
    setState(() => _won = true);
    final counted = await _ladder.win();
    if (!mounted || _deal != deal) return;
    setState(() {
      _countedWin = counted;
      _settled = true;
    });
  }

  /// ⚠️ Название одной строкой: второй литерал — второе место переводить.
  /// Подписи экрана — из общего с вебом словаря (`L.t`): зашитый текст знал бы один язык из двенадцати.
  String get _title => L.t('oneLine');

  /*
   * 🔴 РАЗБОР ИДЁТ ПО ЭТАЛОНУ УРОВНЯ, А НЕ ПО СВОЕМУ ПОИСКУ.
   *
   * Уровень везёт `solutionEdgeIds` и `solutionVertexIds` — маршрут, которым
   * уровень задуман. Свой поиск нашёл бы ДРУГОЙ обход (у графа их много), и
   * человек учился бы не тому пути, который уровень проверяет.
   *
   * ⚠️ Начальная вершина берётся из эталона, а не угадывается: у обычного ребра
   * начать можно с любого конца, и без неё правило начала не сходилось у восьми
   * уровней из тридцати — это записано в самой модели.
   */
  Future<void> _openLesson() async {
    final lvl = _game?.level;
    if (lvl == null || lvl.solutionEdgeIds.isEmpty) return;
    final steps = [for (final id in lvl.solutionEdgeIds) LessonStep(payload: id)];
    LessonUsed.mark();
    _saveTrail();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: _title,
        steps: steps,
        board: (context, side, shown) {
          // Линия строится с нуля и проходит первые `shown` рёбер эталона.
          final g = OneLineGame(lvl);
          if (lvl.solutionVertexIds.isNotEmpty) g.startAt(lvl.solutionVertexIds.first);
          for (var i = 0; i < shown && i < lvl.solutionEdgeIds.length; i++) {
            g.walk(lvl.solutionEdgeIds[i]);
          }
          return OneLineBoard(level: lvl, game: g, fieldHeight: side, onChanged: () {});
        },
      ),
    ));
  }

  @override
  void dispose() {
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Widget _setup(OneLineLevelSet set) {
    final level = _playLevel;
    final active = _game?.level.level == level && !_won && _solutionPreview == null ? _game : null;
    final board = active ?? OneLineGame(set.byLevel(level));
    return GameShell(
      title: _title,
      allowPause: false,
      onRules: () => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_title),
          content: SingleChildScrollView(child: Text(L.t('oneLineIntroDesc'))),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(L.t('btn_got_it')),
            ),
          ],
        ),
      ),
      startAction: GameStartAction(onTap: () => setState(() {
        if (active == null) {
          _dealAt(level);
        } else {
          _setupOpen = false;
        }
      })),
      field: (context, h) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          GameSetupLead.ranked(
            slug: 'one-line', icon: Icons.route_outlined, ladder: _ladder,
            preview: OneLineBoard(
              key: ValueKey('one-line-preview-$level'),
              level: board.level, game: board, fieldHeight: 146, onChanged: () {},
            ),
            onPick: (level) => setState(() => _ladder.selectForSetup(level)),
          ),
          Text(L.t('oneLineDesc')),
          const SizedBox(height: 8),
          Text('${L.t('spatialDone')}: ${board.passesDone}/${board.level.totalPasses}'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final set = _set;
    final game = _game;
    if (set == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_setupOpen || game == null) return _setup(set);
    final level = game.level;
    final preview = _solutionPreview;
    final canShowSolution = !_won && preview == null &&
        level.solutionVertexIds.isNotEmpty && level.solutionEdgeIds.isNotEmpty;
    return GameShell(
      title: _title,
      allowPause: (!_won && preview == null) || GamePreset.isWarmup,
      playLevel: (n) async => setState(() => _dealAt(n)),
      // Разбор — по ЭТАЛОННОМУ маршруту уровня: генератор посчитал его при сборке,
      // и искать заново нечего.
      onLesson: _won || preview != null || level.solutionEdgeIds.isEmpty ? null : _openLesson,
      hud: [
        HudItem(label: L.t('level'), value: '${level.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        HudItem(
            label: L.t('spatialDone'),
            value: '${(preview ?? game).passesDone}/${level.totalPasses}',
            icon: Icons.timeline),
      ],
      // The completed board remains as a read-only detail, after the win is recorded.
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _won
          ? SizedBox(
              height: h,
              child: LevelResult.rankedRound(
                passed: true,
                countedWin: _countedWin,
                settled: _settled,
                playedLevel: level.level,
                ladder: _ladder,
                details: IgnorePointer(
                  child: OneLineBoard(
                    level: level,
                    game: game,
                    fieldHeight: (h * 0.3).clamp(0.0, 220.0),
                    onChanged: () {},
                  ),
                ),
                next: _next,
                settings: _showSetup,
              ),
            )
          : preview != null
          ? SizedBox(
              height: h,
              child: PuzzleSolutionPreview(
                board: (height) => OneLineBoard(
                  level: level,
                  game: preview,
                  fieldHeight: height,
                  onChanged: () {},
                ),
                onRetry: _restart,
              ),
            )
          : OneLineBoard(
              key: const Key('one-line-board'),
              level: level,
              game: game,
              fieldHeight: h,
              onChanged: _check,
            ),
        ),
      auxRow: AuxBar(children: [
        AuxAction(
          icon: Icons.undo,
          label: L.t('btn_undo'),
          onPressed: _claimed || preview != null || game.trail.isEmpty ? null : () => setState(() {
            game.undo();
            _won = game.isWon;
            _saveTrail();
          }),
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
        if (showPersonalGameHome(true))
          PauseAction(label: L.t('settings'), icon: Icons.tune, onPressed: _showSetup),
        if (canShowSolution)
          PauseAction(
            label: L.t('puzzleShowSolution'), icon: Icons.lightbulb_outline, onPressed: _showSolution),
      ],
    );
  }
}
