import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../shell/answer_feedback.dart';
import '../../shell/app_haptics.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_checkpoint.dart';
import 'board.dart';
import 'model.dart';

/// ЭКРАН «РАССТАНОВКИ»: стол, рука из трёх тарелок, цель в тортах.
class CakePlaceScreen extends StatefulWidget {
  const CakePlaceScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<CakePlaceScreen> createState() => _CakePlaceScreenState();
}

class _CakePlaceScreenState extends State<CakePlaceScreen> {
  late final _feedback = AnswerFeedback(widget.state);
  late final LevelLadder _ladder =
      LevelLadder(gameId: 'cake_place', store: SharedLevelStore(widget.state));

  PlaceLevelSet? _set;
  late PlaceLevel _level;

  /// Партия и то, что нарисовано: пока куски съезжаются, на экране промежуточный кадр.
  late PlaceGame _game;
  late PlaceGame _shown;
  final List<PlaceGame> _history = [];

  /// Ходы партии парами «место в руке, клетка» — запись прерванного шага тропы.
  final List<List<int>> _moves = [];
  late final TrailCheckpoint? _trail =
      TrailCheckpoint.current(widget.state, host: 'sorting_hub_trail');
  GameTimer? _frames;

  int? _selected = 0;
  int _playedLevel = 1;
  bool _countedWin = false;
  bool _settled = false;
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_boot());
  }

  @override
  void dispose() {
    _frames?.cancel();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    final raw = await rootBundle.loadString('assets/levels/cake_place.json');
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _set = PlaceLevelSet.fromJsonString(raw);
      _start();
      _resume();
    });
  }

  /// Прерванный шаг тропы продолжается с того же стола: ходы проигрываются заново.
  /// Хоть один невозможный ход — запись чужая, остаётся чистая партия.
  void _resume() {
    final saved = _trail?.read();
    if (saved == null || saved['level'] != _playedLevel) return;
    final moves = saved['moves'];
    if (moves is! List) return;
    var game = _game;
    final history = <PlaceGame>[];
    for (final move in moves) {
      if (move is! List || move.length != 2 || move.any((v) => v is! int)) return;
      final frames = game.place(move[0] as int, move[1] as int);
      if (frames == null) return;
      history.add(game);
      game = frames.last;
    }
    if (game.won) return;
    _shown = _game = game;
    _history.addAll(history);
    _moves.addAll([for (final move in moves) (move as List).cast<int>()]);
    _selected = _firstInHand();
  }

  void _saveTrail() {
    if (_game.won) return;
    unawaited(_trail?.save({
      'level': _playedLevel,
      'moves': [for (final move in _moves) [...move]],
    }));
  }

  void _start() {
    _attempt += 1;
    _frames?.cancel();
    _feedback.clear();
    _playedLevel = _ladder.level;
    _level = _set!.byLevel(_playedLevel);
    _shown = _game = PlaceGame.start(_level);
    _history.clear();
    _moves.clear();
    _selected = 0;
    _countedWin = false;
    _settled = false;
  }

  void _restart() {
    setState(_start);
    _saveTrail();
  }

  void _place(int slot, int cell) {
    if (_game.won || _game.lost) return;
    final frames = _game.place(slot, cell);
    if (frames == null) {
      unawaited(_feedback.show('board', null, right: false));
      return;
    }
    final before = _game;
    setState(() {
      _history.add(before);
      _moves.add([slot, cell]);
      _game = frames.last;
      // Выбранной остаётся та же рука; место опустело — первая оставшаяся.
      _selected = _game.hand[slot] != null ? slot : _firstInHand();
      _play(frames);
    });
    if (_game.done > before.done) {
      unawaited(_feedback.show('board', 'board'));
    } else {
      unawaited(AppHaptics(widget.state).hit());
    }
    if (_game.won) {
      unawaited(_finish());
    } else {
      _saveTrail();
    }
  }

  int? _firstInHand() {
    final at = _game.hand.indexWhere((i) => i != null);
    return at < 0 ? null : at;
  }

  /// Показать кадры хода. Новый ход, отмена и «Заново» их обрывают: партия уже там.
  void _play(List<PlaceGame> frames) {
    _frames?.cancel();
    if (MediaQuery.disableAnimationsOf(context) || frames.length < 2) {
      _shown = frames.last;
      return;
    }
    _shown = frames.first;
    var at = 0;
    void next() {
      _frames = gameTimeout(const Duration(milliseconds: 260), () {
        if (!mounted) return;
        setState(() => _shown = frames[++at]);
        if (at < frames.length - 1) next();
      });
    }

    next();
  }

  Future<void> _finish() async {
    final attempt = _attempt;
    final counted = await _ladder.win(stars: placeStars(_game.used, _level.reference));
    await _trail?.clear();
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _countedWin = counted;
      _settled = true;
    });
  }

  void _undo() {
    if (_history.isEmpty || _game.won) return;
    _frames?.cancel();
    _feedback.clear();
    setState(() {
      _shown = _game = _history.removeLast();
      _moves.removeLast();
      _selected = _selected ?? _firstInHand();
    });
    _saveTrail();
  }

  Future<void> _openLesson() async {
    final level = _level;
    final moves = [
      for (var i = 0; i < level.solution.length; i += 2) (level.solution[i], level.solution[i + 1]),
    ];
    // Сначала правило и цель, потом ходы. Подпись хода говорит, что он сделал:
    // куски съехались или собрался торт. Первый торт объясняет сразу оба события.
    final games = [PlaceGame.start(level), PlaceGame.start(level)];
    final steps = [
      LessonStep(text: L.t('teachCakePlacePut')),
      LessonStep(text: L.t('teachCakePlaceGoal')),
    ];
    var gatherShown = false;
    for (final (slot, cell) in moves) {
      final before = games.last;
      final frames = before.place(slot, cell)!;
      final after = frames.last;
      final gathered = frames.length > 1, cake = after.done > before.done;
      steps.add(LessonStep(
        text: !gathered
            ? null
            : [
                if (!cake || !gatherShown) L.t('teachCakePlaceGather'),
                if (cake) L.t('teachCakePlaceSix'),
              ].join(' '),
      ));
      gatherShown = gatherShown || gathered;
      games.add(after);
    }
    LessonUsed.mark();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: L.t('cakePlace'),
        steps: steps,
        board: (context, side, shown) => PlaceTable(
          game: games[shown.clamp(0, games.length - 1)],
          height: side,
          // Какую тарелку берут следующим ходом (первые два шага — правило, без хода).
          selected: shown > 0 && shown <= moves.length ? moves[shown - 1].$1 : null,
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (_set == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final won = _game.won, lost = _game.lost;
    final canUndo = _history.isNotEmpty && !won;
    return GameShell(
      title: L.t('cakePlace'),
      onLesson: _openLesson,
      hud: [
        if (!GamePreset.isPreset)
          HudItem(label: L.t('level'), value: '$_playedLevel', icon: Icons.flag_outlined, priority: HudPriority.essential),
        HudItem(
          label: L.t('cakePlaceGoal'),
          value: '${_shown.done.clamp(0, _level.goal)}/${_level.goal}',
          icon: Icons.cake_outlined,
          priority: HudPriority.essential,
          widthSample: '${_level.goal}/${_level.goal}',
        ),
        HudItem(label: L.t('cakePlaceLeft'), value: '${_game.left}', icon: Icons.inbox_outlined, priority: HudPriority.essential),
      ],
      field: (context, h) => AnswerMark(
        feedback: _feedback,
        value: 'board',
        child: PlaceTable(
          game: _shown,
          height: h,
          selected: won || lost ? null : _selected,
          onSelect: (slot) {
            if (!won && !lost) setState(() => _selected = slot);
          },
          onPlace: _place,
        ),
      ),
      auxRow: AuxBar(children: [
        AuxAction(icon: Icons.undo, label: L.t('btn_undo'), onPressed: canUndo ? _undo : null),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _restart),
      ]),
      toolbar: won
          ? LevelResult.rankedRound(
              passed: true,
              countedWin: _countedWin,
              settled: _settled,
              playedLevel: _playedLevel,
              ladder: _ladder,
              layout: GameOutcomeLayout.inline,
              score: '${L.t('cakePlaceLeft')}: ${_game.used}',
              next: _restart,
            )
          : lost
              ? LevelResult.adapt(ReportOutcomeAdapter(
                  layout: GameOutcomeLayout.inline,
                  title: L.t('cakePlaceFull'),
                  announceLoss: true,
                  moreActions: [
                    GameResultAction(onTap: _undo, icon: Icons.undo, label: L.t('btn_undo')),
                    GameResultAction(onTap: _restart, icon: Icons.refresh, label: L.t('restart')),
                  ],
                ))
              : null,
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _restart),
        if (canUndo) PauseAction(label: L.t('btn_undo'), icon: Icons.undo, onPressed: _undo),
      ],
    );
  }
}
