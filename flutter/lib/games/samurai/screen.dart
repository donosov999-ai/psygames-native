import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/ability_wallet.dart';
import '../../shell/answer_feedback.dart';
import '../../shell/game_clock.dart';

import '../../shell/aux_action.dart';
import '../../shell/resume_store.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_shell.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_checkpoint.dart';
import 'layout.dart';
import 'levels.dart';
import '../../shell/l10n.dart';
import '../../shell/setup_scroll.dart';
import '../sudoku/family_flow.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../sudoku/lesson.dart';
import '../sudoku/leave_guard.dart';
import '../sudoku/level_map.dart';
import 'rules.dart';

/// САМУРАЙ на общем каркасе — вторая игра раздела в переезде на Flutter.
///
/// Правила — `rules.dart`, сверенный с живым TS (400 ходов плюс целевые случаи на
/// перекрытиях). Доски — данными (`levels.dart`, 72 выгруженные доски). Уровень лежит
/// под тем же ключом, что у веб-версии: `psygames_sudoku_samurai_level_<профиль>`, то
/// есть прогресс один на обе половины.
///
/// 🔴 ГЛАВНОЕ ОТЛИЧИЕ ОТ СУДОКУ — ДВА МАСШТАБА. Поле 21×21 на телефон целиком не влезает
/// играбельно: клетка выходит 16 точек. Карта показывает всю фигуру, рабочий масштаб
/// даёт клетку ≥48 точек и листается. Арифметика вынесена в `layout.dart`, чтобы проба
/// мерила её вызовом.
/// Счёт победы — константы веба (`SAMURAI_TIME_CAP`, `SAMURAI_WIN_FLOOR` в sudoku-samurai.tsx).
const samuraiTimeCap = 1500;

/// Версия снимка незаконченной партии — та же, что у веба (`SAMURAI_RESUME_V`).
const samuraiResumeVersion = 2;
const samuraiWinFloor = 300;

class SamuraiScreen extends StatefulWidget {
  const SamuraiScreen({super.key, required this.state, this.megabossFrom, this.showLevelSetup = false});

  final SharedState state;
  final bool showLevelSetup;

  /// Вход мегабоссом с вехи классической лестницы (каждый 15-й уровень судоку): номер того
  /// уровня. Доска и правила не меняются — меняется только отчёт (`details.megaboss_from`),
  /// как в вебе (`sudoku-samurai.tsx`, megabossFrom).
  final int? megabossFrom;

  @override
  State<SamuraiScreen> createState() => _SamuraiScreenState();
}

class _SamuraiScreenState extends State<SamuraiScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late final TrailCheckpoint? _trail;
  late LevelLadder _ladder;
  SamuraiLevels? _levels;
  SamuraiBoard? _board;

  List<List<int>> _grid = const [];
  List<List<bool>> _given = const [];
  final List<({int r, int c, int was, int to})> _history = [];

  ({int r, int c})? _selected;
  int _errors = 0;
  int _hintsUsed = 0;
  bool _won = false;
  bool _settled = true;
  bool _counted = false;
  int? _wonScore;
  bool _started = false;
  bool _starting = false;
  int? _replayLevel;
  late final bool _owned;
  bool get _home => widget.showLevelSetup && widget.megabossFrom == null &&
      showSudokuFamilyHome(_levels != null && !_started);

  /// Начало партии по часам игры (пауза их держит) — время в отчёте, как у веба.
  int _startedAt = gameNow();
  int get _elapsed => (gameNow() - _startedAt) ~/ 1000;
  bool _lost = false;

  /// 🔴 СТУПЕНЬ СЫГРАННОЙ ПАРТИИ — ДЛЯ ШАПКИ, ПОКА НА ЭКРАНЕ ИТОГ. [LevelLadder.win] поднимает
  /// ступень сразу, и до 21.10 над решённой доской с «Далее» шапка уже показывала следующую
  /// (замер: «Кошки», ступень 1 → «Уровень: 2»). Тот же дефект веба чинила ветка 17.09
  /// `sudoku/cleared-card-level`, в натив он переехал вместе с экраном.
  int? _endLevel;

  int get _hudLevel => (_won || _lost) ? (_endLevel ?? _ladder.level) : _ladder.level;
  String? _failure;
  SamuraiZoom _zoom = SamuraiZoom.map;

  /// 🔴 ВТОРАЯ ЖИЗНЬ И КУПЛЕННАЯ ПОДСКАЗКА — как у классики (задача 576405e7, `sudoku/screen.dart`).
  /// Потраченная жизнь замораживает лестницу (`advance: false` у [LevelLadder.win]/[LevelLadder.fail]).
  /// Купленная подсказка — помощь, как бесплатная: ступень засчитывается (правило #355, решение Дениса
  /// 20.10; до него купленная подсказка здесь тоже морозила ступень, а в классике делала партию учебной).
  late final _wallet = AbilityWallet(widget.state);
  bool _deathOffer = false;
  bool _lifeSpent = false;
  bool _spending = false;
  int _boughtHints = 0;

  bool get _halted => _won || _lost || _deathOffer;
  int get _errorCap => _params.maxErrors + (_lifeSpent ? 1 : 0);

  final _hCtrl = ScrollController();
  final _vCtrl = ScrollController();

  SamuraiLevelParams get _params => samuraiLevelParams(_ladder.level);

  int get _freeHintsLeft => max(0, _params.hintMax - _hintsUsed);
  int get _boughtLeft => _wallet.count(AbilityWallet.sudokuHint);

  @override
  void initState() {
    super.initState();
    _owned = isSudokuFamilyOwned;
    _trail = TrailCheckpoint.current(widget.state, host: 'sudoku');
    // Ключ веб-версии — `psygames_sudoku_samurai_level_<профиль>`, отсюда имя игры.
    _ladder = LevelLadder(
      gameId: 'sudoku_samurai',
      store: SharedLevelStore(widget.state),
      maxLevel: samuraiMaxLevel,
    );
    _boot();
  }

  @override
  void dispose() {
    _persist();   // уход с экрана — с живым временем, а не с тем, что было на прошлом ходу
    _hCtrl.dispose();
    _vCtrl.dispose();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (_ladder.isReplay) _replayLevel = _ladder.level;
    final levels = await SamuraiLevels.load();
    if (!mounted) return;
    setState(() => _levels = levels);
    if (!_home) await _resumeOrDeal();
  }

  Future<void> _resumeOrDeal() async {
    final saved = _trail != null
        ? _trail.read()
        : _owned || _replayLevel != null
        ? null : await _resume.load(preserveInvalid: widget.showLevelSetup);
    if (!mounted) return;
    if (saved == null || !_restore(saved)) _deal();
  }

  void _startFromHome() {
    if (_starting) return;
    setState(() => _starting = true);
    unawaited(_resumeOrDeal());
  }

  void _selectReplay(int level) {
    _ladder.selectForSetup(level);
    _replayLevel = _ladder.isReplay ? _ladder.level : null;
  }

  void _next() {
    if (_replayLevel case final replay?) {
      if (_won && _counted) {
        _replayLevel = null;
        unawaited(_resumeOrDeal());
        return;
      }
      _ladder.selectForSetup(replay);
    }
    _deal();
  }

  /// 🔴 НЕЗАКОНЧЕННАЯ ПАРТИЯ — ФОРМАТ ВЕБА (sudoku-samurai.tsx, SamuraiResume, RESUME_V 2; сверка
  /// 138f7818, задача b5df5096 п.3). Партия идёт под час на 369 клетках, а свёрнутое приложение
  /// натив раздавал заново. Ключ и конверт — каркаса (`ResumeStore`, как `services/resume` веба),
  /// поля — веба: level, megaboss, solution, grid, given, marks (21×21; пометок у натива нет —
  /// нули), errors, hintUses, elapsed, history {past: [{r, c, from, to}], future: []}.
  /// Пишется после каждого хода, подсказки, отмены и при уходе; стирается победой, проигрышем
  /// и новой раздачей (новая доска сразу ложится своим снимком, как в вебе).
  late final ResumeStore _resume = ResumeStore(widget.state, 'sudoku_samurai', samuraiResumeVersion);

  /// Веха мегабосса ПАРТИИ (null — обычная): ездит в снимке — поднятая обычным входом
  /// мега-партия сохраняет свою метку, как в вебе.
  late int? _megaboss = widget.megabossFrom;

  Map<String, Object?> _snapshot() {
    final board = _board!;
    return {
      'level': board.level,
      'megaboss': _megaboss,
      'solution': board.solution,
      'grid': _grid,
      'given': _given,
      'marks': [for (var r = 0; r < samuraiSize; r++) List<int>.filled(samuraiSize, 0)],
      'errors': _errors,
      'hintUses': _hintsUsed,
      if (LessonUsed.inRound) 'lessonUsed': true,
      // Натив-только: веб этих полей не читает; без них поднятая партия забыла бы покупку.
      if (_lifeSpent) 'secondLife': true,
      if (_boughtHints > 0) 'boughtHints': _boughtHints,
      'elapsed': _elapsed,
      'history': {
        'past': [for (final h in _history) {'r': h.r, 'c': h.c, 'from': h.was, 'to': h.to}],
        'future': const <Object>[],
      },
    };
  }

  /// Записать (или стереть, если партия кончилась). Без ожидания: хранилище общее, а экран
  /// не должен ждать диска между касаниями.
  void _persist() {
    if (_replayLevel != null || _board == null || _grid.isEmpty) return;
    if (_trail case final trail?) {
      unawaited(_won || _lost ? trail.clear() : trail.save(_snapshot()));
      return;
    }
    if (_owned) return;
    if (_won || _lost) {
      unawaited(_resume.clear());
      return;
    }
    unawaited(_resume.save(_snapshot()));
  }

  ({
    SamuraiBoard board,
    List<List<int>> grid,
    List<List<bool>> given,
    int? mega,
  })? _decodeField(Map<String, Object?> s) {
    List<List<int>>? ints(Object? v) {
      if (v is! List || v.length != samuraiSize) return null;
      final out = <List<int>>[];
      for (final row in v) {
        if (row is! List || row.length != samuraiSize) return null;
        out.add([for (final x in row) x is num ? x.toInt() : 0]);
      }
      return out;
    }

    final solution = ints(s['solution']), grid = ints(s['grid']);
    final givenRaw = s['given'];
    final level = s['level'];
    if (solution == null || grid == null || level == null || givenRaw is! List || givenRaw.length != samuraiSize) {
      return null;
    }
    if (level is! num || level.toInt() != _ladder.level) return null;
    final given = <List<bool>>[];
    for (final row in givenRaw) {
      if (row is! List || row.length != samuraiSize) return null;
      given.add([for (final x in row) x == true]);
    }
    final mega = _snapshotInt(s['megaboss']);
    if (widget.megabossFrom != null && mega != widget.megabossFrom) return null;
    final puzzle = [
      for (var r = 0; r < samuraiSize; r++) [for (var c = 0; c < samuraiSize; c++) given[r][c] ? solution[r][c] : 0],
    ];
    var blanks = 0;
    for (var r = 0; r < samuraiSize; r++) {
      for (var c = 0; c < samuraiSize; c++) {
        if (isSamuraiCell(r, c) && !given[r][c]) blanks++;
      }
    }
    return (
      board: SamuraiBoard(level: level.toInt(), puzzle: puzzle, solution: solution, tier: null, blanks: blanks),
      grid: grid, given: given, mega: mega,
    );
  }

  static int? _snapshotInt(Object? value) => value is num ? value.toInt() : null;

  /// Restore only the same level and megaboss used by the draft preview.
  bool _restore(Map<String, Object?> s) {
    final data = _decodeField(s);
    if (data == null) return false;
    final history = s['history'];
    final past = history is Map ? history['past'] : null;
    final elapsed = _snapshotInt(s['elapsed']) ?? 0;
    setState(() {
      _started = true;
      _starting = false;
      _counted = false;
      _settled = true;
      _endLevel = null;
      _wonScore = null;
      _board = data.board;
      _failure = null;
      _grid = data.grid;
      _given = data.given;
      _history
        ..clear()
        ..addAll([
          if (past is List)
            for (final m in past.whereType<Map>())
              if (m['kind'] == null || m['kind'] == 'digit')
                if (_snapshotInt(m['r']) case final r? when r >= 0 && r < samuraiSize)
                  if (_snapshotInt(m['c']) case final c? when c >= 0 && c < samuraiSize)
                    (
                      r: r,
                      c: c,
                      was: _snapshotInt(m['from']) ?? 0,
                      to: _snapshotInt(m['to']) ?? 0,
                    ),
        ]);
      _selected = null;
      _errors = _snapshotInt(s['errors']) ?? 0;
      _hintsUsed = _snapshotInt(s['hintUses']) ?? 0;
      _won = false;
      _lost = false;
      _deathOffer = false;
      _lifeSpent = s['secondLife'] == true;
      _boughtHints = _snapshotInt(s['boughtHints']) ?? 0;
      // Время — с НАКОПЛЕННОГО: часы между сессиями ушли вперёд, а партия всё это время стояла.
      _startedAt = gameNow() - elapsed * 1000;
      _megaboss = data.mega;
    });
    if (s['lessonUsed'] == true) LessonUsed.mark();
    // Снимок лёг в момент предложения второй жизни — поднятая партия снова спрашивает.
    if (_errors >= _errorCap) setState(_outOfLives);
    return true;
  }

  /// Раздача уровня, выбранного на ОБЩЕЙ карте каркаса ([GameShell.playLevel]): «Заново?» при живой
  /// партии, затем ступень и доска. Потолок (`best`) не трогается.
  Future<void> _playPicked(int level) => restartGuarded(context, live: _live, deal: () async {
        _selectReplay(level);
        await _resumeOrDeal();
      });

  void _deal() {
    final levels = _levels;
    if (levels == null) return;
    final board = levels.boardFor(_ladder.level, seed: DateTime.now().millisecondsSinceEpoch);
    LessonUsed.reset();
    setState(() {
      _started = true;
      _starting = false;
      _counted = false;
      _settled = true;
      _endLevel = null;
      _wonScore = null;
      _board = board;
      _failure = board == null ? L.t('sdkNoBoards') : null;
      _grid = board == null ? const [] : [for (final row in board.puzzle) [...row]];
      _given = board == null ? const [] : [for (final row in board.puzzle) [for (final v in row) v != 0]];
      _history.clear();
      _selected = null;
      _errors = 0;
      _hintsUsed = 0;
      _won = false;
      _lost = false;
      _deathOffer = false;
      _lifeSpent = false;
      _boughtHints = 0;
      _startedAt = gameNow();
      _megaboss = widget.megabossFrom;
    });
    _persist();
  }

  /// 🔴 ОТЧЁТ ПАРТИИ — КАК У ВЕБА (sudoku-samurai.tsx, saveSession; сверка 138f7818). До 02.10
  /// натив звал `win()` без аргументов: нативные победы не попадали ни в «лучшее время
  /// ступени», ни в счёт, а проигрыш не писался вовсе. Счёт — формула веба: штраф за время
  /// насыщается (партия идёт час), у победы есть пол.
  int _score(int level) => max(samuraiWinFloor,
      (4000 + level * 150 - _errors * 50 - min(_elapsed, samuraiTimeCap) * 2 - _hintsUsed * 60).round());

  Map<String, Object?> _details(int level, {required bool completed}) => {
        'errors': _errors,
        'completed': completed,
        'samurai': true,
        'level': level,
        'hint_uses': _hintsUsed,
        if (_lifeSpent) 'second_life': true,
        if (!completed) 'failed_out': true,
      };

  /// Тычок в клетку. На карте он ещё и ПЕРЕВОДИТ в рабочий масштаб: карта нужна, чтобы
  /// выбрать место, а ходить с клетки в 16 точек нельзя.
  void _select(int r, int c) {
    if (_halted || !isSamuraiCell(r, c)) return;
    setState(() {
      _selected = (r: r, c: c);
      if (_zoom == SamuraiZoom.map) {
        _zoom = SamuraiZoom.work;
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
      }
    });
  }

  void _scrollToSelected() {
    final sel = _selected;
    if (sel == null || !mounted) return;
    final cell = cellSizeFor(MediaQuery.of(context).size.width, SamuraiZoom.work);
    if (_hCtrl.hasClients) {
      _hCtrl.jumpTo((cell * sel.c - 120).clamp(0, _hCtrl.position.maxScrollExtent));
    }
    if (_vCtrl.hasClients) {
      _vCtrl.jumpTo((cell * sel.r - 120).clamp(0, _vCtrl.position.maxScrollExtent));
    }
  }

  /// Поставить цифру. Ошибка — расхождение с решением: доска выгружена с проверкой
  /// единственности, поэтому «не по решению» и есть ошибка. Прощается ровно столько,
  /// сколько обещает ступень (`maxErrors`), и это ось трудности самурая.
  void _place(int value) {
    final board = _board;
    final sel = _selected;
    if (board == null || sel == null || _halted) return;
    if (_given[sel.r][sel.c]) return;
    final right = value == 0 || board.solution[sel.r][sel.c] == value;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));

    setState(() {
      _history.add((r: sel.r, c: sel.c, was: _grid[sel.r][sel.c], to: value));
      _grid[sel.r][sel.c] = value;
      if (value != 0 && board.solution[sel.r][sel.c] != value) {
        _errors += 1;
        if (_errors >= _errorCap) _outOfLives();
        return;
      }
      _checkWin();
    });
    _persist();
  }

  void _erase() => _place(0);

  /// Ошибки кончились: штука в кошельке есть и жизнь ещё не тратили — партия замирает и
  /// спрашивает; иначе — проигрыш. Зовётся внутри `setState`. Автосписания нет, как у «Мишеней».
  void _outOfLives() {
    if (!_lifeSpent && _wallet.count(AbilityWallet.secondLife) > 0) {
      _deathOffer = true;
      return;
    }
    _lose();
  }

  void _lose() {
    _deathOffer = false;
    _lost = true;
    final level = _ladder.level;
    _endLevel = level;
    final board = _board;
    _settled = false;
    unawaited(_ladder.fail(
      timeSeconds: _elapsed,
      errors: _errors,
      mode: 'samurai-level-$level',
      difficulty: 'Level $level',
      details: _details(level, completed: false),
      advance: !_lifeSpent,
    ).then((_) {
      if (mounted && identical(board, _board) && _lost) {
        setState(() => _settled = true);
      }
    }));
  }

  Future<void> _takeLife() async {
    if (_spending || _lifeSpent || !_deathOffer) return;
    setState(() => _spending = true);
    final ok = await _wallet.spend(AbilityWallet.secondLife);
    if (!mounted) return;
    setState(() {
      _spending = false;
      if (!ok) return;
      _lifeSpent = true;
      _deathOffer = false;
    });
    _persist();
  }

  void _declineLife() {
    if (!_deathOffer) return;
    setState(_lose);
    _persist();
  }

  void _undo() {
    if (_history.isEmpty || _halted) return;
    setState(() {
      final last = _history.removeLast();
      _grid[last.r][last.c] = last.was;
    });
    _persist();
  }

  void _hint() {
    final board = _board;
    final sel = _selected;
    if (board == null || sel == null || _halted) return;
    if (_hintsUsed >= _params.hintMax) {
      // Бесплатные кончились — купленная. Клетку задания и уже верную не открываем: штука ушла бы впустую.
      if (_given[sel.r][sel.c] || _grid[sel.r][sel.c] == board.solution[sel.r][sel.c]) return;
      unawaited(_buyHint());
      return;
    }
    _openCell();
  }

  Future<void> _buyHint() async {
    if (_spending) return;
    setState(() => _spending = true);
    final ok = await _wallet.spend(AbilityWallet.sudokuHint);
    if (!mounted) return;
    setState(() => _spending = false);
    if (!ok) return;
    _boughtHints += 1;
    _openCell();
  }

  void _openCell() {
    final board = _board;
    final sel = _selected;
    if (board == null || sel == null || _halted) return;
    setState(() {
      _history.add((r: sel.r, c: sel.c, was: _grid[sel.r][sel.c], to: board.solution[sel.r][sel.c]));
      _grid[sel.r][sel.c] = board.solution[sel.r][sel.c];
      _hintsUsed += 1;
      _checkWin();
    });
    _persist();
  }

  void _checkWin() {
    final board = _board;
    if (board == null) return;
    if (!isSolved(_grid, board.solution)) return;
    _won = true;
    final level = _ladder.level;
    _endLevel = level;
    _settled = false;
    final score = _score(level);
    _wonScore = score;
    unawaited(_ladder.win(
      score: score,
      timeSeconds: _elapsed,
      errors: _errors,
      mode: 'samurai-level-$level',
      difficulty: 'Level $level',
      // Веха классической лестницы: «пришёл мегабоссом с уровня N», а не сам — как в вебе,
      // только у победы (sudoku-samurai.tsx, details.megaboss_from).
      details: {..._details(level, completed: true), 'megaboss_from': ?_megaboss},
      // Жизнь даёт продолжить игру; звёзды по-прежнему учитывают ошибки и подсказки.
      stars: samuraiStars(_errors, _hintsUsed),
    ).then((counted) {
      if (mounted && identical(board, _board) && _won) {
        setState(() {
          _counted = counted;
          _settled = true;
        });
      }
    }));
  }

  int get _left {
    var k = 0;
    for (final cell in samuraiCells) {
      if (_grid[cell[0]][cell[1]] == 0) k++;
    }
    return k;
  }

  /// 🔴 РАЗБОР САМУРАЯ — ТОТ ЖЕ УЧИТЕЛЬ, ЧТО У КЛАССИКИ, НО ПРАВИЛО ДРУГОЕ.
  ///
  /// Кандидаты считает `isValid` самой игры: клетка перекрытия принадлежит двум
  /// сеткам сразу, и своя копия правила в учителе дала бы ход, невозможный в
  /// партии. Приём «в строке осталось одно место» здесь ВЫКЛЮЧЕН: строка поля
  /// 21×21 пересекает две сетки, и подпись «в строке 4» назвала бы не ту линию.
  /// Заголовок один на экран и на разбор: вторая строка — второй долг подписей.
  String get _title => L.t('samuraiTitle');

  List<LessonStep> _lessonSteps() {
    final board = _board;
    if (board == null || _grid.isEmpty) return const [];
    return sudokuLessonSteps(
      say: (key, args) {
        var out = switch (key) {
          'teachSudokuNaked' => L.t('teachSudokuNaked'),
          'teachSudokuHiddenBox' => L.t('teachSudokuHiddenBox'),
          _ => L.t('teachSudokuPlain'),
        };
        for (final e in args.entries) {
          out = out.replaceAll('{${e.key}}', e.value);
        }
        return out;
      },
      grid: _grid,
      solution: board.solution,
      n: samuraiSize,
      br: 3,
      bc: 3,
      candidates: (g, r, c) => [for (var d = 1; d <= 9; d += 1) if (isValid(g, r, c, d)) d],
      exists: isSamuraiCell,
      lineSingles: false,
    );
  }

  Future<void> _openLesson() async {
    final steps = _lessonSteps();
    final board = _board;
    if (steps.isEmpty || board == null) return;
    LessonUsed.mark();
    _persist();
    final h = ScrollController();
    final v = ScrollController();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: _title,
        steps: steps,
        board: (context, side, shown) {
          final m = steps[shown.clamp(0, steps.length - 1)].payload as SudokuMove;
          // Карта целиком, даже если обычная минимальная клетка (12 px)
          // не влезает в квадрат плеера на узком телефоне.
          final canvas = max(side, samuraiSize * 12.0);
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox.square(
              dimension: canvas,
              child: SamuraiField(
                board: board,
                grid: m.grid,
                given: _given,
                selected: (r: m.r, c: m.c),
                zoom: SamuraiZoom.map,
                height: canvas,
                hCtrl: h,
                vCtrl: v,
                onTap: (_, _) {},
              ),
            ),
          );
        },
      ),
    ));
    h.dispose();
    v.dispose();
  }

  /// В партии есть что терять: ход, ошибка или подсказка — и она не кончилась. Тогда выход и «Заново»
  /// спрашивают (leave_guard.dart; сверка 138f7818 п.2).
  bool get _live => (_history.isNotEmpty || _errors > 0 || _hintsUsed > 0) && !_won && !_lost;

  Widget? _setupField() {
    final raw = _replayLevel == null ? _resume.peek() : null;
    final saved = raw == null ? null : _decodeField(raw);
    final board = saved?.board ?? _levels?.boardFor(_ladder.level, seed: 23041);
    if (board == null) return null;
    return FittedBox(
      key: Key(saved == null ? 'samurai-setup-sample' : 'samurai-setup-resume'),
      fit: BoxFit.scaleDown,
      child: SizedBox.square(
        dimension: 256,
        child: SamuraiField(
          board: board,
          grid: saved?.grid ?? board.puzzle,
          given: saved?.given ?? [for (final row in board.puzzle) [for (final n in row) n != 0]],
          height: 256,
          selected: null,
          zoom: SamuraiZoom.map,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_home) {
      return SudokuFamilyHome(
        title: _title,
        startKey: const Key('samurai-home-start'),
        lead: GameSetupLead.ranked(
          slug: 'samurai',
          icon: Icons.grid_on,
          ladder: _ladder,
          preview: _setupField(),
          previewHeight: 224,
          onPick: (level) {
            if (_starting) return;
            setState(() => _selectReplay(level));
          },
        ),
        controls: [Text(L.t('samuraiDesc'), textAlign: TextAlign.center)],
        onStart: _starting ? null : _startFromHome,
      );
    }
    final levels = _levels;
    final board = _board;

    return LeaveGuard(live: _live, saved: true, child: GameShell(
      playLevel: _playPicked, // карта уровней — общая, каркаса
      title: _title,
      onLesson: _lessonSteps().isEmpty ? null : _openLesson,
      hud: [
        HudItem(label: L.t('sdkHudStage'), value: '$_hudLevel', icon: Icons.trending_up),
        HudItem(label: L.t('errors'), value: '$_errors/$_errorCap', icon: Icons.close),
        if (board != null) HudItem(label: L.t('hcLeft'), value: '$_left', icon: Icons.grid_on),
      ],
      field: (context, height) {
        if (levels == null) return const Center(child: CircularProgressIndicator());
        if (board == null) return Center(child: Text(_failure ?? L.t('sdkBoardFailed')));
        return AnswerMark(
          feedback: _answerFeedback,
          value: 'answer',
          child: SamuraiField(
            board: board,
            grid: _grid,
            given: _given,
            selected: _selected,
            zoom: _zoom,
            height: height,
            hCtrl: _hCtrl,
            vCtrl: _vCtrl,
            onTap: _select,
          ),
        );
      },
      auxRow: AuxBar(children: [
        AuxAction(
          icon: _zoom == SamuraiZoom.map ? Icons.zoom_in : Icons.map_outlined,
          label: _zoom == SamuraiZoom.map ? L.t('sdkZoomCloser') : L.t('sdkWholeShape'),
          onPressed: () => setState(() {
            _zoom = _zoom == SamuraiZoom.map ? SamuraiZoom.work : SamuraiZoom.map;
            if (_zoom == SamuraiZoom.work) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
            }
          }),
        ),
        AuxAction(
          icon: Icons.undo,
          label: L.t('btn_undo'),
          onPressed: _history.isEmpty || _halted ? null : _undo,
        ),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: () => restartGuarded(context, live: _live, deal: _deal)),
        AuxAction(
          icon: Icons.lightbulb_outline,
          label: L.t('btn_hint'),
          tint: GameColors.of(context).hint,
          count: _params.hintMax > 0 || _boughtLeft > 0 ? _freeHintsLeft + _boughtLeft : null,
          onPressed: (_freeHintsLeft + _boughtLeft > 0 && _selected != null && !_halted && !_spending)
              ? _hint
              : null,
        ),
      ]),
      toolbar: board == null
          ? null
          : _deathOffer
              ? SecondLifeOffer(
                  left: _wallet.count(AbilityWallet.secondLife),
                  onTake: _spending ? null : _takeLife,
                  onDecline: _declineLife,
                )
              : _Toolbar(
                  won: _won,
                  lost: _lost,
                  playedLevel: _endLevel,
                  owned: _owned,
                  ladder: _ladder,
                  counted: _counted,
                  settled: _settled,
                  score: _wonScore == null ? null : '${L.t('score')}: $_wonScore',
                  onDigit: _place,
                  onErase: _erase,
                  onNext: _next,
                  note: _lifeSpent ? L.t('sudokuSecondLifeUsed') : null,
                ),
      pauseActions: [
        PauseAction(label: L.t('sdkStartOver'), icon: Icons.refresh, onPressed: () => restartGuarded(context, live: _live, deal: _deal)),
      ],
    ));
  }
}

/// Поле: на карте вся фигура целиком, в рабочем масштабе — листается в обе стороны.
class SamuraiField extends StatelessWidget {
  const SamuraiField({
    super.key,
    required this.board,
    required this.grid,
    required this.given,
    required this.selected,
    required this.zoom,
    required this.height,
    this.hCtrl,
    this.vCtrl,
    this.onTap,
  });

  final SamuraiBoard board;
  final List<List<int>> grid;
  final List<List<bool>> given;
  final ({int r, int c})? selected;
  final SamuraiZoom zoom;
  final double height;
  final ScrollController? hCtrl;
  final ScrollController? vCtrl;
  final void Function(int r, int c)? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, c) {
        // 🔴 Размер считается от места, которое ДАЛ КАРКАС (высота плюс ширина), а не от
        // окна. Ровно на этом веб-версия рисовала карту поверх крышки с показателями.
        final cell = cellSizeFor(c.maxWidth, zoom, heightRoom: height);
        final side = cell * samuraiSize;

        final grid0 = SizedBox(
          width: side,
          height: side,
          child: Column(
            children: [
              for (var r = 0; r < samuraiSize; r++)
                SizedBox(
                  height: cell,
                  child: Row(
                    children: [
                      for (var col = 0; col < samuraiSize; col++)
                        if (!isSamuraiCell(r, col))
                          SizedBox(width: cell, height: cell)
                        else
                          _Cell(
                            size: cell,
                            row: r,
                            col: col,
                            value: grid[r][col],
                            given: given[r][col],
                            wrong: cellWrong(grid, board.solution, r, col).error,
                            selected: selected != null && selected!.r == r && selected!.c == col,
                            scheme: scheme,
                            onTap: onTap,
                          ),
                    ],
                  ),
                ),
            ],
          ),
        );

        // 🔴 КАРТА ТОЖЕ ЛИСТАЕТСЯ, КОГДА МЕСТА НЕ ХВАТИЛО. Клетка не опускается ниже
        // 12 точек (мельче карта бесполезна), поэтому в тесном поле 21 ряд по 12 точек
        // = 252 точки может не влезть в высоту каркаса — замер веб-версии давал поле
        // 179. Влезает — показываем целиком по центру; не влезает — листается, но
        // НЕ обрезается молча: нижние сетки иначе пропадают вместе с кнопками.
        if (zoom == SamuraiZoom.map) {
          if (side <= height) return Center(child: grid0);
          return SingleChildScrollView(
            controller: vCtrl,
            child: Center(child: grid0),
          );
        }
        return SingleChildScrollView(
          controller: vCtrl,
          child: SingleChildScrollView(
            controller: hCtrl,
            scrollDirection: Axis.horizontal,
            child: grid0,
          ),
        );
      },
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.size,
    required this.row,
    required this.col,
    required this.value,
    required this.given,
    required this.wrong,
    required this.selected,
    required this.scheme,
    required this.onTap,
  });

  final double size;
  final int row;
  final int col;
  final int value;
  final bool given;
  final bool wrong;
  final bool selected;
  final ColorScheme scheme;
  final void Function(int r, int c)? onTap;

  /// Толстая черта на границе блока 3×3 ЛЮБОЙ из сеток клетки — иначе на перекрытии
  /// пропадает граница, и человек не видит, где кончается одна сетка и начинается другая.
  bool _thick(int r, int c, int dr, int dc) {
    for (final g in gridsOf(r, c)) {
      final rr = r - g[0], cc = c - g[1];
      if (dr != 0 && (dr < 0 ? rr % 3 == 0 : rr % 3 == 2)) return true;
      if (dc != 0 && (dc < 0 ? cc % 3 == 0 : cc % 3 == 2)) return true;
    }
    // Край доски: за ним клетки нет.
    return !isSamuraiCell(r + dr, c + dc);
  }

  BorderSide _side(GameColors gc, bool thick) => BorderSide(
        color: thick ? gc.boardLineStrong : gc.boardLine,
        width: thick ? 1.6 : 0.4,
      );

  @override
  Widget build(BuildContext context) {
    final gc = GameColors.of(context);
    final tap = onTap;
    final bg = wrong
        ? scheme.errorContainer
        : selected
            ? scheme.primaryContainer
            : gc.cell;
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: bg,
        child: InkWell(
          key: Key('${tap == null ? 'setup-' : ''}cell_${row}_$col'),
          onTap: tap == null ? null : () => tap(row, col),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: _side(gc, _thick(row, col, -1, 0)),
                left: _side(gc, _thick(row, col, 0, -1)),
                bottom: _side(gc, _thick(row, col, 1, 0)),
                right: _side(gc, _thick(row, col, 0, 1)),
              ),
            ),
            child: Center(
              child: Text(
                value == 0 ? '' : '$value',
                style: TextStyle(
                  fontSize: size * 0.52,
                  fontWeight: given ? FontWeight.w800 : FontWeight.w500,
                  color: wrong
                      ? scheme.onErrorContainer
                      : given
                          ? gc.onCell
                          : gc.inkPlaced,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Липкий низ: девять цифр и «Стереть», ряды делятся поровну.
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.won,
    required this.lost,
    required this.onDigit,
    required this.onErase,
    required this.onNext,
    this.note,
    this.playedLevel,
    required this.ladder,
    required this.owned,
    required this.counted,
    required this.settled,
    this.score,
  });

  final bool won;
  final bool lost;
  final void Function(int) onDigit;
  final VoidCallback onErase;
  final VoidCallback onNext;

  /// Отметка о потраченной жизни; `null` — строки нет.
  final String? note;
  final int? playedLevel;
  final LevelLadder ladder;
  final bool owned, counted, settled;
  final String? score;

  @override
  Widget build(BuildContext context) {
    final line = note == null
        ? null
        : Text(note!, key: const Key('life-spent-note'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12));
    if (won || lost) {
      return sudokuFamilyResult(
        ladder: ladder, won: won, counted: counted, settled: settled, owned: owned,
        level: playedLevel, next: onNext, score: score, details: line,
        nextLabel: won && counted ? L.t('sdkNextStage') : L.t('retry'),
      );
    }
    final keys = LayoutBuilder(
      builder: (context, c) {
        const keyWidth = 48.0, gap = 6.0;
        const keys = 10;                                      // девять цифр и «Стереть»
        final fit = ((c.maxWidth - 8 + gap) / (keyWidth + gap)).floor().clamp(1, keys);
        final rows = (keys / fit).ceil();
        final perRow = (keys / rows).ceil();
        final width = perRow * keyWidth + (perRow - 1) * gap;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: SizedBox(
              width: width,
              child: Wrap(
                spacing: gap,
                runSpacing: gap,
                alignment: WrapAlignment.center,
                children: [
                  for (var v = 1; v <= 9; v++)
                    SizedBox(
                      width: keyWidth,
                      height: keyWidth,
                      child: FilledButton(
                        key: Key('digit$v'),
                        onPressed: () => onDigit(v),
                        style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text('$v', style: const TextStyle(fontSize: 20)),
                      ),
                    ),
                  SizedBox(
                    width: keyWidth,
                    height: keyWidth,
                    child: OutlinedButton(
                      key: const Key('erase'),
                      onPressed: onErase,
                      style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                      child: const Icon(Icons.backspace_outlined, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    return line == null ? keys : Column(mainAxisSize: MainAxisSize.min, children: [line, keys]);
  }
}
