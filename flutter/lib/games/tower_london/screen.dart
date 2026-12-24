import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/app_haptics.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/preset_cap.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import 'puzzle.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_result_control.dart';
import '../sorting_hub/trail_credit.dart';
import '../sorting_hub/trail_source_credit.dart';
import 'board.dart';
import 'level_bank.dart';
import 'model.dart';

/// ЭКРАН «ЛОНДОНСКОЙ БАШНИ».
///
/// 🔴 ПАРТИЯ — ПЯТЬ ЗАДАЧ, А НЕ ОДНА, и засчитывается она ЦЕЛИКОМ: лишних ходов
/// (сверх минимума, по всем пяти) должно быть не больше пяти. Так это устроено в
/// вебе, и это не формальность: одна задача решается и наугад, пять подряд —
/// уже нет.
///
/// ⚠️ ГЕНЕРАТОР ЗАДАЧ НЕ ПЕРЕНОСИЛСЯ: задачи выгружены живым TS вместе с
/// минимумом ходов и лежат в `assets/levels/tower_london.json`.
class TowerLondonScreen extends StatefulWidget {
  const TowerLondonScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<TowerLondonScreen> createState() => _TowerLondonScreenState();
}

class _TowerLondonScreenState extends State<TowerLondonScreen>
    with WidgetsBindingObserver, AuthoredAttempt<TowerLondonScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);

  @override
  void dispose() {
    closeAuthoredAttempt();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  late LevelLadder _ladder;
  TolLevelSet? _set;
  TolLevel? _level;

  TolPuzzle? _puzzle;
  TolState? _state;
  int? _sel;
  int _round = 1;
  int _moves = 0;
  int _extra = 0;
  int _errors = 0;
  bool _done = false;
  bool _passed = false;
  bool _countedWin = false;
  bool _outcomeReady = false;
  bool _reviewing = false;
  int _attempt = 0;

  /// Задача собрана, показываем это; следующая откроется сама. Ввод на это время закрыт.
  bool _between = false;
  int _playedLevel = 1;
  late final _creditProfile = widget.state.activeProfile;
  final List<TolState> _history = [];

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _ladder = LevelLadder(gameId: 'tower_london', store: SharedLevelStore(widget.state, profile: _creditProfile));
    _boot();
  }

  Future<void> _boot() async {
    final bank = await loadTowerLondonLevelBank();
    await _ladder.load();
    await recoverSortingPersonalLevel(widget.state, _creditProfile, SortingTrailBank.tower, _ladder);
    if (!mounted) return;
    setState(() {
      _set = bank;
      _startGame();
      _restoreAttempt();
    });
  }

  /// Сколько задач в партии. Шаг зарядки задаёт своё число (`trials`), обычный
  /// заход берёт число набора.
  int get _rounds {
    final set = _set!;
    if (!GamePreset.isPreset) return set.rounds;
    final want = GamePreset.num('trials', 0);
    return want > 0 ? want : set.rounds;
  }

  /// 🔴 ШАГ ЗАРЯДКИ ИГРАЕТ СВОЮ СЛОЖНОСТЬ (перенос `tower-london.tsx:175`):
  /// лёгкий — план в 3 хода, средний 5, трудный 7, шаров всегда три. Длина
  /// плана проходит через тот же предел, что и диски ханоя: шаг не даёт
  /// прыгнуть выше освоенного больше чем на ступень.
  TolLevel _pickLevel() {
    final set = _set!;
    if (!GamePreset.isPreset) return set.byLevel(_ladder.level);
    final diff = GamePreset.str('diff', 'medium');
    final want = diff == 'easy' ? 3 : (diff == 'hard' ? 7 : 5);
    final capped = capPresetByLevel(
      want: want,
      atLevel: set.byLevel(_ladder.level).targetMoves,
      atTop: _ladder.level >= set.levels.length,
    );
    return set.byTarget(capped, 3);
  }

  void _startGame() {
    _attempt++;
    _playedLevel = _ladder.level;
    _level = _pickLevel();
    _round = 1;
    _extra = 0;
    _errors = 0;
    _between = false;
    _done = false;
    _passed = false;
    _countedWin = false;
    _outcomeReady = false;
    _reviewing = false;
    _startRound();
  }

  void _startRound() {
    _answerFeedback.clear();
    final level = _level!;
    // Задача берётся по номеру раунда, а не случайно: партия воспроизводима, и
    // «та же доска ещё раз» после перезапуска действительно та же.
    _puzzle = level.puzzles[(_round - 1) % level.puzzles.length];
    _state = _puzzle!.start.copy();
    _sel = null;
    _moves = 0;
    _history.clear();
  }

  void _restart() {
    if (_trailOwnsOutcome) return;
    setState(_startGame);
  }

  @override
  Map<String, Object?>? authoredSnapshot() => _state == null || _done ? null : _between ? {
    // Ушли, пока показывали собранную задачу, — вернёмся сразу к следующей.
    'round': _round + 1, 'extra': _extra, 'errors': _errors,
    'board': _level!.puzzles[_round % _level!.puzzles.length].start.pegs, 'history': const <Object?>[],
  } : {
    'round': _round, 'extra': _extra, 'errors': _errors, 'board': _state!.pegs,
    'history': [for (final s in _history) s.pegs],
    'selected': ?_sel,
  };

  void _restoreAttempt() {
    final data = savedAuthoredAttempt;
    final level = _level;
    if (data == null || level == null) return;
    try {
      final round = data['round'] as int;
      final extra = data['extra'] as int, errors = data['errors'] as int;
      if (round < 1 || round > _rounds || extra < 0 || errors < 0) return;
      final puzzle = level.puzzles[(round - 1) % level.puzzles.length];
      TolState decode(Object? raw) {
        final s = TolState.fromJson(raw as List, puzzle.start.caps);
        if (s.pegs.length != s.caps.length ||
            s.pegs.indexed.any((e) => e.$2.length > s.caps[e.$1]) ||
            ((s.pegs.expand((p) => p).toList()..sort()).join() !=
             (puzzle.start.pegs.expand((p) => p).toList()..sort()).join())) {
          throw const FormatException('Invalid Tower checkpoint');
        }
        return s;
      }
      final board = decode(data['board']);
      final history = (data['history'] as List).map(decode).toList();
      if (board.key == puzzle.goal.key) return;
      _round = round;
      _extra = extra;
      _errors = errors;
      _puzzle = puzzle;
      _state = board;
      _moves = history.length;
      _history.addAll(history);
      final sel = data['selected'];
      if (sel is int && sel >= 0 && sel < board.pegs.length) _sel = sel;
    } on Object {
      clearAuthoredAttempt();
    }
  }

  Future<void> _finish() async {
    final attempt = _attempt;
    final rounds = _rounds;
    _passed = tolPassed(_extra, rounds);
    _done = true;
    clearAuthoredAttempt();
    // Провал опускает уровень только на третий подряд — так работает общая
    // лестница; один промах ничего не стоит.
    var counted = false;
    if (_passed) {
      counted = await _ladder.win(
        stars: tolStars(_extra),
        onConfirmedVictory: captureSortingVictory(
          context, state: widget.state, profile: _creditProfile,
          bank: SortingTrailBank.tower, actualLevel: _level!.level,
        ),
      );
    } else {
      await _ladder.fail();
    }
    if (mounted && _attempt == attempt) {
      setState(() {
        _countedWin = counted;
        _outcomeReady = true;
      });
    }
  }

  void _tapPeg(int i) {
    if (_done || _between) return;
    setState(() {
      final st = _state!;
      if (_sel == null) {
        if (st.pegs[i].isEmpty) return;
        _sel = i;
        return;
      }
      if (_sel == i) {
        _sel = null;
        return;
      }
      final from = _sel!;
      _sel = null;
      _move(from, i);
    });
  }

  void _move(int from, int to) {
    if (_done || _between) return;
    final st = _state!;
    final after = st.move(from, to);
    if (after == null) {
      // Ход запрещён вместимостью стержня — это ошибка, и она идёт в счёт.
      unawaited(_answerFeedback.show('board', null, right: false));
      _errors += 1;
      saveAuthoredAttempt();
      return;
    }
    /*
     * ✅ ГАЛОЧКА — ТОЛЬКО ЗА СОБРАННУЮ ЗАДАЧУ (отзыв 200a604c, 15.11.2026: «doesn't say if
     * solved»). Раньше она вспыхивала на каждом ходе, а собранная доска тем же кадром
     * сменялась следующей: понять, что задача решена, было нельзя.
     */
    final solved = after.key == _puzzle!.goal.key;
    final shown = solved ? _answerFeedback.show('board', 'board') : null;
    if (!solved) unawaited(AppHaptics(widget.state).hit());
    _history.add(st.copy());
    _moves += 1;
    _state = after;
    if (solved) {
      final extra = _moves - _puzzle!.minMoves;
      _extra += extra > 0 ? extra : 0;
      if (_round >= _rounds) {
        _finish();
      } else {
        _between = true;
        unawaited(_nextRound(_attempt, shown!));
      }
    }
    saveAuthoredAttempt();
  }

  /// Собранная башня стоит на экране, пока держится галочка, потом — следующая задача.
  Future<void> _nextRound(int attempt, Future<void> shown) async {
    await shown;
    if (!mounted || attempt != _attempt || !_between) return;
    setState(() {
      _between = false;
      _round += 1;
      _startRound();
    });
    saveAuthoredAttempt();
  }

  bool get _trailOwnsOutcome => _done && TrailResultControl.primaryOf(context) != null;

  void _undo() {
    if (_trailOwnsOutcome || _between) return;
    if (_history.isEmpty) return;
    setState(() {
      if (_done) _reviewing = true;
      _state = _history.removeLast();
      _moves = _moves > 0 ? _moves - 1 : 0;
      _sel = null;
    });
    saveAuthoredAttempt();
  }

  /*
   * 🔴 ШАГИ РАЗБОРА — ИЗ [tolRoute], А НЕ ИЗ ОБЩЕГО ПЕРЕБОРА: тот сдаётся на 120 000
   * положений, а у восьми шаров их 604 800. Плеер и вид шагов — по-прежнему общие.
   */
  /// ⚠️ Название одной строкой на весь экран: второй литерал был бы вторым местом,
  /// где его переводить, и первым, где забудут.
  static String get _title => L.t('towerLondon');

  Future<void> _openLesson() async {
    final from = _state;
    final puzzle = _puzzle;
    if (from == null || puzzle == null) return;
    var at = from;
    final steps = [
      for (final move in tolRoute(from, puzzle.goal))
        LessonStep(payload: (move: move, after: at = at.move(move.from, move.to)!)),
    ];
    if (steps.isEmpty) return;
    LessonUsed.mark();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: _title,
        steps: steps,
        board: (context, side, shown) {
          final at = shown == 0
              ? from
              : (steps[(shown - 1).clamp(0, steps.length - 1)].payload
                  as ({TolMove move, TolState after})).after;
          return TolBoard(
            state: at,
            goal: puzzle.goal,
            fieldHeight: side,
            selected: null,
            onTapPeg: (_) {},
            onDrop: (_, _) {},
          );
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final level = _level;
    final st = _state;
    final puzzle = _puzzle;
    if (level == null || st == null || puzzle == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final rounds = _rounds;

    return GameShell(
      title: _title,
      // Разбор — общим решателем каркаса: игра отдала снимок, ходы и цель,
      // своего учителя не писала.
      onLesson: (_state == null || _puzzle == null) ? null : _openLesson,
      hud: [
        // Счётчик уровня при шаге зарядки скрыт: шаг лестницу не двигает.
        if (!GamePreset.isPreset)
          HudItem(
            label: L.t('level'),
            value: '$_playedLevel',
            icon: Icons.flag_outlined,
            priority: HudPriority.essential,
            widthSample: '${_ladder.maxLevel}',
          ),
        HudItem(
          label: L.t('hud_puzzle'),
          value: '$_round/$rounds',
          icon: Icons.repeat,
          priority: HudPriority.essential,
          widthSample: '$rounds/$rounds',
        ),
        // Ходы ПРОТИВ МИНИМУМА: игра именно про план, и без минимума человек не
        // знает, хорошо ли он спланировал.
        HudItem(
          label: L.t('hud_moves'),
          value: '$_moves/${puzzle.minMoves}',
          icon: Icons.swap_horiz,
          priority: HudPriority.essential,
          widthSample: '888/${puzzle.minMoves}',
        ),
        HudItem(label: L.t('mtExtra'), value: '$_extra', icon: Icons.trending_up),
        // Ошибка здесь — попытка положить шар на ПОЛНЫЙ стержень. Она не
        // отнимает ход, но показывается: молчащий отказ читается как поломка.
        HudItem(label: L.t('errors'), value: '$_errors', icon: Icons.error_outline),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'board',
        child: TolBoard(
          state: st,
          goal: puzzle.goal,
          fieldHeight: h,
          selected: _sel,
          onTapPeg: _tapPeg,
          onDrop: (from, to) => setState(() {
            _sel = null;
            _move(from, to);
          }),
        ),
      ),
      auxRow: AuxBar(children: [
        AuxAction(icon: Icons.undo, label: L.t('btn_undo'), onPressed: _history.isEmpty || _trailOwnsOutcome || _between ? null : _undo),
        if (!_trailOwnsOutcome)
          AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _restart),
      ]),
      toolbar: _done ? _outcome(rounds) : null,
      pauseActions: [
        if (!_trailOwnsOutcome)
          PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _restart),
        if (_history.isNotEmpty && !_trailOwnsOutcome && !_between)
          PauseAction(label: L.t('btn_undo'), icon: Icons.undo, onPressed: _undo),
      ],
    );
  }

  Widget _outcome(int rounds) {
    final numbers = {'e': '$_extra', 'r': '$rounds'};
    final metric = _passed ? L.f('tolWonPreset', numbers) : L.f('tolFailedPreset', numbers);
    const metricKey = ValueKey('tol-result');
    final owned = GamePreset.isWarmup || GamePreset.isTransit;
    if (!_outcomeReady || owned || (_passed && !_countedWin) || _reviewing) {
      return LevelResult.adapt(ReportOutcomeAdapter(
        title: L.t('done'),
        titleKey: metricKey,
        layout: GameOutcomeLayout.inline,
        goalMet: _outcomeReady && owned && !_reviewing ? _passed : null,
        score: '${L.t('mtExtra')}: $_extra/$rounds',
        action: !_outcomeReady || owned ? null : GameResultAction(
          key: const Key('level-result-next'),
          label: L.t('retry'),
          icon: Icons.replay,
          onTap: _restart,
        ),
      ));
    }
    final unlocked = _ladder.lastUnlock;
    final advanced = _passed && unlocked?.from == _playedLevel;
    return LevelResult.rankedRound(
      passed: _passed,
      countedWin: _countedWin,
      playedLevel: _playedLevel,
      ladder: _ladder,
      layout: GameOutcomeLayout.inline,
      details: Text(metric, key: metricKey, textAlign: TextAlign.center),
      next: _restart,
      nextLabel: advanced ? L.f('nextLevelBtn', {'n': '${unlocked!.to}'}) : L.t('retry'),
    );
  }
}
