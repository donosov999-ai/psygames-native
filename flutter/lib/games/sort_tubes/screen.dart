import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/game_effect_audio.dart';
import '../../shell/game_sound_family.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/board_solver.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import 'puzzle.dart';
import '../../shell/shared_state.dart';
import '../sorting_hub/trail_credit.dart';
import '../sorting_hub/trail_source_credit.dart';
import 'board.dart';
import 'level_bank.dart';
import 'model.dart';
import 'water_pour.dart';
import 'starter.dart';
import '../../shell/l10n.dart';
import '../../shell/level_result.dart';

/// ЭКРАН ДВИЖКА СОСУДОВ: «Переливалка», «Шарики», «Гайки».
///
/// 🔴 ОДИН ЭКРАН НА ТРИ ИГРЫ, КАК В ВЕБЕ. Различаются ключ лестницы, шкурка и
/// заголовок — всё остальное общее. Копии здесь быть не должно: три копии
/// шестисотстрочного экрана разъехались бы за неделю (в проекте это уже
/// случилось с двумя экранами судоку).
///
/// ⚠️ РЕШАТЕЛЬ И ГЕНЕРАТОР НЕ ПЕРЕНОСИЛИСЬ: уровни розданы живым TS и лежат в
/// `assets/levels/sort_tubes.json`. Поэтому нет подсказки — она в вебе считается
/// поиском по полю.
class SortTubesScreen extends StatefulWidget {
  const SortTubesScreen({
    super.key,
    required this.state,
    required this.gameId,
    required this.title,
    required this.skin,
  });

  final SharedState state;

  /// Ключ лестницы — ТОТ ЖЕ, что в вебе (`usePersistentLevel`): прогресс общий.
  final String gameId;
  final String title;
  final TubeSkin skin;

  @override
  State<SortTubesScreen> createState() => _SortTubesScreenState();
}

/// Снимок партии для отмены. Храним ПОЛОЖЕНИЯ, а не ходы: перелив меняет два
/// сосуда разом, а отъезд собранного — ещё и их номера; откатывать это обратной
/// операцией дороже и рискованнее, чем вернуть снимок.
class _Snapshot {
  const _Snapshot(this.field, this.hidden, this.moves, this.errors);
  final TubeField field;
  final Set<int> hidden;
  final int moves;
  final int errors;
}

class _SortTubesScreenState extends State<SortTubesScreen>
    with
        WidgetsBindingObserver,
        SingleTickerProviderStateMixin,
        AuthoredAttempt<SortTubesScreen> {
  late final _pourAnimation = AnimationController(
    vsync: this,
    duration: TubeTransfer.duration,
  )..addStatusListener(_pourStatus);
  TubeTransfer? _transfer;

  void _pourStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted || _transfer == null) {
      return;
    }
    setState(() => _transfer = null);
    _completePourFeedback();
  }

  void _cancelPour() {
    if (_transfer == null) return;
    _pourAnimation.stop();
    _transfer = null;
  }

  /// Последний ход собрал сосуд целиком.
  bool _collected = false;

  void _completePourFeedback() {
    unawaited(_answerFeedback.show('board', 'board', move: _collected ? GameSound.group : GameSound.landing));
    if (_won) _scheduleNext();
  }

  late final _answerFeedback = AnswerFeedback(widget.state);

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

  TubeLevelSet? _set;
  List<PieceColor> _palette = const [];
  late LevelLadder _ladder;

  TubeLevel? _level;
  TubeField? _field;
  Set<int> _hidden = {};
  int? _sel;
  int _moves = 0;
  int _errors = 0;
  bool _won = false;
  int _deal = 0;
  late final _creditProfile = widget.state.activeProfile;
  SortingTrailBank? get _creditBank => switch ((widget.gameId, widget.skin)) {
    ('water_sort', TubeSkin.water) => SortingTrailBank.water,
    ('ball_sort', TubeSkin.balls) => SortingTrailBank.balls,
    _ => null,
  };
  bool _nextPending = false;
  Future<bool>? _resultFuture;
  String? _refusal;
  Timer? _refusalTimer;
  final List<_Snapshot> _history = [];

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _ladder = LevelLadder(
      onEarnedVictoryCue: _answerFeedback.victory,
      gameId: widget.gameId,
      store: SharedLevelStore(widget.state, profile: _creditProfile),
    );
    _boot();
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    if (widget.skin != TubeSkin.balls) _pourAnimation.dispose();
    _cancelNext();
    // ⚠️ Открытый таймер после ухода с экрана валит весь прогон проб молча —
    // записано в памяти раздела отдельным уроком.
    _refusalTimer?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    final assets = await loadTubeLevelBank(skin: widget.skin);
    await _ladder.load();
    await recoverSortingPersonalLevel(
      widget.state,
      _creditProfile,
      _creditBank,
      _ladder,
    );
    if (!mounted) return;
    setState(() {
      _palette = assets.palette;
      _set = assets.bank;
      _start(_set!.byLevel(_ladder.level));
      _restoreAttempt();
    });
  }

  void _start(TubeLevel level) {
    _cancelPour();
    _cancelNext();
    _answerFeedback.clear();
    _deal += 1;
    _nextPending = false;
    _resultFuture = null;
    _level = level;
    _field = level.freshField();
    _hidden = {...level.hidden};
    _sel = null;
    _moves = 0;
    _errors = 0;
    _won = false;
    _refusal = null;
    _history.clear();
  }

  @override
  Map<String, Object?>? authoredSnapshot() => _field == null || _won
      ? null
      : {
          'field': _encodeTube(_Snapshot(_field!, _hidden, _moves, _errors)),
          'history': _history.map(_encodeTube).toList(),
          'selected': ?_sel,
        };

  Map<String, Object?> _encodeTube(_Snapshot s) => {
    'board': s.field.toJson(),
    'hidden': s.hidden.toList(),
    'moves': s.moves,
    'errors': s.errors,
  };

  _Snapshot _decodeTube(Object? raw) {
    final data = raw as Map;
    final field = TubeField.fromJson(
      (data['board'] as Map).cast<String, dynamic>(),
    );
    final moves = data['moves'] as int, errors = data['errors'] as int;
    if (moves < 0 ||
        errors < 0 ||
        field.tubes.indexed.any((e) => e.$2.length > field.capOf(e.$1))) {
      throw const FormatException('Invalid tube checkpoint');
    }
    return _Snapshot(
      field,
      (data['hidden'] as List).cast<int>().toSet(),
      moves,
      errors,
    );
  }

  void _restoreAttempt() {
    final data = savedAuthoredAttempt;
    if (data == null) return;
    try {
      final s = _decodeTube(data['field']);
      final history = (data['history'] as List).map(_decodeTube).toList();
      if (history.length != s.moves || s.field.isSolved) return;
      _field = s.field;
      _history.addAll(history);
      _hidden = s.hidden;
      _moves = s.moves;
      _errors = s.errors;
      final sel = data['selected'];
      if (sel is int && sel >= 0 && sel < s.field.length) _sel = sel;
    } on Object {
      clearAuthoredAttempt();
    }
  }

  /// «Заново» возвращает ТУ ЖЕ доску, а не раздаёт новую.
  ///
  /// 📍 Отчёт Дениса 05.09.2026 голосом: «чтобы она не перемешивалась, а
  /// просто… заново». Головоломку перезапускают, когда зашли в тупик и хотят
  /// пройти ЭТУ доску иначе; новый расклад лишает такой возможности вовсе.
  void _restart() {
    if (_confirmedGuestWin) return;
    _cancelNext();
    setState(() => _start(_level!));
  }

  String get _moveScore => '${L.t('hud_moves')}: $_moves';

  SavedLevelWin? get _guestBoardWin =>
      _won ? LevelResult.authoredBoardWin(context, _ladder) : null;
  bool get _confirmedGuestWin => _guestBoardWin != null;

  Future<void> _next() async {
    if (!_won || _nextPending || _transfer != null) return;
    final deal = _deal;
    _cancelNext();
    setState(() => _nextPending = true);
    try {
      // Undo may review the same board; only _start creates a fresh claim.
      final counted = await (_resultFuture ??= _ladder.win(
        stars: starsFor(_moves, _level!.reference, _level!.level),
        onConfirmedVictory: captureSortingVictory(
          context,
          state: widget.state,
          profile: _creditProfile,
          bank: _creditBank,
          actualLevel: _level!.level,
        ),
      ));
      if (!mounted || deal != _deal || !_won) return;
      clearAuthoredAttempt();
      final mayContinue = await LevelResult.presentSavedBoardWin(
        context,
        _ladder,
        counted: counted,
        score: _moveScore,
      );
      if (!mayContinue) return;
      if (!mounted || deal != _deal || !_won) return;
      setState(() => _start(_set!.byLevel(_ladder.level)));
    } finally {
      if (mounted && deal == _deal) setState(() => _nextPending = false);
    }
  }

  void _showRefusal(String? reason) {
    if (reason == null) return;
    _refusalTimer?.cancel();
    setState(() => _refusal = reason);
    _refusalTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _refusal = null);
    });
  }

  void _tap(int i) {
    if (_won || _transfer != null) return;
    final field = _field!;
    setState(() {
      if (_sel == null) {
        if (field.tubes[i].isEmpty || !field.isOpen(i)) {
          unawaited(_answerFeedback.show('board', null, right: false));
          _showRefusal(field.isOpen(i) ? 'empty' : 'closed');
          return;
        }
        _sel = i;
        unawaited(GameCues(widget.state).pick());
        return;
      }
      if (_sel == i) {
        _sel = null;
        return;
      }
      final from = _sel!;
      _sel = null;
      _pour(from, i);
    });
  }

  /// Ход: перелив, затем отъезд собранного.
  ///
  /// ⚠️ ОТКАЗ НАЗЫВАЕТ ПРИЧИНУ, А НЕ МОЛЧИТ. Отчёт тестировщицы (44e6cd21): «не
  /// могу со второго шурупа снять гайки, никуда не хотят сходить, и так и сяк
  /// кликаю» — ход был запрещён правилами, а игра только снимала выбор.
  void _pour(int from, int to) {
    if (_won || _transfer != null) return;
    final field = _field!;
    final after = pour(field, from, to);
    if (after == null) {
      unawaited(_answerFeedback.show('board', null, right: false));
      _errors += 1;
      _showRefusal(refusalReason(field, from, to));
      saveAuthoredAttempt();
      return;
    }
    _history.add(_Snapshot(field.copyWith(), {..._hidden}, _moves, _errors));
    _moves += 1;
    // Отъезд собранного живёт в игровом слое, а не внутри хода: собранный сосуд
    // инертен, и решателю его моделировать незачем (разбор в `pour`).
    final animate =
        widget.skin != TubeSkin.balls &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context);
    if (animate) {
      _answerFeedback.clear();
      _transfer = TubeTransfer(
        from: from,
        to: to,
        before: field,
        after: after,
        hidden: _hidden,
        progress: _pourAnimation,
      );
    }
    _collected = after.tubes[to].isNotEmpty && after.isDone(to);
    final sealed = sealDone(after);
    _field = sealed.field;
    if (sealed.sealed > 0) _hidden = _shiftHidden(_hidden, after, sealed.field);
    _refusal = null;
    _won = _field!.isSolved;
    if (animate) {
      GameSoundScope.play(GameSound.transfer);
      _pourAnimation.forward(from: 0);
    } else {
      _completePourFeedback();
    }
    saveAuthoredAttempt();
  }

  /// Ключи скрытых слоёв после отъезда: номера сосудов СЪЕЗЖАЮТ.
  ///
  /// ⚠️ Ключ это `сосуд * 100 + глубина`. Увезли сосуд — у всех правее номер
  /// уменьшился на единицу, и невредимый ключ стал бы указывать на чужой слой.
  Set<int> _shiftHidden(Set<int> keys, TubeField before, TubeField after) {
    final drop = <int>[];
    for (var i = 0; i < before.length; i += 1) {
      if (before.tubes[i].isNotEmpty && before.isDone(i)) drop.add(i);
    }
    final out = <int>{};
    for (final key in keys) {
      final tube = key ~/ 100;
      final depth = key % 100;
      if (drop.contains(tube)) {
        continue; // сосуд уехал вместе со своей скрытостью
      }
      var shifted = tube;
      for (final d in drop) {
        if (d < tube) shifted -= 1;
      }
      if (shifted < after.length) out.add(layerKey(shifted, depth));
    }
    return out;
  }

  void _undo() {
    if (_confirmedGuestWin) return;
    _cancelNext();
    if (_history.isEmpty) return;
    final s = _history.removeLast();
    setState(() {
      _cancelPour();
      _field = s.field;
      _hidden = s.hidden;
      _moves = s.moves;
      _errors = s.errors;
      _sel = null;
      _won = false;
      _refusal = null;
    });
    saveAuthoredAttempt();
  }

  /// Высота строки причины. Постоянная: см. разбор в `field`.
  static const double _captionH = 26;

  /// Причина отказа словами — по коду из `refusalReason` (коды латиницей, текст из
  /// словаря: те же ключи, что у веб-переливалки). Каждый ключ своим `L.t` —
  /// ключ внутри тернарника сборщик словаря не видит.
  static String _refusalText(String code) {
    switch (code) {
      case 'full':
        return L.t('sortRefuseFull');
      case 'otherColour':
        return L.t('sortRefuseColour');
      case 'pointless':
        return L.t('sortRefusePointless');
      case 'closed':
        return L.t('sortRefuseLocked');
      case 'empty':
        return L.t('sortRefuseEmpty');
    }
    return L.t('sortRefuseNo');
  }

  /*
   * 🔴 РАЗБОР ОБЩИМ ПОИСКОМ, БЕЗ СВОЕГО УЧИТЕЛЯ.
   *
   * ⚠️ ПОТОЛОК ПОИСКА ЗДЕСЬ ВАЖЕН КАК НИГДЕ. У колб пространство положений растёт
   * быстрее, чем у стопок: ход переливает сразу несколько шариков, и ветвление
   * больше. Не уложились — кнопки разбора просто нет; показать неполный путь
   * нельзя, человек дошёл бы по нему до тупика с нашей подачи.
   */
  Future<void> _openLesson() async {
    final from = _field;
    if (from == null) return;
    final steps = await BoardLesson(const TubePuzzle(), from).steps();
    if (!mounted || steps.isEmpty) return;
    LessonUsed.mark();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: widget.title,
          steps: steps,
          board: (context, side, shown) {
            final at = shown == 0
                ? from
                : (steps[(shown - 1).clamp(0, steps.length - 1)].payload
                          as ({TubeMove move, TubeField after}))
                      .after;
            return TubesField(
              field: at,
              fieldHeight: side,
              skin: widget.skin,
              palette: _palette,
              hidden: const {},
              selected: null,
              onTapTube: (_) {},
              onPourTo: (_, _) {},
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final level = _level;
    final field = _field;
    if (level == null || field == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final collected = field.doneCount();
    final showStarter =
        widget.skin != TubeSkin.nuts &&
        _ladder.level == 1 &&
        _ladder.best == 1 &&
        !GamePreset.isWarmup &&
        !GamePreset.isTransit;

    return GameShell(
      // Правило уровня объявляет каркас — в спокойный момент, не поверх партии (задача e371fd3a).
      levelRule: LevelRuleSpot(
        gameId: widget.gameId,
        level: _ladder.level,
        state: widget.state,
        calm: _moves == 0 || _won,
      ),
      title: widget.title,
      // Разбор — общим решателем каркаса. Колбы устроены иначе, чем стопки: за ход
      // переливается сразу несколько шариков, и договор это выдерживает.
      onLesson: _field == null ? null : _openLesson,
      hud: [
        // Счётчик уровня при шаге зарядки скрыт: шаг лестницу не двигает
        // (правило каркаса), и число рядом с партией читалось бы как обещание
        // её засчитать. Так же сделано в вебе — `goods-sort.tsx:2994` и родня.
        if (!GamePreset.isPreset)
          HudItem(
            label: L.t('level'),
            value: '${_ladder.level}',
            icon: Icons.flag_outlined,
          ),
        HudItem(
          label: L.t('hud_moves'),
          value: level.moveLimit > 0 ? '$_moves/${level.moveLimit}' : '$_moves',
          icon: Icons.swap_horiz,
        ),
        HudItem(
          label: L.t('hud_sorted'),
          value: '$collected/${level.colors}',
          widthSample: '${level.colors}/${level.colors}',
          icon: Icons.task_alt,
        ),
      ],
      field: (context, h) => Column(
        children: [
          /*
           * 🔴 ПРИЧИНА ОТКАЗА ВИДНА ГЛАЗАМИ, А НЕ ТОЛЬКО СКРИНРИДЕРУ. Первая
           * редакция клала её в подпись служебной кнопки — а та рисуется
           * подсказкой при наведении, то есть на телефоне НЕ ВИДНА ВООБЩЕ. Это
           * ровно тот дефект, ради которого отказ и заводился: «не могу снять
           * гайки, и так и сяк кликаю».
           *
           * ⚠️ СТРОКА ДЕРЖИТ ПОСТОЯННУЮ ВЫСОТУ и ВЫЧИТАЕТСЯ ИЗ ПОЛЯ. Подмени
           * текст в лоб — и доска дёргалась бы на каждом отказе; не вычти —
           * сосуды вылезли бы за поле, которое дал каркас.
           */
          SizedBox(
            height: _captionH,
            child: Center(
              child: Text(
                _refusal == null
                    ? (level.hiddenLevel
                          ? L.t('waterSortHiddenHint')
                          : L.t('sortGoalOneColour'))
                    : _refusalText(_refusal!),
                key: const ValueKey('tubes-caption'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: _refusal == null
                      ? FontWeight.w400
                      : FontWeight.w700,
                  color: _refusal == null
                      ? const Color(0xFF8A8F98)
                      : const Color(0xFFD9534F),
                ),
              ),
            ),
          ),
          if (showStarter)
            TextButton.icon(
              key: const Key('tube-first-rounds'),
              icon: const Icon(Icons.play_circle_outline),
              label: Text(L.t('sudokuPracticeExample')),
              onPressed: _won || _transfer != null
                  ? null
                  : () => showDialog<void>(
                      context: context,
                      builder: (_) =>
                          TubeStarter(skin: widget.skin, palette: _palette),
                    ),
            ),
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) => AnswerMark(
                feedback: _answerFeedback,
                value: 'board',
                child: TubesField(
                  field: field,
                  fieldHeight: box.maxHeight,
                  skin: widget.skin,
                  palette: _palette,
                  hidden: _hidden,
                  selected: _sel,
                  transfer: _transfer,
                  onTapTube: _tap,
                  onPourTo: (from, to) => setState(() {
                    _sel = null;
                    _pour(from, to);
                  }),
                ),
              ),
            ),
          ),
        ],
      ),
      auxRow: AuxBar(
        children: [
          AuxAction(
            icon: Icons.undo,
            label: L.t('btn_undo'),
            onPressed: _history.isEmpty || _confirmedGuestWin ? null : _undo,
          ),
          if (!_confirmedGuestWin)
            AuxAction(
              inPause: true,
              icon: Icons.refresh,
              label: L.t('restart'),
              onPressed: _restart,
            ),
        ],
      ),
      toolbar: _won && _transfer == null
          ? LevelResult.pendingBoard(
              score: _moveScore,
              confirm: _nextPending ? null : _next,
              authoredWin: _guestBoardWin,
            )
          : null,
      pauseActions: [
        if (!_confirmedGuestWin)
          PauseAction(
            label: L.t('restart'),
            icon: Icons.refresh,
            onPressed: _restart,
          ),
        if (_history.isNotEmpty && !_confirmedGuestWin)
          PauseAction(
            label: L.t('btn_undo'),
            icon: Icons.undo,
            onPressed: _undo,
          ),
      ],
    );
  }
}
