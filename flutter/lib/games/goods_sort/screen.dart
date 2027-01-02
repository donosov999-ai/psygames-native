import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/app_haptics.dart';
import '../../shell/daily_calendar.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/level_result.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_effect_audio.dart';
import '../../shell/audio_host.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_checkpoint.dart';
import 'board.dart';
import 'model.dart';
import 'sets.dart';
import 'solver.dart';
import 'motion.dart';
import 'feedback.dart';
import 'first_triple.dart';
import 'goal_strip.dart';
import 'challenges.dart';
import 'player_search.dart';

/// «СОРТИРОВКА ТОВАРОВ» на общем каркасе — первый экран раздела на Flutter.
///
/// 🔴 ПОЧЕМУ ЭТОТ ЭКРАН ПЕРВЫЙ. По отзывам за 45 дней у него ЧЕТЫРЕ жалобы на
/// вёрстку — больше, чем у любого другого экрана раздела: «полки мелкие,
/// непонятные», «тулбары занимают половину экрана». Причина в вебе была одна и
/// та же: доска считалась от окна, а не от места, которое осталось после шапки,
/// счётчиков и ряда кнопок. Здесь высоту поля даёт каркас числом.
///
/// ⚠️ ГЕНЕРАТОР НЕ ПЕРЕНОСИЛСЯ. Уровни розданы нынешним TS-генератором (с
/// доказательством решаемости там, где оно есть) и лежат в `assets/levels/`:
/// по файлу на каждый из шести наборов плюс каталог `goods_sets.json`.
///
/// 🔴 ВЫБОР НАБОРА ТОВАРОВ (25.09.2026, решение Дениса «перенести выбор набора
/// нативно выпадающим списком»). До этого в приложении жил ОДИН набор из шести:
/// выгрузка делалась только для «Микса», и выбор перенос потерял целиком — при
/// том, что все 44 спрайта товаров уже ехали в сборке.
///
/// ⚠️ ВЫБОР НЕ СТАЛ ЭКРАНОМ НАСТРОЙКИ ПЕРЕД ИГРОЙ. В вебе он там и живёт, и
/// именно поэтому экран настройки тянется на 1209 точек при окне 844 (замер
/// 17.09.2026, задача 473f6023). Здесь набор меняется ИЗ ПАРТИИ — значком в ряду
/// под полем: игра по-прежнему начинается сразу, а витрина открывается одним
/// нажатием и закрывается выбором.
class GoodsSortScreen extends StatefulWidget {
  const GoodsSortScreen({
    super.key,
    required this.state,
    this.feedback,
    this.reviewAction,
    this.fixedTrailBoard = false,
    this.daily = false,
    this.workshop = false,
  });

  final SharedState state;
  /// Optional, session-only comparison harness. Ordinary routes pass neither.
  final GoodsFeedbackOptions? feedback;
  final PauseAction? reviewAction;

  /// Use the same Mix board on every profile and viewport in a trail transit.
  final bool fixedTrailBoard;
  final bool daily;
  final bool workshop;

  @override
  State<GoodsSortScreen> createState() => _GoodsSortScreenState();
}

/// Сколько разбор вправе думать на нажатии. Задача 747a6ece: время разбора на
/// эмуляторе Android ≤ 1 с; остаток секунды — на сборку шагов и переход.
const Duration _lessonDeadline = Duration(milliseconds: 700);

/// Снимок партии для отмены: ход необратим по частям — каскад троек, закрытие
/// полок и приход из очереди случаются разом.
class _Snapshot {
  _Snapshot(this.board, this.obstacles, this.covered, this.frozenRow, this.frozenType, this.moves, this.score, this.move);
  final GoodsBoard board;
  final List<Obstacle?> obstacles;
  final Set<String> covered;
  final int? frozenRow;
  final int? frozenType;
  final int moves;
  final int score;

  /// Ход, сделанный ИЗ этого положения. Разбору нужно знать, каким ходом человек
  /// пришёл туда, где стоит: обратный ему решатель пробует последним.
  final GoodsMove move;
}

class _GoodsSortScreenState extends State<GoodsSortScreen>
    with WidgetsBindingObserver, AuthoredAttempt<GoodsSortScreen> {
  final _motion = GoodsMotion();
  late final _answerFeedback = AnswerFeedback(widget.state);
  late GameEffectAudio _audio;
  late final GoodsFeedbackOptions _feedback;
  GoodsAudioEngine? _activeEngine;
  Future<void> _audioSwitch = Future.value();
  int _audioRevision = 0;
  bool get _soundEnabled => _feedback.engine != GoodsAudioEngine.off &&
      appSoundOn(widget.state) && widget.state.get('${SharedState.prefix}game_sfx_enabled') != 'false';
  double get _soundVolume => ((int.tryParse(widget.state.get('${SharedState.prefix}volume') ?? '') ?? 80).clamp(0, 100) / 100) * .3;

  void _preferencesChanged() {
    _audio.volume = _soundVolume;
    if (!_soundEnabled) unawaited(_audio.stop());
  }

  void _feedbackChanged() {
    // Invalidates a pending landing before changing presentation options.
    _motion.cancel();
    if (_activeEngine != _feedback.engine) {
      _activeEngine = _feedback.engine;
      final revision = ++_audioRevision;
      unawaited(_audio.suspend(true));
      _audioSwitch = _audioSwitch.then((_) async {
        await _audio.dispose();
        if (!mounted || revision != _audioRevision) return;
        _feedback.audioError.value = null;
        _audio = GameEffectAudio(backend: _feedback.createBackend(), enabled: () => _soundEnabled,
          onError: (error) { if (mounted) _feedback.reportAudioError(error); })
          ..volume = _soundVolume;
        await _audio.suspend(_effectsHeld);
      });
    }
    if (mounted) setState(() {});
  }
  int _soundId = 0;
  bool _background = false;
  bool get _effectsHeld => _background || isGameHeld();

  void _syncEffects() {
    unawaited(_audio.suspend(_effectsHeld));
    if (_effectsHeld) _motion.cancel();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    _background = state != AppLifecycleState.resumed;
    _syncEffects();
  }
  late final VoidCallback _releaseHoldListener;
  /// Старое окно отмены последнего хода. Это не время салюта: общие эффекты
  /// стартуют после подтверждённой записи, а переходом управляет LevelResult.
  GameTimer? _commitTimer;

  void _scheduleCommit() {
    _cancelCommit();
    _commitTimer = gameTimeout(const Duration(milliseconds: 1400), () {
      if (mounted && _won) unawaited(_settleWin());
    });
  }

  void _cancelCommit() {
    _commitTimer?.cancel();
    _commitTimer = null;
  }

  GoodsChallenge? _challenge;
  late final _exercises = goodsWorkshop();
  bool _challengeUnavailable = false;
  late final _challengeProgress = GoodsChallengeProgress(widget.state);
  late final _challengeTrail = TrailCheckpoint.current(
    widget.state, host: GamePreset.str('ladderGame'),
  );
  Future<void> _challengeWrites = Future.value();
  bool _assisted = false;

  GoodsLevelSet? _set;
  late LevelLadder _ladder;

  /// Каталог наборов и выбранный набор. Ключ хранения — свой у профиля: наборы
  /// назначаются по профилю, и общий ключ подменил бы ребёнку витрину взрослого.
  GoodsSets? _sets;
  String _setKey = 'mix';
  String get _setStoreKey => goodsSetKey(widget.state);

  GoodsLevel? _level;
  GoodsBoard? _board;
  List<Obstacle?> _obstacles = [];
  Set<String> _covered = {};
  int? _frozenRow;
  int? _frozenType;

  GoodsPick? _sel;
  int _moves = 0;
  int _score = 0;
  bool _won = false;
  bool _lost = false;
  // Undo reviews a completed attempt; only an explicit new deal resets its
  // result. The shared future also serializes timer/manual submission.
  Future<bool>? _resultFuture;
  bool _recordedLoss = false;
  bool _reviewAfterLoss = false;
  bool _submitting = false;
  bool _winSettled = false;
  bool _countedWin = false;
  int _playedLevel = 1;
  bool get _owned => GamePreset.isWarmup || GamePreset.isTransit;
  bool get _undoable => _history.isNotEmpty && (!_won || _resultFuture == null || _recordedLoss);
  int _deal = 0;

  /// Сколько раз ехала полка со стрелкой: от него запускается её движение на экране.
  int _scrollTick = 0;
  final List<_Snapshot> _history = [];

  @override
  void dispose() {
    closeAuthoredAttempt();
    // Открытый таймер после ухода с экрана валит весь прогон проб молча.
    _cancelCommit();
    _releaseHoldListener();
    WidgetsBinding.instance.removeObserver(this);
    _audioRevision++;
    widget.state.writes.removeListener(_preferencesChanged);
    _feedback.removeListener(_feedbackChanged);
    if (widget.feedback == null) _feedback.dispose();
    unawaited(_audio.dispose());
    unawaited(_answerFeedback.dispose());
    _motion.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (!widget.daily && !widget.workshop) watchAuthoredAttempt(widget.state);
    _feedback = widget.feedback ?? GoodsFeedbackOptions();
    _activeEngine = _feedback.engine;
    _audio = GameEffectAudio(backend: _feedback.createBackend(), enabled: () => _soundEnabled,
      onError: (error) { if (mounted) _feedback.reportAudioError(error); })
      ..volume = _soundVolume;
    _feedback.addListener(_feedbackChanged);
    widget.state.writes.addListener(_preferencesChanged);
    if (!hasAuthoredAttempt) WidgetsBinding.instance.addObserver(this);
    _releaseHoldListener = onGameHold((_) => _syncEffects());
    _ladder = LevelLadder(
      gameId: widget.workshop ? goodsWorkshopId
          : widget.daily ? 'goods_sort_daily' : 'goods_sort',
      store: SharedLevelStore(widget.state),
      maxLevel: widget.workshop ? goodsWorkshopLength : widget.daily ? 1 : 999,
    );
    _boot();
  }

  bool get _fixedTrailBoard => widget.fixedTrailBoard && GamePreset.isTransit;

  Future<void> _boot() async {
    if (widget.daily) {
      await _ladder.load();
      final savedDay = _challengeTrail?.read()?['date'];
      final selectedDay = DateTime.tryParse(
        savedDay is String ? savedDay : GamePreset.params['goodsDay'] ?? '',
      );
      try {
        final challenge = (await GoodsDailyBank.load()).on(selectedDay ?? currentPuzzleDay());
        if (!mounted) return;
        if (challenge == null) {
          setState(() => _challengeUnavailable = true);
          return;
        }
        setState(() => _openChallenge(challenge));
      } catch (_) {
        if (mounted) setState(() => _challengeUnavailable = true);
      }
      return;
    }
    if (widget.workshop) {
      await _ladder.load();
      if (mounted) {
        setState(() => _openChallenge(_exercises[_ladder.level - 1]));
      }
      return;
    }
    final sets = await GoodsSets.load();
    await _ladder.load();
    /*
     * 🔴 НАБОР БЕРЁТСЯ В ТРИ ШАГА, И ПОРЯДОК ВАЖЕН.
     * 1. Что человек выбрал сам — если этот набор ему уже открыт.
     * 2. Иначе набор его ПРОФИЛЯ (таблица из веба), если открыт.
     * 3. Иначе самый широкий «Микс»: он открыт с первого уровня по построению.
     * Открытость считается по ПОТОЛКУ (`best`), а не по текущему уровню:
     * переигровка лёгкого уровня не имеет права отбирать заработанное выше.
     */
    final chosen = widget.state.get(_setStoreKey);
    final key = _fixedTrailBoard
        ? 'mix'
        : (chosen != null && sets.available(chosen, _ladder.best))
            ? chosen
            : sets.defaultFor(widget.state.activeProfile, _ladder.best);
    final raw = await (_fixedTrailBoard ? loadGoodsTrailData() : loadGoodsLevelData(sets.byKey(key)));
    /*
     * 🔴 РАЗДАЧА БЕРЁТСЯ ПО ШИРИНЕ ЭКРАНА, А НЕ ОДНА НА ВСЕХ. На телефоне сетка
     * узкая (3 колонки, больше рядов — «вниз экран тянется, вбок нет»), и от неё
     * зависит не только рисунок: другая маска → другое число ниш → другая доска
     * и другая цель. Первая выгрузка ушла широкой, и телефон получил бы уровни,
     * которых в игре нет. Порог тот же, что в вебе: 560.
     */
    if (!mounted) return;
    final set = GoodsLevelSet.fromJsonString(
      raw,
      width: _fixedTrailBoard ? 390 : MediaQuery.of(context).size.width,
    );
    setState(() {
      _sets = sets;
      _setKey = key;
      _set = set;
      _start(set.byLevel(_ladder.level));
      _restoreAttempt();
    });
  }


  void _showChallengeError(String message) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(message)));
  }

  /// ВИТРИНА НАБОРОВ — лист снизу, а не экран перед игрой.
  ///
  /// ⚠️ ЗАПЕРТЫЕ НАБОРЫ ПОКАЗЫВАЮТСЯ, А НЕ СКРЫВАЮТСЯ, и подписаны уровнем, с
  /// которого откроются: «с 18-го уровня» — это причина играть дальше, а пустое
  /// место в списке не говорит ничего. Так же сделано в вебе.
  Future<void> _pickSet() async {
    final sets = _sets;
    if (sets == null) return;
    final reached = _ladder.best;
    /*
     * 🔴 ВСЕ ШЕСТЬ СТРОК ОБЯЗАНЫ БЫТЬ ВИДНЫ БЕЗ ПРОКРУТКИ.
     *
     * 📍 ЗАМЕР 25.09.2026: у листа по умолчанию потолок — половина экрана (422
     * точки на 390×844), шесть строк `ListTile` с подписями «с N-го уровня»
     * занимали больше, и ШЕСТАЯ («Зверята») уезжала за край. Поймала проба,
     * печатавшая содержимое витрины: «Микс | Еда | Напитки | Игрушки |
     * Молочное» — пяти хватило, шестой не было. Прокрутить лист человек мог, но
     * последний набор — самый дальний по лестнице, то есть ровно тот, за которым
     * в витрину и заходят.
     *
     * `isScrollControlled` снимает потолок половины экрана, `dense` сжимает
     * строку с 72 до 56 точек — шесть строк с заголовком встают в 376 точек.
     */
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(L.t('goodsSetsLabel'), style: Theme.of(context).textTheme.titleMedium),
            ),
            for (final s in sets.sets)
              _SetRow(
                set: s,
                sets: sets,
                current: s.key == _setKey,
                open: sets.available(s.key, reached, granted: _setKey),
                onPick: () => Navigator.of(context).pop(s.key),
              ),
          ],
        ),
      ),
    );
    if (chosen != null) await _switchSet(chosen);
  }

  /// Смена набора из партии: лестницы наборов параллельны, поэтому номер уровня
  /// сохраняется, а партия начинается заново — доска у другого набора другая.
  Future<void> _switchSet(String key) async {
    final sets = _sets;
    if (sets == null || key == _setKey) return;
    _cancelCommit();
    _motion.cancel();
    unawaited(_audio.stop());
    final raw = await loadGoodsLevelData(sets.byKey(key));
    if (!mounted) return;
    final set = GoodsLevelSet.fromJsonString(raw, width: MediaQuery.of(context).size.width);
    await widget.state.set(_setStoreKey, key);
    if (!mounted) return;
    setState(() {
      _setKey = key;
      _set = set;
      _start(set.byLevel(_ladder.level));
    });
  }

  void _start(GoodsLevel level) {
    _motion.cancel();
    _answerFeedback.clear();
    _audio.reset();
    LessonUsed.reset();
    _cancelCommit();
    _deal += 1;
    _resultFuture = null;
    _recordedLoss = false;
    _reviewAfterLoss = false;
    _submitting = false;
    _winSettled = false;
    _countedWin = false;
    _playedLevel = _challenge == null ? _ladder.level : level.level;
    _assisted = false;
    _level = level;
    _board = level.freshBoard();
    _obstacles = [...level.obstacles];
    _covered = {...level.covered};
    _frozenRow = level.frozenRow;
    _frozenType = level.frozenType;
    _sel = null;
    _moves = 0;
    _score = 0;
    _won = false;
    _lost = false;
    _history.clear();
  }

  Map<String, Object?> _encodeGoods(_Snapshot s) {
    final board = s.board;
    return {
      'cells': board.cells, 'caps': board.caps, 'jokers': ?board.jokers,
      'ids': ?board.ids, 'col': ?board.col, 'back': ?board.back,
      'queue': [for (final q in board.queue) {'cell': q.cell, 'cap': q.cap, 'joker': q.joker}],
      'obstacles': [
        for (final o in s.obstacles)
          o == null ? null : {'kind': o.kind, 'movesLeft': o.movesLeft},
      ],
      'covered': s.covered.toList(), 'row': ?s.frozenRow, 'type': ?s.frozenType,
      if (board.stuck.isNotEmpty) 'stuck': board.stuck.toList(),
      'moves': s.moves, 'score': s.score, 'from': s.move.from, 'to': s.move.to,
    };
  }

  _Snapshot _decodeGoods(Object? raw) {
    final v = raw as Map;
    List<List<int>> rows(Object? list) => (list as List)
        .map((r) => (r as List).cast<int>()).toList();
    final board = GoodsBoard(
      cells: rows(v['cells']), caps: (v['caps'] as List).cast<int>(),
      jokers: (v['jokers'] as List?)?.cast<bool>(),
      ids: (v['ids'] as List?)?.cast<int>(), col: (v['col'] as List?)?.cast<int>(),
      back: v['back'] == null ? null : rows(v['back']),
      stuck: (v['stuck'] as List? ?? const []).cast<int>().toSet(),
      queue: [
        for (final q in v['queue'] as List)
          Shelf.fromJson((q as Map).cast<String, dynamic>()),
      ],
    );
    final obstacles = (v['obstacles'] as List).map(Obstacle.fromJson).toList();
    final moves = v['moves'] as int, score = v['score'] as int;
    if (moves < 0 || score < 0 || obstacles.length != board.cells.length ||
        board.cells.indexed.any((e) => e.$2.length > board.caps[e.$1])) {
      throw const FormatException('Invalid Goods checkpoint');
    }
    return _Snapshot(board, obstacles, (v['covered'] as List).cast<String>().toSet(),
        v['row'] as int?, v['type'] as int?, moves, score,
        (from: v['from'] as int, to: v['to'] as int));
  }

  @override
  Map<String, Object?>? authoredSnapshot() => _board == null || _won || _lost ||
      _resultFuture != null ? null : {
    'board': _encodeGoods(_Snapshot(_board!, _obstacles, _covered,
        _frozenRow, _frozenType, _moves, _score, (from: 0, to: 0))),
    'history': _history.map(_encodeGoods).toList(),
  };

  void _restoreAttempt() {
    final challenge = _challenge;
    final saved = challenge == null
        ? savedAuthoredAttempt
        : _owned ? _challengeTrail?.read()
        : _challengeProgress.draft(challenge).peek();
    if (saved == null) return;
    if (_owned && challenge != null && saved['id'] != challenge.id) return;
    try {
      final s = _decodeGoods(saved['board']);
      final history = (saved['history'] as List).map(_decodeGoods).toList();
      if (history.length != s.moves) return;
      _board = s.board;
      _obstacles = s.obstacles;
      _covered = s.covered;
      _frozenRow = s.frozenRow;
      _frozenType = s.frozenType;
      _moves = s.moves;
      _score = s.score;
      _history.addAll(history);
      if (challenge != null) {
        _assisted = saved['assisted'] == true;
        if (_assisted) LessonUsed.mark();
        _won = _play.won;
        if (_won) _scheduleCommit();
      }
    } on Object {
      if (challenge != null) {
        unawaited(_writeChallenge(() => _clearChallengeDraft(challenge)));
      } else {
        clearAuthoredAttempt();
      }
    }
  }

  Future<void> _writeChallenge(Future<void> Function() change) {
    final pending = _challengeWrites.then((_) => change());
    _challengeWrites = pending.catchError((Object error) {
      debugPrint('Goods challenge write: $error');
      if (mounted) _showChallengeError(L.t('goodsChallengeSaveError'));
    });
    return pending;
  }

  void _saveAttempt() {
    final challenge = _challenge;
    if (challenge == null) {
      saveAuthoredAttempt();
      return;
    }
    if (_board == null || _lost || _resultFuture != null) return;
    final draft = _challengeProgress.draft(challenge);
    final snapshot = {
      'board': _encodeGoods(_Snapshot(_board!, _obstacles, _covered,
          _frozenRow, _frozenType, _moves, _score, (from: 0, to: 0))),
      'history': _history.map(_encodeGoods).toList(),
      'assisted': _assisted,
      'id': challenge.id,
      if (challenge.day case final day?) 'date': day.toIso8601String(),
    };
    unawaited(_writeChallenge(() async {
      if (_owned) {
        await _challengeTrail?.save(snapshot);
      } else {
        await draft.save(snapshot);
      }
    }).catchError((Object _) {}));
  }

  Future<void> _clearChallengeDraft(GoodsChallenge challenge) async {
    if (_owned) {
      await _challengeTrail?.clear();
    } else {
      await _challengeProgress.draft(challenge).clear();
    }
  }

  void _openChallenge(GoodsChallenge challenge) {
    _challenge = challenge;
    _start(challenge.level);
    _restoreAttempt();
  }

  void _restart() {
    if (_challenge case final challenge?) {
      unawaited(_writeChallenge(() => _clearChallengeDraft(challenge)).catchError((Object _) {}));
    } else {
      _ladder.restoreAttemptLevel(_playedLevel);
    }
    setState(() => _start(_level!));
  }

  Future<void> _settleWin() async {
    if (!_won || _submitting || _winSettled || _recordedLoss) return;
    setState(() => _submitting = true);
    _cancelCommit();
    _motion.cancel();
    unawaited(_audio.stop());
    final deal = _deal;
    try {
      final counted = await _recordResult(true);
      if (!mounted || deal != _deal || !_won) return;
      if (counted && !_owned && !_effectsHeld && !_assisted) {
        // Keep one victory cue on the same audio engine as the moves when
        // that engine is configured. Ordinary builds can use the common cue.
        final ownAudio = widget.feedback != null ||
            _feedback.engine != GoodsAudioEngine.off;
        if (ownAudio) _audio.emit(GameSound.victory, 'win:$deal');
        _answerFeedback.victory(
          sound: !ownAudio &&
              widget.state.get('${SharedState.prefix}game_sfx_enabled') != 'false',
          haptics: widget.feedback?.haptics ?? true,
        );
      }
      setState(() {
        _winSettled = true;
        _countedWin = counted;
      });
    } catch (_) {
      if (_challenge == null) rethrow;
      if (mounted && deal == _deal) _resultFuture = null;
    } finally {
      if (mounted && deal == _deal) setState(() => _submitting = false);
    }
  }

  void _continue() {
    if (!_countedWin) {
      _restart();
    } else if (widget.workshop) {
      if (_playedLevel == goodsWorkshopLength) {
        Navigator.of(context).pop();
      } else {
        setState(() => _openChallenge(_exercises[_ladder.level - 1]));
      }
    } else {
      setState(() => _start(_set!.byLevel(_ladder.level)));
    }
  }

  Future<bool> _recordResult(bool passed) {
    final recorded = _resultFuture;
    if (recorded != null) return recorded;
    clearAuthoredAttempt();
    _recordedLoss = !passed;
    if (_challenge case final challenge?) {
      final assisted = _assisted;
      final moves = _moves;
      var counted = passed;
      return _resultFuture = _writeChallenge(() async {
        if (widget.workshop || _owned) {
          if (passed) {
            counted = await _ladder.win(
              score: _score,
              stars: starsForMoves(moves, _level!.reference),
            );
          } else {
            await _ladder.fail(score: _score, advance: false);
          }
        } else if (passed) {
          await _challengeProgress.win(challenge, moves, assisted: assisted);
        }
        await _clearChallengeDraft(challenge);
      }).then((_) => counted);
    }
    final level = _level!;
    final details = <String, Object?>{'moves': _moves, 'moveLimit': level.moveLimit};
    // The warm-up's mode/difficulty labels remain owned by LevelLadder;
    // ordinary history identifies the actual set and played level.
    final mode = GamePreset.isPreset ? null : _setKey;
    final difficulty = GamePreset.isPreset ? null : '${level.level}';
    return _resultFuture = passed
        ? _ladder.win(
            score: _score,
            stars: starsForMoves(_moves, level.reference),
            mode: mode,
            difficulty: difficulty,
            details: details,
          )
        : _ladder.fail(score: _score, mode: mode, difficulty: difficulty, details: details).then((_) => false);
  }

  /// Можно ли трогать нишу. ОДНА проверка и на «взять отсюда», и на «положить сюда»:
  /// поставь запрет на одну сторону — препятствие станет полупрозрачным.
  ///
  /// 🔴 ПРАВИЛО ЛЕЖИТ В `GoodsPlay`, А НЕ ЗДЕСЬ. Пока оно было написано на
  /// экране, правды о доступности ниши было две: у экрана полная, у решателя и
  /// разбора — никакой, и разбор прокладывал путь сквозь запертую нишу. Одна
  /// дверь на всех — единственное, что не даёт им разойтись снова.
  bool _usable(int i) {
    if (_board == null || _level == null) return false;
    return _play.usable(i);
  }

  /// Ляжет ли взятое в нишу.
  ///
  /// ⚠️ ПРОВЕРЯЕТСЯ ТИП ВЗЯТОГО ТОВАРА, А НЕ ВЕРХНЕГО В НИШЕ. В вебе здесь
  /// расхождение: `canPlaceInto` смотрит на верхний товар (`src[src.length-1]`), а
  /// `moveItem` переносит тот, по которому ткнули. На строгой укладке (с L30) это
  /// пускает товар в нишу, куда он по правилу не ложится. Перенесено честно.
  bool _canDrop(GoodsPick pick, int to) {
    if (pick.cell == to) return false;
    if (!_usable(pick.cell) || !_usable(to)) return false;
    return _board!.canPlace(to, pick.type, _level!.strict);
  }

  void _pick(GoodsPick p) {
    if (_won || _lost || _motion.busy || _effectsHeld) return;
    if (!_usable(p.cell)) return;
    if (_board!.isStuck(p.cell, p.index)) {
      // Липкий товар не берётся, но К НЕМУ несут: с товаром в руке касание — это «положить сюда».
      if (_sel != null && _sel!.cell != p.cell) {
        _tapNiche(p.cell);
      } else {
        unawaited(_answerFeedback.show('board', null, right: false));
      }
      return;
    }
    setState(() {
      if (_sel != null && _sel!.cell == p.cell && _sel!.index == p.index) {
        _sel = null;   // повторный тык по тому же товару — отмена выбора
      } else if (_sel != null && _sel!.cell != p.cell && _canDrop(_sel!, p.cell)) {
        final from = _sel!;
        _sel = null;
        _move(from, p.cell);
      } else {
        _sel = p;
        _audio.emit(GameSound.selection, 'select:${++_soundId}');
      }
    });
  }

  void _tapNiche(int i) {
    if (_won || _lost || _motion.busy || _effectsHeld) return;
    final sel = _sel;
    if (sel == null) return;
    setState(() {
      _sel = null;
      if (sel.cell != i) _move(sel, i);
    });
  }

  /// Ход: взятый товар уезжает в нишу, ядро разбирает тройки, препятствия стареют.
  void _move(GoodsPick pick, int to) {
    if (_won || _lost || _submitting || _motion.busy || _effectsHeld) return;
    if (!_canDrop(pick, to)) {
      unawaited(_answerFeedback.show('board', null, right: false));
      return;
    }
    final board = _board!;
    final level = _level!;

    // 🔴 ХОД ДЕЛАЕТ `GoodsPlay`, А НЕ ЭКРАН. Здесь раньше лежала вторая копия
    // правил: перенос товара, старение замков, снятие заслона тройкой по
    // соседству и оттепель примёрзшего ряда. Решатель этих правил не знал, и
    // разбор показывал ходы, которых игра не приняла бы. Теперь дверь одна.
    final report = CollapseReport();
    final played = _play.move(pick.cell, pick.index, to, report);
    if (played == null) return;
    final soundToken = 'move:${++_soundId}';
    _audio.emit(GameSound.transfer, soundToken);
    final deal = _deal;
    void landed() {
      if (!mounted || deal != _deal || _effectsHeld) return;
      _audio.emit(GameSound.landing, soundToken);
      final collected = report.clearedTypes.isNotEmpty;
      if (collected) _audio.emit(GameSound.group, soundToken);
      if (GamePreset.isPreset) return;
      // Галочка и звук «верно» — только за собранную тройку: «ход разрешён» ещё
      // не «ход верный». Обычный ход подтверждает лёгкий щелчок вибрации.
      unawaited(collected ? _answerFeedback.show('board', 'board') : AppHaptics(widget.state).hit());
    }
    final arrived = report.shift[to] ?? to;
    final animated = _motion.begin(pick.cell, pick.index, pick.type, to,
      onLand: landed,
      hide: !report.clearedTypes.contains(pick.type) &&
          played.board.cells[arrived].isNotEmpty && played.board.cells[arrived].last == pick.type
          ? '$arrived:${played.board.cells[arrived].length - 1}' : null);
    final after = played.board;

    // ⚠️ СНИМОК ДЛЯ ОТМЕНЫ — ПОСЛЕ проверки хода, а не до неё: иначе отказанный
    // ход всё равно клал бы в историю лишний шаг, и «Отменить» откатывало бы
    // пустоту.
    _history.add(_Snapshot(
      board.copyWith(),
      [..._obstacles],
      {..._covered},
      _frozenRow,
      _frozenType,
      _moves,
      _score,
      (from: pick.cell, to: to),
    ));

    _moves += 1;
    _score += scoreForClears(report.clearedTypes.length);

    /*
     * Накрытые товары: сперва ключи едут вместе с содержимым ниши (позиции
     * съезжают после изъятия), потом открывается всё, перед чем никого не
     * осталось. Обе функции ПЕРЕНЕСЕНЫ из живого TS и сверены эталонами —
     * самодельная версия этих двух правил тут уже стояла и путала их в одно.
     */
    _covered = revealUncovered(
      [
        for (final k in shiftCoveredAfterTake(_covered, pick.cell, pick.index))
          // Полка со стрелкой увозит скрытый товар вместе с его нишей.
          if (report.shift[int.parse(k.split(':').first)] case final int seat)
            '$seat:${k.split(':').last}'
          else
            k,
      ],
      after.cells,
    ).toSet();

    if (report.shift.isNotEmpty) _scrollTick += 1;
    _obstacles = played.obstacles;
    _frozenRow = played.frozenRow;
    _frozenType = played.frozenType;
    _board = after;

    if (levelWon(after.cells, level.goal, queueLength: after.queue.length, back: after.back)) {
      _won = true;
      if (!_recordedLoss) _scheduleCommit();
    } else if (movesExhausted(_moves, level.moveLimit, after.cells, level.goal)) {
      _lost = true;
      // A failed warm-up/transit step is still completed. Keeping it only in
      // the toolbar left the host waiting forever and retry erased history.
      final loss = _recordResult(false);
      unawaited(_challenge == null ? loss : loss.catchError((Object _) => false));
    }
    if (!animated) landed();
    _saveAttempt();
  }

  // ⚠️ СОСЕДИ НИШИ ПЕРЕЕХАЛИ В `GoodsPlay.neighbours`: по ним снимается заслон,
  // а значит их обязан знать и решатель. Копия на экране была бы вторым местом,
  // где чинить сетку с дырами.

  void _undo() {
    if (!_undoable) return;
    _motion.cancel();
    unawaited(_audio.stop());
    _cancelCommit();
    final s = _history.removeLast();
    setState(() {
      _board = s.board;
      _obstacles = s.obstacles;
      _covered = s.covered;
      _frozenRow = s.frozenRow;
      _frozenType = s.frozenType;
      _moves = s.moves;
      _score = s.score;
      _sel = null;
      _won = false;
      _lost = false;
      _reviewAfterLoss = _recordedLoss;
    });
    _saveAttempt();
  }

  Widget? _outcome() {
    if (!_won && !_lost && !_reviewAfterLoss) return null;
    final score = '${L.t('hud_moves')}: $_moves · ${L.t('score')}: $_score';
    const layout = GameOutcomeLayout.inline;
    if (_reviewAfterLoss) {
      return LevelResult.adapt(ReportOutcomeAdapter(
        layout: layout,
        title: L.t('puzzleLossReview'),
        score: score,
        action: _won || _lost ? GameResultAction(
                onTap: _restart,
                icon: Icons.replay,
                label: _lost ? L.t('outOfMovesRetry') : L.t('retry'),
              ) : null,
      ));
    }
    if (_won && !_winSettled) {
      return LevelResult.pendingBoard(
        score: score,
        showAction: !_owned,
        confirmKey: const Key('goods-confirm-win'),
        confirm: _submitting ? null : () => unawaited(_settleWin()),
      );
    }
    if (_challenge case final challenge? when challenge.daily) {
      final result = _challengeProgress.read(challenge);
      return LevelResult.adapt(ReportOutcomeAdapter(
        layout: layout,
        hideWhenCovered: true,
        goalMet: _won,
        announceLoss: !_won,
        keepReviewControls: _undoable,
        title: _won ? L.t('goodsChallengeComplete') : L.t('outOfMovesRetry'),
        details: _won && challenge.skill != null ? Text(goodsSkillTip(challenge.skill!)) : null,
        score: score,
        awardStars: _won ? starsForMoves(_moves, _level!.reference) : null,
        stats: [
          if (result.best case final moves?)
            GameResultStat(label: L.t('personalBest'), value: '$moves', icon: Icons.timer_outlined),
          if (result.solo case final moves?)
            GameResultStat(label: L.t('goodsUnaided'), value: '$moves', icon: Icons.verified_outlined),
        ],
        action: GameResultAction(label: L.t('retry'), icon: Icons.replay, onTap: _restart),
        exit: GameResultAction(
          label: L.t('back'),
          icon: Icons.arrow_back,
          onTap: () => Navigator.of(context).pop(),
        ),
      ));
    }
    return LevelResult.rankedRound(
      layout: layout,
      passed: _won,
      countedWin: _countedWin,
      playedLevel: _playedLevel,
      ladder: _ladder,
      celebrate: widget.feedback?.rewards ?? true,
      keepReviewControls: _undoable,
      score: score,
      next: _won ? _continue : _restart,
      details: widget.workshop && _challenge != null
          ? Text(goodsSkillTip(_challenge!.skill!))
          : null,
      nextLabel: _won
          ? (_countedWin
              ? (widget.workshop && _playedLevel == goodsWorkshopLength ? L.t('back') : null)
              : L.t('retry'))
          : L.t('outOfMovesRetry'),
    );
  }

  String _goalText(GoodsLevel level) {
    switch (level.goal.kind) {
      case 'pick':
        return L.t('goalShortPick');
      case 'free':
        return L.t('goalShortFree');
      case 'moves':
        return L.t('goalShortMoves');
      default:
        return L.t('goalShortAll');
    }
  }

  /// 🔴 РАЗБОР ТОВАРОВ: ПУТЬ РЕШАТЕЛЯ ДО КОНЦА, С ПРИЧИНОЙ НА КАЖДОМ ШАГЕ.
  ///
  /// Прежняя редакция показывала ПРАВИЛО И ОДИН ХОД, и отказ от полного пути был
  /// записан так: «перебор у товаров стоит секунды, гонять его на телефоне ради
  /// ролика нельзя». Замер 24.09.2026 это опроверг: перенесённый решатель
  /// (`solver.dart`) проходит уровни 1–30 целиком, 810 ходов в путях, и самый
  /// тяжёлый случай — L21, где решения НЕТ вовсе, — упирается в бюджет за 160 мс.
  /// Цифра «секунды» была взята из веб-замера на предельном бюджете 120 000, а не
  /// из рабочего 20 000.
  ///
  /// ⚠️ ПУТЬ НАХОДИТСЯ НЕ ВСЕГДА, И ЭТО НЕ ВСЕГДА ВИНА ПЕРЕБОРА. Девять уровней
  /// узкой лестницы из шестидесяти двух НЕВЫИГРЫВАЕМЫ по арифметике: на доске
  /// лежит вид, которого не кратно трём, а тройка — это три ОДИНАКОВЫХ товара.
  /// Там разбор честно возвращается к правилу вместо выдуманного решения
  /// (замер и список — `test/goods_solver_test.dart`).
  ///
  /// Заголовок один на экран и на разбор: вторая строка — второй долг подписей.
  String get _title => _challenge?.modeName ?? L.t('goodsSort');

  /// Положение партии целиком — доска ПЛЮС препятствия и примёрзший ряд. Именно
  /// его видит решатель, иначе он проложил бы путь сквозь запертую нишу.
  GoodsPlay get _play => GoodsPlay(
        level: _level!,
        board: _board!,
        obstacles: _obstacles,
        frozenRow: _frozenRow,
        frozenType: _frozenType,
      );

  /// ЗАЧЕМ ЭТОТ ХОД. Причина берётся ЗАМЕРОМ доски до и после, а не положением
  /// шага в пути: «третий такой же» и «освободили нишу» — разные уроки, и
  /// раздать их по счётчику значило бы называть ход наугад.
  ///
  /// 🔴 СЛОВАРЬ ЗОВЁТСЯ ЗДЕСЬ, ЛИТЕРАЛОМ, А КЛЮЧ НЕ УЕЗЖАЕТ В `techniqueKey`.
  /// Причина не в красоте: словарь нативных экранов СОБИРАЕТСЯ вырезкой из
  /// веб-словаря по вхождениям `L.t('…')`/`L.f('…')` в исходнике
  /// (`tools/embed-l10n.mjs`). Ключ, отданный полем шага или собранный
  /// переменной, в вырезку не попадает — а `L.t` на промахе возвращает САМ КЛЮЧ
  /// и ничего не ломает. Замер 24.09.2026: из пяти новых ключей разбора в
  /// словарь попал ровно один — тот, что зовётся через `L.t`; остальные четыре
  /// человек увидел бы как «teachGoodsWhyTriple» вместо объяснения.
  String _why(GoodsPlay before, GoodsMove m, GoodsPlay after, {int? index}) {
    int goods(GoodsPlay p) => p.board.cells.fold<int>(0, (n, c) => n + c.length);
    if (goods(after) < goods(before)) return L.t('teachGoodsWhyTriple');
    // По доске ДО хода: полка со стрелкой после него уже подвезла на это место другое.
    if (before.board.cells[m.from].length == 1 && (before.board.back?[m.from] ?? const []).isEmpty) return L.t('teachGoodsWhyFree');
    // «К своему виду» — только когда сверху и правда свой: на мягком уровне и на
    // джокере путь кладёт товар и на чужой (запасной перебор, 07.10.2026).
    final dst = before.board.cells[m.to];
    final src = before.board.cells[m.from];
    if (dst.isNotEmpty && dst.last == src[index ?? src.length - 1]) return L.t('teachGoodsWhyStack');
    return L.t('teachGoodsWhyRoom');
  }

  Future<void> _openLesson() async {
    final level = _level;
    if (level == null || _board == null) return;
    final start = _play;
    if (_challenge != null && !_won && !_lost) {
      _assisted = true;
      _saveAttempt();
    }
    // 🔴 ПРОЙДЕННОЕ — РЕШАТЕЛЮ (задача 978b07b4). Без истории перебор начинает с
    // чистого листа, и второй разбор подряд открывался откатом хода, который
    // показал первый: человек сделал шаг — разбор велит вернуть, вернул — велит
    // снова. Почему так и что меряно — в шапке `solveStrict`.
    final solve = _challenge == null ? solveStrict(
      start,
      behind: [
        for (final s in _history)
          GoodsPlay(level: level, board: s.board, obstacles: s.obstacles, frozenRow: s.frozenRow),
      ],
      lastMove: _history.isEmpty ? null : _history.last.move,
      // Человек ждёт разбора на нажатии: дольше — показываем правило, а не
      // зависаем (задача 747a6ece, замер — в шапке `solveStrict`).
      deadline: _lessonDeadline,
    ) : null;

    // Первый шаг — само правило: без него путь выглядит набором перекладываний.
    final steps = <LessonStep>[
      LessonStep(text: L.t('teachGoodsTriple'), payload: start),
    ];
    if (_challenge case final challenge?) {
      if (challenge.skill case final skill?) {
        steps.first = LessonStep(text: goodsSkillTip(skill), payload: start);
      }
      final path = searchGoodsPlayerMoves(
        start,
        maxMoves: level.moveLimit > 0 ? (level.moveLimit - _moves).clamp(0, 16) : 16,
        nodeBudget: 20000,
        deadline: const Duration(milliseconds: 350),
      ).path;
      var play = start;
      for (final move in path) {
        final next = play.move(move.from, move.index, move.to);
        if (next == null) break;
        steps.add(LessonStep(text: _why(play, (from: move.from, to: move.to), next, index: move.index), payload: next));
        play = next;
      }
    } else if (solve?.solvable == true) {
      var play = start;
      for (final m in solve!.path) {
        final next = play.moveTopOf(m.from, m.to);
        // Договор нарушен — короткий разбор честнее ложного.
        if (next == null) break;
        steps.add(LessonStep(text: _why(play, m, next), payload: next));
        play = next;
      }
    } else {
      steps
        ..add(LessonStep(text: L.t('teachGoodsNoPath'), payload: start))
        ..add(LessonStep(text: L.t('teachGoodsFree'), payload: start))
        ..add(LessonStep(text: L.t('teachGoodsCap'), payload: start));
    }

    if (!mounted) return;
    LessonUsed.mark();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: _title,
        steps: steps,
        board: (context, side, shown) {
          final at = steps[shown.clamp(0, steps.length - 1)].payload! as GoodsPlay;
          return GoodsField(
            level: level,
            board: at.board,
            fieldHeight: side,
            shelf: shelfForProfile(widget.state.activeProfile),
            // Препятствия и оттепель берутся ИЗ ШАГА, а не с экрана: замок по
            // ходу разбора стареет, заслон снимается тройкой, и доска, на которой
            // они застыли, показывала бы ход в нишу, закрытую только на картинке.
            obstacles: at.obstacles,
            covered: const {},
            frozenRow: at.frozenRow,
            selection: null,
            canDrop: (_, _) => false,
            onPickItem: (_) {},
            onTapNiche: (_) {},
            onDrop: (_, _) {},
          );
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    _motion.enabled = _feedback.motion && !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context) && !_effectsHeld;
    if (!_motion.enabled && _motion.busy) {
      // System Reduce Motion can change while a flight is in progress.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_motion.enabled) _motion.cancel();
      });
    }
    final level = _level;
    final board = _board;
    if (_challengeUnavailable) {
      return GameShell(
        title: L.t('goodsDailyOrder'),
        allowPause: false,
        field: (_, _) => Center(child: Text(L.t('goodsModesUnavailable'))),
      );
    }
    if (level == null || board == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final left = typesLeft(board);
    final progress = goalProgress(board.cells, level.goal, left: left);
    // Keep the sample separate from the real round and from preset launches.
    final challenge = _challenge;
    final showStarter = challenge == null && _playedLevel == 1 && _ladder.best == 1 &&
        !GamePreset.isWarmup && !GamePreset.isTransit;
    return GameShell(
      // Правило уровня объявляет каркас — в спокойный момент, не поверх партии (задача e371fd3a).
      levelRule: challenge == null
          ? LevelRuleSpot(gameId: 'goods_sort', level: _playedLevel, state: widget.state, calm: _moves == 0)
          : null,
      title: _title,
      onLesson: _board == null ? null : _openLesson,
      hud: [
        // Счётчик уровня при шаге зарядки скрыт: шаг лестницу не двигает
        // (правило каркаса), и число рядом с партией читалось бы как обещание
        // её засчитать. Так же сделано в вебе — `goods-sort.tsx:2994` и родня.
        if (!widget.daily && !GamePreset.isPreset)
          HudItem(label: L.t('level'), value: '$_playedLevel', icon: Icons.flag_outlined),
        HudItem(
          label: L.t('hud_moves'),
          value: level.moveLimit > 0 ? '$_moves/${level.moveLimit}' : '$_moves',
          icon: Icons.swap_horiz,
        ),
        if (progress != null)
          HudItem(label: L.t('goalLabel'), value: '${progress.done}/${progress.total}', icon: Icons.task_alt),
        HudItem(label: L.t('score'), value: '$_score', icon: Icons.star_outline),
      ],
      field: (context, h) {
        Widget field(double height) => AnswerMark(
          feedback: _answerFeedback,
          value: 'board',
          child: GoodsField(
            motion: _motion,
            scrollTick: _scrollTick,
            level: level,
            board: board,
            fieldHeight: height,
            // Шкаф берёт стиль у ПРОФИЛЯ, как в вебе. Зашитая берёза показывала бы
            // `nzt48` берёзу вместо ореха — и веб с приложением разошлись бы молча.
            shelf: shelfForProfile(widget.state.activeProfile),
            obstacles: _obstacles,
            covered: _covered,
            frozenRow: _frozenRow,
            selection: _sel,
            canDrop: _canDrop,
            onPickItem: _pick,
            onTapNiche: _tapNiche,
            onDrop: (pick, to) => setState(() {
              _sel = null;
              _move(pick, to);
            }),
          ),
        );
        return Column(
          children: [
            GoodsGoalStrip(goal: level.goal, text: _goalText(level), left: left),
            if (challenge != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: Text(challenge.title,
                    style: Theme.of(context).textTheme.titleSmall),
              ),
            if (showStarter) TextButton.icon(
              key: const Key('goods-first-triple'),
              icon: const Icon(Icons.play_circle_outline),
              label: Text(L.t('sudokuPracticeExample')),
              onPressed: _won || _lost || _motion.busy
                  ? null
                  : () => showDialog<void>(
                        context: context,
                        builder: (_) => GoodsFirstTriple(
                          firstLevel: level,
                          shelf: shelfForProfile(widget.state.activeProfile),
                        ),
                      ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (_, box) => field(box.maxHeight),
              ),
            ),
          ],
        );
      },
      auxRow: AuxBar(children: [
        AuxAction(icon: Icons.undo, label: L.t('btn_undo'), onPressed: _undoable ? _undo : null),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _restart),
        // Витрина наборов — одним нажатием ИЗ ПАРТИИ, а не экраном перед игрой.
        if (challenge == null && !_fixedTrailBoard) AuxAction(
          key: const Key('goods-set-pick'),
          icon: Icons.shopping_basket_outlined,
          label: '${L.t('goodsSetsLabel')}: ${goodsSetTitle(_setKey, _sets)}',
          onPressed: _sets == null ? null : _pickSet,
        ),
      ]),
      toolbar: _outcome(),
      pauseActions: [
        if (widget.reviewAction != null) widget.reviewAction!,
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _restart),
        if (_undoable) PauseAction(label: L.t('btn_undo'), icon: Icons.undo, onPressed: _undo),
      ],
    );
  }
}

/// Строка набора в витрине: название, сколько видов, шесть картинок и замок.
class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.set,
    required this.sets,
    required this.current,
    required this.open,
    required this.onPick,
  });

  final GoodsSet set;
  final GoodsSets? sets;
  final bool current;
  final bool open;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sub = StringBuffer('🛒 ${set.pool.length}');
    if (set.alike) sub.write(' · ${L.t('goodsSetAlike')}');
    // ⚠️ `{n}` подставляется, а не склеивается: в других языках срок стоит в
    // другом месте фразы («from level 18»).
    if (!open) sub.write(' · ${L.t('goodsSetFromLevel').replaceAll('{n}', '${set.unlockLevel}')}');
    return ListTile(
      key: Key('goods-set-${set.key}'),
      dense: true,
      visualDensity: VisualDensity.compact,
      enabled: open,
      selected: current,
      leading: Icon(open ? (current ? Icons.check_circle : Icons.storefront) : Icons.lock_outline,
          color: open ? (current ? scheme.primary : scheme.onSurfaceVariant) : scheme.outline),
      title: Text(goodsSetTitle(set.key, sets)),
      subtitle: Text(sub.toString()),
      // Шесть товаров набора — витрина честно показывает, что внутри.
      trailing: Wrap(
        spacing: 2,
        children: [
          for (final i in set.preview.take(6))
            Opacity(
              opacity: open ? 1 : 0.35,
              child: Image.asset('assets/goods/good$i.webp', width: 22, height: 22),
            ),
        ],
      ),
      onTap: open ? onPick : null,
    );
  }
}
