import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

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
import '../../shell/shared_state.dart';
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
  OneLineLevelSet? _set;
  late LevelLadder _ladder;

  /// Уровень партии: из адреса (шаг зарядки по правилу «освоенный −20 %», вызов дня) важнее
  /// сохранённого — как в вебе (`num('level', lvl.level)`). Сторож параметров #273, задача 3e685a46.
  int get _playLevel => GamePreset.num('level', _ladder.level);
  OneLineGame? _game;
  OneLineGame? _solutionPreview;
  bool _won = false;
  int _deal = 0;
  bool _nextPending = false;
  Future<bool>? _resultFuture;

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(gameId: 'one_line', store: SharedLevelStore(widget.state));
    _boot();
  }

  Future<void> _boot() async {
    final raw = await rootBundle.loadString('assets/levels/one_line.json');
    await _ladder.load();
    if (!mounted) return;
    final set = OneLineLevelSet.fromJsonString(raw);
    setState(() {
      _set = set;
      _game = OneLineGame(set.byLevel(_playLevel));
    });
  }

  void _restart() => setState(() {
        LessonUsed.reset();
        _ladder.startIndependentAttempt();
        _deal += 1;
        _nextPending = false;
        _resultFuture = null;
        _game = OneLineGame(_set!.byLevel(_playLevel));
        _solutionPreview = null;
        _won = false;
      });

  Future<void> _next() async {
    if (!_won || _nextPending) return;
    final deal = _deal;
    setState(() => _nextPending = true);
    try {
      // Claim before await: double Next must not credit the same board twice.
      await (_resultFuture ??= _ladder.win());
      if (!mounted || deal != _deal || !_won) return;
      _restart();
    } finally {
      if (mounted && deal == _deal) setState(() => _nextPending = false);
    }
  }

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
    setState(() => _solutionPreview = preview);
  }

  void _check() {
    if (_solutionPreview == null && _game!.isWon && !_won) {
      unawaited(_answerFeedback.show('answer', 'answer'));
      setState(() => _won = true);
    }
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

  @override
  Widget build(BuildContext context) {
    final set = _set;
    final game = _game;
    if (set == null || game == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final level = game.level;
    final preview = _solutionPreview;
    final canShowSolution = !_won && preview == null &&
        level.solutionVertexIds.isNotEmpty && level.solutionEdgeIds.isNotEmpty;
    return GameShell(
      title: _title,
      // Разбор — по ЭТАЛОННОМУ маршруту уровня: генератор посчитал его при сборке,
      // и искать заново нечего.
      onLesson: level.solutionEdgeIds.isEmpty ? null : _openLesson,
      hud: [
        HudItem(label: L.t('level'), value: '$_playLevel', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        HudItem(
            label: L.t('spatialDone'),
            value: '${(preview ?? game).passesDone}/${level.totalPasses}',
            icon: Icons.timeline),
      ],
      // Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень. Зачёт
      // победы по-прежнему в [_next] — его и зовёт итог; пройденная линия остаётся снимком в подробностях.
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _won
          ? SizedBox(
              height: h,
              child: LevelResult(
                passed: true,
                level: _playLevel,
                details: IgnorePointer(
                  child: OneLineBoard(
                    level: level,
                    game: game,
                    fieldHeight: (h * 0.3).clamp(0.0, 220.0),
                    onChanged: () {},
                  ),
                ),
                onNext: _next,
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
          onPressed: preview != null || game.trail.isEmpty ? null : () => setState(() {
            game.undo();
            _won = game.isWon;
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
        if (canShowSolution)
          PauseAction(
            label: L.t('puzzleShowSolution'), icon: Icons.lightbulb_outline, onPressed: _showSolution),
      ],
    );
  }
}
