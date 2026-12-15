import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/game_clock.dart';
import '../../shell/aux_action.dart';
import '../../shell/boss_round.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'model.dart';

/// «Зрительный поиск» на общем каркасе: найди все цели среди отвлекающих.
///
/// 🔴 РАУНД ЗАКРЫВАЕТСЯ, ТОЛЬКО КОГДА НАЙДЕНЫ ВСЕ ЦЕЛИ. Промежуточная находка
/// подсвечивается и поиск продолжается без остановки; промах — ошибка и короткий
/// красный отклик. Партия из `trials` раундов; уровень берётся при ошибках ≤ 1.
///
/// 🔴 СТОРОНА ПОЛЯ БЕРЁТ МЕНЬШЕЕ ИЗ ШИРИНЫ И ВЫСОТЫ. В вебе она считалась
/// только от ширины — там страница прокручивалась. Каркас отдаёт высоту ЧИСЛОМ,
/// и квадрат, посчитанный по ширине, вылезал бы за низ: ровно эта жалоба
/// («игры ездят») и завела переезд. Раздача мест считается от итоговой стороны,
/// иначе предметы уехали бы за край поля.
class VisualSearchScreen extends StatefulWidget {
  const VisualSearchScreen({
    super.key,
    required this.state,
    this.rnd,
    this.trials = 8,
  });

  final SharedState state;

  /// Только для проб: делает раздачу повторяемой.
  final Rng? rnd;

  /// Раундов в партии (в вебе выбирается 5/8/12 до старта).
  final int trials;

  @override
  State<VisualSearchScreen> createState() => _VisualSearchScreenState();
}

enum _Phase { playing, wrong, right, result }

class _VisualSearchScreenState extends State<VisualSearchScreen>
    with WidgetsBindingObserver, AuthoredAttempt<VisualSearchScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  static const _rightDelay = Duration(milliseconds: 500);
  static const _wrongDelay = Duration(milliseconds: 450);

  late LevelLadder _ladder;
  late Rng _rng;
  late VsCfg _cfg;
  late VsTarget _target;

  List<VsItem> _items = const [];
  int _round = 1;

  /// Раундов в этой партии: [VisualSearchScreen.trials] и, с 32-го, лишние (`vsDrawExtraTrials`).
  int _trials = 8;
  int _found = 0;
  int _hits = 0;
  int _errors = 0;
  bool _won = false;
  bool _countedWin = false;
  int _run = 0;

  /// Сыгранный уровень — для итога (после победы лестница уже на следующем).
  int _levelPlayed = 1;

  /// Итог боя с боссом после этой партии; `null` — боя не было (веб: `bossWon`).
  bool? _boss;
  bool _ready = false;
  _Phase _phase = _Phase.playing;
  double _side = 0;
  GameTimer? _next;
  Set<int>? _restoredFound;
  bool _ending = false;
  String get _authorId => GamePreset.str('trailTask');

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _rng = widget.rnd ?? math.Random().nextDouble;
    _ladder = LevelLadder(
      gameId: 'visual_search',
      store: SharedLevelStore(widget.state),
      maxLevel: 999,
    );
    _boot();
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    _next?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _reset(restore: true);
      _ready = true;
    });
  }

  void _reset({bool restore = false}) {
    // Новая партия — снова зачётная. Отметку «разбор смотрели» ставит плеер, а
    // снимать её обязана новая раздача (договор shell/lesson.dart): без этого
    // один открытый разбор навсегда выключал бы рост уровня — отметка общая.
    LessonUsed.reset();
    _next?.cancel();
    _round = 1;
    _hits = 0;
    _errors = 0;
    _won = false;
    _countedWin = false;
    _run += 1;
    _phase = _Phase.playing;
    _ending = false;
    _restoredFound = null;
    if (hasAuthoredAttempt) _rng = createRng(_authorId);
    // С 32-го раундов в среднем больше (ось без предела, model.dart). Шаг зарядки — прежняя
    // длина: пресет лестницу не двигает, а бюджет шага рассчитан на неё.
    // Раундов — из адреса (`?trials=`), как веб (`visual-search.tsx:242`, читает всегда); иначе — свои.
    // Лишние раунды оси роста (с 32-го) — только в партии по уровню, не в шаге зарядки (задача 945f9d4d).
    _trials = math.max(1, GamePreset.num('trials', widget.trials)) +
        (GamePreset.isPreset ? 0 : vsDrawExtraTrials(_ladder.level, _rng));
    _newRound(1);
    if (restore) _restoreAttempt();
  }

  void _newRound(int r) {
    _round = r;
    _cfg = vsLevelParams(_ladder.level, r);
    _found = 0;
    _phase = _Phase.playing;
    _target = vsPickTarget(_cfg.conjunction, vsPaletteFor(_ladder.level),
        hasAuthoredAttempt ? createRng('$_authorId/target/$r') : _rng);
    _items = const []; // доска раздаётся, когда известна сторона поля
  }

  /// Раздача откладывается до первого измерения поля: раскладка мест считается
  /// от СТОРОНЫ, и раздать раньше — значит разложить предметы не по тому полю.
  /// 🔴 МЕСТА РАЗДАЮТСЯ ПО ВНУТРЕННЕМУ ПРЯМОУГОЛЬНИКУ, УЖЕ НА ПОЛРАЗМЕРА ПРЕДМЕТА
  /// С КАЖДОЙ СТОРОНЫ. Раздача возвращает СЕРЕДИНЫ, а предмет занимает 32 точки:
  /// середина у самого края выносит половину предмета за доску. Замер 23.09.2026:
  /// на 360×640, L12 предмет торчал из поля на 1,24 точки — а обрезать его нельзя,
  /// целью может оказаться именно он, и нажать стало бы не по чему.
  void _deal(double side) {
    final previous = _restoredFound ?? {
      for (final (i, item) in _items.indexed)
        if (item.found) i,
    };
    _side = side;
    if (hasAuthoredAttempt) {
      const logicalSide = 320.0;
      final scale = math.max(vsItemSize, side - vsItemSize) / (logicalSide - vsItemSize);
      final items = _searchItems(_ladder.level, _cfg, _target, logicalSide,
          createRng('$_authorId/board/$_round'));
      _items = [
        for (final (i, item) in items.indexed)
          VsItem(x: item.x * scale, y: item.y * scale, rot: item.rot,
              isTarget: item.isTarget, shape: item.shape, color: item.color,
              decoy: item.decoy, found: item.isTarget && previous.contains(i)),
      ];
      _found = _items.where((item) => item.found).length;
    } else {
      _items = _searchItems(_ladder.level, _cfg, _target, side, _rng);
    }
    _restoredFound = null;
  }

  @override
  Map<String, Object?>? authoredSnapshot() =>
      !_ready || _ending || _phase == _Phase.result ? null : {
    'round': _round, 'hits': _hits, 'errors': _errors, 'phase': _phase.name,
    'found': (_restoredFound ?? {
      for (final (i, item) in _items.indexed) if (item.found) i,
    }).toList(), 'gap': ?_next?.remainingMs,
  };

  void _restoreAttempt() {
    final saved = savedAuthoredAttempt;
    if (saved == null) return;
    final round = saved['round'], hits = saved['hits'], errors = saved['errors'];
    final phase = _Phase.values.asNameMap()[saved['phase']];
    final found = saved['found'];
    if (round is! int || round < 1 || round > _trials ||
        hits is! int || hits < 0 || hits > round || errors is! int || errors < 0 ||
        phase == null || phase == _Phase.result ||
        found is! List || found.any((i) => i is! int || i < 0)) {
      return;
    }
    _newRound(round);
    _hits = hits;
    _errors = errors;
    _phase = phase;
    _restoredFound = found.cast<int>().toSet();
    final gap = saved['gap'];
    if (phase == _Phase.right) {
      _next = gameTimeout(Duration(milliseconds: gap is int ? gap.clamp(0, 500) : 500), _advance);
    } else if (phase == _Phase.wrong) {
      _armWrong(Duration(milliseconds: gap is int ? gap.clamp(0, 450) : 450));
    }
  }

  void _pick(int index) {
    if (_phase != _Phase.playing) return;
    final it = _items[index];
    if (it.found) return;
    if (it.isTarget) {
      setState(() {
        it.found = true;
        _found += 1;
      });
      unawaited(_answerFeedback.show('answer', 'answer'));
      if (_found >= _cfg.targetCount) {
        setState(() {
          _hits += 1;
          _phase = _Phase.right;
        });
        _next?.cancel();
        _next = gameTimeout(_rightDelay, _advance);
      }
      saveAuthoredAttempt();
      return;
    }
    // Промах — в том числе по ПРИМАНКЕ: она выглядит как цель, и отличить её
    // можно только точкой. Это и есть ось подавления.
    unawaited(_answerFeedback.show('answer', null, right: false));
    setState(() {
      _errors += 1;
      _phase = _Phase.wrong;
    });
    _next?.cancel();
    _armWrong(_wrongDelay);
    saveAuthoredAttempt();
  }

  void _armWrong(Duration delay) {
    _next = gameTimeout(delay, () {
      if (!mounted) return;
      setState(() => _phase = _Phase.playing);
      saveAuthoredAttempt();
    });
  }

  Future<void> _advance() async {
    if (!mounted) return;
    if (_round >= _trials) {
      _ending = true;
      final run = _run;
      final passed = _errors <= vsErrorsAllowed;
      _levelPlayed = _ladder.level;
      // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «сложи подсвеченные».
      bool? boss;
      var counted = false;
      if (passed) {
        boss = await BossRound.winThenBoss(context, _ladder,
            type: BossType.counting,
            color: const Color(0xFF536976),
            win: () async => counted = await _ladder.win());
      } else {
        await _ladder.fail();
      }
      if (!mounted || _run != run) return;
      clearAuthoredAttempt();
      setState(() {
        _won = passed;
        _countedWin = counted;
        _boss = boss;
        _phase = _Phase.result;
      });
      return;
    }
    setState(() => _newRound(_round + 1));
    saveAuthoredAttempt();
  }

  /// РАЗБОР ПОКАЗЫВАЕТ СТИМУЛ ТЕМ ЖЕ ВИДЖЕТОМ, ЧТО РИСУЕТ ПАРТИЯ.
  ///
  /// Фигуру нельзя «нарисовать похоже»: в игре она под случайным поворотом, и
  /// «Аврора» (лист 23, «Поиск глазами»): цель — одной карточкой, образец крупно слева, подпись справа.
  /// Счётчики «Найдено / Ошибки» остаются фишками HUD рамки — второй раз их не дублируем.
  Widget _auroraTargetCard(BuildContext context) {
    final roles = GameColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
      decoration: BoxDecoration(
        color: roles.cellAlt,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: roles.boardLine),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: _searchPaper(context), borderRadius: BorderRadius.circular(12)),
          child: VsGlyph(shape: _target.shape, color: _target.color, size: 36, adaptive: true, key: const Key('sample')),
        ),
        const SizedBox(width: 12),
        Text(
          _cfg.conjunction ? L.t('vsFindConj') : L.t('vsFindAll'),
          key: const Key('hint'),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(color: roles.onCell),
        ),
      ]),
    );
  }

  /// именно поворот делает поиск трудным. Поэтому образец — `_Glyph`, тот же
  /// класс, что стоит на поле, и цель берётся у того же выбора цели.
  List<DemoTrial> _demoTrials() {
    final formOnly = vsPickTarget(false, vsColors, createRng('lesson-form'));
    final pair = vsPickTarget(true, vsColors, createRng('lesson-pair'));
    return [
      DemoTrial(
        text: '',
        rule: L.t('vsFindAll'),
        art: VsGlyph(shape: formOnly.shape, color: formOnly.color, size: 64, adaptive: true),
      ),
      DemoTrial(
        text: '',
        // Со восьмого уровня цель задаётся ПАРОЙ признаков, и отвлекающий делит
        // с ней ровно один — про это и правило второго примера.
        rule: L.t('vsFindConj'),
        art: VsGlyph(shape: pair.shape, color: pair.color, size: 64, adaptive: true),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return GameShell(
      title: L.t('visualSearch'),
      // Правила уровня объявляются до первого нажатия уровня и на итоге. До 02.10.2026 экран
      // их не объявлял вовсе: «несколько целей» (L4) и «цвет + форма» (L8) включались молча,
      // хотя в таблице правил стояли (задача 7f81fbc6, вместе с «цвета ближе» с L32).
      levelRule: LevelRuleSpot(
        gameId: 'visual_search',
        level: _ladder.level,
        state: widget.state,
        calm: (_round == 1 && _hits == 0 && _errors == 0 && _found == 0) || _phase == _Phase.result,
      ),
      onLesson: () => openDemoLesson(context, title: L.t('visualSearch'), trials: _demoTrials()),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '${_ladder.level}',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('personalBest'),
          value: '${_ladder.best}',
          icon: Icons.emoji_events_outlined,
        ),
        HudItem(
          label: L.t('round'),
          value: '$_round/$_trials',
          icon: Icons.repeat,
        ),
        HudItem(
          label: L.t('label_found'),
          value: '$_found/${_cfg.targetCount}',
          icon: Icons.center_focus_strong,
        ),
        HudItem(
          label: L.t('errors'),
          value: '$_errors/$vsErrorsAllowed',
          icon: Icons.error_outline,
        ),
      ],
      // Партия кончилась — итог на поле ([_result]).
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _phase == _Phase.result ? SizedBox(height: h, child: _result()) : LayoutBuilder(
        builder: (context, c) {
          const headH = 64.0;
          final side = math.max(
            120.0,
            math.min(vsBoardSize(c.maxWidth + 32).w, h - headH),
          );
          if (_items.isEmpty || side != _side) _deal(side);
          return Column(
            children: [
              SizedBox(
                height: headH,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _aurora(context) ? _auroraTargetCard(context) : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _cfg.conjunction ? L.t('vsFindConj') : L.t('vsFindAll'),
                        key: const Key('hint'),
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: _searchPaper(context),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: VsGlyph(
                          shape: _target.shape,
                          color: _target.color,
                          size: 26,
                          adaptive: true,
                          key: const Key('sample'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: _SearchSquare(
                    side: side,
                    items: _items,
                    wrong: _phase == _Phase.wrong,
                    onPick: _phase == _Phase.playing ? _pick : null,
                    preview: false,
                  ),
                ),
              ),
            ],
          );
        },
      ),
        ),
      auxRow: AuxBar(
        children: [
          AuxAction(
            // Тот же обработчик, что «Заново» в паузе — под «Авророй» только в паузе.
            inPause: true,
            icon: Icons.refresh,
            label: L.t('restart'),
            onPressed: () => setState(_reset),
          ),
        ],
      ),
      toolbar: _toolbar(context),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: () => setState(_reset),
        ),
      ],
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
  Widget _result() {
    final score = '$_hits/$_trials · ${L.t('errors')} $_errors';
    final details = BossOutcomeLine(_boss);
    if (_won) {
      return LevelResult.recordedWin(
        counted: _countedWin,
        playedLevel: _levelPlayed,
        ladder: _ladder,
        score: score,
        details: details,
        next: () => setState(_reset),
      );
    }
    return LevelResult.adapt(LevelOutcomeAdapter(
      passed: false,
      playedLevel: _levelPlayed,
      advanceLadder: _ladder,
      score: score,
      details: details,
      playNext: () => setState(_reset),
    ));
  }

  Widget _toolbar(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (_phase == _Phase.result) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Text(
        L.t('visualSearchDesc'),
        key: const Key('task'),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: text.bodySmall,
      ),
    );
  }
}

List<VsItem> _searchItems(int level, VsCfg cfg, VsTarget target, double side, Rng random) {
  final inner = math.max(vsItemSize, side - vsItemSize);
  return vsMakeBoard(
    count: cfg.count,
    targetShape: target.shape,
    targetColor: target.color,
    targetCount: cfg.targetCount,
    conjunction: cfg.conjunction,
    w: inner,
    h: inner,
    rnd: random,
    palette: vsPaletteFor(level),
    decoyCount: cfg.decoys,
  );
}

class VisualSearchSetupField extends StatelessWidget {
  const VisualSearchSetupField({super.key, required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final rng = createRng('visual-search-setup-$level');
    final cfg = vsLevelParams(level, 1);
    final target = vsPickTarget(cfg.conjunction, vsPaletteFor(level), rng);
    const side = 380.0;
    return Semantics(
      excludeSemantics: true,
      label: cfg.conjunction ? L.t('vsFindConj') : L.t('vsFindAll'),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: VsGlyph(
              shape: target.shape,
              color: target.color,
              size: 56,
              adaptive: true,
            ),
          ),
          _SearchSquare(
            side: side,
            items: _searchItems(level, cfg, target, side, rng),
            preview: true,
          ),
        ],
      ),
    );
  }
}

class _SearchSquare extends StatelessWidget {
  const _SearchSquare({
    required this.side,
    required this.items,
    required this.preview,
    this.wrong = false,
    this.onPick,
  });

  final double side;
  final List<VsItem> items;
  final bool preview;
  final bool wrong;
  final void Function(int)? onPick;

  @override
  Widget build(BuildContext context) {
    final pick = onPick;
    return Container(
      key: Key(preview ? 'vs-preview-square' : 'board'),
      width: side,
      height: side,
      decoration: BoxDecoration(
        color: _searchPaper(context),
        border: Border.all(
          color: wrong
              ? _auroraOr(context, GameColors.of(context).wrong, const Color(0xFFF43F5E))
              : Theme.of(context).colorScheme.outlineVariant,
          width: 2,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Stack(
        children: [
          for (var i = 0; i < items.length; i++)
            Positioned(
              left: items[i].x - vsItemSize / 2,
              top: items[i].y - vsItemSize / 2,
              child: _ItemView(
                key: Key(preview ? 'vs-preview-item-$i' : 'item$i'),
                item: items[i],
                onTap: pick == null ? null : () => pick(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _ItemView extends StatelessWidget {
  const _ItemView({super.key, required this.item, this.onTap});

  final VsItem item;
  final VoidCallback? onTap;

  /// Подпись читает ТОЛЬКО ТО, ЧТО НАРИСОВАНО: форму, цвет, метку приманки и
  /// отметку «найдено». Ни цель, ни ответ в неё не попадают — иначе экранный
  /// диктор (и проба) знали бы больше, чем видит игрок.
  String get _label {
    final shape = switch (item.shape) {
      VsShape.t => 'T',
      VsShape.l => 'L',
      VsShape.i => 'I',
      VsShape.plus => 'plus',
    };
    final marks = [
      shape,
      item.color,
      if (item.decoy) 'dot',
      if (item.found) 'found',
    ];
    return marks.join(' ');
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _label,
      button: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: vsItemSize,
          height: vsItemSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: item.found ? _auroraOr(context, GameColors.of(context).highlight.withValues(alpha: 0.4), const Color(0x6622C55E)) : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: item.rot * math.pi / 180,
                child: VsGlyph(shape: item.shape, color: item.color, size: 26, adaptive: true),
              ),
              if (item.decoy)
                // Точка в середине — единственное отличие приманки от цели. Своя, а
                // не цветом: цвет с восьмого уровня уже несёт смысл.
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _searchInk(context, item.color),
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _color(String hex) =>
    Color(int.parse(hex.substring(1), radix: 16) | 0xFF000000);

Color _searchPaper(BuildContext context) {
  final theme = GameShell.auroraFrameOf(context) ?? Theme.of(context);
  return theme.brightness == Brightness.light
      ? theme.colorScheme.surface
      : GameColors.of(context).stimulusField;
}

Color _searchInk(BuildContext context, String token) {
  final source = token.isEmpty ? vsNeutral : token;
  final color = _color(source);
  final theme = GameShell.auroraFrameOf(context) ?? Theme.of(context);
  if (theme.brightness == Brightness.dark) return color;
  final ink = theme.colorScheme.onSurface;
  if (source == vsNeutral) return ink;
  // Keep hue distinctions, including the closely spaced hard-level palette.
  return Color.lerp(color, ink, .50)!;
}

/// Фигура рисуется теми же черточками, что в вебе: стебель плюс перекладина на
/// своём месте. T, plus и I держат стебель по центру, L — слева.
/// Фигура зрительного поиска. Геометрия — ДОЛЯМИ размера: на 26 точках (доска игры) это
/// те же 11/5/3 точки, что были; крупнее (разбор, окна раннера «Поиска») — не съезжает.
class VsGlyph extends StatelessWidget {
  const VsGlyph({
    super.key,
    required this.shape,
    required this.color,
    required this.size,
    this.adaptive = false,
  });

  final VsShape shape;
  final String color;
  final double size;
  final bool adaptive;

  @override
  Widget build(BuildContext context) {
    final paint = adaptive ? _searchInk(context, color) : _color(color.isEmpty ? vsNeutral : color);
    final u = size / 26;
    final sw = 3.0 * u;
    final centerStem =
        shape == VsShape.t || shape == VsShape.plus || shape == VsShape.i;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            bottom: 0,
            left: (centerStem ? 11 : 5) * u,
            width: sw,
            child: ColoredBox(color: paint),
          ),
          if (shape == VsShape.t)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: sw,
              child: ColoredBox(color: paint),
            ),
          if (shape == VsShape.plus)
            Positioned(
              top: 11 * u,
              left: 0,
              right: 0,
              height: sw,
              child: ColoredBox(color: paint),
            ),
          if (shape == VsShape.l)
            Positioned(
              bottom: 0,
              left: 5 * u,
              right: 0,
              height: sw,
              child: ColoredBox(color: paint),
            ),
        ],
      ),
    );
  }
}

/// «Аврора» — роль `GameColors`, Classic — прежний цвет игры: Classic до ворот Г3/Г4 не меняется
/// (`flutter/DESIGN_SYSTEM.md`, правило 6). Там, где classic-значение роли совпадает с прежним цветом,
/// роль стоит напрямую.
Color _auroraOr(BuildContext context, Color role, Color classic) =>
    Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora ? role : classic;

bool _aurora(BuildContext context) =>
    Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora;
