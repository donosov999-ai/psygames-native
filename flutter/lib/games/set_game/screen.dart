import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/boss_round.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_time_strip.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/puzzle_solution_preview.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import 'model.dart';

/// SET на общем каркасе: двенадцать карт, найти тройку, где каждый признак либо
/// одинаков у всех трёх, либо различен.
///
/// 🔴 РАСКЛАД ВСЕГДА РЕШАЕМ. Стол пересобирается, пока в нём нет ни одного сета:
/// искать то, чего нет, — не задача, а наказание. Свойство держит проба.
///
/// 🔴 ПОДПИСИ — ИЗ ОБЩЕГО СЛОВАРЯ (`L.t`), не зашиты. Правило приехало с main
/// гейтом «зашитого текста не становится больше»: в приложении двенадцать языков.
class SetGameScreen extends StatefulWidget {
  const SetGameScreen({super.key, required this.state, this.rnd});

  final SharedState state;

  /// Только для проб: делает раздачу повторяемой.
  final Rng? rnd;

  @override
  State<SetGameScreen> createState() => _SetGameScreenState();
}

enum _Phase { setup, playing, review, result }

class _SetGameScreenState extends State<SetGameScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  late Rng _rng;
  late SetParams _params;

  List<SetCard> _board = const [];
  final List<int> _picked = [];
  int _round = 1;
  int _hits = 0;
  int _errors = 0;
  bool? _right;
  int _leftMs = 0;
  bool _won = false;
  bool _countedWin = false;
  int _attempt = 0;

  /// Сыгранный уровень — для итога (после победы лестница уже на следующем).
  int _levelPlayed = 1;

  /// Итог боя с боссом после этой партии; `null` — боя не было (веб: `bossWon`).
  bool? _boss;
  bool _ready = false;
  _Phase _phase = _Phase.setup;
  GameTimer? _tick;
  GameTimer? _betweenRounds;

  @override
  void initState() {
    super.initState();
    _rng = widget.rnd ?? math.Random().nextDouble;
    _ladder = LevelLadder(gameId: 'set_game', store: SharedLevelStore(widget.state), maxLevel: 999);
    _boot();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _betweenRounds?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      if (!showPersonalGameHome(true)) _begin();
      _ready = true;
    });
  }

  void _begin() {
    _attempt += 1;
    _answerFeedback.clear();
    _ladder.startIndependentAttempt();
    _tick?.cancel();
    _betweenRounds?.cancel();
    // 🔴 ШАГ ЗАРЯДКИ — СВОЁ ЧИСЛО РАСКЛАДОВ И БЕЗ ЛИМИТА ВРЕМЕНИ, как в вебе
    // (`set-game.tsx`: `isPreset ? { trials, timeLimit: 0 } : levelParams(...)`).
    // Разминка не должна давить часами; число раскладов задаёт шаг (по
    // умолчанию 6), а не ступень лестницы. Лестница при пресете и так не
    // двигается — это держит каркас (LevelLadder).
    _params = GamePreset.isPreset
        ? SetParams(trials: math.max(1, GamePreset.num('trials', 6)), timeLimit: 0)
        : levelParams(_ladder.level);
    _round = 1;
    _hits = 0;
    _errors = 0;
    _won = false;
    _countedWin = false;
    _boss = null;
    _levelPlayed = _ladder.level;
    _phase = _Phase.playing;
    _deal();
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
        _board = const [];
        _phase = _Phase.setup;
      }
    });
  }

  void _nextLevel() {
    final newlyUnlocked = _countedWin && _ladder.lastUnlock?.from == _levelPlayed;
    final target = newlyUnlocked ? _ladder.level : _levelPlayed;
    _restart(
      play: !LevelRules.cardDue(widget.state, 'set_game', target),
      level: newlyUnlocked ? null : target,
    );
  }

  void _deal() {
    _tick?.cancel();
    _picked.clear();
    _right = null;
    _board = buildBoard(_rng);
    _leftMs = (_params.timeLimit * 1000).round();
    if (_params.timeLimit <= 0) return;
    // Давление временем с одиннадцатого уровня: просрочка засчитывается ошибкой.
    _tick = gameInterval(const Duration(milliseconds: 100), () {
      if (!mounted || _phase != _Phase.playing || _right != null) return;
      setState(() => _leftMs = math.max(0, _leftMs - 100));
      if (_leftMs <= 0) _judge(late: true);
    });
  }

  void _tap(int index) {
    if (_phase != _Phase.playing || _right != null || isGameHeld()) return;
    setState(() {
      if (_picked.contains(index)) {
        _picked.remove(index);
      } else if (_picked.length < 3) {
        _picked.add(index);
      }
    });
    if (_picked.length == 3) _judge();
  }

  void _judge({bool late = false}) {
    _tick?.cancel();
    final ok = !late && isSet(_board[_picked[0]], _board[_picked[1]], _board[_picked[2]]);
    unawaited(_answerFeedback.show('answer', ok ? 'answer' : null, right: ok));
    setState(() {
      _right = ok;
      if (ok) {
        _hits += 1;
      } else {
        _errors += 1;
      }
    });
    final attempt = _attempt;
    _betweenRounds?.cancel();
    _betweenRounds = gameTimeout(const Duration(milliseconds: 700), () async {
      if (!mounted || attempt != _attempt || _phase != _Phase.playing) return;
      if (_round >= _params.trials) {
        final passed = _errors <= setErrorsAllowed;
        // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «какой цифры не хватает».
        bool? boss;
        var counted = false;
        if (passed) {
          final outcome = await BossRound.countedWinThenBoss(
            context, _ladder,
            type: BossType.lightning, color: const Color(0xFF43CEA2),
            win: () => _ladder.win(stars: LevelLadder.starsForErrors(_errors)),
          );
          counted = outcome.counted;
          boss = outcome.boss;
        } else {
          await _ladder.fail();
        }
        if (!mounted || attempt != _attempt) return;
        setState(() {
          _won = passed;
          _countedWin = counted;
          _boss = boss;
          _phase = _Phase.result;
        });
        return;
      }
      setState(() {
        _round += 1;
        _deal();
      });
    });
  }

  /// Показать сет для разбора, не засчитывая ответ и не продолжая серию.
  void _showSolution() {
    final found = findAnySet(_board);
    if (found == null || _phase != _Phase.playing || _right != null) return;
    _tick?.cancel();
    _betweenRounds?.cancel();
    _ladder.showSolutionForReview();
    setState(() {
      _phase = _Phase.review;
      _picked
        ..clear()
        ..addAll(found);
    });
  }

  /// РАЗБОР — НАСТОЯЩИЙ СЕТ С НАСТОЯЩЕЙ ДОСКИ, НАРИСОВАННЫЙ ТЕМ ЖЕ ХУДОЖНИКОМ.
  ///
  /// Тройка берётся у того же генератора и находится тем же поиском, что
  /// проверяет партию (`findAnySet`), а карты рисует `_CardPainter` — цвета
  /// Окабэ–Ито и заливки те же, что на поле. Придуманная тройка могла бы
  /// случайно оказаться не сетом, и разбор научил бы ошибке.
  List<DemoTrial> _demoTrials() {
    final board = buildBoard(createRng('lesson'));
    final set = findAnySet(board) ?? const [0, 1, 2];
    return [
      DemoTrial(
        text: '',
        rule: L.t('setGameDesc'),
        art: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final i in set)
            Container(
              width: 64,
              height: 88,
              margin: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _auroraOr(context, GameColors.of(context).highlight, const Color(0xFF22C55E)), width: 2),
              ),
              child: CustomPaint(painter: _CardPainter(board[i])),
            ),
        ]),
      ),
    ];
  }

  void _openLesson() => openDemoLesson(context, title: L.t('setGame'), trials: _demoTrials());

  Widget _setup() {
    final level = _ladder.level;
    final p = levelParams(level);
    // Keep timed deals fair: the example uses the same table, not the live RNG.
    final example = buildBoard(createRng('setup-example-$level'));
    return GameShell(
      title: L.t('setGame'),
      allowPause: false,
      onLesson: _openLesson,
      startAction: GameStartAction(onTap: () => setState(_begin)),
      levelRule: LevelRuleSpot(
        gameId: 'set_game', level: _ladder.level, state: widget.state, calm: true,
      ),
      field: (context, h) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          GameSetupLead.ranked(
            slug: 'set-game', icon: Icons.style_outlined, ladder: _ladder,
            preview: LayoutBuilder(builder: (_, size) => _Table(
              board: example,
              picked: const [],
              right: null,
              height: size.maxHeight,
            )),
            onPick: (level) => setState(() => _ladder.selectForSetup(level)),
          ),
          if (!GamePreset.isPreset)
            OutlinedButton.icon(
              key: const Key('set-gentle-open'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const _SetGentleStart(),
                ),
              ),
              icon: const Icon(Icons.style_outlined),
              label: Text(_setGentleText('open')),
            ),
          Text(L.t('setGameDesc'), style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Text('${L.t('hud_trials')}: ${p.trials}'),
          if (p.timeLimit > 0)
            Text('${L.t('time')}: ${p.timeLimit.toStringAsFixed(p.timeLimit == p.timeLimit.round() ? 0 : 1)} ${L.t('secShort')}'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_phase == _Phase.setup) return _setup();
    final inPlay = _phase == _Phase.playing;
    return GameShell(
      title: L.t('setGame'),
      timeProgress: inPlay && _params.timeLimit > 0
          ? GameTimeProgress.fromRemaining(
              remainingMs: _leftMs,
              totalMs: (_params.timeLimit * 1000).round(),
            )
          : null,
      onLesson: inPlay ? _openLesson : null,
      allowPause: inPlay || GamePreset.isWarmup,
      playLevel: (level) async => _restart(level: level),
      hud: inPlay ? [
        HudItem(label: L.t('level'), value: '$_levelPlayed', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        HudItem(label: L.t('round'), value: '$_round/${_params.trials}', icon: Icons.repeat),
        HudItem(label: L.t('hud_correct'), value: '$_hits', icon: Icons.check_circle_outline),
        HudItem(label: L.t('hud_errors'), value: '$_errors/$setErrorsAllowed', icon: Icons.error_outline),
        if (_params.timeLimit > 0)
          HudItem(label: L.t('time'), value: '${(_leftMs / 1000).ceil()}', icon: Icons.timer_outlined),
      ] : const [],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _phase == _Phase.result
          ? SizedBox(height: h, child: _result())
          : _phase == _Phase.review
          ? SizedBox(
              height: h,
              child: PuzzleSolutionPreview(
                board: (height) => _Table(
                  board: _board,
                  picked: _picked,
                  right: null,
                  height: height,
                  onTap: _tap,
                ),
                onRetry: () => _restart(play: true, level: _levelPlayed),
              ),
            )
          : _Table(
              board: _board,
              picked: _picked,
              right: _right,
              height: h,
              onTap: _tap,
            ),
        ),
      auxRow: inPlay ? AuxBar(children: [
        AuxAction(
          icon: Icons.backspace_outlined,
          label: L.t('a11yErase'),
          onPressed: _phase != _Phase.playing || _picked.isEmpty || _right != null
              ? null
              : () => setState(_picked.clear),
        ),
        AuxAction(
          icon: Icons.lightbulb_outline,
          label: L.t('puzzleShowSolution'),
          onPressed: _phase == _Phase.playing && _right == null ? _showSolution : null,
        ),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: () => _restart(play: true)),
      ]) : null,
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: () => _restart(play: true)),
      ],
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
  Widget _result() => LevelResult.rankedRound(
        passed: _won,
        countedWin: _countedWin,
        playedLevel: _levelPlayed,
        ladder: _ladder,
        score: '${L.t('hud_correct')} $_hits · ${L.t('hud_errors')} $_errors',
        details: BossOutcomeLine(_boss),
        next: _nextLevel,
        settings: () => _restart(),
      );
}

String _setGentleText(String key) {
  const words = <String, List<String>>{
    'ru': [
      'Спокойное знакомство',
      'Здесь отличается только число фигур: одна, две и три. Вместе это тройка.',
      'Попробовать самому',
      'Найди три карты: каждый признак одинаков у всех или разный у всех.',
      'Попробуй другую тройку',
      'К обычной игре',
    ],
    'en': [
      'Gentle introduction',
      'Only the number of shapes differs: one, two and three form a set.',
      'Try it yourself',
      'Find three cards: each feature must be all the same or all different.',
      'Try another three cards',
      'Go to the game',
    ],
    'es': [
      'Introducción tranquila',
      'Solo cambia el número de figuras: una, dos y tres forman un trío.',
      'Pruébalo',
      'Busca tres cartas: cada atributo debe ser igual en todas o distinto en todas.',
      'Prueba otro trío',
      'Ir al juego',
    ],
    'de': [
      'Ruhiger Einstieg',
      'Nur die Anzahl ist verschieden: eins, zwei und drei bilden ein Set.',
      'Selbst versuchen',
      'Finde drei Karten: Jedes Merkmal ist überall gleich oder überall verschieden.',
      'Versuche drei andere Karten',
      'Zum Spiel',
    ],
    'fr': [
      'Découverte en douceur',
      'Seul le nombre de formes change : un, deux et trois forment un trio.',
      'Essayer',
      'Trouve trois cartes : chaque caractéristique est identique ou différente sur les trois.',
      'Essaie un autre trio',
      'Aller au jeu',
    ],
    'it': [
      'Introduzione graduale',
      'Cambia solo il numero di figure: una, due e tre formano un tris.',
      'Prova tu',
      'Trova tre carte: ogni caratteristica è uguale su tutte o diversa su tutte.',
      'Prova un altro tris',
      'Vai al gioco',
    ],
    'pt': [
      'Introdução tranquila',
      'Só muda a quantidade de figuras: uma, duas e três formam um trio.',
      'Tente você',
      'Encontre três cartas: cada característica é igual em todas ou diferente em todas.',
      'Tente outro trio',
      'Ir ao jogo',
    ],
    'ar': [
      'بداية هادئة',
      'يختلف عدد الأشكال فقط: واحد واثنان وثلاثة تشكل مجموعة.',
      'جرّب بنفسك',
      'اختر ثلاث بطاقات: كل صفة متطابقة في الجميع أو مختلفة في الجميع.',
      'جرّب ثلاث بطاقات أخرى',
      'إلى اللعبة',
    ],
    'hi': [
      'धीरे-धीरे शुरुआत',
      'केवल आकृतियों की संख्या अलग है: एक, दो और तीन मिलकर एक सेट बनाते हैं।',
      'खुद कोशिश करें',
      'तीन कार्ड खोजें: हर गुण सभी में समान या सभी में अलग हो।',
      'दूसरे तीन कार्ड चुनें',
      'खेल पर जाएँ',
    ],
    'ja': [
      'ゆっくり始める',
      '違うのは図形の数だけ。1個、2個、3個でセットです。',
      '自分で試す',
      '3枚を選びます。各特徴がすべて同じか、すべて違えば正解です。',
      '別の3枚を試そう',
      'ゲームへ',
    ],
    'ko': [
      '차분하게 시작하기',
      '도형의 개수만 다릅니다. 하나, 둘, 셋은 한 세트입니다.',
      '직접 해 보기',
      '세 장을 찾으세요. 각 특징은 모두 같거나 모두 달라야 합니다.',
      '다른 세 장을 골라 보세요',
      '게임으로',
    ],
    'zh': [
      '轻松入门',
      '只有图形数量不同：一个、两个和三个组成一组。',
      '自己试试',
      '找出三张牌：每个特征必须全部相同或全部不同。',
      '再试试其他三张牌',
      '进入游戏',
    ],
  };
  final entries = words[L.locale.split(RegExp('[-_]')).first] ?? words['en']!;
  return entries[const {
    'open': 0,
    'example': 1,
    'try': 2,
    'rule': 3,
    'wrong': 4,
    'game': 5,
  }[key]!];
}

class _SetGentleStart extends StatefulWidget {
  const _SetGentleStart();
  @override
  State<_SetGentleStart> createState() => _SetGentleStartState();
}

class _SetGentleStartState extends State<_SetGentleStart> {
  static const _example = [
    SetCard(shape: 'circle', fill: 'solid', color: 'red', count: 1),
    SetCard(shape: 'circle', fill: 'solid', color: 'red', count: 2),
    SetCard(shape: 'circle', fill: 'solid', color: 'red', count: 3),
  ];
  static const _board = [
    SetCard(shape: 'circle', fill: 'solid', color: 'red', count: 1),
    SetCard(shape: 'square', fill: 'striped', color: 'green', count: 1),
    SetCard(shape: 'circle', fill: 'solid', color: 'red', count: 2),
    SetCard(shape: 'triangle', fill: 'open', color: 'purple', count: 2),
    SetCard(shape: 'circle', fill: 'solid', color: 'red', count: 3),
    SetCard(shape: 'square', fill: 'open', color: 'red', count: 3),
  ];
  bool _playing = false, _won = false, _wrong = false;
  final _picked = <int>[];

  void _tap(int index) {
    if (_won) return;
    setState(() {
      _wrong = false;
      if (_picked.contains(index)) {
        _picked.remove(index);
        return;
      }
      _picked.add(index);
      if (_picked.length == 3) {
        _won = isSet(
          _board[_picked[0]],
          _board[_picked[1]],
          _board[_picked[2]],
        );
        if (!_won) {
          _picked.clear();
          _wrong = true;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_setGentleText('open'))),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              _setGentleText(_playing ? 'rule' : 'example'),
              textAlign: TextAlign.center,
            ),
            if (_wrong)
              Text(_setGentleText('wrong'), key: const Key('set-gentle-wrong')),
            if (_won) Text(L.t('done'), key: const Key('set-gentle-done')),
            Expanded(
              child: LayoutBuilder(
                builder: (_, box) => _Table(
                  board: _playing ? _board : _example,
                  picked: _picked,
                  right: _won ? true : null,
                  height: box.maxHeight,
                  onTap: _playing ? _tap : null,
                ),
              ),
            ),
            if (!_playing || _won)
              FilledButton(
                key: const Key('set-gentle-next'),
                onPressed: _won
                    ? () => Navigator.of(context).pop()
                    : () => setState(() => _playing = true),
                child: Text(_setGentleText(_won ? 'game' : 'try')),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Стол: двенадцать карт в три колонки, размер — от высоты, которую дал каркас.
class _Table extends StatelessWidget {
  const _Table({
    required this.board,
    required this.picked,
    required this.right,
    required this.height,
    this.onTap,
  });

  final List<SetCard> board;
  final List<int> picked;
  final bool? right;
  final double height;
  final void Function(int)? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tap = onTap;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: LayoutBuilder(builder: (context, c) {
        final t = setTable(c.maxWidth, math.max(0, height - 16),
            count: board.length, compact: tap == null);
        return Center(
          child: SizedBox(
            key: tap == null ? const Key('set-setup-table') : const Key('стол'),
            width: t.card * t.columns + t.gap * (t.columns - 1),
            child: Wrap(
              spacing: t.gap,
              runSpacing: t.gap,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < board.length; i += 1)
                  GestureDetector(
                    key: tap == null ? Key('set-setup-card-$i') : Key('карта$i'),
                    onTap: tap == null ? null : () => tap(i),
                    child: Container(
                      width: t.card,
                      height: t.card * 1.5,
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: picked.contains(i)
                              ? (right == null
                                  ? scheme.primary
                                  : (right! ? GameColors.of(context).correct : _auroraOr(context, GameColors.of(context).wrong, const Color(0xFFF43F5E))))
                              : scheme.outlineVariant,
                          width: picked.contains(i) ? 3 : 1,
                        ),
                      ),
                      child: CustomPaint(painter: _CardPainter(board[i])),
                    ),
                  ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

/// Рисунок карты: столько значков, сколько велит число; форма, цвет и заливка —
/// три остальных признака. Цвета взяты из набора Окабэ–Ито, как в вебе: без них
/// сет не собрать, поэтому они обязаны различаться и при дальтонизме.
class _CardPainter extends CustomPainter {
  _CardPainter(this.card);
  final SetCard card;

  static const Map<String, Color> _colors = {
    'red': Color(0xFFD55E00),
    'green': Color(0xFF009E73),
    'purple': Color(0xFFCC79A7),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final color = _colors[card.color]!;
    final slot = size.height / (card.count + 1);
    final w = size.width * 0.52;
    final h = math.min(slot * 0.7, size.height * 0.2);
    for (var i = 0; i < card.count; i += 1) {
      final center = Offset(size.width / 2, slot * (i + 1));
      final rect = Rect.fromCenter(center: center, width: w, height: h);
      final path = Path();
      switch (card.shape) {
        case 'circle':
          path.addOval(rect);
        case 'square':
          path.addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(3)));
        default:
          path
            ..moveTo(rect.center.dx, rect.top)
            ..lineTo(rect.right, rect.bottom)
            ..lineTo(rect.left, rect.bottom)
            ..close();
      }
      final stroke = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      switch (card.fill) {
        case 'solid':
          canvas.drawPath(path, Paint()..color = color);
        case 'striped':
          canvas.save();
          canvas.clipPath(path);
          for (var y = rect.top; y < rect.bottom; y += 4) {
            canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y),
                Paint()..color = color..strokeWidth = 1.5);
          }
          canvas.restore();
          canvas.drawPath(path, stroke);
        default:
          canvas.drawPath(path, stroke);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CardPainter old) => old.card.id != card.id;
}

/// «Аврора» — роль `GameColors`, Classic — прежний цвет игры: Classic до ворот Г3/Г4 не меняется
/// (`flutter/DESIGN_SYSTEM.md`, правило 6). Там, где classic-значение роли совпадает с прежним цветом,
/// роль стоит напрямую.
Color _auroraOr(BuildContext context, Color role, Color classic) =>
    Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora ? role : classic;
