/// ЭКРАН «КОШЕК» (Queens / Star Battle с одной фигурой).
///
/// Решение Дениса 24.09.2026: игра кладётся карточкой в развилку «Судоку». Поведение
/// снято с кадра, который он показал: тычок гоняет клетку по кругу «пусто → ✕ → кошка»,
/// сверху счётчик найденных и жизни, снизу отмена и подсказка.
///
/// 🔴 ✕ — ЭТО НЕ ХОД, А ПОМЕТКА. Тот же смысл, что карандаш в судоку: человек
/// отмечает «сюда нельзя» и ничем не рискует. Ошибкой считается только КОШКА не на
/// своём месте — как в судоку ошибкой считается цифра не по решению.
///
/// 🔴 ЛЕСТНИЦА — ПО МЕРЕ ТРУДНОСТИ, А НЕ ПО РАЗМЕРУ ПОЛЯ (звено 3, задача a7987915).
/// Прежняя заглушка растила сторону 6 → 10; замер 01.10.2026 показал, что размер
/// трудности не даёт. Теперь уровень — окно меры ([gradeCats]: нужный приём и цена), карта
/// отбирается под окно ([dealCatsLevel]); таблица и замер — в шапке `ladder.dart`.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/soft_entry.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/swipe_select.dart';
import '../../shell/game_colors.dart';
import 'cat_token.dart';
import 'grade.dart';
import 'ladder.dart';
import 'lesson.dart';
import 'rules.dart';

class CatsScreen extends StatefulWidget {
  const CatsScreen({super.key, required this.state, this.showLevelSetup = false, this.sizeLadder = false});

  final SharedState state;
  final bool showLevelSetup;
  final bool sizeLadder;

  @override
  State<CatsScreen> createState() => _CatsScreenState();
}

class _CatsScreenState extends State<CatsScreen> {
  late bool _usingSizeLadder = widget.sizeLadder || GamePreset.sudokuTrailIntro;
  bool _switchingTrack = false;

  bool get _introFinished =>
      _usingSizeLadder && _won && _settled && _counted &&
      _endLevel == catsSizeLadderLength;

  Future<void> _openRegularLevels() async {
    if (_switchingTrack || !_introFinished) return;
    _switchingTrack = true;
    try {
      await widget.state.set(regularAfterIntroKey(widget.state, 'cats'), '1');
      if (!mounted) return;
      useRegularLevelPreset();
      LevelLadder.newScreen();
      _usingSizeLadder = false;
      await _boot();
    } finally {
      _switchingTrack = false;
    }
  }

  static const lives = 3;
  /// Подсказок на партию — от ступени ([catsHintMax]); берётся при раздаче, чтобы победа,
  /// поднявшая ступень, не перерисовала счётчик под уже сыгранной доской.
  int _hintMax = 3;
  String? _hintExplanation;

  late LevelLadder _ladder;
  CatsBoard? _board;

  /// Мера выданной карты — уходит в отчёт партии.
  CatsGrade? _grade;

  /// Что игрок поставил в каждой клетке.
  final Map<CatCell, CatMark> _marks = {};
  late final _answerFeedback = AnswerFeedback(widget.state);

  /// Лента ходов: отмена возвращает клетку в прежнее состояние.
  final List<({CatCell cell, CatMark was})> _history = [];

  int _errors = 0;
  int _hintsUsed = 0;
  bool _won = false;
  bool _lost = false;
  bool _ready = false;
  bool _started = false;
  bool _settled = false;
  bool _counted = false;
  bool get _home => widget.showLevelSetup && showPersonalGameHome(_ready && !_started);
  Future<CatsDeal?>? _setupDeal;
  (int, int, bool)? _setupKey;

  /// 🔴 СТУПЕНЬ СЫГРАННОЙ ПАРТИИ — ДЛЯ ШАПКИ, ПОКА НА ЭКРАНЕ ИТОГ. [LevelLadder.win] поднимает
  /// ступень сразу, и до 21.10 над решённой доской с «Далее» шапка уже показывала следующую
  /// (замер: «Кошки», ступень 1 → «Уровень: 2»). Тот же дефект веба чинила ветка 17.09
  /// `sudoku/cleared-card-level`, в натив он переехал вместе с экраном.
  int? _endLevel;

  int get _hudLevel => (_won || _lost) ? (_endLevel ?? _ladder.level) : _ladder.level;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    _ladder = LevelLadder(
      gameId: _usingSizeLadder ? catsSizeLadderId : 'cats',
      store: SharedLevelStore(widget.state),
      maxLevel: _usingSizeLadder ? catsSizeLadderLength : 999,
      sessionType: 'cats',
      sessionMode: _usingSizeLadder ? 'sizes' : null,
    );
    await _ladder.load();
    if (!mounted) return;
    setState(() => _ready = true);
    if (_home) {
      _prepareSetup();
    } else {
      _deal();
    }
  }

  /// Ключ счётчика попыток — тот же приём, что в судоку: номер попытки входит в
  /// зерно, поэтому после проигрыша приходит ДРУГАЯ доска, а не та же самая.
  String get _tryKey =>
      '${SharedState.prefix}${_usingSizeLadder ? catsSizeLadderId : 'cats'}_try_${widget.state.activeProfile}';

  int get _attempt => int.tryParse(widget.state.get(_tryKey) ?? '') ?? 0;

  static CatsDeal? _buildDeal((int, int, bool) key) => key.$3
      ? dealCatsSizeLevel(key.$1, key.$2)
      : dealCatsLevel(key.$1, 'cats|L${key.$1}|A${key.$2}', boardVariant: key.$2);

  void _prepareSetup() {
    final key = (_ladder.level, _attempt, _usingSizeLadder);
    if (key == _setupKey) return;
    _setupKey = key;
    _setupDeal = compute(_buildDeal, key);
  }

  void _deal({CatsDeal? prepared}) {
    final level = _ladder.level;
    final deal = prepared ?? _buildDeal((level, _attempt, _usingSizeLadder));
    setState(() {
      _started = true;
      _settled = false;
      _counted = false;
      _board = deal?.puzzle.board;
      _grade = deal?.grade;
      _marks.clear();
      _history.clear();
      _errors = 0;
      _hintsUsed = 0;
      _hintExplanation = null;
      _hintMax = _usingSizeLadder ? (level <= 2 ? 3 : level <= 4 ? 2 : 1) : catsHintMax(catsLevel(level));
      _won = false;
      _lost = false;
    });
  }

  Set<CatCell> get _cats =>
      {for (final e in _marks.entries) if (e.value == CatMark.cat) e.key};

  /// Вскрытая клетка (кошка или промах) — правда о ней уже показана, тычки её не меняют.
  bool _revealed(CatCell cell) {
    final m = _marks[cell];
    return m == CatMark.cat || m == CatMark.miss;
  }

  /// Короткий тычок — пометка ✕: пусто ↔ ✕. Это заметка игрока, жизни не стоит.
  ///
  /// ⚠️ До 02.10.2026 тычок гонял клетку по кругу пусто → ✕ → кошка, и кошка вставала
  /// в любую клетку — неверная оставалась на доске со снятой жизнью, и так, пока не
  /// расставишь всех (замечание Дениса). Кошка теперь только вскрывается: [_reveal].
  void _tap(int r, int c) {
    final board = _board;
    if (board == null || _won || _lost) return;
    final cell = r * board.n + c;
    if (_revealed(cell)) return;
    final was = _marks[cell] ?? CatMark.empty;
    setState(() {
      _history.add((cell: cell, was: was));
      if (was == CatMark.cross) {
        _marks.remove(cell);
      } else {
        _marks[cell] = CatMark.cross;
      }
    });
  }

  /// Протяжка по клеткам (общий жест каркаса, `shell/swipe_select.dart`) ставит ✕ на каждую пройденную
  /// клетку — как короткий тычок, но не переключая: уже помеченная не снимается. Вскрытие кошки остаётся
  /// за долгим нажатием: палец, ушедший с клетки, долгое нажатие отменяет сам, поэтому протяжка кошку
  /// не вскроет и жизнь не снимет.
  void _swipeMark(int r, int c) {
    final board = _board;
    if (board == null || _won || _lost) return;
    final cell = r * board.n + c;
    if (_revealed(cell) || _marks[cell] == CatMark.cross) return;
    setState(() {
      _history.add((cell: cell, was: _marks[cell] ?? CatMark.empty));
      _marks[cell] = CatMark.cross;
    });
  }

  /// Возврат пальца на предыдущую клетку снимает ✕, поставленный последним в этой протяжке.
  void _swipeUnmark(int r, int c) {
    final board = _board;
    if (board == null || _won || _lost) return;
    final cell = r * board.n + c;
    if (_marks[cell] != CatMark.cross || _history.isEmpty || _history.last.cell != cell) return;
    setState(() {
      final last = _history.removeLast();
      if (last.was == CatMark.empty) {
        _marks.remove(cell);
      } else {
        _marks[cell] = last.was;
      }
    });
  }

  /// Долгое нажатие — вскрыть кошку. В разгадке — кошка встаёт насовсем; нет — промах:
  /// красный ✕ и минус жизнь. Доска с единственным решением позволяет сказать это
  /// прямо: «не в разгадке» и значит «неверно». Вибрация — через общий тумблер.
  void _reveal(int r, int c) {
    final board = _board;
    if (board == null || _won || _lost) return;
    final cell = r * board.n + c;
    if (_revealed(cell)) return;
    final hit = board.solutionCells.contains(cell);
    unawaited(_answerFeedback.show('answer', hit ? 'answer' : null, right: hit));
    setState(() {
      _marks[cell] = hit ? CatMark.cat : CatMark.miss;
      if (hit) {
        _checkWin();
        return;
      }
      _errors += 1;
      if (_errors >= lives) {
        _lost = true;
        if (!GamePreset.isWarmup && !GamePreset.isTransit) _bumpAttempt();
        _endLevel = _ladder.level;
        unawaited(_settle(board, passed: false));
      }
    });
  }

  /// Следующая партия этого уровня — с другой доской.
  void _bumpAttempt() => widget.state.set(_tryKey, '${_attempt + 1}');

  /// Сколько пометок можно отменить: вскрытые клетки из истории не считаются.
  int get _undoable => _history.where((h) => !_revealed(h.cell)).length;

  /// Отмена снимает последнюю пометку ✕. Вскрытое не отменяется: пометка на клетке,
  /// которую потом вскрыли, из истории просто выпадает.
  void _undo() {
    if (_won || _lost) return;
    while (_history.isNotEmpty && _revealed(_history.last.cell)) {
      _history.removeLast();
    }
    if (_history.isEmpty) return;
    setState(() {
      final last = _history.removeLast();
      if (last.was == CatMark.empty) {
        _marks.remove(last.cell);
      } else {
        _marks[last.cell] = last.was;
      }
    });
  }

  void _hint() {
    final board = _board;
    if (board == null || _won || _lost || _hintsUsed >= _hintMax) return;
    final proof = explainNextCat(board, _cats);
    if (proof == null) {
      setState(() => _hintExplanation = L.t('catsHintNoProof'));
      return;
    }
    final reason = proof.unit < board.n
        ? L.t('catsWhyRow')
        : proof.unit < board.n * 2
        ? L.t('catsWhyColumn')
        : L.t('catsWhyRegion');
    final rejected = proof.rejected;
    setState(() {
      _hintExplanation = [
        if (rejected != null)
          proof.rejectedAfterSplit
              ? L.f('catsHintBranch', {
                  'row': '${rejected ~/ board.n + 1}',
                  'col': '${rejected % board.n + 1}',
                })
              : L.f('catsHintContradiction', {
                  'row': '${rejected ~/ board.n + 1}',
                  'col': '${rejected % board.n + 1}',
                })
        else if (proof.deductions.contains(CatsStep.touch))
          L.t('catsHintTouch')
        else if (proof.deductions.isNotEmpty)
          L.t('catsHintLock'),
        '$reason.',
      ].join(' ');
      _marks[proof.cell] = CatMark.cat;
      _hintsUsed += 1;
      _checkWin();
    });
  }

  /// Отчёт партии: поле и мера выданной карты — по ним калибруется лестница (сколько
  /// побед и провалов на каждом окне меры).
  Map<String, Object?> _report(CatsBoard board) {
    final g = _grade;
    return {
      'n': board.n,
      if (g != null) ...{'tier': g.tier, 'cost': g.cost, 'steps': g.steps},
      'hints_used': _hintsUsed,
      'hints_max': _hintMax,
    };
  }

  void _checkWin() {
    final board = _board;
    if (board == null) return;
    if (!catsSolved(board, _cats)) return;
    // The last correct move hands off to the shared victory stage.
    _answerFeedback.clear();
    _won = true;
    _endLevel = _ladder.level;
    unawaited(_settle(board, passed: true));
  }

  Future<void> _settle(CatsBoard board, {required bool passed}) async {
    var counted = false;
    if (passed) {
      counted = await _ladder.win(errors: _errors, details: _report(board));
    } else {
      await _ladder.fail(errors: _errors, details: _report(board));
    }
    if (mounted && identical(board, _board) && (_won || _lost)) {
      setState(() {
        _counted = counted;
        _settled = true;
      });
    }
  }

  Widget _setup() => FutureBuilder<CatsDeal?>(
    future: _setupDeal,
    builder: (context, snap) {
      final deal = snap.connectionState == ConnectionState.done ? snap.data : null;
      const previewHeight = 224.0;
      return GameShell(
        title: L.t('catsTitle'),
        levelMap: false,
        allowPause: false,
        startAction: GameStartAction(
          key: const Key('cats-home-start'),
          onTap: deal == null ? null : () => _deal(prepared: deal),
        ),
        field: (_, height) => SetupScroll(
          height: height,
          onStart: null,
          shellOwnsStart: true,
          children: [
            GameSetupLead.ranked(
              slug: 'cats-regions',
              icon: Icons.pets_outlined,
              ladder: _ladder,
              previewHeight: previewHeight,
              preview: deal != null
                  ? CatsBoardView(
                      key: const Key('cats-setup-field'),
                      board: deal.puzzle.board,
                      marks: const {},
                      height: previewHeight,
                    )
                  : snap.connectionState == ConnectionState.done
                      ? Text(L.t('sdkNoBoards'), textAlign: TextAlign.center)
                      : const CircularProgressIndicator(),
              onPick: (level) => setState(() {
                _ladder.selectForSetup(level);
                _prepareSetup();
              }),
            ),
            Text(L.t('catsDesc'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(L.t('catsHowPress'), textAlign: TextAlign.center),
          ],
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    if (_home) return _setup();
    final board = _board;
    final n = board?.n ?? 0;
    return GameShell(
      title: L.t('catsTitle'),
      onRules: () => _showRules(context),
      onLesson: board == null ? null : _openLesson,
      hud: [
        HudItem(label: L.t('level'), value: '${_board == null ? 1 : _hudLevel}', icon: Icons.trending_up),
        HudItem(
          label: L.t('label_found'),
          value: '${_cats.length}/$n',
          icon: Icons.pets,
        ),
        HudItem(
          label: L.t('label_lives'),
          value: '${(lives - _errors).clamp(0, lives)}',
          icon: Icons.favorite,
        ),
      ],
      field: (context, height) {
        if (board == null) return const Center(child: CircularProgressIndicator());
        // Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующую доску. Доска
        // партии остаётся под счётом — видно, где стояли кошки и где были ошибки.
        if ((_won || _lost) && _settled) {
          return SizedBox(
            height: height,
            child: LevelResult.rankedRound(
              passed: _won,
              playedLevel: _endLevel ?? _ladder.level,
              ladder: _ladder,
              countedWin: _counted,
              score: '${L.t('label_found')}: ${_cats.length}/$n · ${L.t('errors')}: $_errors',
              details: VictoryReviewBoard(
                animationField: CatsBoardView(board: board, marks: _marks, height: height),
                child: CatsBoardView(
                  board: board,
                  marks: _marks,
                  height: (height - 340).clamp(72.0, 265.0),
                ),
              ),
              next: _introFinished ? _openRegularLevels : _deal,
              nextLabel: _introFinished ? L.t('sudokuRegularLevels') : null,
              settings: widget.showLevelSetup
                  ? () => setState(() {
                      _started = false;
                      _prepareSetup();
                    })
                  : null,
            ),
          );
        }
        return AnswerMark(
          feedback: _answerFeedback,
          value: 'answer',
          child: CatsBoardView(
            board: board,
            marks: _marks,
            height: height,
            onTap: _tap,
            onLongPress: _reveal,
            onSwipeMark: _swipeMark,
            onSwipeUnmark: _swipeUnmark,
          ),
        );
      },
      auxRow: AuxBar(children: [
        AuxAction(
          icon: Icons.undo,
          label: L.t('btn_undo'),
          count: _undoable == 0 ? null : _undoable,
          onPressed: _undoable == 0 || _won || _lost ? null : _undo,
        ),
        AuxAction(
          icon: Icons.lightbulb_outline,
          label: L.t('btn_hint'),
          tint: GameColors.of(context).hint,
          count: (_hintMax - _hintsUsed).clamp(0, _hintMax),
          onPressed: (_hintsUsed < _hintMax && !_won && !_lost) ? _hint : null,
        ),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _deal),
      ]),
      toolbar: (_won || _lost)
          ? null
          // 🔴 КАК СТАВИТЬ КОШКУ — НА ЭКРАНЕ, А НЕ ТОЛЬКО ЗА «?» (отзыв 9449db7a, 19.10: «как ставить
          // котов?», на кадре — одни ✕). Кошка ставится долгим нажатием, а короткое — пометка; без
          // строки под полем это угадывается только из окна правил, которое само не открывается.
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
              child: Text(
                _hintExplanation ?? L.t('catsHowPress'),
                key: const Key('cats-how-press-line'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _deal),
      ],
    );
  }

  /// Разбор: та же доска, кошки открываются по одной, каждый шаг назван приёмом.
  ///
  /// ⚠️ ПАРТИЯ С РАЗБОРОМ В УРОВЕНЬ НЕ ЗАСЧИТЫВАЕТСЯ — отметку ставит плеер каркаса
  /// (`LessonUsed.mark()`), снимает новая раздача. Правило общее для всех игр.
  Future<void> _openLesson() async {
    final board = _board;
    if (board == null) return;
    final moves = catsLessonMoves(board);
    if (moves.isEmpty) return;
    LessonUsed.mark();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: L.t('catsTitle'),
        steps: catsLessonSteps(board),
        board: (context, side, shown) => CatsBoardView(
          board: board,
          marks: catsLessonMarks(board, moves, shown),
          height: side,
          onTap: (_, _) {},
        ),
        onNewBoard: _deal,
      ),
    ));
  }

  void _showRules(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('rules'),
        title: Text(L.t('catsTitle')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('• ${L.t('catsRuleColor')}'),
            const SizedBox(height: 8),
            Text('• ${L.t('catsRuleLine')}'),
            const SizedBox(height: 8),
            Text('• ${L.t('catsRuleTouch')}'),
            const SizedBox(height: 12),
            Text(L.t('catsHowPress'), key: const Key('cats-how-press')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(L.t('start'))),
        ],
      ),
    );
  }
}

/// Девять цветов областей. Те же значения, что у закраски судоку: одна палитра на
/// раздел — второй набор разъехался бы с первым при следующей правке темы.
const _regionColors = <Color>[
  Color(0xFF8B5CF6), Color(0xFF0EA5E9), Color(0xFF22C55E), Color(0xFFF59E0B), Color(0xFFEC4899),
  Color(0xFFEF4444), Color(0xFF14B8A6), Color(0xFF6366F1), Color(0xFF84CC16),
  Color(0xFF94A3B8),
];

/// Доска: квадрат внутри высоты, которую дал каркас.
///
/// 🔴 СТОРОНА — ОТ МЕНЬШЕГО ИЗ ВЫСОТЫ ПОЛЯ И ШИРИНЫ. Ровно этого не делала веб-версия
/// судоку, и ровно про это пять жалоб на вёрстку.
///
/// Публичная, потому что ту же доску показывает разбор: вторая копия разъехалась бы
/// с первой на первой же правке вида.
class CatsBoardView extends StatelessWidget {
  const CatsBoardView({
    super.key,
    required this.board,
    required this.marks,
    required this.height,
    this.onTap,
    this.onLongPress,
    this.onSwipeMark,
    this.onSwipeUnmark,
  });

  final CatsBoard board;
  final Map<CatCell, CatMark> marks;
  final double height;

  /// Короткий тычок — пометка ✕.
  final void Function(int r, int c)? onTap;

  /// Долгое нажатие — вскрыть кошку; `null` — поле только показывает (разбор).
  final void Function(int r, int c)? onLongPress;

  /// Протяжка по клеткам — ✕ на каждую пройденную; `null` — поле только показывает (разбор).
  final void Function(int r, int c)? onSwipeMark;

  /// Возврат пальца на предыдущую клетку — снять последний ✕ протяжки.
  final void Function(int r, int c)? onSwipeUnmark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, c) {
        final side = ((height < c.maxWidth ? height : c.maxWidth) - 16).clamp(0.0, 640.0);
        final n = board.n;
        final cell = side / n;
        return Center(
          child: SizedBox(
            width: side,
            height: side,
            child: SwipeSelect(
              enabled: onSwipeMark != null,
              // Уже с ✕ или вскрытая клетка протяжкой не берётся: ✕ не переключается.
              isSelected: (i) => marks[i] != null && marks[i] != CatMark.empty,
              onSelect: (i) => onSwipeMark?.call(i ~/ n, i % n),
              onUnselect: (i) => onSwipeUnmark?.call(i ~/ n, i % n),
              child: Column(
                children: [
                  for (var r = 0; r < n; r++)
                    SizedBox(
                      height: cell,
                      child: Row(
                        children: [
                          for (var col = 0; col < n; col++)
                            SwipeTarget(
                              index: r * n + col,
                              child: _Cell(
                                size: cell,
                                row: r,
                                col: col,
                                region: board.regionAt(r, col),
                                mark: marks[r * n + col] ?? CatMark.empty,
                                scheme: scheme,
                                onTap: onTap,
                                onLongPress: onLongPress,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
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
    required this.region,
    required this.mark,
    required this.scheme,
    required this.onTap,
    this.onLongPress,
  });

  final double size;
  final int row;
  final int col;
  final int region;
  final CatMark mark;
  final ColorScheme scheme;
  final void Function(int r, int c)? onTap;
  final void Function(int r, int c)? onLongPress;

  @override
  Widget build(BuildContext context) {
    final press = onLongPress;
    final tap = onTap;
    return SizedBox(
      width: size,
      height: size,
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: Material(
          color: _regionColors[region % _regionColors.length].withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(4),
          child: InkWell(
            key: Key('${tap == null ? 'setup-' : ''}cell_${row}_$col'),
            onTap: tap == null ? null : () => tap(row, col),
            onLongPress: press == null ? null : () => press(row, col),
            child: Center(
              child: switch (mark) {
                CatMark.empty => const SizedBox.shrink(),
                CatMark.cross => Icon(Icons.close,
                    key: Key('cross_${row}_$col'),
                    size: size * 0.45,
                    color: scheme.onSurface.withValues(alpha: 0.55)),
                CatMark.cat => CatToken(
                    key: Key('cat_${row}_$col'),
                    size: size * 0.86, region: region),
                // Промах вскрытия: кошки здесь нет — красный ✕, видный издалека.
                CatMark.miss => Icon(Icons.close,
                    key: Key('miss_${row}_$col'), size: size * 0.6, color: const Color(0xFFDC2626)),
              },
            ),
          ),
        ),
      ),
    );
  }
}
