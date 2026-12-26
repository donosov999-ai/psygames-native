import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:flutter_svg/flutter_svg.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_time_strip.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/game_shell.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_map.dart';
import '../../shell/level_result.dart';
import '../../shell/level_rules.dart';
import '../../shell/resume_store.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/seeded_random.dart';
import '../../shell/trail_checkpoint.dart';
import 'model.dart';
import 'resume.dart';

/// МАДЖОНГ на общем каркасе — вторая перенесённая тап-игра раздела.
///
/// 🔴 ПОЛЕ БЕРЁТ ВЫСОТУ У КАРКАСА ЧИСЛОМ. Доска здесь считается дважды: по сетке
/// (свобода плитки) и в пикселях (показ). Если пиксельный размер брать от окна,
/// две арифметики разъезжаются — ровно та жалоба, с которой начался переезд:
/// «слои криво доступны и скачут».
///
/// ⚠️ Раскладки — чужие данные (ffalt/mah, MIT), лежат ресурсом; уведомление об
/// авторстве в самом ресурсе и в шапке `model.dart`.
class MahjongScreen extends StatefulWidget {
  const MahjongScreen({super.key, required this.state, this.rnd});

  final SharedState state;

  /// Зерно раздачи. В приложении не задаётся (каждая партия своя), в пробах
  /// задаётся, чтобы проба знала, какая доска перед ней, и играла по ней НАЖАТИЯМИ.
  final Random? rnd;

  @override
  State<MahjongScreen> createState() => _MahjongScreenState();
}

class _MahjongScreenState extends State<MahjongScreen>
    with WidgetsBindingObserver {
  late final _answerFeedback = AnswerFeedback(
    widget.state,
    adapter: const ContinuousAnswerFeedbackAdapter(),
  );

  /// Сколько держать подсветку тех, кто держит плитку.
  static const _blockersFor = Duration(milliseconds: 900);

  /// Рисунков в наборе: 36 — классика, по 4 плитки на рисунок при полном наборе.
  static const _symbolCount = 36;

  late LevelLadder _ladder;
  late final _resume = ResumeStore(
    widget.state,
    'mahjong',
    mahjongResumeVersion,
  );
  late final bool _personal = !GamePreset.autostart && !GamePreset.isTransit;
  TrailCheckpoint? _trail;
  String? _trailId;
  MahjongLayouts? _layouts;
  LevelLayout? _picked;
  String? _tileArt;
  late bool _settingUp = _personal;
  int? _setupLevel;
  MahjongResume? _savedAttempt;
  String? _setupSnapshot;
  bool _resumeSelected = false;
  bool _starting = false;
  final _setupDeals = <int, List<Tile>>{};
  MahjongExtent? _frame;
  int _pairsTotal = 0;
  int _score = 0, _levelBaseScore = 0;
  bool _dirty = false;
  bool _settling = false;
  bool _playedLesson = false;
  bool _checkedShuffle = false;
  List<Tile>? _shufflePlan;

  List<Tile> _tiles = const [];
  List<bool> _alive = const [];
  List<List<bool>> _history = []; // снимки маски для отмены
  List<int> _blockers = const [];

  int? _selected;
  int _matched = 0;
  int _errors = 0;
  int? _firstMoveMs, _movesBeforeFirstReveal;
  int _hiddenMoves = 0, _planRevisions = 0;
  int _boardShownAt = 0;
  int _shufflesUsed = 0;
  int _undosUsed = 0;
  bool _won = false;
  bool? _countedWin;
  Timer? _blockersTimer;

  /// Уровень раздачи — для итога: после победы лестница уже на следующем.
  int _levelPlayed = 1;

  /// Время на доску этого уровня, секунд; `null` — лимита нет (до 29-го или тихий шаг).
  double? _limitSec;

  /// Часы партии — на игровом времени каркаса: пауза и разбор поверх игры их не съедают.
  /// Идут с первого нажатия, а не с показа доски.
  int? _startedAt;
  int? _endedAt;
  GameTimer? _clock;
  bool _timedOut = false;
  bool _bootStarted = false;

  int get _elapsedMs =>
      _startedAt == null ? 0 : max(0, (_endedAt ?? gameNow()) - _startedAt!);
  bool get _inTime => mahjongWithinLimit(_limitSec, _elapsedMs);

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: 'mahjong',
      store: SharedLevelStore(widget.state),
      failStreakThreshold: 5,
      persistFailStreak: true,
    );
    _trail = TrailCheckpoint.current(widget.state, host: 'search_hub_trail');
    if (_trail != null) _trailId = GamePreset.str('trailTask');
    if (_personal || _trail != null) WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bootStarted) return;
    _bootStarted = true;
    unawaited(_boot(DefaultAssetBundle.of(context)));
  }

  @override
  void dispose() {
    if (_personal || _trail != null) WidgetsBinding.instance.removeObserver(this);
    _flush();
    _blockersTimer?.cancel();
    _clock?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _flush();
  }

  Future<void> _boot(AssetBundle bundle) async {
    await _ladder.load();
    final raw = await bundle.loadString(
      'assets/levels/mahjong_layouts.json',
    );
    if (_personal) await _readSetupSnapshot();
    if (!mounted) return;
    _layouts = MahjongLayouts.fromJson(raw);
    setState(() {
      if (!_personal) {
        _deal();
        _restoreTrail();
      }
    });
    // A cosmetic texture is optional and must not block opening or
    // restoring a real board while the platform manifest is still loading.
    unawaited(_loadOptionalTileArt());
  }

  Future<void> _loadOptionalTileArt() async {
    try {
      final art = await _loadTileArt();
      if (mounted && art != null) setState(() => _tileArt = art);
    } catch (error) {
      debugPrint('Mahjong tile art unavailable: ${error.runtimeType}');
    }
  }

  String get _resumeKey =>
      '${SharedState.prefix}resume_mahjong_${SharedState.progressProfile(widget.state.activeProfile)}';

  Future<void> _readSetupSnapshot() async {
    final raw = widget.state.get(_resumeKey);
    final saved = MahjongResume.read(await _resume.load(preserveInvalid: true));
    if (!mounted) return;
    _setupSnapshot = raw;
    _savedAttempt = saved;
    _resumeSelected = saved != null;
  }

  Future<bool> _confirmNewBoard(String key, String raw) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(L.t('sudokuSupportSavedTitle')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(L.t('btn_cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(L.t('sudokuSupportRestart')),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        key != _resumeKey ||
        widget.state.get(key) != raw) {
      return false;
    }
    // Keep this identity independent of the paused gameplay clock.
    final stamp = DateTime.now().microsecondsSinceEpoch; // wall-clock: recovery snapshot identity
    final backup = '${key}_backup_$stamp';
    await widget.state.set(backup, raw);
    if (!mounted ||
        key != _resumeKey ||
        widget.state.get(backup) != raw ||
        widget.state.get(key) != raw) {
      return false;
    }
    await _resume.clear();
    return mounted && key == _resumeKey && widget.state.get(key) == null;
  }

  Future<void> _startFromSetup() async {
    if (!_settingUp || _starting) return;
    final slot = _resumeKey;
    final raw = widget.state.get(slot);
    if (raw != _setupSnapshot) {
      await _readSetupSnapshot();
      if (mounted) setState(() {});
      return;
    }
    final saved = _resumeSelected ? _savedAttempt : null;
    if (saved == null && raw != null) {
      setState(() => _starting = true);
      bool confirmed;
      try {
        confirmed = await _confirmNewBoard(slot, raw);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(content: Text(L.t('msg_backup_create_failed'))),
          );
        }
        confirmed = false;
      } finally {
        if (mounted) setState(() => _starting = false);
      }
      if (!mounted || !confirmed) return;
    }
    setState(() {
      _settingUp = false;
      _setupSnapshot = null;
      _savedAttempt = null;
      if (saved != null) {
        _ladder.restoreAttemptLevel(saved.level);
        _deal(generate: false);
        _restore(saved);
      } else {
        _ladder.selectForSetup(_setupLevel ?? _ladder.level);
        _deal(prepared: _setupDeals[_ladder.level]);
      }
      _setupDeals.clear();
      _setupLevel = null;
    });
  }

  Future<String?> _loadTileArt() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    return manifest
        .listAssets()
        .where(
          (asset) =>
              asset.startsWith(
                'assets/web/assets/assets/images/games/mahjong-tile.',
              ) &&
              asset.endsWith('.webp'),
        )
        .firstOrNull;
  }

  MahjongLevelCfg get _cfg => mahjongLevel(_ladder.level);
  bool get _hidden => mahjongHidden(_ladder.level);
  void _deal({bool generate = true, List<Tile>? prepared}) {
    // Новая партия — снова зачётная (договор shell/lesson.dart: отметку «разбор
    // смотрели» снимает новая раздача). Отметка общая на всё приложение, и без
    // сброса один открытый разбор выключал бы рост уровня во всех играх.
    LessonUsed.reset();
    _blockersTimer?.cancel();
    _picked = _layouts?.forLevel(_ladder.level);
    final places = _picked?.places ?? const <Place>[];
    _tiles = generate
        ? prepared ??
            dealSolvable(places, _symbolCount, rnd: _trailRandom()).tiles
        : const [];
    _alive = List<bool>.filled(_tiles.length, true);
    _frame = mahjongExtent(_tiles);
    _pairsTotal = _tiles.length ~/ 2;
    _history = [];
    _blockers = const [];
    _selected = null;
    _matched = 0;
    _errors = 0;
    _firstMoveMs = null;
    _movesBeforeFirstReveal = null;
    _hiddenMoves = 0;
    _planRevisions = 0;
    _boardShownAt = gameNow();
    _shufflesUsed = 0;
    _undosUsed = 0;
    _won = false;
    _countedWin = null;
    _dirty = false;
    _levelBaseScore = _score;
    _settling = false;
    _playedLesson = false;
    _forgetShuffle();
    _levelPlayed = _ladder.level;
    _clock?.cancel();
    _clock = null;
    _startedAt = null;
    _endedAt = null;
    _timedOut = false;
    _limitSec = GamePreset.isCalm ? null : mahjongTimeLimitSec(_ladder.level);
  }

  void _restore(MahjongResume saved) {
    _levelPlayed = saved.level;
    _limitSec = GamePreset.isCalm ? null : mahjongTimeLimitSec(saved.level);
    _tiles = saved.tiles;
    _alive = List<bool>.filled(_tiles.length, true);
    _frame = saved.extent;
    _pairsTotal = saved.pairsTotal;
    _matched = saved.matched;
    _errors = saved.errors;
    _boardShownAt = gameNow() - saved.boardWaitMs;
    _firstMoveMs = saved.firstMoveMs;
    _movesBeforeFirstReveal = saved.movesBeforeFirstReveal;
    _hiddenMoves = saved.moves;
    _planRevisions = saved.planRevisions;
    _shufflesUsed = saved.shufflesUsed;
    _undosUsed = saved.undosUsed;
    _score = saved.score;
    _levelBaseScore = max(0, _score - _matched * mahjongPairScore);
    _startedAt = gameNow() - saved.elapsedMs;
    _dirty = true;
    if (saved.practice) LessonUsed.mark();
    _startCountdown();
  }

  double Function()? _trailRandom([String suffix = '']) {
    final id = _trailId;
    return id == null ? widget.rnd?.nextDouble : TrailSeededRandom('$id$suffix').nextDouble;
  }

  void _restoreTrail() {
    final json = _trail?.read();
    if (json?['trailVersion'] != 1) return;
    final saved = MahjongResume.read(json);
    if (saved == null ||
        saved.level != _levelPlayed ||
        saved.pairsTotal != _pairsTotal) {
      return;
    }
    final full = MahjongResume.read({
      ...json!,
      'tiles': json['trailTiles'],
      'matched': 0,
    });
    if (full == null) return;
    final aliveIds = saved.tiles.map((tile) => tile.id).toSet();
    final fresh = {for (final tile in _tiles) tile.id: (tile.x, tile.y, tile.layer)};
    if (full.tiles.any((tile) => fresh[tile.id] != (tile.x, tile.y, tile.layer)) ||
        !full.tiles.map((tile) => tile.id).toSet().containsAll(aliveIds)) {
      return;
    }
    final alive = [for (final tile in full.tiles) aliveIds.contains(tile.id)];
    final rawHistory = json['trailHistory'];
    if (rawHistory is! List || rawHistory.length > saved.matched) return;
    final history = <List<bool>>[];
    for (final row in rawHistory) {
      if (row is! List || row.length != alive.length || row.any((v) => v is! bool)) {
        return;
      }
      history.add(row.cast<bool>().toList());
    }
    for (var n = 0; n < history.length; n++) {
      final before = history[n];
      final after = n + 1 == history.length ? alive : history[n + 1];
      var removed = 0;
      for (var i = 0; i < alive.length; i++) {
        if (!before[i] && after[i]) return;
        if (before[i] && !after[i]) removed++;
      }
      if (removed != 2) return;
    }
    final selected = json['trailSelected'];
    if (selected != null &&
        (selected is! int || selected < 0 || selected >= alive.length ||
            !alive[selected] || !isFree(full.tiles, alive, selected))) {
      return;
    }
    _restore(saved);
    _tiles = full.tiles;
    _alive = alive;
    _history = history;
    _selected = selected as int?;
  }

  void _flush() {
    if ((!_personal && _trail == null) ||
        _settingUp || !_dirty || _won || _timedOut || _settling) {
      return;
    }
    final remaining = [
      for (var i = 0; i < _tiles.length; i++)
        if (_alive[i]) _tiles[i],
    ];
    if (remaining.isEmpty) return;
    final snapshot = MahjongResume(
            level: _levelPlayed,
            tiles: remaining,
            pairsTotal: _pairsTotal,
            matched: _matched,
            errors: _errors,
            score: _score,
            shufflesUsed: _shufflesUsed,
            undosUsed: _undosUsed,
            elapsedMs: _elapsedMs,
            extent: _frame!,
            practice: LessonUsed.inRound,
            boardWaitMs: _firstMoveMs ?? max(0, gameNow() - _boardShownAt),
            firstMoveMs: _firstMoveMs,
            planRevisions: _planRevisions,
            movesBeforeFirstReveal: _movesBeforeFirstReveal,
            moves: _hiddenMoves,
    ).toJson();
    if (_trail case final trail?) {
      trail.save({
        ...snapshot,
        'trailVersion': 1,
        'trailTiles': [
          for (final t in _tiles)
            {'id': t.id, 'x': t.x, 'y': t.y, 'layer': t.layer, 'symbol': t.symbol},
        ],
        'trailHistory': _history,
        'trailSelected': _selected,
      }).ignore();
    } else {
      _resume.save(snapshot).ignore();
    }
  }

  void _recordMove() {
    _dirty = true;
    _flush();
  }

  Future<void> _clearResume() async {
    if (_trail case final trail?) {
      await trail.clear();
    } else if (_personal && !_settingUp) {
      await _resume.clear();
    }
  }

  /// First touch starts the clock. Only timed levels need to repaint each tick.
  void _startClock() {
    if (_startedAt != null) return;
    _startedAt = gameNow();
    _startCountdown();
  }

  void _startCountdown() {
    if (_limitSec == null) return;
    _clock = gameInterval(const Duration(milliseconds: 250), () {
      if (!mounted || _won || _timedOut) return;
      if (!_inTime) {
        _timeUp();
        return;
      }
      setState(() {});
    });
  }

  /// Время вышло: доска встаёт, уровень не засчитан.
  void _timeUp() {
    if (_settling || _timedOut || _won) return;
    _clock?.cancel();
    setState(() {
      _timedOut = true;
      _endedAt = gameNow();
      _selected = null;
    });
    _finish(passed: false, timedOut: true).ignore();
  }

  Future<void> _finish({
    required bool passed,
    bool timedOut = false,
    bool stuck = false,
  }) async {
    _settling = true;
    _playedLesson = LessonUsed.inRound;
    final seconds = _elapsedMs;
    final info = <String, Object?>{
      'level': _levelPlayed,
      'pairs': _pairsTotal,
      'layers': _cfg.layers,
      if (timedOut) 'timed_out': true,
      if (stuck) 'stuck': true,
      if (_hidden) ...{
        'hidden_info': true,
        'time_to_first_move_ms': _firstMoveMs,
        'plan_revisions': _planRevisions,
        'moves_before_first_reveal': _movesBeforeFirstReveal,
      },
    };
    final mode = 'lvl$_levelPlayed';
    final difficulty = _levelPlayed <= 5
        ? 'easy'
        : (_levelPlayed <= 10 ? 'medium' : 'hard');
    try {
      await _clearResume().catchError((Object _) {});
      if (passed) {
        _countedWin = await _ladder.win(
          score: _score,
          timeSeconds: seconds ~/ 1000,
          errors: _errors,
          mode: mode,
          difficulty: difficulty,
          details: info,
        );
      } else {
        await _ladder.fail(
          score: _levelBaseScore,
          timeSeconds: seconds ~/ 1000,
          errors: _errors,
          mode: mode,
          difficulty: difficulty,
          details: info,
        );
      }
    } finally {
      if (mounted) {
        if (stuck) _score = _levelBaseScore;
        setState(stuck ? _deal : () => _settling = false);
      }
    }
  }

  /// Минуты и секунды для подписи лимита.
  String _mmss(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  int get _openPairs => availablePairs(_tiles, _alive);

  /// Даст ли перетасовка разбираемую доску — спрашиваем раздатчика, а не бюджет.
  /// «Бюджет не пуст» ещё не значит, что тасовать есть смысл.
  bool get _shuffleDeals {
    if (!canShuffle(_cfg.shuffles, _shufflesUsed)) return false;
    final places = [
      for (var i = 0; i < _tiles.length; i += 1)
        if (_alive[i])
          Place(x: _tiles[i].x, y: _tiles[i].y, layer: _tiles[i].layer),
    ];
    return places.length >= 2 &&
        (_openPairs > 0 || _plannedShuffle(places).isNotEmpty);
  }

  List<Tile> _plannedShuffle(List<Place> places) {
    if (!_checkedShuffle) {
      _checkedShuffle = true;
      _shufflePlan = dealSolvable(
        places,
        _symbolCount,
        rnd: _trailRandom('/shuffle/$_shufflesUsed'),
      ).tiles;
    }
    return _shufflePlan ?? const [];
  }

  void _forgetShuffle() {
    _checkedShuffle = false;
    _shufflePlan = null;
  }

  StuckInput get _stuck => StuckInput(
    openPairs: _openPairs,
    shufflesLeft: shufflesLeft(_cfg.shuffles, _shufflesUsed),
    shuffleDeals: _shuffleDeals,
    canUndo: _history.isNotEmpty && _undosUsed < undosPerLevel,
  );

  void _tap(int i) {
    if (_won || _timedOut || _settling || !_alive[i]) return;
    // Нажатие после лимита, пришедшее раньше тика часов, — уже не ход.
    if (!_inTime) {
      _timeUp();
      return;
    }
    _startClock();
    if (!isFree(_tiles, _alive, i)) {
      // Отказ без объяснения читается как «не нажалось», а не как «правило не пускает»:
      // показываем тех, кто держит.
      setState(() => _blockers = blockersOf(_tiles, _alive, i));
      _blockersTimer?.cancel();
      _blockersTimer = Timer(_blockersFor, () {
        if (mounted) setState(() => _blockers = const []);
      });
      return;
    }
    if (_selected == null) {
      setState(() => _selected = i);
      _recordMove();
      return;
    }
    if (_selected == i) {
      setState(() => _selected = null);
      if (_trail != null) _recordMove();
      return;
    }
    if (_tiles[_selected!].symbol == _tiles[i].symbol) {
      final a = _selected!;
      if (_hidden) {
        _hiddenMoves++;
        _firstMoveMs ??= max(0, gameNow() - _boardShownAt);
        if (_movesBeforeFirstReveal == null) {
          final after = List<bool>.from(_alive)
            ..[a] = false
            ..[i] = false;
          for (var j = 0; j < _tiles.length; j++) {
            if (after[j] &&
                coveredFromAbove(_tiles, _alive, j) &&
                !coveredFromAbove(_tiles, after, j)) {
              _movesBeforeFirstReveal = _hiddenMoves - 1;
              break;
            }
          }
        }
      }
      unawaited(_answerFeedback.show('answer', 'answer'));
      setState(() {
        _history.add(List<bool>.from(_alive));
        _alive[a] = false;
        _alive[i] = false;
        _selected = null;
        _matched += 1;
        _score += mahjongPairScore;
        _forgetShuffle();
      });
      if (_matched >= _pairsTotal) {
        _clock?.cancel();
        setState(() {
          _won = true;
          _endedAt = gameNow();
          _score += max(60, (500 - _errors * 20 - _elapsedMs * 0.002).round());
          _history = []; // уровень собран — отменять уже нечего
        });
        _finish(passed: true).ignore();
      } else {
        _recordMove();
      }
      return;
    }
    // Не совпали — ошибка и перевыбор на новую плитку, как в вебе.
    unawaited(_answerFeedback.show('answer', null, right: false));
    setState(() {
      _errors += 1;
      _selected = i;
    });
    _recordMove();
  }

  void _shuffle() {
    if (_settling || !canShuffle(_cfg.shuffles, _shufflesUsed)) return;
    final idx = [
      for (var i = 0; i < _tiles.length; i += 1)
        if (_alive[i]) i,
    ];
    final places = [
      for (final i in idx)
        Place(x: _tiles[i].x, y: _tiles[i].y, layer: _tiles[i].layer),
    ];
    final deal = _plannedShuffle(places);
    if (deal.isEmpty) return;
    setState(() {
      for (var k = 0; k < idx.length && k < deal.length; k += 1) {
        _tiles[idx[k]].symbol = deal[k].symbol;
      }
      _selected = null;
      _shufflesUsed += 1;
      _history = []; // доска стала другой: старые снимки к ней не относятся
      _forgetShuffle();
    });
    _recordMove();
  }

  void _undo() {
    if (_settling || _history.isEmpty || _undosUsed >= undosPerLevel) return;
    setState(() {
      _alive = _history.removeLast();
      _undosUsed += 1;
      if (_hidden) _planRevisions++;
      _matched = max(0, _matched - 1);
      _score = max(_levelBaseScore, _score - mahjongPairScore);
      _selected = null;
      _forgetShuffle();
    });
    _recordMove();
  }

  void _restart() {
    if (_settling) return;
    if (!_won &&
        !_timedOut &&
        mahjongStuckKey(_stuck) == 'mahjongStuckRestart') {
      _clock?.cancel();
      _endedAt = gameNow();
      _finish(passed: false, stuck: true).ignore();
      return;
    }
    if (!_won || _playedLesson) _score = _levelBaseScore;
    _clearResume().ignore();
    setState(_deal);
  }

  String get _stuckLine {
    switch (mahjongStuckKey(_stuck)) {
      case 'mahjongNoPairs':
        return L.t('mahjongNoPairs');
      case 'mahjongStuckShuffle':
        return L.t('mahjongStuckShuffle');
      case 'mahjongStuckUndo':
        return L.t('mahjongStuckUndo');
      case 'mahjongStuckRestart':
        return L.t('mahjongStuckRestart');
      default:
        return '';
    }
  }

  /// 🔴 РАЗБОР МАДЖОНГА ПОКАЗЫВАЕТ ПАРУ НА ЭТОЙ ЖЕ ДОСКЕ, А НЕ НА ПРИДУМАННОЙ.
  ///
  /// Правило свободы («сверху ничего и свободен бок») словами понятно, а глазами
  /// на завале — нет. Поэтому второй шаг подсвечивает конкретную пару, которую
  /// можно снять прямо сейчас: её ищет тот же `isFree`, которым ходит игра.
  /// Заголовок один на экран и на разбор: вторая строка — второй долг подписей.
  String get _title => L.t('mahjong');

  int get _chosenSetupLevel =>
      (_resumeSelected ? _savedAttempt?.level : null) ??
      _setupLevel ??
      _ladder.level;

  Widget? _setupField(int level, MahjongResume? saved) {
    final tiles = saved?.tiles ?? _setupDeals.putIfAbsent(level, () {
      final places = _layouts?.forLevel(level)?.places;
      if (places == null) return const [];
      return dealSolvable(places, _symbolCount, rnd: widget.rnd?.nextDouble).tiles;
    });
    if (tiles.isEmpty) return null;
    return MahjongBoard(
      key: Key(saved == null ? 'mahjong-setup-sample' : 'mahjong-setup-resume'),
      tiles: tiles,
      alive: List<bool>.filled(tiles.length, true),
      selected: null,
      blockers: const [],
      hidden: mahjongHidden(level),
      won: false,
      height: 224,
      tileArt: _tileArt,
      frame: saved?.extent,
      preview: true,
    );
  }

  Widget _setupHome() {
    final chosen = _chosenSetupLevel;
    final cfg = mahjongLevel(chosen);
    final limit = GamePreset.isCalm ? null : mahjongTimeLimitSec(chosen);
    final layers = switch (cfg.layers) {
      2 => L.t('lr_mahjong_layers2_title'),
      3 => L.t('lr_mahjong_layers3_title'),
      4 => L.t('lr_mahjong_layers4_title'),
      _ => L.t('lr_mahjong_layers5_title'),
    };
    final saved = _savedAttempt;
    final visibleSave = _resumeSelected ? saved : null;
    final secondsLeft = limit == null
        ? null
        : max(0, limit.ceil() - (visibleSave?.elapsedMs ?? 0) ~/ 1000);
    final shuffles = shufflesLeft(cfg.shuffles, visibleSave?.shufflesUsed ?? 0);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GameSetupLead(
            slug: 'mahjong',
            icon: Icons.layers_outlined,
            preview: _setupField(chosen, visibleSave),
            previewHeight: 224,
            trail: LadderSetupTrail(
              ladder: _ladder,
              current: chosen,
              onPick: (level) {
                if (_starting) return;
                setState(() {
                  _setupLevel = level;
                  _resumeSelected = false;
                });
              },
            ),
          ),
          if (saved != null) ...[
            Text(
              L.t('sudokuSupportSavedTitle'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Align(
              child: OutlinedButton(
                key: Key(
                  _resumeSelected
                      ? 'mahjong-new-choice'
                      : 'mahjong-resume-choice',
                ),
                onPressed: _starting
                    ? null
                    : () => setState(() => _resumeSelected = !_resumeSelected),
                child: Text(
                  _resumeSelected ? L.t('sdkNewGame') : L.t('exitConfirmStay'),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${L.t('level')} ${saved.level} · ${L.t('label_found')}: ${saved.matched}/${saved.pairsTotal}',
              key: const Key('mahjong-saved-progress'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
          ] else if (_setupSnapshot != null)
            Text(L.t('sudokuSupportSavedTitle'), textAlign: TextAlign.center),
          Text(
            '${L.t('level')} $chosen · $layers',
            key: const Key('mahjong-level-settings'),
            textAlign: TextAlign.center,
          ),
          Text(
            '${L.t('pairsDuelPairs')}: ${visibleSave?.pairsTotal ?? cfg.pairs}'
            ' · ${L.t('mjShufflesLeft')}: ${shuffles < 0 ? '∞' : shuffles}'
            '${secondsLeft == null ? '' : ' · ${L.t('time')}: ${_mmss(secondsLeft)}'}',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(L.t('mahjongIntroDesc'), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  void _backToSetup() {
    if (!_personal || _settling) return;
    setState(() {
      if (!_won || _playedLesson) _score = _levelBaseScore;
      _setupLevel = _ladder.level;
      _resumeSelected = false;
      _dirty = false;
      _settingUp = true;
    });
  }

  Widget _result() {
    final score = _won
        ? '${L.f('mjCleared', {'errors': '$_errors'})} · ${L.t('score')}: $_score'
        : L.f('mjTimeUp', {'limit': _mmss(_limitSec!.round())});
    if (_settling ||
        (_won &&
            (_countedWin != true ||
                GamePreset.isWarmup ||
                GamePreset.isTransit)) ||
        GamePreset.isTransit) {
      final owned = GamePreset.isWarmup || GamePreset.isTransit;
      return LevelResult.adapt(
        ReportOutcomeAdapter(
          title: L.t('done'),
          goalMet: _settling || !owned ? null : _won,
          score: score,
          action: _settling || owned
              ? null
              : GameResultAction(
                  label: L.t('retry'),
                  icon: Icons.replay,
                  onTap: _restart,
                ),
        ),
      );
    }
    return LevelResult.adapt(
      LevelOutcomeAdapter(
        passed: _won,
        playedLevel: _levelPlayed,
        advanceLadder: _ladder,
        score: score,
        playNext: _restart,
        settings: _personal ? _backToSetup : null,
      ),
    );
  }

  List<int>? _freePair() {
    final free = freeFlags(_tiles, _alive);
    final seen = <int, int>{};
    // Пара из ВЕРХНЕГО слоя полезнее: каждая верхняя плитка держит нижние.
    final order = [for (var i = 0; i < _tiles.length; i += 1) i]
      ..sort((x, y) => _tiles[y].layer.compareTo(_tiles[x].layer));
    for (final i in order) {
      if (!_alive[i] || !free[i]) continue;
      final twin = seen[_tiles[i].symbol];
      if (twin != null) return [twin, i];
      seen[_tiles[i].symbol] = i;
    }
    return null;
  }

  Future<void> _openLesson() async {
    final pair = _freePair();
    final steps = <LessonStep>[
      LessonStep(text: L.t('teachMahjongFree'), payload: const <int>[]),
      if (pair != null)
        LessonStep(text: L.t('teachMahjongPair'), payload: pair),
      LessonStep(text: L.t('teachMahjongCount'), payload: const <int>[]),
    ];
    LessonUsed.mark();
    _flush();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: _title,
          steps: steps,
          board: (context, side, shown) {
            final mark =
                steps[shown.clamp(0, steps.length - 1)].payload! as List<int>;
            return MahjongBoard(
              tiles: _tiles,
              alive: _alive,
              selected: mark.isEmpty ? null : mark.first,
              // Вторая плитка пары подсвечивается тем же способом, которым игра
              // показывает «кто держит»: свой цвет ради разбора заводить незачем.
              blockers: mark.length > 1 ? [mark[1]] : const [],
              hidden: false,
              won: false,
              height: side,
              tileArt: _tileArt,
              frame: _frame,
              onTap: (_) {},
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_layouts == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_settingUp) {
      return GameShell(
        title: _title,
        allowPause: false,
        profilePlaySurface: true,
        startAction: GameStartAction(
          key: const Key('mahjong-start'),
          label: _resumeSelected ? L.t('exitConfirmStay') : null,
          onTap: _starting ? null : _startFromSetup,
        ),
        field: (context, h) => SizedBox(height: h, child: _setupHome()),
      );
    }
    if (_tiles.isEmpty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final left = shufflesLeft(_cfg.shuffles, _shufflesUsed);
    final limit = _limitSec;
    return GameShell(
      profilePlaySurface: true,
      timeProgress: limit != null && !_won && !_timedOut
          ? GameTimeProgress(
              elapsedMs: _elapsedMs,
              totalMs: (limit * 1000).round(),
            )
          : null,
      // Правило уровня объявляет каркас — в спокойный момент, не поверх партии (задача e371fd3a).
      levelRule: LevelRuleSpot(
        gameId: 'mahjong',
        level: _ladder.level,
        state: widget.state,
        calm: _matched == 0 || _won,
      ),
      title: _title,
      onLesson: _won || _timedOut || _settling ? null : _openLesson,
      hud: [
        HudItem(
          label: L.t('level'),
          value: '${_ladder.level}',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('label_found'),
          value: '$_matched/$_pairsTotal',
          icon: Icons.layers_outlined,
          widthSample:
              '${'8' * _pairsTotal.toString().length}/${'8' * _pairsTotal.toString().length}',
          priority: HudPriority.essential,
        ),
        HudItem(
          label: L.t('mahjongPairsOpen'),
          value: '$_openPairs',
          icon: Icons.touch_app_outlined,
        ),
        if (_cfg.shuffles >= 0)
          HudItem(
            label: L.t('mjShufflesLeft'),
            value: left < 0 ? '∞' : '$left',
            icon: Icons.shuffle,
            priority: HudPriority.secondary,
          ),
        if (_limitSec != null)
          HudItem(
            label: L.t('time'),
            value: _mmss(max(0, _limitSec!.ceil() - _elapsedMs ~/ 1000)),
            icon: Icons.timer_outlined,
            widthSample: '88:88',
          ),
      ],
      // Синапс идёт дальше только после подтверждённого открытия уровня.
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _won || _timedOut
            ? SizedBox(height: h, child: _result())
            : MahjongBoard(
                tiles: _tiles,
                alive: _alive,
                selected: _selected,
                blockers: _blockers,
                hidden: _hidden,
                won: _won,
                height: h,
                onTap: _tap,
                tileArt: _tileArt,
                frame: _frame,
              ),
      ),
      auxRow: AuxBar(
        children: [
          AuxAction(
            icon: Icons.shuffle,
            label: L.t('shuffleBtn'),
            onPressed: !_won && !_timedOut && _shuffleDeals ? _shuffle : null,
          ),
          AuxAction(
            key: const Key('mahjong-undo'),
            icon: Icons.undo,
            label: '${L.t('btn_undo')} (${undosPerLevel - _undosUsed})',
            onPressed:
                !_won &&
                    !_timedOut &&
                    _history.isNotEmpty &&
                    _undosUsed < undosPerLevel
                ? _undo
                : null,
          ),
        ],
      ),
      // Тупик — подсказка под доской; конец партии рисует итог каркаса в поле.
      toolbar: !_won && !_timedOut && _openPairs == 0
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _stuckLine,
                    key: const Key('итог'),
                    textAlign: TextAlign.center,
                  ),
                  if (mahjongStuckKey(_stuck) == 'mahjongStuckRestart')
                    OutlinedButton(
                      key: const Key('mj-stuck-restart'),
                      onPressed: _restart,
                      child: Text(L.t('restart')),
                    ),
                ],
              ),
            )
          : null,
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: _restart,
        ),
      ],
    );
  }
}

/// Доска: плитки лежат стопками, поэтому рисуются слоями снизу вверх.
class MahjongBoard extends StatelessWidget {
  const MahjongBoard({
    super.key,
    required this.tiles,
    required this.alive,
    required this.selected,
    required this.blockers,
    required this.hidden,
    required this.won,
    required this.height,
    this.onTap,
    this.preview = false,
    this.tileArt,
    this.frame,
    this.numbered = false,
  });

  final List<Tile> tiles;
  final List<bool> alive;
  final int? selected;
  final List<int> blockers;
  final bool hidden;
  final bool won;
  final double height;
  final void Function(int)? onTap;
  final bool preview;
  final String? tileArt;
  final MahjongExtent? frame;
  final bool numbered;

  static String face(int symbol) =>
      _TileView._faces[symbol.abs() % _TileView._faces.length];

  @override
  Widget build(BuildContext context) {
    final (halfX: halfX, halfY: halfY, layer: maxLayer) =
        frame ?? mahjongExtent(tiles);
    final offset = layerOffsetFor(maxLayer);
    final tap = onTap;

    return LayoutBuilder(
      builder: (context, c) {
        // 🔴 Размер полуклетки — от МЕНЬШЕГО из «что дал каркас» и ширины, с запасом
        // под подъём слоёв. Доска не знает про окно: окно не знает про шапку и ряд значков.
        final byWidth = (c.maxWidth - 8 - maxLayer * offset) / max(1, halfX);
        final byHeight = (height - 8 - (maxLayer + 1) * offset) / halfY;
        final half = max(preview ? 1.0 : 6.0, min(byWidth, byHeight));
        final tileW = half * 2;
        final tileH = half * 2;
        final boardW = halfX * half + maxLayer * offset;
        final boardH = halfY * half + (maxLayer + 1) * offset;

        // Порядок отрисовки: нижние слои первыми, иначе верхние окажутся под ними.
        final order = [for (var i = 0; i < tiles.length; i += 1) i]
          ..sort((a, b) {
            final byLayer = tiles[a].layer.compareTo(tiles[b].layer);
            if (byLayer != 0) return byLayer;
            final byY = tiles[a].y.compareTo(tiles[b].y);
            return byY != 0 ? byY : tiles[a].x.compareTo(tiles[b].x);
          });

        return Center(
          child: SizedBox(
            width: boardW,
            height: boardH,
            child: Stack(
              children: [
                for (final i in order)
                  if (alive[i])
                    _TileView(
                      key: Key('${preview ? 'setup-' : ''}плитка$i'),
                      index: i,
                      tile: tiles[i],
                      maxLayer: maxLayer,
                      half: half,
                      offset: offset,
                      width: tileW,
                      height: tileH,
                      tileArt: tileArt,
                      numbered: numbered,
                      preview: preview,
                      free: isFree(tiles, alive, i),
                      selected: selected == i,
                      blocking: blockers.contains(i),
                      // Скрытая информация: лицо видно, только когда сверху никто не лежит.
                      faceUp: !hidden || !coveredFromAbove(tiles, alive, i),
                      onTap: won || tap == null ? null : () => tap(i),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TileView extends StatelessWidget {
  const _TileView({
    super.key,
    required this.index,
    required this.tile,
    required this.maxLayer,
    required this.half,
    required this.offset,
    required this.width,
    required this.height,
    required this.free,
    required this.selected,
    required this.blocking,
    required this.faceUp,
    required this.onTap,
    required this.tileArt,
    required this.preview,
    required this.numbered,
  });

  final int index;
  final Tile tile;
  final int maxLayer;
  final double half;
  final int offset;
  final double width;
  final double height;
  final bool free;
  final bool selected;
  final bool blocking;
  final bool faceUp;
  final VoidCallback? onTap;
  final String? tileArt;
  final bool preview;
  final bool numbered;

  // The original web deck, in the same order: a saved symbol id therefore
  // restores the same artwork instead of being remapped to a different face.
  static const _faces = [
    '🀄',
    '🎋',
    '🌸',
    '🐉',
    '🀙',
    '⭐',
    '🍀',
    '🔥',
    '💎',
    '🌙',
    '🎴',
    '🐲',
    '🍁',
    '🌊',
    '⚡',
    '❄️',
    '☀️',
    '🍎',
    '🍇',
    '🍋',
    '🐟',
    '🦋',
    '🐢',
    '🐧',
    '🐝',
    '🌺',
    '🌵',
    '🍄',
    '🎯',
    '🎲',
    '🔔',
    '⚓',
    '🎵',
    '🌈',
    '🎈',
    '🍒',
  ];

  @override
  Widget build(BuildContext context) {
    final scale = tileScaleFor(tile.layer, maxLayer);
    final actualWidth = width * scale, actualHeight = height * scale;
    final dx = (width - actualWidth) / 2, dy = (height - actualHeight) / 2;
    final left = tile.x * half + tile.layer * offset + dx;
    final top = tile.y * half + (maxLayer - tile.layer) * offset + dy;
    final shade = tileShadeFor(tile.layer, maxLayer, free);
    final face = faceUp ? MahjongBoard.face(tile.symbol) : '?';
    return Positioned(
      left: left,
      top: top,
      width: actualWidth,
      height: actualHeight,
      child: Semantics(
        label: free
            ? L.f('mjTileFreeA11y', {
                'face': faceUp ? face : L.t('mjTileHidden'),
              })
            : L.f('mjTileA11y', {'face': faceUp ? face : L.t('mjTileHidden')}),
        value: numbered ? '${index + 1}' : '${left.round()},${top.round()}',
        child: Material(
          color: const Color(0xFFFFFDF7),
          // A compact preview has very little space between layers. Keep the
          // real layer offsets and shading but leave out the full-size shadow.
          elevation: preview ? 0 : 1.0 + 1.7 * tile.layer,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(6),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(6),
            child: Container(
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: selected
                      ? _auroraOr(
                          context,
                          GameColors.of(context).selected,
                          Theme.of(context).colorScheme.primary,
                        )
                      : blocking
                      ? _auroraOr(
                          context,
                          GameColors.of(context).wrong,
                          Theme.of(context).colorScheme.error,
                        )
                      : const Color(0x22000000),
                  width: selected || blocking ? 2.5 : 1,
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (tileArt != null)
                    Image.asset(
                      tileArt!,
                      fit: BoxFit.fill,
                      excludeFromSemantics: true,
                    ),
                  Center(
                    child: ExcludeSemantics(
                      child: faceUp
                          ? SvgPicture.asset(
                              'assets/mahjong_faces/emoji_u${face.runes.first.toRadixString(16)}.svg',
                              width: actualWidth * 0.60,
                              height: actualHeight * 0.60,
                              excludeFromSemantics: true,
                            )
                          : Text(
                              '?',
                              style: TextStyle(
                                fontSize: actualWidth * 0.60,
                                color: const Color(0xFF1F2937),
                                height: 1,
                              ),
                            ),
                    ),
                  ),
                  IgnorePointer(
                    child: ColoredBox(
                      color: const Color(0xFF262A34)
                          .withValues(alpha: shade * 0.70),
                    ),
                  ),
                  if (numbered)
                    Positioned(
                      left: 1,
                      bottom: 1,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xff283946),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontSize: (actualWidth * .24).clamp(8, 13),
                                color: Colors.white,
                                height: 1.15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «Аврора» — роль `GameColors`, Classic — прежний цвет игры: Classic до ворот Г3/Г4 не меняется
/// (`flutter/DESIGN_SYSTEM.md`, правило 6). Там, где classic-значение роли совпадает с прежним цветом,
/// роль стоит напрямую.
Color _auroraOr(BuildContext context, Color role, Color classic) =>
    Theme.of(context).extension<UiTemplateTheme>()?.template ==
        UiTemplate.aurora
    ? role
    : classic;
