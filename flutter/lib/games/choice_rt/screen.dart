import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/boss_round.dart';
import '../../shell/game_preset.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/l10n.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/tap_latency.dart';
import 'model.dart';
import '../../shell/direction_pad.dart';

/// «Выбор-реакция» на Flutter.
///
/// 🔴 КРЕСТОВИНА РИСУЕТ ВСЕ ЧЕТЫРЕ ПОЗИЦИИ ВСЕГДА, неактивные — пустыми. Это не
/// украшение, а условие меры: если при двух вариантах кнопки стоят ближе, чем при
/// четырёх, в замер влезает закон Фиттса (время ∝ log₂(2D/W)), и наклон Хика выйдет
/// смесью двух законов. Расстояние до любой живой кнопки обязано не зависеть от их числа.
enum ChoiceRtPhase { ready, playing, done }

/// Порог прохода уровня — 80 % верных, как в веб-версии.
const double choiceRtPassAccuracy = 0.8;

/// Партия начинается сама (флаг сборки AUTOSTART) — нужен замеру отклика.
const bool choiceRtAutostart = bool.fromEnvironment('AUTOSTART');

/// Пауза на отклик между пробами, мс — то же число, что в веб-версии.
const int choiceRtFeedbackMs = 350;

class ChoiceRtScreen extends StatefulWidget {
  const ChoiceRtScreen({super.key, required this.state, this.clock, this.rnd});

  final SharedState state;

  /// Часы для замеров и проб. Не заданы — настоящие.
  final int Function()? clock;

  /// Случайность. Не задана — настоящая; пробе нужна заданная.
  final Random? rnd;

  @override
  State<ChoiceRtScreen> createState() => _ChoiceRtScreenState();
}

class _ChoiceRtScreenState extends State<ChoiceRtScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  ChoiceRtGame? _game;
  ChoiceRtPhase _phase = ChoiceRtPhase.ready;
  ChoiceOutcome? _flash;
  Timer? _timer;
  bool _passed = false;
  bool _counted = false;
  bool? _boss; // итог боя на вехе; null — боя не было

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(gameId: 'choice_rt', store: SharedLevelStore(widget.state));
    _boot();
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (choiceRtAutostart || GamePreset.autostart) _start();
  }

  /// Лестница поднялась этой партией — кнопка ведёт на новый уровень и сразу его начинает, как
  /// «Дальше» у Струпа и `nextNow` веба. «Ещё раз» после победы читалось как повтор (отзыв ec36e399).
  void _reset() {
    _timer?.cancel();
    _game = ChoiceRtGame(level: _ladder.level, nowMs: widget.clock, rnd: widget.rnd);
    _phase = ChoiceRtPhase.ready;
    _flash = null;
    _passed = false;
    _counted = false;
  }

  void _start() {
    setState(() {
      _phase = ChoiceRtPhase.playing;
      _flash = null;
    });
    _game!.begin();
    _nextTrial();
  }

  /// Примеры разбора: два направления и НЕЙТРАЛЬ (пустой круг — жать нельзя).
  ///
  /// ⚠️ Начертание знака берётся у уровня партии: с 4-го уровня стрелки
  /// сменяются шевронами, с 9-го — скобками, и разбор со стрелками показывал бы
  /// знак, которого человек на своём уровне не увидит.
  List<DemoTrial> _demoTrials(BuildContext context) {
    final g = _game!;
    final color = Theme.of(context).colorScheme.onSurface;
    Widget sign(IconData icon) => Icon(icon, size: 72, color: color);
    return [
      for (final d in [ChoiceDirection.left, ChoiceDirection.right])
        DemoTrial(
          text: '',
          art: sign(choiceGlyphIcon(g.params.glyph, d)),
          answer: d == ChoiceDirection.left ? L.t('a11yLeft') : L.t('a11yRight'),
          ruleKey: 'choiceRtHint',
        ),
      DemoTrial(
        text: '',
        art: sign(Icons.circle_outlined),
        answer: L.t('demoHold'),
        ruleKey: 'choiceRtHint',
      ),
    ];
  }

  void _nextTrial() {
    final g = _game!;
    _timer?.cancel();
    if (!g.nextTrial()) {
      _finish();
      return;
    }
    setState(() {});
    _timer = Timer(Duration(milliseconds: g.preDelayMs), () {
      if (!mounted || _phase != ChoiceRtPhase.playing) return;
      setState(g.showStimulus);
      measureStimulusFrame('Flutter/ChoiceRt');
      _timer = Timer(Duration(milliseconds: g.params.windowMs), () {
        if (!mounted || _phase != ChoiceRtPhase.playing) return;
        _after(g.timeout());
      });
    });
  }

  void _answer(ChoiceDirection d) {
    final g = _game;
    // `finished` — партия уже сдана в `_finish`, а фаза ещё «игра»: пока лестница пишет
    // победу и открывается бой, последний знак на экране, и нажатие сдало бы партию
    // второй раз.
    if (g == null || _phase != ChoiceRtPhase.playing || !g.stimulusShown || g.finished) return;
    _after(g.answer(d));
  }

  void _after(ChoiceOutcome outcome) {
    _timer?.cancel();
    final right = outcome == ChoiceOutcome.hit || outcome == ChoiceOutcome.heldOnNeutral;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    setState(() => _flash = outcome);
    _timer = Timer(const Duration(milliseconds: choiceRtFeedbackMs), () {
      if (!mounted) return;
      setState(() => _flash = null);
      _nextTrial();
    });
  }

  Future<void> _finish() async {
    final g = _game!;
    _timer?.cancel();
    final passed = g.accuracy >= choiceRtPassAccuracy;
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «жми / не жми», потом итог.
    bool? boss;
    var counted = false;
    if (passed) {
      final outcome = await BossRound.countedWinThenBoss(context, _ladder,
          type: BossType.gonogo, color: const Color(0xFFFDC830));
      boss = outcome.boss;
      counted = outcome.counted;
    } else {
      await _ladder.fail();
    }
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _phase = ChoiceRtPhase.done;
      _passed = passed;
      _counted = counted;
      _boss = boss;
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final home = showPersonalGameHome(_phase == ChoiceRtPhase.ready);
    return GameShell(
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      profilePlaySurface: true,
      directionControls: DirectionControlsPreference(
        widget.state, 'choice_rt', defaultVisible: true, requiredForPlay: true,
      ),
      // Тексты — из общего словаря теми же ключами, что зовёт веб-версия игры.
      title: L.t('choiceRt'),
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined, widthSample: '88'),
        HudItem(label: L.t('round'), value: '${g.round}/${g.trialsTotal}', icon: Icons.numbers, widthSample: '88/88'),
        HudItem(label: L.t('hud_correct'), value: '${g.hits}', icon: Icons.check, widthSample: '88'),
        HudItem(label: L.t('reaction'), value: '${g.meanRtMs ?? 0}', icon: Icons.bolt, widthSample: '8888'),
      ],
      onLesson: _game == null
          ? null
          : () => openDemoLesson(context, title: L.t('choiceRt'), trials: _demoTrials(context)),
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Field(
        game: g,
        phase: _phase,
        flash: _flash,
        passed: _passed,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/choice-rt', state: widget.state, ladder: _ladder,
          iconArt: 'choice_rt',
          preview: _ChoiceRtGlyph(
            icon: choiceGlyphIcon(g.params.glyph, g.params.dirs.first),
          ),
          onPick: (level) => setState(() {
            _ladder.selectForSetup(level);
            _reset();
          }),
        ) : null,
        boss: _boss,
        height: h,
        onStart: _start,
        onAgain: () {
          setState(() {
            _ladder.selectForSetup(g.level);
            _reset();
          });
          _start();
        },
        onContinue: () {
          setState(_reset);
          _start();
        },
      ),
        ),
      toolbar: _phase == ChoiceRtPhase.playing
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(L.t('choiceRtHint'), textAlign: TextAlign.center),
              ),
              _Pad(game: g, onPick: _answer),
            ])
          : null,
    );
  }
}

const Color _good = Color(0xFF22C55E);
const Color _bad = Color(0xFFEF4444);

class _ChoiceRtGlyph extends StatelessWidget {
  const _ChoiceRtGlyph({required this.icon, this.glyphKey});

  final IconData icon;
  final Key? glyphKey;

  @override
  Widget build(BuildContext context) => Icon(
    icon,
    key: glyphKey,
    size: 72,
    color: GamePlaySurface.boardOf(context).onCell,
  );
}

/// Знак направления: три начертания, одно на уровень.
IconData choiceGlyphIcon(ChoiceGlyph glyph, ChoiceDirection d) {
  switch (glyph) {
    case ChoiceGlyph.arrow:
      return switch (d) {
        ChoiceDirection.left => Icons.arrow_back,
        ChoiceDirection.right => Icons.arrow_forward,
        ChoiceDirection.up => Icons.arrow_upward,
        ChoiceDirection.down => Icons.arrow_downward,
      };
    case ChoiceGlyph.chevron:
      return switch (d) {
        ChoiceDirection.left => Icons.chevron_left,
        ChoiceDirection.right => Icons.chevron_right,
        ChoiceDirection.up => Icons.expand_less,
        ChoiceDirection.down => Icons.expand_more,
      };
    case ChoiceGlyph.bracket:
      return switch (d) {
        ChoiceDirection.left => Icons.first_page,
        ChoiceDirection.right => Icons.last_page,
        ChoiceDirection.up => Icons.vertical_align_top,
        ChoiceDirection.down => Icons.vertical_align_bottom,
      };
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.phase,
    required this.flash,
    required this.passed,
    required this.counted,
    required this.ladder,
    this.setupLead,
    required this.boss,
    required this.height,
    required this.onStart,
    required this.onAgain,
    required this.onContinue,
  });

  final ChoiceRtGame game;
  final ChoiceRtPhase phase;
  final ChoiceOutcome? flash;
  final bool passed, counted;
  final LevelLadder ladder;
  final Widget? setupLead;
  final bool? boss;

  /// Высота поля приходит числом от каркаса.
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;

  /// Уровень, на который партия подняла лестницу; `null` — не подняла (проигрыш, зарядка, транзит).
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case ChoiceRtPhase.ready:
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text('${L.t('level')} ${game.level}', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(L.t('choiceRtHint'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              L.t('choiceRtLvlParams')
                  .replaceAll('{n}', '${game.trialsTotal}')
                  .replaceAll('{d}', '${game.params.dirs.length}')
                  .replaceAll('{w}', (game.params.windowMs / 1000).toStringAsFixed(1)),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(L.t('passCorrect80Window'),
                style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
          ],
        );
      case ChoiceRtPhase.done:
        return SizedBox(
          height: height,
          child: attentionRoundResult(
            ladder: ladder,
            played: game.level,
            passed: passed,
            counted: counted,
            nextLevelKey: const Key('level-next'),
            retry: onAgain,
            playOn: onContinue,
            details: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${L.t('hud_correct')}: ${game.hits}/${game.trialsTotal} · '
                    '${L.t('hud_errors')}: ${game.errors}',
                  ),
                  Text(
                    game.meanRtMs == null
                        ? '${L.t('meanReaction')}: —'
                        : '${L.t('meanReaction')}: ${game.meanRtMs} ${L.t('msShort')}',
                  ),
                  BossOutcomeLine(boss),
                ],
              ),
          ),
        );
      case ChoiceRtPhase.playing:
        final board = GamePlaySurface.boardOf(context);
        final border = switch (flash) {
          ChoiceOutcome.hit => _good,
          ChoiceOutcome.heldOnNeutral => _good,
          null => board.boardLine,
          _ => _bad,
        };
        final stim = game.stimulus;
        return SizedBox(
          height: height,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180, maxHeight: 180),
              child: AspectRatio(
                aspectRatio: 1,
                child: DecoratedBox(
                  key: const Key('choicert-stimulus'),
                  decoration: BoxDecoration(
                    color: board.cell,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border, width: flash == null ? 1 : 3),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: !game.stimulusShown
                              ? const Text('•', style: TextStyle(fontSize: 36))
                              : stim == null
                                  ? const _ChoiceRtGlyph(
                                      icon: Icons.circle_outlined, glyphKey: Key('choicert-neutral'))
                                  : _ChoiceRtGlyph(
                                      icon: choiceGlyphIcon(game.params.glyph, stim),
                                      glyphKey: Key('choicert-stim-${stim.name}')),
                        ),
                      ),
                      if (flash != null)
                        PositionedDirectional(
                          top: 6,
                          end: 6,
                          child: switch (flash) {
                            ChoiceOutcome.hit => const Icon(Icons.check_circle, color: _good, key: Key('choicert-hit')),
                            ChoiceOutcome.heldOnNeutral => const Icon(Icons.check_circle, color: _good, key: Key('choicert-held')),
                            ChoiceOutcome.falseAlarm => const Icon(Icons.cancel, color: _bad, key: Key('choicert-false-alarm')),
                            ChoiceOutcome.wrong => const Icon(Icons.cancel, color: _bad, key: Key('choicert-wrong')),
                            ChoiceOutcome.miss => const Icon(Icons.timer_off, color: _bad, key: Key('choicert-miss')),
                            null => const SizedBox.shrink(),
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
    }
  }
}

/// Крестовина «перевёрнутой Т»: вверх сверху, влево-вниз-вправо снизу.
///
/// 🔴 ВСЕ ЧЕТЫРЕ ПОЗИЦИИ ЗАНЯТЫ ВСЕГДА. Неактивное направление рисуется ПУСТЫМ
/// местом того же размера, а не исчезает: иначе расстояние до живых кнопок
/// зависело бы от их числа, и в наклон Хика влез бы закон Фиттса.
/// ⚠️ RTL-пин: раскладка физическая, не зеркалится — сторона ответа обязана
/// совпадать со стороной знака.
class _Pad extends StatelessWidget {
  const _Pad({required this.game, required this.onPick});

  final ChoiceRtGame game;
  final void Function(ChoiceDirection) onPick;

  static const double _cell = 64;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: DirectionPad(
          cell: _cell,
          gap: 8,
          rowGap: 8,
          emptyKey: const Key('choicert-empty'),
          latencyTag: 'Flutter/ChoiceRt',
          slots: {
            for (final d in game.activeDirs)
              PadDirection.values.byName(d.name): DirectionPadAction(
                key: Key('choicert-answer-${d.name}'),
                onPressed: () => onPick(d),
                icon: choiceGlyphIcon(game.params.glyph, d),
              ),
          },
        ),
      );
}
