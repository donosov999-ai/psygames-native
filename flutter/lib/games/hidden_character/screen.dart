import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/trail/seeded_random.dart';
import 'model.dart';

/// ЭКРАН «КТО СПРЯТАЛСЯ?» — развилка «Головоломки», движок MindLab (решение Дениса
/// 30.09.2026: «добавляем нативно, дорабатываем потом»). Веб-двойника нет
/// (`NATIVE_ONLY_GAMES`). Сначала экран вёл раздел «Судоку» (развилка «Головоломки»,
/// задача 5c011a93); с 21.10 игра в развилке «Поиск глазами», владелец — раздел «Поиск»
/// (`OWNERSHIP_145.csv`, строка 43).
///
/// Спрашиваешь «шляпа?» — неподходящие гаснут сами. Когда уверен — выбираешь
/// персонажа и подтверждаешь. Счёт — вопросы против эталона (наименьшее число
/// вопросов в худшем случае), а не голая победа.
class HiddenCharacterScreen extends StatefulWidget {
  const HiddenCharacterScreen({super.key, required this.state, this.seed});

  final SharedState state;

  /// Зерно раздачи для проб; без него — случайная.
  final int? seed;

  @override
  State<HiddenCharacterScreen> createState() => _HiddenCharacterScreenState();
}

/// Вопрос о признаке — литералом, чтобы словарь собрал ключ из исходника.
String featureQuestion(Feature f) => switch (f) {
      Feature.hat => L.t('hcAskHat'),
      Feature.glasses => L.t('hcAskGlasses'),
      Feature.beard => L.t('hcAskBeard'),
      Feature.redShirt => L.t('hcAskRedShirt'),
      Feature.smile => L.t('hcAskSmile'),
      Feature.earring => L.t('hcAskEarring'),
    };

/// Подпись вопроса без знака вопроса: «¿Sombrero?» → «Sombrero», «Chapeau ?» → «Chapeau».
String _bare(String q) => q.replaceFirst(RegExp(r'^¿'), '').replaceFirst(RegExp(r'\s*[?？؟]$'), '').trim();

/// Первая буква строчной — для второй половины «A или b?» там, где существительные
/// пишутся со строчной (в шаблоне языка это `{b~}`; немецкий берёт `{b}` как есть).
String _lowerFirst(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

/// Текст вопроса: один признак — его вопрос, пара — шаблон «{a} или {b~}?» языка.
/// [second] — `null`, когда второй признак ещё не выбран: подпись «Шляпа или …?».
String eitherText(Feature a, Feature? second) {
  final b = second == null ? '…' : _bare(featureQuestion(second));
  return L.t('hcEither')
      .replaceAll('{a}', _bare(featureQuestion(a)))
      .replaceAll('{b~}', second == null ? b : _lowerFirst(b))
      .replaceAll('{b}', b);
}

String questionText(Question q) {
  final fs = questionFeatures(q);
  return fs.length == 1 ? featureQuestion(fs.single) : eitherText(fs[0], fs[1]);
}

class _HiddenCharacterScreenState extends State<HiddenCharacterScreen>
    with WidgetsBindingObserver, AuthoredAttempt<HiddenCharacterScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late final LevelLadder _ladder;
  late final math.Random _rnd;
  HiddenRound? _round;
  int _levelNo = 1;
  bool _ready = false;
  bool _countedWin = false;
  bool _settled = false;
  int? _chosen;
  int? _picked;
  String _note = '';

  /// Режим «или…»: первое нажатие выбирает признак, второе задаёт «A или B?».
  bool _orMode = false;
  Feature? _orFirst;
  int _started = 0;

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _rnd = math.Random(widget.seed);
    _ladder = LevelLadder(gameId: 'hidden_character', store: SharedLevelStore(widget.state));
    _boot();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _ready = true;
      if (!showPersonalGameHome(true)) _deal(restoreTrail: true);
    });
  }

  HiddenRound _board() {
    final task = authoredTaskId;
    return HiddenRound.deal(
      _levelNo,
      task == null ? _rnd : TrailSeededRandom(task),
    );
  }

  void _deal({bool restoreTrail = false}) {
    _ladder.startIndependentAttempt();
    _answerFeedback.clear();
    _levelNo = _ladder.level;
    _round = _board();
    _chosen = null;
    _picked = null;
    _orMode = false;
    _orFirst = null;
    _note = L.t('hcStart');
    _countedWin = false;
    _settled = false;
    _started = gameNow();
    if (restoreTrail && hasAuthoredAttempt) _restoreTrail();
    saveAuthoredAttempt();
  }

  @override
  Map<String, Object?>? authoredSnapshot() {
    final board = _round;
    if (board == null || _over) return null;
    return {
      'v': 1,
      'level': _levelNo,
      'questions': [for (final (question, _) in board.asked) question],
      'chosen': _chosen,
      'orMode': _orMode,
      'orFirst': _orFirst?.name,
      'elapsedMs': gameNow() - _started,
    };
  }

  void _restoreTrail() {
    final saved = savedAuthoredAttempt;
    if (saved?['v'] != 1 || saved?['level'] != _levelNo) return;
    final questions = saved?['questions'];
    final chosen = saved?['chosen'];
    final orMode = saved?['orMode'];
    final orName = saved?['orFirst'];
    final elapsed = saved?['elapsedMs'];
    final board = _round!;
    final orFirst = Feature.values.asNameMap()[orName];
    if (questions is! List || questions.length > board.questions.length ||
        questions.toSet().length != questions.length ||
        questions.any((q) => q is! int || !board.questions.contains(q)) ||
        (chosen != null && (chosen is! int || chosen < 0 || chosen >= board.suspects.length)) ||
        orMode is! bool ||
        (orMode && !board.withOr) ||
        (orName != null && (!orMode || !board.features.contains(orFirst))) ||
        elapsed is! int || elapsed < 0) {
      return;
    }
    for (final q in questions.cast<int>()) {
      final yes = board.askQuestion(q);
      _note = '${questionText(q)} — ${yes ? L.t('hcYes') : L.t('hcNo')}';
    }
    _chosen = board.remaining.contains(chosen) ? chosen as int? : null;
    _orMode = orMode;
    _orFirst = orFirst;
    _started -= elapsed;
  }

  bool get _over => _round?.won != null;

  void _ask(Feature f) {
    final r = _round;
    if (r == null || _over) return;
    if (!_orMode) {
      _askQuestion(askAbout(f));
      return;
    }
    final first = _orFirst;
    if (first == null || first == f) {
      setState(() => _orFirst = first == f ? null : f);   // выбрать или снять первый
      saveAuthoredAttempt();
      return;
    }
    _askQuestion(askEither(first, f));
  }

  void _askQuestion(Question q) {
    final r = _round;
    if (r == null || _over || r.wasAskedQuestion(q)) return;
    final yes = r.askQuestion(q);
    setState(() {
      _note = '${questionText(q)} — ${yes ? L.t('hcYes') : L.t('hcNo')}';
      _orMode = false;
      _orFirst = null;
      if (_chosen != null && !r.remaining.contains(_chosen)) _chosen = null;
    });
    saveAuthoredAttempt();
  }

  /// Можно ли ещё задать хоть одну пару с признаком [f].
  bool _pairOpen(HiddenRound r, Feature f) =>
      r.features.any((g) => g != f && !r.wasAskedQuestion(askEither(f, g)));

  /// Показывать ли кнопку признака сейчас.
  bool _showFeature(HiddenRound r, Feature f) {
    if (!_orMode) return !r.wasAsked(f);
    final first = _orFirst;
    if (first == null) return _pairOpen(r, f);
    return f == first || !r.wasAskedQuestion(askEither(first, f));
  }

  void _choose(int i) {
    final r = _round;
    if (r == null || _over || !r.remaining.contains(i)) return;
    final newlyChosen = _chosen == i ? null : i;
    setState(() => _chosen = newlyChosen);
    saveAuthoredAttempt();
    if (newlyChosen != null) _confirm();
  }

  Future<void> _confirm() async {
    final r = _round;
    final i = _chosen;
    if (r == null || i == null || _over) return;
    final candidates = r.remaining.length;
    final won = r.pick(i);
    clearAuthoredAttempt();
    unawaited(_answerFeedback.show('answer', won ? 'answer' : null, right: won));
    setState(() {
      _picked = i;
      _note = won ? L.t('hcRight') : L.t('hcWrong');
    });
    final details = <String, Object?>{
      'won': won,
      'questions_used': r.asked.length,
      'optimal_questions': r.optimal,
      'extra_questions': r.extraQuestions,
      // Навык — ошибочные выборы (вопрос ухудшил гарантию), а не число вопросов.
      'mistakes': r.mistakes,
      'traps': (r.traps * 100).round() / 100,
      'candidates_at_pick': candidates,
      'suspects': r.suspects.length,
      'features': r.features.length,
      'or_questions': r.withOr,
    };
    final seconds = (gameNow() - _started) ~/ 1000;
    var counted = false;
    if (won) {
      counted = await _ladder.win(
        errors: r.mistakes,
        timeSeconds: seconds,
        details: details,
        stars: _earnedStars(r),
      );
    } else {
      await _ladder.fail(errors: r.mistakes + 1, timeSeconds: seconds, details: details);
    }
    if (!mounted || !identical(r, _round)) return;
    setState(() {
      _countedWin = counted;
      _settled = true;
    });
  }

  void _restart({bool play = false, int? level}) {
    setState(() {
      if (level != null) _ladder.selectForSetup(level);
      LessonUsed.reset();
      if (play || GamePreset.isWarmup || GamePreset.isTransit) {
        _deal();
      } else {
        _answerFeedback.clear();
        _round = null;
      }
    });
  }

  void _next() {
    final newlyUnlocked = _countedWin && _ladder.lastUnlock?.from == _levelNo;
    _restart(play: true, level: newlyUnlocked ? null : _levelNo);
  }

  /// Снимок партии остаётся в подробностях, а звёзды рисует только каркас.
  Widget _result(HiddenRound r, double h) => SizedBox(
        height: h,
        child: LevelResult.rankedRound(
          passed: r.won!,
          countedWin: _countedWin,
          playedLevel: _levelNo,
          ladder: _ladder,
          settled: _settled,
          score: '${L.t('hcQuestions')}: ${r.asked.length}',
          details: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _note,
                key: const ValueKey('hc-note'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              SizedBox(
                height: h * 0.45,
                child: LayoutBuilder(
                  builder: (context, c) => _Grid(
                    roster: (features: r.features, suspects: r.suspects),
                    alive: r.remaining,
                    maxW: c.maxWidth,
                    maxH: c.maxHeight,
                    chosen: _chosen,
                    picked: _picked,
                    revealedTarget: r.target,
                  ),
                ),
              ),
            ],
          ),
          next: _next,
          settings: () => _restart(),
        ),
      );

  static final _compact = OutlinedButton.styleFrom(
    visualDensity: VisualDensity.compact,
    minimumSize: const Size(0, 36),
    padding: const EdgeInsets.symmetric(horizontal: 10),
  );
  /// Выбранный признак и включённое «или…» — заметно отличаются от остальных кнопок.
  static ButtonStyle _compactPicked(GameColors roles) => OutlinedButton.styleFrom(
    visualDensity: VisualDensity.compact,
    minimumSize: const Size(0, 36),
    padding: const EdgeInsets.symmetric(horizontal: 10),
    backgroundColor: roles.highlight.withValues(alpha: 0.2),
    side: BorderSide(color: roles.highlight, width: 2),
  );
  /// Звёзды — за выбор вопросов, а не за удачу ответов (замер 30.09 в model.dart).
  int _earnedStars(HiddenRound r) {
    if (r.mistakes == 0) return 3;
    return r.mistakes == 1 ? 2 : 1;
  }

  /*
   * РАЗБОР — ПРИЁМ «ДЕЛИ ПОПОЛАМ». Из того, что осталось сейчас, каждый шаг берёт
   * вопрос с наименьшим худшим случаем и называет, как он делит («да — 5, нет — 7»);
   * ответ применяется настоящий, поэтому партия с разбором не засчитывается.
   */
  Future<void> _openLesson() async {
    // Setup can teach on its own example without dealing the player's round.
    final r = _round ?? HiddenRound.deal(_ladder.level, math.Random(1));
    var left = r.remaining.toList()..sort();
    // Все ещё не заданные вопросы, включая пары «или» на ступенях 9+.
    final avail = [for (final q in r.questions) if (!r.wasAskedQuestion(q)) q];
    final steps = <LessonStep>[];
    while (left.length > 1) {
      final masks = [for (final i in left) r.suspects[i]];
      final q = bestQuestionFor(masks, avail);
      if (q == null) break;
      final yes = masks.where((m) => answersYes(m, q)).length;
      final answer = answersYes(r.suspects[r.target], q);
      left = [for (final i in left) if (answersYes(r.suspects[i], q) == answer) i];
      avail.remove(q);
      steps.add(LessonStep(
        payload: left.toSet(),
        techniqueKey: 'teachHiddenHalf',
        text: L.f('teachHiddenHalf', {
          'q': questionText(q),
          'yes': '$yes',
          'no': '${masks.length - yes}',
        }),
      ));
    }
    steps.add(LessonStep(payload: left.toSet(), techniqueKey: 'teachHiddenLast', text: L.t('teachHiddenLast')));
    if (_round != null) LessonUsed.mark();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: L.t('hiddenCharacter'),
        steps: steps,
        board: (context, side, shown) {
          final alive = shown == 0 ? r.remaining : steps[(shown - 1).clamp(0, steps.length - 1)].payload as Set<int>;
          return SizedBox(
            width: side,
            height: side,
            child: _Grid(
              roster: (features: r.features, suspects: r.suspects),
              alive: alive, maxW: side, maxH: side,
            ),
          );
        },
      ),
    ));
  }

  @override
  void dispose() {
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Widget _setup() {
    final example = hiddenSetupExample(_ladder.level);
    final alive = {for (var i = 0; i < example.suspects.length; i++) i};
    return GameShell(
      title: L.t('hiddenCharacter'),
      allowPause: false,
      startAction: GameStartAction(onTap: () => setState(_deal)),
      onLesson: _openLesson,
      field: (context, h) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          GameSetupLead.ranked(
            slug: 'hidden-character',
            icon: Icons.person_search_outlined,
            ladder: _ladder,
            preview: LayoutBuilder(
              builder: (_, size) => _Grid(
                roster: example,
                alive: alive,
                maxW: size.maxWidth,
                maxH: size.maxHeight,
                compact: true,
              ),
            ),
            onPick: (level) => setState(() => _ladder.selectForSetup(level)),
          ),
          Text(
            L.t('hiddenCharacterDesc'),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final r = _round;
    if (r == null) return _setup();
    return GameShell(
      title: L.t('hiddenCharacter'),
      onLesson: _over ? null : _openLesson,
      allowPause: !_over || GamePreset.isWarmup,
      playLevel: (level) async => _restart(level: level),
      hud: _over ? const [] : [
        HudItem(label: L.t('level'), value: '$_levelNo', icon: Icons.flag_outlined),
        HudItem(label: L.t('hcQuestions'), value: '${r.asked.length}', icon: Icons.help_outline),
        HudItem(label: L.t('hcLeft'), value: '${r.remaining.length}', icon: Icons.people_outline),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _over
          ? _result(r, h)
          : Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: _noteBox(
              context,
              Text(
                _note,
                key: const ValueKey('hc-note'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => _Grid(
                roster: (features: r.features, suspects: r.suspects),
                alive: r.remaining,
                maxW: c.maxWidth,
                maxH: c.maxHeight,
                chosen: _chosen,
                picked: _picked,
                revealedTarget: _over ? r.target : null,
                onTap: _over ? null : _choose,
              ),
            ),
          ),
        ],
      ),
        ),
      auxRow: _over ? null : AuxBar(children: [
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: () => _restart(play: true)),
      ]),
      toolbar: _over ? null : Padding(
        padding: const EdgeInsets.all(10),
        child:
            /*
             * 🔴 ВОПРОСЫ И «ЭТО ОН!» — ОДНИМ РЯДОМ С ПЕРЕНОСОМ, КНОПКИ КОМПАКТНЫЕ.
             * Замер 30.09.2026 (проба mindlab_small_screens): на 320×568 шесть вопросов
             * вставали в три ряда, «Это он!» — отдельным четвёртым, и низ выдавливал поле
             * с 24 персонажами — колонка переполнялась на 10 px. Один перенос вместо
             * «ряд + строка» и плотность compact возвращают полю место; высота кнопки не
             * ниже 36 — палец попадает.
             */
            Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final f in r.features)
                    if (_showFeature(r, f))
                      OutlinedButton(
                        key: ValueKey('hc-ask-${f.name}'),
                        style: f == _orFirst ? _compactPicked(GameColors.of(context)) : _compact,
                        onPressed: () => _ask(f),
                        child: Text(featureQuestion(f)),
                      ),
                  // Ступени 9+: «или…» — следующие два нажатия задают «A или B?».
                  if (r.withOr && r.features.any((f) => _pairOpen(r, f)))
                    OutlinedButton(
                      key: const ValueKey('hc-or'),
                      style: _orMode ? _compactPicked(GameColors.of(context)) : _compact,
                      onPressed: () {
                        setState(() {
                          _orMode = !_orMode;
                          _orFirst = null;
                        });
                        saveAuthoredAttempt();
                      },
                      child: Text(_orFirst == null ? L.t('hcOrMode') : eitherText(_orFirst!, null)),
                    ),

                ],
              ),
      ),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: () => _restart(play: true)),
      ],
    );
  }
}

/// Персонажи сеткой: колонок столько, чтобы все встали без прокрутки.
class _Grid extends StatelessWidget {
  const _Grid({
    required this.roster,
    required this.alive,
    required this.maxW,
    required this.maxH,
    this.chosen,
    this.picked,
    this.revealedTarget,
    this.compact = false,
    this.onTap,
  });

  final HiddenRoster roster;
  final Set<int> alive;
  final double maxW;
  final double maxH;
  final int? chosen;
  final int? picked;
  final int? revealedTarget;
  final bool compact;
  final void Function(int)? onTap;

  @override
  Widget build(BuildContext context) {
    final n = roster.suspects.length;
    final cols = n <= 8 ? 4 : n <= 12 ? 4 : n <= 16 ? 4 : n <= 20 ? 5 : 6;
    final rows = (n / cols).ceil();
    final gap = compact ? 4.0 : 6.0;
    final cell = math.max(compact ? 1.0 : 36.0,
        math.min((maxW - 16 - gap * (cols - 1)) / cols, (maxH - 8 - gap * (rows - 1)) / rows));
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Wrap(
        spacing: gap,
        runSpacing: gap,
        alignment: WrapAlignment.center,
        children: [for (var i = 0; i < n; i++) _card(context, i, cell, scheme, GameColors.of(context))],
      ),
    );
  }

  Widget _card(BuildContext context, int i, double cell, ColorScheme scheme, GameColors roles) {
    final on = alive.contains(i);
    final correct = i == revealedTarget;
    var border = scheme.outlineVariant;
    var width = 1.5;
    if (chosen == i) {
      border = _auroraOr(context, roles.selected, const Color(0xFF6D4C41));
      width = 4;
    }
    if (correct) {
      border = _auroraOr(context, roles.correct, const Color(0xFF16A34A));
      width = 4;
    } else if (revealedTarget != null && i == picked) {
      border = _auroraOr(context, roles.wrong, const Color(0xFFDC2626));
      width = 4;
    }
    final tap = onTap;
    return Semantics(
      button: tap != null && on,
      selected: chosen == i,
      label: [
        for (final f in roster.features)
          if (hasFeature(roster.suspects[i], f)) featureQuestion(f),
      ].join(' '),
      child: InkWell(
        key: ValueKey(compact ? 'hc-setup-suspect-$i' : 'hc-suspect-$i'),
        borderRadius: BorderRadius.circular(cell * 0.16),
        onTap: tap == null || !on ? null : () => tap(i),
        child: Opacity(
          opacity: on || correct ? 1 : 0.28,
          child: Container(
            width: cell,
            height: cell,
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(cell * 0.16),
              border: Border.all(color: border, width: width),
            ),
            child: Stack(children: [
              Positioned.fill(child: CustomPaint(painter: FacePainter(roster.suspects[i]))),
              if (!on && !correct)
                Positioned.fill(child: Icon(Icons.close, color: _auroraOr(context, roles.muted, const Color(0xFF9CA3AF)), size: cell * 0.7)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Лицо персонажа из маски признаков: шляпа, очки, борода, красная/синяя кофта,
/// улыбка, серёжка. Нарисовано, а не собрано из эмодзи: эмодзи не складываются в
/// одно лицо и выглядят на каждой платформе по-своему.
class FacePainter extends CustomPainter {
  const FacePainter(this.mask);
  final int mask;

  bool _has(Feature f) => hasFeature(mask, f);

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final cx = size.width / 2;
    final top = (size.height - s) / 2;
    final ink = Paint()
      ..color = Colors.black87
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, s * 0.03)
      ..strokeCap = StrokeCap.round;
    // Кофта — плечи по низу карточки.
    final shirt = Paint()..color = _has(Feature.redShirt) ? const Color(0xFFE53935) : const Color(0xFF1E88E5);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(cx - s * 0.36, top + s * 0.74, s * 0.72, s * 0.26),
        topLeft: Radius.circular(s * 0.16),
        topRight: Radius.circular(s * 0.16),
      ),
      shirt,
    );
    // Голова.
    final head = Offset(cx, top + s * 0.46);
    final hr = s * 0.25;
    canvas.drawCircle(head, hr, Paint()..color = const Color(0xFFF5CBA7));
    // Борода — по нижней половине головы.
    if (_has(Feature.beard)) {
      final beard = Path()
        ..moveTo(head.dx - hr * 0.95, head.dy + hr * 0.05)
        ..quadraticBezierTo(head.dx, head.dy + hr * 1.55, head.dx + hr * 0.95, head.dy + hr * 0.05)
        ..quadraticBezierTo(head.dx, head.dy + hr * 0.75, head.dx - hr * 0.95, head.dy + hr * 0.05);
      canvas.drawPath(beard, Paint()..color = const Color(0xFF6D4C41));
    }
    canvas.drawCircle(head, hr, ink);
    // Шляпа или волосы.
    if (_has(Feature.hat)) {
      final hat = Paint()..color = const Color(0xFF263238);
      canvas.drawRect(Rect.fromLTWH(head.dx - hr * 1.2, head.dy - hr * 0.95, hr * 2.4, hr * 0.22), hat);
      canvas.drawRect(Rect.fromLTWH(head.dx - hr * 0.7, head.dy - hr * 1.75, hr * 1.4, hr * 0.85), hat);
    } else {
      canvas.drawArc(Rect.fromCircle(center: head, radius: hr), math.pi * 1.1, math.pi * 0.8, false,
          Paint()
            ..color = const Color(0xFF8D6E63)
            ..style = PaintingStyle.stroke
            ..strokeWidth = hr * 0.35);
    }
    // Глаза и очки.
    final ey = head.dy - hr * 0.12;
    final ex = hr * 0.42;
    final pupil = Paint()..color = Colors.black87;
    canvas.drawCircle(Offset(head.dx - ex, ey), hr * 0.09, pupil);
    canvas.drawCircle(Offset(head.dx + ex, ey), hr * 0.09, pupil);
    if (_has(Feature.glasses)) {
      final frame = Paint()
        ..color = Colors.black87
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.4, s * 0.035);
      canvas.drawCircle(Offset(head.dx - ex, ey), hr * 0.3, frame);
      canvas.drawCircle(Offset(head.dx + ex, ey), hr * 0.3, frame);
      canvas.drawLine(Offset(head.dx - ex + hr * 0.3, ey), Offset(head.dx + ex - hr * 0.3, ey), frame);
    }
    // Рот: улыбка или прямая черта.
    final my = head.dy + hr * 0.42;
    if (_has(Feature.smile)) {
      canvas.drawArc(Rect.fromCenter(center: Offset(head.dx, my - hr * 0.12), width: hr * 0.9, height: hr * 0.5),
          0.15, math.pi - 0.3, false, ink);
    } else {
      canvas.drawLine(Offset(head.dx - hr * 0.3, my), Offset(head.dx + hr * 0.3, my), ink);
    }
    // Серёжка — золотой кружок у уха.
    if (_has(Feature.earring)) {
      final ear = Offset(head.dx + hr * 0.98, head.dy + hr * 0.25);
      canvas.drawCircle(ear, hr * 0.16, Paint()..color = const Color(0xFFFFC107));
      canvas.drawCircle(ear, hr * 0.16, ink..strokeWidth = math.max(1, s * 0.02));
    }
  }

  @override
  bool shouldRepaint(FacePainter old) => old.mask != mask;
}

/// «Аврора» — роль `GameColors`, Classic — прежний цвет игры: Classic до ворот Г3/Г4 не меняется
/// (`flutter/DESIGN_SYSTEM.md`, правило 6). Там, где classic-значение роли совпадает с прежним цветом,
/// роль стоит напрямую.
Color _auroraOr(BuildContext context, Color role, Color classic) =>
    Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora ? role : classic;

/// «Аврора» (лист 24, «Кто это»): вопрос и ответ — карточкой «текущего вопроса» над героями.
/// Кнопки «Да / Нет» с листа сюда не переносятся: там на вопрос отвечает игрок, а здесь вопрос
/// выбирает игрок, отвечает спрятанный герой — другая механика. Classic — прежняя строка.
Widget _noteBox(BuildContext context, Widget note) {
  if (Theme.of(context).extension<UiTemplateTheme>()?.template != UiTemplate.aurora) return note;
  final roles = GameColors.of(context);
  return Container(
    key: const ValueKey('hc-note-card'),
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: roles.cellAlt,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: roles.boardLine),
    ),
    child: note,
  );
}
