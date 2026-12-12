import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../shell/board_tile_style.dart';
import 'package:flutter/gestures.dart';
import '../../shell/direction_pad.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/game_shell.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_map.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import 'board.dart';
import 'deal.dart';
import '../spatial_hub/trail_checkpoint.dart';
import 'net.dart';
import 'netslide.dart';
import 'sixteen.dart';
import 'twiddle.dart';

/// «ЛАБОРАТОРИЯ ПРОСТРАНСТВА» — ЧЕТЫРЕ УПРАЖНЕНИЯ НА ОДНОМ ЭКРАНЕ.
///
/// Поворот чисел, сеть труб, сдвиг чисел, сеть со сдвигом. Поле и ход у них общие (`board.dart`),
/// различаются только правило победы и то, ЧЕМ ходят: плиткой, блоком 2×2 или целой линией.
///
/// 🔴 ЛЕСТНИЦА ОДНОСТОРОННЯЯ. Головоломка без проигрыша: понижать не за что, и `fail()` здесь не
/// зовётся НИКОГДА. Ровно это правило стоит и в веб-версии — иначе человек терял бы ступень за
/// то, что вышел с экрана.
///
/// ⚠️ У КАЖДОГО УПРАЖНЕНИЯ СВОЯ ЛЕСТНИЦА, и ключи те же, что у веба
/// (`psygames_spatial_lab_<упражнение>_level_<профиль>`): иначе прогресс разъедется молча.
/// Два нажатия по той же цели не дальше этого — поворот по часовой. То же число, что у веба
/// (`SpatialLab.tsx`, `ДВОЙНОЕ_НАЖАТИЕ_МС`): порог у двух половин приложения обязан совпадать.
const labDoubleTapMs = 350;

/// Правила упражнения из общего словаря.
///
/// ⚠️ ВЫЗОВЫ `L.t('…')` СТОЯТ ЛИТЕРАЛАМИ НАРОЧНО. `flutter/tools/embed-l10n.mjs` вырезает в
/// `assets/l10n/` только те ключи, что видит как `L.t('ключ')`. Спрячь ключ в переменную или
/// в поле — скрипт отработает зелёным, ключа в словаре приложения не будет, и вместо правил
/// человек увидит `spatialLabRulesNet`. Замер 23.09.2026 на развилке: 49 ключей вместо 69.
String labRules(LabMode mode) => switch (mode) {
  LabMode.twiddle => L.t('spatialLabRulesTwiddle'),
  LabMode.net => L.t('spatialLabRulesNet'),
  LabMode.sixteen => L.t('spatialLabRulesSixteen'),
  LabMode.netslide => L.t('spatialLabRulesNetslide'),
};

enum LabPhase { config, playing }

/// Упражнение по `mode` адреса — правило веба (`spatial-lab.tsx`, `ИЗ_АДРЕСА`): незнакомое или
/// пустое значение — «Поворот чисел».
LabMode labModeFromAddress(String mode) =>
    LabMode.values.firstWhere((m) => m.name == mode, orElse: () => LabMode.twiddle);

class SpatialLabScreen extends StatefulWidget {
  const SpatialLabScreen({super.key, required this.state, this.seed, this.banks, this.now});

  final SharedState state;

  /// Семя раздачи. Проба задаёт своё и получает то же поле, что построит ядро.
  final int? seed;

  /// Банки точных позиций 3×3; в приложении грузятся из ассетов.
  final LabBanks? banks;

  /// Часы для двойного нажатия. Проба подставляет свои, чтобы мерить порог точно; в
  /// приложении — настоящее время.
  final DateTime Function()? now;

  @override
  State<SpatialLabScreen> createState() => _SpatialLabScreenState();
}

class _SpatialLabScreenState extends State<SpatialLabScreen>
    with WidgetsBindingObserver {
  late final _feedback = AnswerFeedback(widget.state);
  SpatialTrailCheckpoint? _trailCheckpoint;
  ({int level, int seed})? _fixedTrail;
  final Map<LabMode, LevelLadder> _ladders = {};
  LabBanks _banks = LabBanks.empty;
  bool _ready = false;

  LabMode _mode = LabMode.twiddle;
  LabPhase _phase = LabPhase.config;
  int _chosenLevel = 1;
  bool _freeSelected = false;
  Deal? _deal;
  int _selection = 0;
  bool _won = false;
  bool _outcomeRecorded = false;
  bool _outcomeSettled = false;
  bool _countedWin = false;
  final _attemptTime = GameAttemptTime();

  /// Последнее нажатие по клетке: что выбрано и когда. Нужно только двойному нажатию.
  int? _lastTapTarget;
  DateTime? _lastTapAt;

  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();
    _trailCheckpoint = SpatialTrailCheckpoint.capture(widget.state);
    if (_trailCheckpoint != null) {
      _fixedTrail = (
        level: GamePreset.num('level', 1).clamp(1, 50),
        seed: GamePreset.num('seed', 42).clamp(0, 0xffffffff),
      );
      WidgetsBinding.instance.addObserver(this);
    }
    for (final m in LabMode.values) {
      _ladders[m] = LevelLadder(
        gameId: 'spatial_lab_${m.name}',
        store: SharedLevelStore(widget.state),
        maxLevel: 50,
        // Партию веб пишет типом `spatial_lab` с упражнением в `mode` (spatial-lab.tsx),
        // иначе в статистике её нет нигде. Уровень — по-прежнему у каждого упражнения свой.
        sessionType: 'spatial_lab',
        sessionMode: m.name,
      );
    }
    _boot();
  }

  @override
  void dispose() {
    _saveTrail();
    if (_trailCheckpoint != null) WidgetsBinding.instance.removeObserver(this);
    unawaited(_feedback.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _saveTrail();
  }

  Future<void> _boot() async {
    for (final l in _ladders.values) {
      await l.load();
    }
    final banks =
        widget.banks ??
        LabBanks(
          twiddle: BankEntry.parse(
            jsonDecode(await rootBundle.loadString('assets/spatial/twiddle-bank.json')) as List,
          ),
          sixteen: BankEntry.parse(
            jsonDecode(await rootBundle.loadString('assets/spatial/sixteen-bank.json')) as List,
          ),
        );
    if (!mounted) return;
    setState(() {
      _banks = banks;
      _mode = labModeFromAddress(GamePreset.str('mode'));
      _ladder.activateForCurrentScreen();
      _chosenLevel = _ladder.level;
      _ready = true;
    });
    // 🔴 ШАГ ЗАРЯДКИ — СРАЗУ В ПАРТИЮ, тем уровнем и тем зерном, что в адресе: веб
    // (`spatial-lab.tsx`) отдаёт `SpatialLab` готовый `preset={mode, level, seed}` и пропускает
    // настройку. До 08.10.2026 натив адрес не читал вовсе: карточка «Сеть труб» развилки
    // (`/games/spatial-lab?mode=net`) открывала «Поворот чисел», а шаг — экран настройки.
    if (GamePreset.isPreset ||
        (GamePreset.isTransit &&
            GamePreset.str('ladderGame') == 'spatial_rotation_trail')) {
      _request(
        GamePreset.num('level', 1).clamp(1, 50),
        seed: GamePreset.num('seed', 42).clamp(0, 0xffffffff),
        restore: true,
      );
    } else if (!showPersonalGameHome(true)) {
      _request(GamePreset.flag('spatialFree') ? 0 : _chosenLevel);
    }
  }

  LevelLadder get _ladder => _ladders[_mode]!;

  /// Новая раздача. `level == 0` — свободная игра: лестницу она не двигает.
  void _request(int level, {int? seed, bool restore = false}) {
    final fixed = _fixedTrail;
    level = fixed?.level ?? level;
    _feedback.clear();
    if (level > 0) _ladder.selectForSetup(level);
    _ladder.startIndependentAttempt();
    LessonUsed.reset();
    seed = fixed?.seed ?? seed ?? widget.seed ?? _random.nextInt(0xffffffff);
    final deal = createDeal(_mode, seed, level: level, banks: _banks);
    final saved = restore ? _trailCheckpoint?.read() : null;
    final selection = saved?['selection'];
    final played = saved?['played'];
    final history = saved?['history'];
    final resumed = saved?['mode'] == _mode.name && saved?['level'] == level &&
        selection is int && selection >= 0 &&
        selection < deal.state.initial.cells.length &&
        (deal.task?.locked.contains(selection) != true) &&
        played is int && played >= 0 &&
        history is Map<String, dynamic> &&
        deal.state.restoreCheckpoint(history) &&
        !labWon(_mode, deal.state.present);
    if (!resumed) {
      _trailCheckpoint?.clear();
      deal.state.present = deal.state.initial;
      deal.state.past.clear();
      deal.state.future.clear();
    } else if (saved?['lesson'] == true) {
      LessonUsed.mark();
    }
    _attemptTime.restart(elapsedMs: resumed ? played : 0);
    setState(() {
      _deal = deal;
      _selection = resumed ? selection : deal.selection;
      _phase = LabPhase.playing;
      _won = false;
      _outcomeRecorded = false;
      _outcomeSettled = false;
      _countedWin = false;
      // Память о первом касании не переживает новую раздачу. Иначе: нажал клетку, нажал
      // «Новая раздача», снова быстро нажал ту же клетку — и свежее поле поворачивается от
      // ПЕРВОГО касания по нему, если выбор новой раздачи совпал с нажатой клеткой.
      _lastTapTarget = null;
      _lastTapAt = null;
    });
  }

  void _saveTrail() {
    final deal = _deal;
    if (_trailCheckpoint == null || deal == null || _won ||
        _phase != LabPhase.playing || _outcomeRecorded) {
      return;
    }
    _trailCheckpoint!.write({
      'mode': _mode.name,
      'level': deal.task!.level,
      'selection': _selection,
      'played': _attemptTime.elapsedMs,
      'history': deal.state.checkpoint(),
    });
  }

  void _move(Command command) {
    final deal = _deal;
    if (deal == null || _won) return;
    if (deal.task?.locked.contains(_selection) ?? false) {
      unawaited(_feedback.show('board', null, right: false));
      return;
    }
    unawaited(_feedback.show('board', 'board'));
    setState(() {
      deal.state.commit(command);
      _won = labWon(_mode, deal.state.present);
    });
    // Один исход на раздачу: Undo/Redo — просмотр, а не новая попытка. Закрываем
    // зачёт ДО асинхронной отправки, чтобы повторная сборка не послала дубль.
    // Свободная победа тоже отправляет партию и исход, но не двигает лестницу.
    if (_won && !_outcomeRecorded) {
      _trailCheckpoint?.clear();
      _outcomeRecorded = true;
      _attemptTime.stop();
      final playedLevel = deal.task?.level ?? 0;
      final freePlay = playedLevel == 0;
      final ladder = _ladder;
      unawaited(ladder.win(
        timeSeconds: _attemptTime.seconds,
        advance: playedLevel > 0,
        difficulty: freePlay ? 'free' : null,
        details: freePlay ? {'freePlay': true} : {'level': playedLevel},
      ).then((counted) {
        if (!mounted || !identical(deal, _deal)) return;
        setState(() {
          _outcomeSettled = true;
          _countedWin = counted;
        });
      }));
    } else {
      _saveTrail();
    }
  }

  void _turn(int amount) {
    final n = _deal!.state.present.width;
    _move(
      _mode == LabMode.net
          ? Command.tile(_selection, amount: amount)
          : Command.block(row: _selection ~/ n, col: _selection % n, amount: amount),
    );
  }

  void _shift(CommandKind kind, int amount) {
    final n = _deal!.state.present.width;
    final index = kind == CommandKind.row ? _selection ~/ n : _selection % n;
    _move(Command.line(kind, index, amount: amount));
  }

  void _swipeShift(int cell, PadDirection direction) {
    final deal = _deal;
    if (deal == null || _won || deal.task?.locked.contains(cell) == true) return;
    setState(() => _selection = cell);
    final horizontal = direction == PadDirection.left || direction == PadDirection.right;
    final backwards = direction == PadDirection.left || direction == PadDirection.up;
    _shift(horizontal ? CommandKind.row : CommandKind.column, backwards ? -1 : 1);
  }

  /// Тычок по клетке: у сети и сдвигов выбирается сама клетка, у поворота чисел — блок 2×2,
  /// поэтому выбор прижимается к полю: блок не может начаться в последней строке или столбце.
  ///
  /// 🔴 ВТОРОЕ НАЖАТИЕ ПО ТОЙ ЖЕ ЦЕЛИ БЫСТРЕЕ [labDoubleTapMs] — ПОВОРОТ ПО ЧАСОВОЙ.
  /// Отчёт Дениса 60913453 («Сеть труб»): «по двойному нажатию вращение, чтобы шло тоже».
  /// В вебе это сделано 17.09.2026 (задача f3fae4e2, `SpatialLab.tsx`, `ДВОЙНОЕ_НАЖАТИЕ_МС`), а
  /// перенос на Flutter 23.09 его ПОТЕРЯЛ: с выпуска 2.56.0 экран открывается нативно, и у людей
  /// пропала функция, которую они просили и уже получили. Здесь — то же правило один в один:
  ///   · цель — сама клетка у сети, блок 2×2 у поворота чисел (нажатие по ЛЮБОЙ клетке блока);
  ///   · поворот, только если цель уже выбрана — первое нажатие выбирает, второе крутит;
  ///   · у упражнений сдвига направления у нажатия нет, там двойное нажатие — просто выбор.
  /// ⚠️ Не `GestureDetector.onDoubleTap`: он придерживает КАЖДОЕ одиночное нажатие на время
  /// ожидания второго, и выбор клетки начинает запаздывать. Здесь одиночное срабатывает сразу.
  void _pick(int index) {
    final n = _deal!.state.present.width;
    var next = index;
    if (_mode == LabMode.twiddle) {
      final r = math.min(index ~/ n, n - 2), c = math.min(index % n, n - 2);
      next = r * n + c;
    }
    if (_deal!.task?.locked.contains(next) ?? false) return;
    // `_selection == next` — страховка, как в вебе, и она РАВНОСИЛЬНА отсутствию: выбор
    // присваивается только здесь и в `_request`, а `_request` стирает память о касании.
    // Поэтому узнанное второе касание всегда приходит на уже выбранную цель. Мутация «убрать
    // сверку выбора» пробу не роняет — это доказано, а не дыра (30.09.2026).
    if (_secondTap(next) && !isShift(_mode) && _selection == next) {
      _turn(1);
      return;
    }
    setState(() => _selection = next);
    _saveTrail();
  }

  /// Это нажатие — второе по той же цели не позже порога? Первое запоминается.
  bool _secondTap(int target) {
    final t = (widget.now ?? DateTime.now)();
    final prevAt = _lastTapAt;
    if (prevAt != null && _lastTapTarget == target && t.difference(prevAt).inMilliseconds <= labDoubleTapMs) {
      _lastTapTarget = null;
      _lastTapAt = null;
      return true;
    }
    _lastTapTarget = target;
    _lastTapAt = t;
    return false;
  }

  /// Заголовок один на экран и на разбор — имя упражнения, как на вкладке веб-версии.
  /// Все подписи экрана — из общего с вебом словаря (`L.t`), теми же ключами, что зовёт
  /// `frontend/src/components/SpatialLab.tsx`: зашитый текст знал бы один язык из двенадцати
  /// (храповик `test/ui_text_debt_does_not_grow_test.dart`).
  String get _title => labModeWord(_mode);

  /// Отдельный учебный пример, не ответ на открытую партию.
  List<DemoTrial> _demoTrials() {
    final deal = createDeal(_mode, 42, level: 1, banks: _banks);
    return [
      DemoTrial(
        text: '',
        rule: labRules(_mode),
        art: SizedBox(
          width: 240,
          height: 240,
          child: _PlayField(
            mode: _mode,
            deal: deal,
            selection: deal.selection,
            won: false,
            height: 240,
          ),
        ),
      ),
    ];
  }

  bool get _resumeDeal {
    final deal = _deal;
    return deal != null &&
        !_won &&
        !_outcomeRecorded &&
        (deal.task?.level ?? 0) == (_freeSelected ? 0 : _chosenLevel);
  }

  void _startFromSetup() {
    if (_resumeDeal) {
      _attemptTime.resume();
      setState(() => _phase = LabPhase.playing);
    } else {
      _request(_freeSelected ? 0 : _chosenLevel);
    }
  }

  void _openSetup() {
    final level = _deal?.task?.level ?? 0;
    _attemptTime.stop();
    setState(() {
      _phase = LabPhase.config;
      _freeSelected = _deal != null && level == 0;
      _chosenLevel = !_won && level > 0 ? level : _ladder.level;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final deal = _deal;
    final playing = _phase == LabPhase.playing && deal != null;
    final level = deal?.task?.level ?? 0;
    final directions = isShift(_mode)
        ? DirectionControlsPreference(widget.state, 'spatial_lab_${_mode.name}', defaultVisible: true)
        : null;

    void restartTrailAttempt() => _request(level);

    Widget playField(double height, {required bool showDirections}) => _PlayField(
          mode: _mode,
          deal: deal!,
          selection: _selection,
          won: _won,
          height: height,
          onPick: _pick,
          onSwipe: showDirections ? null : _swipeShift,
        );

    return GameShell(
      title: _title,
      directionControls: directions,
      profilePlaySurface: true,
      onLesson: () async {
        final lesson = openDemoLesson(context, title: _title, trials: _demoTrials(),
            markRound: playing);
        _saveTrail();
        await lesson;
      },
      onRules: () => _showRules(context),
      allowPause: playing && (!_won || GamePreset.isWarmup),
      startAction: playing
          ? null
          : GameStartAction(key: const Key('начать-ступень'), onTap: _startFromSetup),
      levelMap: _fixedTrail == null && !_freeSelected && !(playing && level == 0),
      playLevel: (n) async {
        if (playing) {
          _request(n);
        } else {
          setState(() => _chosenLevel = n);
        }
      },
      hud: playing ? [
        if (level > 0)
          HudItem(label: L.t('level'), value: '$level', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        if (playing)
          HudItem(
            label: L.t('hud_moves'),
            value: '${deal.state.past.length}',
            icon: Icons.swap_horiz,
          ),
        if (playing && level == 0)
          HudItem(
            label: L.t('mode'), value: L.t('spatialFreePlay'), widthSample: L.t('spatialFreePlay'),
            icon: Icons.all_inclusive, priority: HudPriority.essential,
          ),
      ] : const [],
      field: (context, h) => playing && _won
          ? SizedBox(height: h, child: _result(level))
          : playing
          ? AnswerMark(
              feedback: _feedback,
              value: 'board',
              child: directions?.watch((shown) => playField(h, showDirections: shown))
                  ?? playField(h, showDirections: true),
            )
          : _config(context, directions),
      auxRow: playing
          ? AuxBar(
              children: [
                AuxAction(
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: deal.state.past.isEmpty
                      ? null
                      : () => setState(() {
                          deal.state.undo();
                          _won = labWon(_mode, deal.state.present);
                          _saveTrail();
                        }),
                ),
                AuxAction(
                  icon: Icons.redo,
                  label: L.t('spatialLabRedo'),
                  onPressed: deal.state.future.isEmpty
                      ? null
                      : () => setState(() {
                          deal.state.redo();
                          _won = labWon(_mode, deal.state.present);
                          _saveTrail();
                        }),
                ),
                if (_fixedTrail != null)
                  AuxAction(
                    icon: Icons.refresh,
                    label: L.t('restart'),
                    onPressed: restartTrailAttempt,
                    inPause: true,
                  )
                else
                  AuxAction(
                    icon: Icons.shuffle,
                    label: L.t('spatialLabNew'),
                    onPressed: () => _request(level),
                  ),
                if (_fixedTrail == null) AuxAction(
                  icon: Icons.tune,
                  label: L.t('settings'),
                  onPressed: _openSetup,
                ),
              ],
            )
          : null,
      // Решено — итог на поле ([_result]), полоса пустая.
      toolbar: playing
          ? _won
              ? null
              : directions?.watch((shown) => shown ? _controls(context, deal) : const SizedBox.shrink())
                  ?? _controls(context, deal)
          : null,
      pauseActions: [
        if (playing && _fixedTrail != null)
          PauseAction(
            label: L.t('restart'),
            icon: Icons.refresh,
            onPressed: restartTrailAttempt,
          ),
        if (_fixedTrail == null) PauseAction(
          label: L.t(directions == null ? 'settings' : 'mode'),
          icon: Icons.tune,
          onPressed: _openSetup,
        ),
      ],
    );
  }

  void _showRules(BuildContext context) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(labModeWord(_mode)),
      // Правила — у КАЖДОГО упражнения свои, из общего с вебом словаря (задача 848da95d).
      // Раньше тексты были зашиты по-русски: на любом другом из двенадцати языков правила
      // открывались на русском. И описывали только цель — теперь ещё и управление, ровно то,
      // что экран умеет: кнопки под полем, двойное нажатие у сети и поворота чисел, стрелки
      // у сдвигов.
      content: Text(labRules(_mode), key: const Key('правила-текст')),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(L.t('btn_got_it'))),
      ],
    ),
  );

  // ─── настройка ──────────────────────────────────────────────────────────

  Widget _config(BuildContext context, DirectionControlsPreference? directions) {
    final scheme = Theme.of(context).colorScheme;
    final level = _freeSelected ? 0 : _chosenLevel;
    // The generator does not persist in-progress boards across app launches.
    // Returning from an active board keeps the exact position in this screen;
    // a fresh entry uses a separate, deterministic sample of the selected level.
    final preview = _resumeDeal
        ? _deal!
        : createDeal(_mode, 127651 + _mode.index * 53 + level, level: level, banks: _banks);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      children: [
        GameSetupLead(
          slug: 'spatial-lab',
          icon: isNetwork(_mode) ? Icons.account_tree_outlined : Icons.grid_on,
          preview: FittedBox(
            key: ValueKey('lab-preview-${_mode.name}-$level'),
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 272,
              height: 272,
              child: _PlayField(
                mode: _mode,
                deal: preview,
                selection: _resumeDeal ? _selection : preview.selection,
                won: false,
                height: 272,
              ),
            ),
          ),
          trail: _freeSelected ? null : LadderSetupTrail(
            ladder: _ladder,
            current: _chosenLevel,
            onPick: (n) => setState(() => _chosenLevel = n),
          ),
        ),
        if (!GamePreset.flag('hubModePicked')) ...[
          Text(L.t('mode'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in LabMode.values)
                ChoiceChip(
                  key: Key('упражнение-${m.name}'),
                  label: Text(labModeWord(m)),
                  selected: _mode == m,
                  onSelected: (_) => setState(() {
                    _mode = m;
                    _ladder.activateForCurrentScreen();
                    _chosenLevel = _ladders[m]!.level;
                    _deal = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        SwitchListTile(
          key: const Key('свободная-игра'),
          contentPadding: EdgeInsets.zero,
          title: Text(L.t('spatialFreePlay')),
          value: _freeSelected,
          onChanged: (value) => setState(() => _freeSelected = value),
        ),
        if (!_freeSelected) Row(
          children: [
            IconButton.outlined(
              key: const Key('проще'),
              onPressed: _chosenLevel > 1 ? () => setState(() => _chosenLevel -= 1) : null,
              icon: const Icon(Icons.remove),
              tooltip: L.t('spatialLabEasier'),
            ),
            const SizedBox(width: 12),
            Text('$_chosenLevel', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(width: 12),
            IconButton.outlined(
              key: const Key('сложнее'),
              // Выше достигнутого не прыгаем: ступени идут по порядку, как в веб-версии.
              onPressed: _chosenLevel < _ladder.best
                  ? () => setState(() => _chosenLevel += 1)
                  : null,
              icon: const Icon(Icons.add),
              tooltip: L.t('spatialLabHarder'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _freeSelected ? labRules(_mode) : _levelNote(),
          key: const Key('про-ступень'),
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        ),
        if (directions != null) directions.checkbox(),
      ],
    );
  }

  /*
   * 🔴 ОПИСАНИЕ СТУПЕНИ — ПЕРЕНОС `levelNote` ИЗ `frontend/src/components/spatialLabLevelNote.ts`.
   *
   * Те же ключи и те же числа, что у веб-версии, на языке игрока: первые ступени называют приём
   * словами, дальше — числа ступени после двоеточия (склонять число в двенадцати языках нечем).
   * Раньше здесь стояла своя русская фраза на каждое упражнение — на любом другом из двенадцати
   * языков описание ступени оставалось русским.
   *
   * ⚠️ ОДНО РАСХОЖДЕНИЕ С ВЕБОМ, И ОНО ОТ МЕСТА, А НЕ ОТ НЕБРЕЖНОСТИ. Веб пишет описание в
   * партии, по розданной доске; здесь — на экране настройки, по спецификации ступени, ДО раздачи.
   * У «Сдвига чисел» на полях 4×4 и 5×5 нижняя оценка ходов считается по самой доске
   * (`sixteenDisplacement`: по строкам и столбцам порознь), и до раздачи её нет. Поэтому там
   * описание без последней фразы — ключ `spatialLabShiftDisplacement`, та же строка без «ходов —
   * не меньше». Выдумывать число, которого доска ещё не показала, хуже, чем промолчать.
   */
  static const _twiddleOpeningKeys = <String>[
    'spatialLabTwiddleL1',
    'spatialLabTwiddleL2',
    'spatialLabTwiddleL3',
    'spatialLabTwiddleL4',
    'spatialLabTwiddleL5',
  ];
  static const _netOpeningKeys = <String>[
    'spatialLabNetL1',
    'spatialLabNetL2',
    'spatialLabNetL3',
    'spatialLabNetL4',
    'spatialLabNetL5',
  ];

  /// Предложения склеиваются пробелом — но не после «。»: в китайском и японском его там не ставят.
  static String _joinSentences(List<String> parts) => parts.where((p) => p.isNotEmpty).fold(
    '',
    (all, part) => all.isEmpty ? part : (RegExp(r'[。！？]$').hasMatch(all) ? '$all$part' : '$all $part'),
  );

  // ⚠️ Ключи — литералами в `L.t`/`L.f` или списком `const …Keys`: сборщик словаря
  // (`flutter/tools/embed-l10n.mjs`) видит только их. Ключ в переменной не доедет в сборку.
  String _levelNote() {
    final level = _chosenLevel;
    switch (_mode) {
      case LabMode.twiddle:
        if (level <= _twiddleOpeningKeys.length) return L.t(_twiddleOpeningKeys[level - 1]);
        final s = twiddleLevels[level - 1];
        final w = '${s.width}';
        final main = s.distance != null
            ? L.f('spatialLabTwiddleExact', {'w': w, 'n': '${s.distance}'})
            // Та же оценка, что у раздачи (`twiddle.dart`): поворот блока 2×2 сдвигает 4 числа.
            : L.f('spatialLabTwiddleBound', {'w': w, 'd': '${s.displacement}', 'm': '${(s.displacement! / 4).ceil()}'});
        return _joinSentences([main, s.liveColour ? '' : L.t('spatialLabTwiddleNoColour')]);
      case LabMode.net:
        if (level <= _netOpeningKeys.length) return L.t(_netOpeningKeys[level - 1]);
        final s = netLevels[level - 1];
        return _joinSentences([
          L.f('spatialLabNetPatch', {'w': '${s.width}', 'a': '${s.affected}', 'j': '${s.junctions}'}),
          s.cycles > 0 ? L.f('spatialLabNetLoops', {'c': '${s.cycles}'}) : '',
          s.liveColour ? '' : L.t('spatialLabNetNoColour'),
        ]);
      case LabMode.sixteen:
        if (level == 1) return L.t('spatialLabShiftL1');
        final s = sixteenLevels[level - 1];
        return s.distance != null
            ? L.f('spatialLabTwiddleExact', {'w': '${s.width}', 'n': '${s.distance}'})
            : L.f('spatialLabShiftDisplacement', {'w': '${s.width}', 'd': '${s.displacement}'});
      case LabMode.netslide:
        if (level == 1) return L.t('spatialLabShiftL1');
        final s = netslideLevels[level - 1];
        return L.f('spatialLabNetslideShifts', {'w': '${s.width}', 's': '${s.shifts}'});
    }
  }

  // ─── органы управления ──────────────────────────────────────────────────

  void _next(int level) {
    final unlock = _ladder.lastUnlock;
    if (_countedWin && unlock != null && unlock.from == level) {
      _request(unlock.to);
    } else if (level > 0 && (GamePreset.isWarmup || GamePreset.isTransit)) {
      // Standalone test/host without a playlist owner: keep the existing
      // session-only next puzzle, never a personal level award.
      _request(math.min(50, level + 1));
    } else {
      _request(level);
    }
  }

  /// Undo/redo is review only. The first solved state alone may award stars.
  Widget _result(int level) => LevelResult.rankedRound(
    passed: true,
    countedWin: _countedWin,
    settled: _outcomeSettled,
    playedLevel: level,
    ladder: _ladder,
    personal: level > 0,
    reportTitle: L.t('done'),
    nextLabel: level == 0 ? L.t('spatialLabNew') : null,
    details: Text(
      L.t('spatialLabSolved'),
      textAlign: TextAlign.center,
      style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700),
    ),
    next: () => _next(level),
    settings: _fixedTrail == null ? _openSetup : null,
  );

  Widget _controls(BuildContext context, Deal deal) {
    final locked = deal.task?.locked.contains(_selection) ?? false;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: isShift(_mode)
          ? Center(
              heightFactor: 1,
              child: DirectionPad(slots: {
                for (final a in [
                  (PadDirection.left, CommandKind.row, -1, L.t('spatialLabShiftRowLeft'), 'shift-row-left'),
                  (PadDirection.right, CommandKind.row, 1, L.t('spatialLabShiftRowRight'), 'shift-row-right'),
                  (PadDirection.up, CommandKind.column, -1, L.t('spatialLabShiftColUp'), 'shift-col-up'),
                  (PadDirection.down, CommandKind.column, 1, L.t('spatialLabShiftColDown'), 'shift-col-down'),
                ])
                  a.$1: DirectionPadAction(
                    key: Key(a.$5),
                    label: a.$4,
                    onPressed: () => _shift(a.$2, a.$3),
                  ),
              }),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton(
                  key: const Key('влево'),
                  onPressed: locked ? null : () => _turn(-1),
                  child: Text('↶ ${L.t('a11yLeft')}'),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  key: const Key('вправо'),
                  onPressed: locked ? null : () => _turn(1),
                  child: Text('${L.t('a11yRight')} ↷'),
                ),
              ],
            ),
    );
  }
}

/// Поле партии: доска и строка состояния. Доска считается от МЕНЬШЕЙ стороны поля.
class _PlayField extends StatelessWidget {
  const _PlayField({
    required this.mode,
    required this.deal,
    required this.selection,
    required this.won,
    required this.height,
    this.onPick,
    this.onSwipe,
  });

  final LabMode mode;
  final Deal deal;
  final int selection;
  final bool won;
  final double height;
  final void Function(int)? onPick;
  final void Function(int cell, PadDirection direction)? onSwipe;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final b = deal.state.present;
    final n = b.width;
    final info = isNetwork(mode)
        ? network(b, mode == LabMode.netslide ? b.cells.indexWhere((c) => c.id == 0) : 0)
        : null;

    return LayoutBuilder(
      builder: (context, c) {
        final side = math.min(c.maxWidth - 24, height - (onSwipe == null ? 56 : 100)).clamp(120.0, 520.0).toDouble();
        final cell = (side - (n - 1) * 4) / n;
        Offset? swipeFrom;
        final grid = SizedBox(
          width: side,
          height: side,
          child: Column(
            children: [
              for (var r = 0; r < n; r++) ...[
                if (r > 0) const SizedBox(height: 4),
                Row(
                  children: [
                    for (var col = 0; col < n; col++) ...[
                      if (col > 0) const SizedBox(width: 4),
                      _CellView(
                        index: r * n + col,
                        cell: b.cells[r * n + col],
                        mode: mode,
                        size: cell,
                        selected: _isSelected(r, col, n),
                        locked: deal.task?.locked.contains(r * n + col) ?? false,
                        highlighted: deal.task?.highlighted.contains(r * n + col) ?? false,
                        connected: info?.connected.contains(r * n + col) ?? false,
                        onTap: onPick,
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        );
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              won
                  ? L.t('spatialLabSolved')
                  : info != null
                  ? L.f('spatialLabOpenEnds', {'n': '${info.leaks}'})
                  // «Поворот чисел» выбирает блок, «Сдвиг чисел» — строку и столбец клетки.
                  : mode == LabMode.twiddle
                  ? L.f('spatialLabBlockPos', {'r': '${selection ~/ n + 1}', 'c': '${selection % n + 1}'})
                  : L.f('spatialLabLinePos', {'r': '${selection ~/ n + 1}', 'c': '${selection % n + 1}'}),
              key: onPick == null ? null : const Key('состояние'),
              style: TextStyle(
                color: won ? scheme.primary : scheme.onSurfaceVariant,
                fontWeight: won ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
            const SizedBox(height: 8),
            if (onSwipe == null)
              grid
            else ...[
              GestureDetector(
                key: const Key('spatial-line-swipe'),
                behavior: HitTestBehavior.opaque,
                dragStartBehavior: DragStartBehavior.down,
                onPanStart: (d) => swipeFrom = d.localPosition,
                onPanEnd: (d) {
                  final from = swipeFrom;
                  if (from == null) return;
                  final direction = lineSwipeDirection(d.localPosition - from);
                  if (direction == null) return;
                  final row = (from.dy / (cell + 4)).floor().clamp(0, n - 1);
                  final col = (from.dx / (cell + 4)).floor().clamp(0, n - 1);
                  onSwipe!(row * n + col, direction);
                },
                child: grid,
              ),
              const SizedBox(height: 8),
              Text(L.t('directionPadSwipeLine'), textAlign: TextAlign.center),
            ],
          ],
        );
      },
    );
  }

  /// У поворота чисел выбран БЛОК 2×2, у остальных — одна клетка.
  bool _isSelected(int r, int c, int n) {
    if (mode != LabMode.twiddle) return selection == r * n + c;
    final sr = selection ~/ n, sc = selection % n;
    return r >= sr && r < sr + 2 && c >= sc && c < sc + 2;
  }
}

class _CellView extends StatelessWidget {
  const _CellView({
    required this.index,
    required this.cell,
    required this.mode,
    required this.size,
    required this.selected,
    required this.locked,
    required this.highlighted,
    required this.connected,
    this.onTap,
  });

  final int index;
  final Cell cell;
  final LabMode mode;
  final double size;
  final bool selected;
  final bool locked;
  final bool highlighted;
  final bool connected;
  final void Function(int)? onTap;

  @override
  Widget build(BuildContext context) {
    final pipes = isNetwork(mode);
    final tile = BoardTileStyle.of(context);
    final board = tile.colors;
    Color tinted(Color accent) => Color.alphaBlend(accent.withValues(alpha: .20), board.cell);
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        key: onTap == null ? null : Key('клетка$index'),
        color: locked
            ? board.cellAlt
            : highlighted
            ? tinted(board.highlight)
            : tile.fill(selected: selected),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BoardTileStyle.radius),
          side: tile.edge(selected: selected),
        ),
        child: InkWell(
          onTap: locked || onTap == null ? null : () => onTap!(index),
          borderRadius: BorderRadius.circular(8),
          child: pipes
              ? CustomPaint(
                  painter: PipePainter(
                    maskAt(cell),
                    source: cell.id == 0,
                    connected: connected,
                    colour: connected ? board.link : board.onCell,
                  ),
                )
              : Center(
                  child: Text(
                    '${cell.id + 1}',
                    style: TextStyle(
                      fontSize: math.max(12, size * 0.4),
                      color: board.onCell,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Труба: отрезки от центра клетки в стороны, куда открыт её конец.
class PipePainter extends CustomPainter {
  const PipePainter(
    this.mask, {
    required this.source,
    required this.connected,
    required this.colour,
  });

  final int mask;

  /// Источник — плитка с номером 0; его видно кружком.
  final bool source;
  final bool connected;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = colour
      ..strokeWidth = size.shortestSide * 0.16
      ..strokeCap = StrokeCap.round;
    // Биты: 1 — север, 2 — восток, 4 — юг, 8 — запад.
    if (mask & 1 != 0) canvas.drawLine(centre, Offset(centre.dx, 0), paint);
    if (mask & 2 != 0) canvas.drawLine(centre, Offset(size.width, centre.dy), paint);
    if (mask & 4 != 0) canvas.drawLine(centre, Offset(centre.dx, size.height), paint);
    if (mask & 8 != 0) canvas.drawLine(centre, Offset(0, centre.dy), paint);
    canvas.drawCircle(
      centre,
      size.shortestSide * (source ? 0.2 : 0.1),
      Paint()..color = colour,
    );
  }

  @override
  bool shouldRepaint(PipePainter old) =>
      old.mask != mask || old.connected != connected || old.colour != colour;
}
