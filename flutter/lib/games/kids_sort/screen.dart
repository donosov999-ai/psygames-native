import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import '../../shell/centered_play_content.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/drop_baskets.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_result.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_checkpoint.dart';
import 'input_preference.dart';
import 'model.dart';

/// ЭКРАН «ЦВЕТОВ И ФОРМ» — раздел «Сортировки», движок MindLab (решение Дениса
/// 30.09.2026: «добавляем, потом доработаем»).
///
/// Вверху карточка, внизу две коробки-образца: красный круг и синий квадрат.
/// Карточку перетаскивают в коробку (режим по умолчанию) или нажимают на коробку — тогда карточка
/// ложится туда сама; режим выбирается в паузе и запоминается ([KidsInputMode], общий компонент
/// `shell/drop_baskets.dart`, задача 2d300f4e). После каждого ответа — ✓ или ✗.
/// Сначала верно «по цвету», потом правило молча меняется на «по форме», с пятой
/// ступени — и обратно: догадаться о смене ребёнок может только по ✗.
///
/// 🔴 СЕРИЯ ЗАСЧИТЫВАЕТСЯ НЕ ВСЕГДА (доработка 02.10.2026, задача e95b7e2f). Прежде любая
/// досмотренная серия поднимала ступень, и ребёнок, раскладывавший всё по цвету, уходил к
/// сменам правила, которых не замечал. Теперь ступень растёт, если в каждой фазе не больше
/// ошибок, чем позволяет критерий пробы ([KidsSortSession.passed]); иначе — провал, и
/// третий подряд опускает ступень.
class KidsSortScreen extends StatefulWidget {
  const KidsSortScreen({super.key, required this.state, this.seed});

  final SharedState state;

  /// Зерно раздачи для проб; без него — случайная.
  final int? seed;

  @override
  State<KidsSortScreen> createState() => _KidsSortScreenState();
}

class _KidsSortScreenState extends State<KidsSortScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  late Random _rnd;
  KidsSortSession? _session;
  int _phase = 1;
  int _index = 0;
  bool? _lastOk;
  Timer? _flash;
  bool _finishing = false;
  bool _personalReady = false;
  bool _personalCounted = false;
  int _playedLevel = 1;
  TrailCheckpoint? _trail;
  final _trailBoxes = <int>[];
  bool get _externalRun =>
      GamePreset.isWarmup || (GamePreset.isTransit && _trail == null);

  /// Способ ответа: перетаскивать карточку (по умолчанию) или нажимать на коробку.
  late bool _drag = kidsDragMode(widget.state);

  bool get _done => _session != null && _phase == _session!.phases.length && _index >= _session!.nCards;

  /// Идентификатор карточки на столе: фаза и номер — разные карточки не путаются при перетаскивании.
  int get _cardId => _phase * 1000 + _index;

  KidsCard? get _card {
    final s = _session;
    if (s == null || _done) return null;
    return s.phases[_phase - 1].cards[_index];
  }

  @override
  void initState() {
    super.initState();
    _rnd = Random(widget.seed);
    _trail = TrailCheckpoint.current(widget.state, host: 'sorting_hub_trail');
    _ladder = LevelLadder(gameId: 'kids_sort', store: SharedLevelStore(widget.state));
    _boot();
  }

  @override
  void dispose() {
    _flash?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _deal();
      final saved = _trail?.read();
      final boxes = saved?['boxes'];
      if (saved?['level'] != _playedLevel || boxes is! List) return;
      for (final box in boxes.take(_session!.nCards * _session!.phases.length - 1)) {
        if (box is! int || box < 0 || box >= kidsTargets.length) break;
        _session!.answer(_phase, _card!, box);
        _trailBoxes.add(box);
        _nextCard(_session!);
      }
    });
  }

  Future<bool>? _recordedWin;

  void _deal() {
    _flash?.cancel();
    _answerFeedback.clear();
    _ladder.startIndependentAttempt();
    _playedLevel = _ladder.level;
    _session = KidsSortSession(
      _trail == null ? _rnd : Random(_trail!.seed),
      nCards: kidsCardsFor(_playedLevel),
      phases: kidsPhasesFor(_playedLevel),
    );
    _phase = 1;
    _index = 0;
    _lastOk = null;
    _finishing = false;
    _recordedWin = null;
    _personalReady = false;
    _personalCounted = false;
    _trailBoxes.clear();
  }

  void _nextCard(KidsSortSession session) {
    _index += 1;
    // The rule changes silently at the same boundary as standalone play.
    if (_phase < session.phases.length && _index >= session.nCards) {
      _phase += 1;
      _index = 0;
    }
  }

  void _saveTrail() {
    if (_trail case final trail? when !_done) {
      unawaited(trail.save({'level': _playedLevel, 'boxes': _trailBoxes}));
    }
  }

  void _answer(int box) {
    final s = _session;
    final card = _card;
    if (s == null || card == null) return;
    final ok = s.answer(_phase, card, box);
    final feedback = _answerFeedback.show('answer', ok ? 'answer' : null, right: ok);
    _flash?.cancel();
    setState(() {
      _lastOk = ok;
      _nextCard(s);
    });
    if (_trail != null) {
      _trailBoxes.add(box);
      _saveTrail();
    }
    _flash = Timer(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _lastOk = null);
    });
    if (_done && !_externalRun) unawaited(_finishPersonal(s, feedback));
  }

  Future<void> _finishPersonal(KidsSortSession session, Future<void> feedback) async {
    var counted = false;
    if (session.passed) {
      counted = await _ladder.win(errors: session.errors);
    } else {
      await _ladder.fail(errors: session.errors);
    }
    if (_trail case final trail?) await trail.clear();
    await feedback;
    if (!mounted || !identical(session, _session)) return;
    setState(() {
      _personalCounted = counted;
      _personalReady = true;
    });
  }

  String _score(KidsSortSession s) =>
      '${L.t('errors')}: ${s.errors} · ${L.t('kidsSortPersev')}: ${s.perseverative}';

  Widget _personalOutcome(KidsSortSession session) {
    if (_trail != null) {
      return LevelResult.rankedRound(
        passed: session.passed,
        playedLevel: _playedLevel,
        countedWin: _personalCounted,
        settled: _personalReady,
        ladder: _ladder,
        score: _score(session),
        next: _restart,
      );
    }
    if (session.passed && !_personalCounted) {
      return LevelResult.adapt(ReportOutcomeAdapter(
        title: L.t('done'),
        score: _score(session),
        action: GameResultAction(
          key: const ValueKey('ks-next'),
          label: L.t('retry'),
          icon: Icons.replay,
          onTap: _restart,
        ),
      ));
    }
    return LevelResult.adapt(LevelOutcomeAdapter(
      passed: session.passed,
      playedLevel: _playedLevel,
      advanceLadder: _ladder,
      score: _score(session),
      playNext: _restart,
      nextKey: const ValueKey('ks-next'),
      auto: session.passed,
    ));
  }

  Future<void> _next() async {
    final s = _session;
    if (s == null || !_done || _finishing) return;
    setState(() => _finishing = true);
    _flash?.cancel();
    try {
      if (s.passed) {
        await (_recordedWin ??= _ladder.win(errors: s.errors));
        if (!mounted || !identical(_session, s)) return;
      } else {
        await _ladder.fail(errors: s.errors);
      }
      if (mounted && identical(_session, s)) setState(_deal);
    } finally {
      if (mounted && identical(_session, s)) {
        setState(() => _finishing = false);
      }
    }
  }

  void _restart() {
    setState(_deal);
    _saveTrail();
  }

  void _setDrag(bool drag) {
    if (drag == _drag) return;
    setState(() => _drag = drag);
    widget.state.set(kidsInputKey(widget.state), drag ? 'drag' : 'tap');
  }

  /*
   * РАЗБОР — три шага словами на образцах, без чужой партии: как класть по
   * цвету, что правило может смениться без предупреждения и как это заметить
   * (✗ на карточке, которую только что клал верно), и что делать дальше.
   */
  Future<void> _openLesson() async {
    // Имя кончается на `Keys` — по нему сборщик словаря (embed-l10n.mjs) находит
    // ключи, которые зовутся не литералом `L.t('…')`.
    const lessonKeys = ['teachKidsSortRule', 'teachKidsSortSwitch', 'teachKidsSortShape', 'teachKidsSortAgain'];
    // Четвёртый шаг — про то, что правило возвращается: он нужен, только когда смен больше одной.
    final keys = kidsPhasesFor(_ladder.level) > 2 ? lessonKeys : lessonKeys.take(3);
    final steps = [
      for (final k in keys) LessonStep(techniqueKey: k, text: L.t(k)),
    ];
    LessonUsed.mark();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: L.t('kidsSort'),
        steps: steps,
        board: (context, side, shown) => Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final t in kidsTargets)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: _CardFace(card: t, size: min(96, side / 3)),
                ),
            ],
          ),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    if (s == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final card = _card;
    return GameShell(
      title: L.t('kidsSort'),
      onLesson: _done ? null : _openLesson,
      levelRule: LevelRuleSpot(
        gameId: 'kids_sort',
        level: _playedLevel,
        state: widget.state,
        calm: (_phase == 1 && _index == 0) || _done,
      ),
      hud: [
        HudItem(label: L.t('level'), value: '$_playedLevel', icon: Icons.flag_outlined),
        HudItem(label: L.t('errors'), value: '${s.errors}', icon: Icons.error_outline),
        HudItem(
          label: L.t('kidsSortCards'),
          value: '${(_phase - 1) * s.nCards + min(_index, s.nCards)}/${s.phases.length * s.nCards}',
          icon: Icons.style_outlined,
        ),
      ],
      field: (context, h) => _personalReady
          ? SizedBox(height: h, child: _personalOutcome(s))
          : AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: DropBasketsScope<int, int>(
        // Ответ принимается, пока на столе есть карточка; карточка одна, поэтому тап по коробке
        // кладёт её сразу (implicitItem), а перетащить можно ту же самую.
        enabled: card != null,
        resetKey: s,
        implicitItem: card == null ? null : _cardId,
        canDrop: (id) => card != null && id == _cardId,
        isLive: (id) => card != null && id == _cardId,
        isCorrect: (id, box) => card != null && s.phases[_phase - 1].check(card, box),
        onAnswer: (id, box) => _answer(box),
        child: CenteredPlayContent(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 40,
            child: _lastOk == null
                ? null
                : Text(
                    _lastOk! ? '✓' : '✗',
                    key: ValueKey('ks-feedback-${_lastOk! ? 'ok' : 'no'}'),
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: _lastOk! ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                    ),
                  ),
          ),
          if (card != null)
            _drag
                ? DropCard<int>(
                    key: const ValueKey('ks-card'),
                    item: _cardId,
                    label: L.t('kidsSort'),
                    feedbackWidth: min(140, h * 0.3),
                    builder: (context, selected) => _CardFace(card: card, size: min(140, h * 0.3), selected: selected),
                  )
                : _CardFace(key: const ValueKey('ks-card'), card: card, size: min(140, h * 0.3))
          else
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _score(s),
                key: const ValueKey('ks-summary'),
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var box = 0; box < kidsTargets.length; box += 1)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: DropBasket<int, int>(
                    key: ValueKey('ks-box-$box'),
                    target: box,
                    label: '',
                    borderRadius: 16,
                    builder: (context, highlighted) => _BasketFace(
                      card: kidsTargets[box],
                      size: min(96, h * 0.2),
                      highlighted: highlighted,
                    ),
                  ),
                ),
            ],
          ),
        ],
      )),
      ),
        ),
      auxRow: _done ? null : AuxBar(children: [
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _restart),
      ]),
      toolbar: _done && _externalRun
          ? LevelResult.adapt(ReportOutcomeAdapter(
              layout: GameOutcomeLayout.inline,
              title: s.passed ? L.t('done') : L.t('sameLevelRetry'),
              action: GameResultAction(
                key: const ValueKey('ks-next'),
                onTap: _finishing ? null : _next,
                icon: Icons.arrow_forward,
                label: s.passed ? L.t('nextLabel') : L.t('retry'),
              ),
            ))
          : null,
      pauseActions: [
        if (!_done)
          PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _restart),
        // «Режим: Перетаскивать · Нажимать» — выбор из двух, каркас кладёт их рядом сегментами.
        PauseAction(
          label: L.t('dropModeDrag'),
          icon: _drag ? Icons.radio_button_checked : Icons.radio_button_unchecked,
          onPressed: () => _setDrag(true),
        ),
        PauseAction(
          label: L.t('dropModeTap'),
          icon: _drag ? Icons.radio_button_unchecked : Icons.radio_button_checked,
          onPressed: () => _setDrag(false),
        ),
      ],
    );
  }
}

/// One offline example, not the live card, and no active baskets.
class KidsSortSetupField extends StatelessWidget {
  const KidsSortSetupField({super.key, required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final perPhase = kidsCardsFor(level);
    final total = perPhase * kidsPhasesFor(level);
    final card = KidsSortTask(KidsRule.color, Random(420 + level), 1).cards.single;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 220,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CardFace(key: const Key('ks-preview-card'), card: card, size: 60),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final (i, face) in kidsTargets.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: _BasketFace(key: ValueKey('ks-preview-box-$i'), card: face, size: 28, padding: 6),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text('${L.t('kidsSortCards')}: $total', key: const Key('ks-preview-count')),
          ],
        ),
      ),
    );
  }
}

class _BasketFace extends StatelessWidget {
  const _BasketFace({
    super.key,
    required this.card,
    required this.size,
    this.highlighted = false,
    this.padding = 12,
  });

  final KidsCard card;
  final double size;
  final bool highlighted;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlighted ? scheme.primary : scheme.outline,
          width: highlighted ? 3 : 2,
        ),
      ),
      child: _CardFace(card: card, size: size),
    );
  }
}

/// Карточка: фигура своего цвета; маленькая — вдвое меньше большой.
class _CardFace extends StatelessWidget {
  const _CardFace({super.key, required this.card, required this.size, this.selected = false});

  final KidsCard card;
  final double size;

  /// Карточка выбрана (взята пальцем или нажата): рамка, как у слов в «Сортировке слов».
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = card.color == KidsColor.red ? const Color(0xFFE11D48) : const Color(0xFF2563EB);
    final figure = card.size == KidsSize.big ? size * 0.8 : size * 0.45;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: selected ? Border.all(color: Theme.of(context).colorScheme.primary, width: 3) : null,
      ),
      child: Container(
        width: figure,
        height: figure,
        decoration: BoxDecoration(
          color: color,
          shape: card.shape == KidsShape.circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: card.shape == KidsShape.square ? BorderRadius.circular(4) : null,
        ),
      ),
    );
  }
}
