import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/boss_round.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/preset_cap.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import 'model.dart';

/// «Найди отличия» на общем каркасе: две почти одинаковые сцены, три раунда.
///
/// 🔴 НАЖАТИЕ ЛОВИТ СЦЕНА, А НЕ ФИГУРА. Раньше обработчик висел на самой фигуре,
/// и в мелкий треугольник было почти не попасть. Теперь ищется ближайший объект,
/// промах прощается до края плюс 16 точек.
class FindDifferencesScreen extends StatefulWidget {
  const FindDifferencesScreen({super.key, required this.state, this.rnd, this.trailRounds});

  final SharedState state;
  final int? trailRounds;

  /// Только для проб: делает раздачу повторяемой.
  final Rng? rnd;

  @override
  State<FindDifferencesScreen> createState() => _FindDifferencesScreenState();
}

enum _Phase { setup, playing, settling, result }

/// Значки вместо тематических спрайтов веба: силуэты РАЗНЫЕ, иначе отличие
/// «по зверю» превращается в угадывание — та же причина, по которой в SDMT
/// огонь заменили на месяц.
const List<IconData> findDifferenceSprites = [
  Icons.pets, Icons.cruelty_free, Icons.flutter_dash, Icons.bug_report,
  Icons.egg, Icons.set_meal, Icons.emoji_nature, Icons.catching_pokemon,
  Icons.spa, Icons.park, Icons.savings, Icons.rocket_launch,
];

const _mapSprites = [
  Icons.park, Icons.home, Icons.water_drop, Icons.hiking,
  Icons.local_florist, Icons.landscape, Icons.terrain, Icons.local_cafe,
  Icons.pedal_bike, Icons.cabin, Icons.sailing, Icons.forest,
];

class _FindDifferencesScreenState extends State<FindDifferencesScreen>
    with WidgetsBindingObserver, AuthoredAttempt<FindDifferencesScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  late Rng _rng;
  late FdParams _params;

  List<Shape> _left = const [];
  List<Shape> _right = const [];
  List<int> _diffIdx = const [];
  final Set<int> _found = {};
  int _round = 1;

  /// Раундов в этой партии: три и, с 34-го, лишние (`fdDrawExtraRounds`).
  int _rounds = roundsPerLevel;
  int _roundsWon = 0;
  double _left_ = 0;
  int _elapsedMs = 0;
  bool _won = false;
  bool _countedWin = false;
  int _attempt = 0;

  /// Сыгранный уровень — для итога: после победы лестница уже на следующем.
  int _levelPlayed = 1;

  /// Итог боя с боссом после этой партии; `null` — боя не было (веб: `bossWon`).
  bool? _boss;
  bool _ready = false;
  _Phase _phase = _Phase.setup;
  GameTimer? _tick;
  GameTimer? _betweenRounds;
  SceneSize _scene = const SceneSize(320, 240);
  Map<String, Object?>? _restoring;
  bool _ending = false;
  String get _authorId => GamePreset.str('trailTask');
  ({int level, List<Shape> left, List<Shape> right})? _setupScenes;

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _rng = widget.rnd ?? math.Random().nextDouble;
    _ladder = LevelLadder(gameId: 'find_differences', store: SharedLevelStore(widget.state), maxLevel: 999);
    _boot();
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    _tick?.cancel();
    _betweenRounds?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      if (!showPersonalGameHome(true)) _begin(restore: true);
      _ready = true;
    });
  }

  void _begin({bool restore = false}) {
    _attempt += 1;
    _ladder.startIndependentAttempt();
    _answerFeedback.clear();
    _tick?.cancel();
    _betweenRounds?.cancel();
    _levelPlayed = _ladder.level;
    _ending = false;
    if (hasAuthoredAttempt) _rng = createRng(_authorId);
    _params = levelParams(_ladder.level);
    // Шаг зарядки задаёт число отличий сам (`?diffCount=`, профиль «Дети» шлёт 2–3) — но не выше
    // освоенного больше чем на одно: веб `find-differences.tsx:401`, `capPresetByLevel`. Без этого
    // натив молча играл число отличий уровня (сторож каркаса 44f7e4e0, задача 50139f1d).
    if (GamePreset.isPreset) {
      final want = GamePreset.num('diffCount', _params.diffCount);
      _params = _params.withDiffCount(capPresetByLevel(want: want, atLevel: _params.diffCount));
    }
    // С 34-го раундов в среднем больше (ось без предела, model.dart). Шаг зарядки — прежние три:
    // пресет лестницу не двигает, а бюджет шага рассчитан на них.
    _rounds = _params.rounds + (GamePreset.isPreset ? 0 : fdDrawExtraRounds(_ladder.level, _rng));
    final trailRounds = widget.trailRounds;
    if (GamePreset.isTransit && trailRounds != null) {
      _rounds = trailRounds;
    }
    _round = 1;
    _roundsWon = 0;
    _won = false;
    _countedWin = false;
    _boss = null;
    _phase = _Phase.playing;
    // ⚠️ РАЗДАЧА ЖДЁТ РАЗМЕРА ПОЛЯ. Раньше сцена раздавалась дважды: сперва на
    // размере по умолчанию, потом на настоящем, — и зерно тратилось вхолостую,
    // из-за чего партия у экрана и у пробы расходилась. Поймано пробой.
    _left = const [];
    _right = const [];
    _diffIdx = const [];
    _found.clear();
    _restoring = restore ? savedAuthoredAttempt : null;
  }

  void _restart({bool play = false, int? level}) {
    setState(() {
      if (level != null) _ladder.selectForSetup(level);
      LessonUsed.reset();
      if (play || GamePreset.isWarmup || GamePreset.isTransit) {
        _begin();
      } else {
        _attempt += 1;
        _tick?.cancel();
        _betweenRounds?.cancel();
        _answerFeedback.clear();
        _phase = _Phase.setup;
      }
    });
  }

  void _next() {
    final newlyUnlocked = _countedWin && _ladder.lastUnlock?.from == _levelPlayed;
    final target = newlyUnlocked ? _ladder.level : _levelPlayed;
    _restart(
      play: !LevelRules.cardDue(widget.state, 'find_differences', target),
      level: newlyUnlocked ? null : target,
    );
  }

  void _deal() {
    _tick?.cancel();
    _found.clear();
    final saved = _restoring;
    _restoring = null;
    final round = saved?['round'], wins = saved?['wins'];
    final elapsed = saved?['elapsed'], found = saved?['found'];
    final valid = round is int && round >= 1 && round <= _rounds &&
        wins is int && wins >= 0 && wins <= round &&
        elapsed is int && elapsed >= 0 && elapsed <= _params.roundTimeSec * 1000 &&
        found is List && found.every((i) => i is int);
    if (valid) {
      _round = round;
      _roundsWon = wins;
    }
    // Сцена считается от РАЗМЕРА, который дал каркас: он приходит числом, и
    // объекты обязаны лечь внутрь него, а не «примерно».
    final logical = hasAuthoredAttempt ? const SceneSize(320, 240) : _scene;
    final rng = hasAuthoredAttempt ? createRng('$_authorId/scene/$_round') : _rng;
    final map = _practiceMapId;
    final pair = map == null ? null : fdPracticeMap(map, logical);
    final scene = pair?.left ??
        generateScene(logical.width, logical.height, _params.objectCount, _params.spriteAlphabet, rng);
    final alt = pair?.right ??
        withDifference(scene, _params.diffCount, _params.spriteAlphabet, rng, subtlety: _params.subtlety);
    _left = hasAuthoredAttempt ? _resize(scene, logical, _scene) : scene;
    _right = hasAuthoredAttempt ? _resize(alt.shapes, logical, _scene) : alt.shapes;
    _diffIdx = alt.diffIdx;
    _elapsedMs = valid ? elapsed : 0;
    if (valid) _found.addAll(found.cast<int>().where(_diffIdx.contains));
    _left_ = math.max(0, _params.roundTimeSec - _elapsedMs / 1000);
    if (valid && saved?['settling'] == true) {
      _phase = _Phase.settling;
      final ms = saved?['gap'];
      _scheduleEnd(ms is int ? ms.clamp(0, 700) : 700);
      return;
    }
    // 🔴 ТИХИЙ ШАГ (вечер и ночь) — БЕЗ ТАЙМЕРА ВОВСЕ, как в вебе
    // (`find-differences.tsx`: `if (isCalm) { setTimeLeft(0); return; }`).
    // Не «много секунд», а НЕТ ограничения: тикающая цифра торопит всё равно,
    // а слот задуман как успокоение перед сном (отчёт «нельзя таймер», 18.08).
    if (GamePreset.isCalm) return;
    _tick = gameInterval(const Duration(milliseconds: 100), () {
      if (!mounted || _phase != _Phase.playing) return;
      _elapsedMs += 100;
      setState(() => _left_ = math.max(0, _params.roundTimeSec - _elapsedMs / 1000));
      if (_left_ <= 0) _endRound(false);
    });
  }

  List<Shape> _resize(List<Shape> shapes, SceneSize from, SceneSize to) {
    final x = to.width / from.width, y = to.height / from.height;
    return [
      for (final shape in shapes)
        Shape(sprite: shape.sprite, x: shape.x * x, y: shape.y * y,
            size: shape.size * math.min(x, y), rot: shape.rot),
    ];
  }

  @override
  Map<String, Object?>? authoredSnapshot() => !_ready || _left.isEmpty || _ending ||
      (_phase != _Phase.playing && _phase != _Phase.settling) ? null : {
    'round': _round, 'wins': _roundsWon, 'elapsed': _elapsedMs,
    'found': _found.toList(), 'settling': _phase == _Phase.settling,
    'gap': ?_betweenRounds?.remainingMs,
  };

  int? get _practiceMapId =>
      !hasAuthoredAttempt && !GamePreset.isTransit && !GamePreset.isWarmup &&
      !GamePreset.autostart
      ? fdPracticeMapId(_levelPlayed, _round)
      : null;

  void _tap(double x, double y) {
    if (_phase != _Phase.playing) return;
    final idx = _practiceMapId == null
        ? hitTest(_right, x, y)
        : hitPracticeMap(_right, x, y);
    if (idx == null || _found.contains(idx)) return;
    if (!_diffIdx.contains(idx)) {
      unawaited(_answerFeedback.show('answer', null, right: false));
      return;
    }
    setState(() => _found.add(idx));
    unawaited(_answerFeedback.show('answer', 'answer'));
    if (_found.length == _diffIdx.length) _endRound(true);
    saveAuthoredAttempt();
  }

  void _endRound(bool cleared) {
    if (_phase != _Phase.playing) return;
    setState(() => _phase = _Phase.settling);
    if (!cleared) unawaited(_answerFeedback.show('answer', null, right: false));   // время вышло
    _tick?.cancel();
    if (cleared) _roundsWon += 1;
    _betweenRounds?.cancel();
    _scheduleEnd(700);
    saveAuthoredAttempt();
  }

  void _scheduleEnd(int delayMs) {
    final attempt = _attempt;
    _betweenRounds = gameTimeout(Duration(milliseconds: delayMs), () async {
      if (!mounted || attempt != _attempt) return;
      if (_round >= _rounds) {
        _ending = true;
        // Уровень берётся, только если закрыты ВСЕ раунды: недобор — не проход.
        final passed = _roundsWon >= _rounds;
        // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «сложи подсвеченные».
        bool? boss;
        var counted = false;
        if (passed) {
          final outcome = await BossRound.countedWinThenBoss(context, _ladder,
              type: BossType.counting, color: const Color(0xFF34E89E));
          counted = outcome.counted;
          boss = outcome.boss;
        } else {
          await _ladder.fail();
        }
        if (!mounted || attempt != _attempt) return;
        clearAuthoredAttempt();
        setState(() {
          _won = passed;
          _countedWin = counted;
          _boss = boss;
          _phase = _Phase.result;
        });
        return;
      }
      setState(() {
        _phase = _Phase.playing;
        _round += 1;
        _deal();
      });
      saveAuthoredAttempt();
    });
  }

  /// РАЗБОР — ДВЕ СЦЕНЫ ТЕМ ЖЕ ВИДЖЕТОМ, ЧТО В ПАРТИИ, И ОТЛИЧИЕ ОБВЕДЕНО.
  ///
  /// Сцены раздаёт тот же генератор (первый уровень, своё зерно разбора), а
  /// «найденным» помечено ровно то, что генератор изменил. Нарисовать пример
  /// «похоже» нельзя: трудность игры — в размере, повороте и сходстве зверей, и
  /// придуманная картинка учила бы не той игре.
  List<DemoTrial> _demoTrials() {
    final p = levelParams(1);
    final rng = createRng('lesson');
    const size = SceneSize(150, 112);
    final scene = generateScene(size.width, size.height, p.objectCount, p.spriteAlphabet, rng);
    final alt = withDifference(scene, p.diffCount, p.spriteAlphabet, rng);
    final diff = alt.diffIdx.toSet();
    return [
      DemoTrial(
        text: '',
        rule: L.t('findDiffDesc'),
        art: Row(mainAxisSize: MainAxisSize.min, children: [
          _Scene(shapes: scene, size: size, found: const {}),
          const SizedBox(width: 8),
          _Scene(shapes: alt.shapes, size: size, found: diff),
        ]),
      ),
    ];
  }

  void _openLesson() =>
      openDemoLesson(context, title: L.t('findDiff'), trials: _demoTrials());

  Widget _setupField(FdParams params) {
    final level = _ladder.level;
    const size = SceneSize(320, 240);
    var preview = _setupScenes;
    if (preview == null || preview.level != level) {
      // Separate sample: studying it neither reveals the timed round nor
      // consumes its first deal from the real RNG.
      final rng = createRng('setup-field-$level');
      final left = generateScene(
        size.width, size.height, params.objectCount, params.spriteAlphabet, rng,
      );
      final right = withDifference(
        left, params.diffCount, params.spriteAlphabet, rng,
        subtlety: params.subtlety,
      ).shapes;
      preview = _setupScenes = (level: level, left: left, right: right);
    }
    return Padding(
      key: const Key('fd-setup-scenes'),
      padding: const EdgeInsets.all(6),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Scene(shapes: preview.left, size: size, found: const {}),
            const SizedBox(width: 8),
            _Scene(shapes: preview.right, size: size, found: const {}),
          ],
        ),
      ),
    );
  }

  Widget _setup() {
    final p = levelParams(_ladder.level);
    return GameShell(
      title: L.t('findDiff'),
      allowPause: false,
      onLesson: _openLesson,
      startAction: GameStartAction(onTap: () => setState(_begin)),
      levelRule: LevelRuleSpot(
        gameId: 'find_differences', level: _ladder.level, state: widget.state, calm: true,
      ),
      field: (context, h) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          GameSetupLead.ranked(
            slug: 'find-differences',
            icon: Icons.compare_outlined,
            ladder: _ladder,
            preview: _setupField(p),
            previewHeight: 168,
            onPick: (level) => setState(() => _ladder.selectForSetup(level)),
          ),
          Text(L.t('findDiffDesc'), style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Text('${L.t('time')}: ${p.roundTimeSec} ${L.t('secShort')}'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_phase == _Phase.setup) return _setup();
    final inPlay = _phase != _Phase.result;
    return GameShell(
      title: L.t('findDiff'),
      allowPause: inPlay || GamePreset.isWarmup,
      onLesson: _openLesson,
      playLevel: (level) async => _restart(level: level),
      hud: inPlay ? [
        HudItem(label: L.t('level'), value: '$_levelPlayed', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        HudItem(label: L.t('round'), value: '$_round/$_rounds', icon: Icons.repeat),
        HudItem(
          label: L.t('label_found'),
          value: '${_found.length}/${_diffIdx.length}',
          icon: Icons.search,
          priority: HudPriority.essential,
          widthSample: '${_diffIdx.length}/${_diffIdx.length}',
        ),
        // В тихом шаге показателя времени нет: считать нечего, и цифра торопила бы.
        if (!GamePreset.isCalm)
          HudItem(label: L.t('time'), value: '${_left_.ceil()}', icon: Icons.timer_outlined),
      ] : const [],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: LayoutBuilder(builder: (context, c) {
        // Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход — сразу новая партия (после
        // победы лестница уже на следующем уровне).
        if (_phase == _Phase.result) {
          return SizedBox(
            height: h,
            child: LevelResult.rankedRound(
              passed: _won,
              countedWin: _countedWin,
              playedLevel: _levelPlayed,
              ladder: _ladder,
              score: '${L.t('round')} $_roundsWon/$_rounds',
              details: BossOutcomeLine(_boss),
              next: _next,
              settings: () => _restart(),
            ),
          );
        }
        final s = sceneSize(c.maxWidth, h);
        final map = _practiceMapId;
        if ((hasAuthoredAttempt || map != null) && _left.isNotEmpty &&
            (s.width != _scene.width || s.height != _scene.height)) {
          final pair = map == null ? null : fdPracticeMap(map, s);
          _left = pair?.left ?? _resize(_left, _scene, s);
          _right = pair?.right.shapes ?? _resize(_right, _scene, s);
        }
        // Размер сцены нужен первой раздаче, не предпросмотру.
        _scene = s;
        if (_left.isEmpty) {
          final attempt = _attempt;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && attempt == _attempt && _phase == _Phase.playing && _left.isEmpty) {
              setState(_deal);
            }
          });
          return const SizedBox.shrink();
        }
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // ⚠️ ВЫСОТА ПОДСКАЗКИ ЗАФИКСИРОВАНА, И ЭТО ЧАСТЬ БЮДЖЕТА. Бюджет сцены
            // считает `sceneSize` из чисел «подсказка 16 + зазоры», и если строка
            // окажется выше своих шестнадцати, колонка переполнится — ровно это
            // поймала проба раскладки (8 точек).
            SizedBox(
              height: 16,
              child: Text(
                L.t('findDiffDesc'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 12),
            _Scene(
              key: const Key('сцена-лево'), shapes: _left, size: s,
              found: map == null ? const {} : _found, mapMarkers: map != null,
              onTap: map != null && _phase == _Phase.playing ? _tap : null,
            ),
            const SizedBox(height: 18),
            _Scene(key: const Key('сцена-право'), shapes: _right, size: s, found: _found,
                mapMarkers: map != null,
                onTap: _phase == _Phase.playing ? _tap : null),
          ]),
        );
      }),
        ),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: () => _restart()),
      ],
    );
  }
}

/// Одна сцена. Нажатие ловит контейнер по координате — см. `hitTest`.
class _Scene extends StatelessWidget {
  const _Scene({super.key, required this.shapes, required this.size, required this.found, this.onTap,
    this.mapMarkers = false});

  final List<Shape> shapes;
  final SceneSize size;
  final Set<int> found;
  final void Function(double, double)? onTap;
  final bool mapMarkers;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final roles = GameColors.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: onTap == null ? null : (d) => onTap!(d.localPosition.dx, d.localPosition.dy),
      child: Container(
        width: size.width,
        height: size.height,
        decoration: BoxDecoration(
          color: mapMarkers ? roles.stimulusField : scheme.surfaceContainerHighest,
          border: Border.all(color: scheme.outlineVariant, width: 2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Stack(children: [
          for (var i = 0; i < shapes.length; i += 1)
            // Ключа у объекта нет намеренно: пробы нажимают ПО КООРДИНАТЕ, как
            // палец, а ключ с интерполяцией ещё и считался бы зашитым текстом.
            Positioned(
              left: shapes[i].x - shapes[i].size / 2 - (mapMarkers ? 2 : 0),
              top: shapes[i].y - shapes[i].size / 2 - (mapMarkers ? 2 : 0),
              child: Transform.rotate(
                angle: shapes[i].rot * math.pi / 180,
                child: Container(
                  width: shapes[i].size,
                  height: shapes[i].size,
                  decoration: mapMarkers
                      ? BoxDecoration(
                          shape: BoxShape.circle,
                          color: roles.cellAlt,
                          border: Border.all(
                            color: found.contains(i) ? roles.highlight : roles.boardLineStrong,
                            width: found.contains(i) ? 3 : 1,
                          ),
                        )
                      : found.contains(i)
                      ? BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: _auroraOr(context, GameColors.of(context).highlight, const Color(0xFF22C55E)), width: 3),
                        )
                      : null,
                  child: Icon(
                    (mapMarkers ? _mapSprites : findDifferenceSprites)[shapes[i].sprite % spriteCount],
                    size: shapes[i].size * 0.8,
                    color: scheme.primary,
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// «Аврора» — роль `GameColors`, Classic — прежний цвет игры: Classic до ворот Г3/Г4 не меняется
/// (`flutter/DESIGN_SYSTEM.md`, правило 6). Там, где classic-значение роли совпадает с прежним цветом,
/// роль стоит напрямую.
Color _auroraOr(BuildContext context, Color role, Color classic) =>
    Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora ? role : classic;
