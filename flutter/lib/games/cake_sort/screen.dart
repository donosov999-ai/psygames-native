import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/shared_state.dart';
import '../sorting_hub/trail_credit.dart';
import '../sorting_hub/trail_source_credit.dart';
import 'board.dart';
import 'level_bank.dart';
import 'model.dart';
import '../../shell/l10n.dart';
import '../../shell/level_result.dart';

/// ЭКРАН «ТОРТОВ» И «ПИЦЦЫ»: одна игра, две шкурки и две лестницы.
///
/// ⚠️ РЕШАТЕЛЬ И ГЕНЕРАТОР НЕ ПЕРЕНОСИЛИСЬ. Уровни лежали ДАННЫМИ и раньше —
/// 120 доказанных раскладов в `core/levels.json`; файл скопирован как есть в
/// `assets/levels/cake_sort.json`. Поэтому нет подсказки: она в вебе считается
/// поиском решения на лету.
class CakeSortScreen extends StatefulWidget {
  const CakeSortScreen({
    super.key,
    required this.state,
    required this.gameId,
    required this.title,
    required this.skin,
  });

  final SharedState state;

  /// Ключ лестницы — ТОТ ЖЕ, что в вебе: пройденное в тортах пиццу не открывает.
  final String gameId;
  final String title;
  final CakeSkin skin;

  @override
  State<CakeSortScreen> createState() => _CakeSortScreenState();
}

class _Snapshot {
  const _Snapshot(this.board, this.moves);
  final CakeBoard board;
  final int moves;
}

class _CakeSortScreenState extends State<CakeSortScreen>
    with WidgetsBindingObserver, AuthoredAttempt<CakeSortScreen> {
  late final _feedback = AnswerFeedback(widget.state);
  /// 🔴 СЛЕДУЮЩИЙ УРОВЕНЬ ЕДЕТ САМ (Денис 24.09.2026: «не переходит на
  /// следующий уровень сам»).
  ///
  /// Итог со звёздами показывается 1,4 секунды — столько, чтобы человек увидел
  /// оценку, — и партия продолжается. Кнопка остаётся для тех, кто не ждёт.
  ///
  /// ⚠️ Таймер гасится при уходе с экрана, отмене хода и «начать заново»:
  /// открытый таймер после размонтирования валит весь прогон проб молча.
  Timer? _autoNext;

  void _scheduleNext() {
    _autoNext?.cancel();
    _autoNext = Timer(const Duration(milliseconds: 1400), () {
      if (mounted && _won) _next();
    });
  }

  void _cancelNext() {
    _autoNext?.cancel();
    _autoNext = null;
  }

  CakeLevelSet? _set;
  late LevelLadder _ladder;

  CakeLevel? _level;
  CakeBoard? _board;

  /// Записанные решения вшитых уровней: номер уровня → плоские тройки
  /// «откуда, вид, куда». Пусто — разбора нет.
  Map<int, List<int>> _solutions = const {};

  /// Раскрытая тарелка: в ней выбирают КУСОК (на столе сектор 15 точек — не
  /// попасть). Так это устроено в вебе.
  int? _zoom;

  /// Кусок в руке: откуда и какого вида.
  int? _sel;
  int? _selType;
  int _moves = 0;
  bool _won = false;
  // Undo keeps this attempt's claimed result; only a new deal resets it.
  Future<bool>? _resultFuture;
  bool _nextPending = false;
  int _generation = 0;
  late final _creditProfile = widget.state.activeProfile;
  SortingTrailBank? get _creditBank =>
      widget.gameId == 'cake_sort' && widget.skin == CakeSkin.cake
          ? SortingTrailBank.cake : null;
  final List<_Snapshot> _history = [];

  @override
  void dispose() {
    closeAuthoredAttempt();
    // Открытый таймер после ухода с экрана валит весь прогон проб молча.
    _cancelNext();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _ladder = LevelLadder(gameId: widget.gameId, store: SharedLevelStore(widget.state, profile: _creditProfile));
    _boot();
  }

  Future<void> _boot() async {
    final trail = GamePreset.str('ladderGame').endsWith('_hub_trail');
    /*
     * 🔴 РЕШЕНИЯ ЗАПИСАНЫ, А НЕ ИЩУТСЯ. У тортов ветвление такое, что поиск пути на
     * телефоне стоит секунды: замер веб-стороны — L10 (102 продолжения) 24 954 мс,
     * L20 больше минуты. Поэтому путь каждого вшитого уровня посчитан ЗАРАНЕЕ
     * (`tools/record-solutions.gen.ts`) и лежит рядом с уровнями. Разбор его
     * ПРОИГРЫВАЕТ — это и дешевле, и доказательнее поиска: видно конкретное
     * решение, а не «поиск что-то нашёл».
     */
    try {
      final bytes = await rootBundle.load('assets/levels/cake_solutions${trail ? '_trail' : ''}.json');
      final sol = jsonDecode(utf8.decode(bytes.buffer.asUint8List(
        bytes.offsetInBytes, bytes.lengthInBytes,
      ))) as Map<String, dynamic>;
      _solutions = (sol['moves'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(int.parse(k), (v as List).cast<int>()),
      );
    } catch (_) {
      // Решений нет — кнопки разбора не будет; играть это не мешает.
    }
    final bank = await loadCakeLevelBank(trail: trail);
    await _ladder.load();
    await recoverSortingPersonalLevel(widget.state, _creditProfile, _creditBank, _ladder);
    if (!mounted) return;
    setState(() {
      _set = bank;
      _start(_set!.byLevel(_ladder.level));
      _restoreAttempt();
    });
  }

  void _start(CakeLevel level) {
    _generation += 1;
    _feedback.clear();
    _resultFuture = null;
    _nextPending = false;
    _level = level;
    _board = level.freshBoard();
    _zoom = null;
    _sel = null;
    _selType = null;
    _moves = 0;
    _won = false;
    _history.clear();
  }

  @override
  Map<String, Object?>? authoredSnapshot() => _board == null || _won ? null : {
    'board': _board!.toJson(),
    'history': [for (final s in _history) s.board.toJson()],
  };

  void _restoreAttempt() {
    final data = savedAuthoredAttempt;
    if (data == null) return;
    CakeBoard decode(Object? raw) =>
        CakeBoard.fromJson((raw as Map).cast<String, dynamic>());
    try {
      final board = decode(data['board']);
      final history = (data['history'] as List).map(decode).toList();
      if (board.isCleared) return;
      _board = board;
      _moves = history.length;
      _history.addAll([
        for (final (i, prior) in history.indexed) _Snapshot(prior, i),
      ]);
    } on Object {
      clearAuthoredAttempt();
    }
  }

  void _restart() {
    if (_guestBoardWin != null) return;
    _cancelNext();
    setState(() => _start(_level!));
  }

  String get _moveScore => '${L.t('hud_moves')}: $_moves';

  SavedLevelWin? get _guestBoardWin => _won ? LevelResult.authoredBoardWin(context, _ladder) : null;

  Future<void> _next() async {
    if (!_won || _nextPending) return;
    setState(() => _nextPending = true);
    _cancelNext();
    final generation = _generation;
    try {
      final counted = await (_resultFuture ??= _ladder.win(
        stars: starsFor(_moves, _level!.circles + _level!.queue.length, _level!.min, _level!.path),
        onConfirmedVictory: captureSortingVictory(
          context, state: widget.state, profile: _creditProfile,
          bank: _creditBank, actualLevel: _level!.level,
        ),
      ));
      if (!mounted || generation != _generation || !_won) return;
      clearAuthoredAttempt();
      final mayContinue = await LevelResult.presentSavedBoardWin(
        context, _ladder, counted: counted, score: _moveScore,
      );
      if (!mayContinue) return;
      if (!mounted || generation != _generation || !_won) return;
      setState(() => _start(_set!.byLevel(_ladder.level)));
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _nextPending = false);
      }
    }
  }

  /// Ляжет ли кусок этого вида на тарелку. ОДИН предикат на тап, на
  /// перетаскивание и на подсветку: разведи их — и подсветка начнёт обещать ход,
  /// которого нет.
  bool _canDrop(int type, int to) => _board!.canPlace(to, type);

  /// Тап по тарелке. Рука пуста — тарелка РАСКРЫВАЕТСЯ; кусок в руке — тарелка
  /// становится целью хода. Повторный тап по своей же тарелке роняет руку.
  void _tapPlate(int plate) {
    if (_won) return;
    setState(() {
      final board = _board!;
      if (_sel != null && _selType != null) {
        if (_sel == plate) {
          _sel = null;
          _selType = null;
          return;
        }
        _move(_sel!, _selType!, plate);
        return;
      }
      if (board.plates[plate].isEmpty) return;   // с пустой брать нечего
      _zoom = plate;
    });
  }

  /// Взять кусок из раскрытой тарелки: круг закрывается, кусок уходит в руку.
  ///
  /// ⚠️ БЕРЁТСЯ ВИД, А НЕ МЕСТО: правило хода — `moveType`, кусок может лежать и
  /// в середине круга. Возьми «верхний» — и половина ходов игры станет
  /// недоступной.
  void _pickSlice(int type) {
    setState(() {
      _sel = _zoom;
      _selType = type;
      _zoom = null;
    });
  }

  /// Ход ВЫБРАННЫМ куском, а не обязательно верхним: игрок ткнул в конкретный.
  void _move(int from, int type, int to) {
    if (_won) return;
    final board = _board!;
    final after = moveType(board, from, type, to);
    // Ошибка выбора цели не должна молча ронять выбранный кусок.
    if (after == null) {
      unawaited(_feedback.show('board', null, right: false));
      return;
    }
    unawaited(_feedback.show('board', 'board'));
    _sel = null;
    _selType = null;
    _history.add(_Snapshot(board.copy(), _moves));
    _moves += 1;
    _board = after;
    if (after.isCleared) {
      _won = true;
      _scheduleNext();
    }
    saveAuthoredAttempt();
  }

  void _undo() {
    if (_guestBoardWin != null) return;
    _cancelNext();
    if (_history.isEmpty) return;
    final s = _history.removeLast();
    setState(() {
      _generation += 1;
      _nextPending = false;
      _board = s.board;
      _moves = s.moves;
      _sel = null;
      _selType = null;
      _won = false;
    });
    saveAuthoredAttempt();
  }

  Future<void> _openLesson() async {
    final level = _set?.byLevel(_ladder.level);
    final flat = _solutions[_ladder.level];
    if (level == null || flat == null || flat.length < 3) return;
    // Тройки «откуда, вид, куда» — ровно та же форма, что у хода экрана (`moveType`).
    final moves = [
      for (var i = 0; i + 2 < flat.length; i += 3) (flat[i], flat[i + 1], flat[i + 2]),
    ];
    LessonUsed.mark();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: widget.title,
        steps: [for (final m in moves) LessonStep(payload: m)],
        board: (context, side, shown) {
          // Доска собирается с нуля и проигрывает первые `shown` ходов записи.
          var b = level.freshBoard();
          for (var i = 0; i < shown && i < moves.length; i++) {
            final (from, type, to) = moves[i];
            final next = moveType(b, from, type, to);
            if (next == null) break;   // запись разошлась с уровнем — лучше короткий разбор
            // ⚠️ `collapse` здесь НЕ вызывается: `moveType` уже вернул свёрнутую
            // доску. Второй вызов был бы не просто лишним — он читался бы как
            // «свёртка нужна», и разбор разошёлся бы с игрой, если она изменится.
            b = next;
          }
          return CakeTable(
            board: b,
            fieldHeight: side,
            skin: widget.skin,
            selected: null,
            selectedType: null,
            canDrop: (_, _) => false,
            onTapPlate: (_) {},
            onDrop: (_, _) {},
          );
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final level = _level;
    final board = _board;
    if (level == null || board == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final left = board.plates.fold<int>(0, (n, p) => n + p.length) +
        board.queue.fold<int>(0, (n, p) => n + p.length);
    final stuck = !_won && !board.hasAnyMove;

    return GameShell(
      // Правило уровня объявляет каркас — в спокойный момент, не поверх партии (задача e371fd3a).
      levelRule: LevelRuleSpot(gameId: widget.gameId, level: _ladder.level, state: widget.state, calm: _moves == 0 || _won),
      title: widget.title,
      hud: [
        // Счётчик уровня при шаге зарядки скрыт: шаг лестницу не двигает
        // (правило каркаса), и число рядом с партией читалось бы как обещание
        // её засчитать. Так же сделано в вебе — `goods-sort.tsx:2994` и родня.
        if (!GamePreset.isPreset)
          HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('hud_moves'), value: '$_moves', icon: Icons.swap_horiz),
        HudItem(label: L.t('hud_slices'), value: '$left', icon: Icons.pie_chart_outline),
        HudItem(label: L.t('hud_queue'), value: '${board.queue.length}', icon: Icons.inbox_outlined),
      ],
      // Разбор — проигрывание записанного решения этого уровня.
      onLesson: (_solutions[_ladder.level] == null) ? null : _openLesson,
      field: (context, h) => AnswerMark(
        feedback: _feedback,
        value: 'board',
        child: Stack(
          children: [
            CakeTable(
              board: board,
              fieldHeight: h,
              skin: widget.skin,
              selected: _sel,
              selectedType: _selType,
              canDrop: _canDrop,
              onTapPlate: _tapPlate,
              onDrop: (pick, to) => setState(() => _move(pick.from, pick.type, to)),
            ),
            if (_zoom != null)
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, c) => CakeZoom(
                    plate: board.plates[_zoom!],
                    skin: widget.skin,
                    dishIndex: _zoom!,
                    size: zoomSize(c.maxWidth, c.maxHeight),
                    onPick: _pickSlice,
                    onClose: () => setState(() => _zoom = null),
                  ),
                ),
              ),
          ],
        ),
      ),
      auxRow: AuxBar(children: [
        AuxAction(icon: Icons.undo, label: L.t('btn_undo'), onPressed: _history.isEmpty || _guestBoardWin != null ? null : _undo),
        if (_guestBoardWin == null)
          AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _restart),
      ]),
      toolbar: _won
          ? LevelResult.pendingBoard(
              score: _moveScore,
              confirm: _nextPending ? null : _next,
              authoredWin: _guestBoardWin,
            )
          // ТУПИК — ЭТО ПРОВАЛ УРОВНЯ, А НЕ НЕУДОБСТВО: из расклада без ходов
          // выйти можно только отменой или заново, и об этом надо сказать вслух.
          : stuck
              ? LevelResult.adapt(ReportOutcomeAdapter(
                  layout: GameOutcomeLayout.inline,
                  title: L.t('sameLevelRetry'),
                  announceLoss: true,
                  moreActions: [
                    GameResultAction(
                      onTap: _history.isEmpty ? _restart : _undo,
                      icon: _history.isEmpty ? Icons.refresh : Icons.undo,
                      label: _history.isEmpty ? L.t('noMovesRestart') : L.t('noMovesUndo'),
                    ),
                  ],
                ))
              : null,
      pauseActions: [
        if (_guestBoardWin == null)
          PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _restart),
        if (_history.isNotEmpty && _guestBoardWin == null)
          PauseAction(label: L.t('btn_undo'), icon: Icons.undo, onPressed: _undo),
      ],
    );
  }
}
