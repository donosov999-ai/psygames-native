import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/answer_controls.dart';
import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/resume_store.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../card_solitaire/klondike.dart' show Suit, SuitColor;
import '../card_solitaire/screen.dart' show CardFace;
import 'model.dart';

enum _Phase { setup, show, hold, recall, result }

class OrderRecallScreen extends StatefulWidget {
  const OrderRecallScreen({super.key, required this.state, required this.kind});

  final SharedState state;
  final RecallKind kind;

  @override
  State<OrderRecallScreen> createState() => _OrderRecallScreenState();
}

class _OrderRecallScreenState extends State<OrderRecallScreen>
    with WidgetsBindingObserver {
  late final _ladder = LevelLadder(
    gameId: widget.kind.id,
    store: SharedLevelStore(widget.state),
    maxLevel: widget.kind.boards.length,
  );
  late final _feedback = AnswerFeedback(widget.state);
  late final bool _personal;
  late final _resume = ResumeStore(widget.state, widget.kind.id, 1);
  final _time = GameAttemptTime();
  _Phase _phase = _Phase.setup;
  GameTimer? _timer;
  RecallRound? _round;
  RecallDraft? _draft;
  bool _resumeSelected = false;
  Suit? _suit;
  bool _loaded = false;
  bool _settled = false;
  bool _counted = false;
  int _played = 1;

  bool get _cards => widget.kind == RecallKind.cards;
  List<int> get _example => _cards ? const [3, 34, 45] : const [10, 11, 0];
  String get _title => L.t(widget.kind.titleKey);
  String get _rules =>
      _cards ? L.t('spanCardOrderRules') : L.t('spanPictureOrderRules');

  @override
  void initState() {
    super.initState();
    _personal = showPersonalGameHome(true);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    final draft = _personal
        ? RecallDraft.read(widget.kind, _resume.peek())
        : null;
    setState(() {
      _loaded = true;
      if (draft != null && draft.level <= _ladder.best) {
        _draft = draft;
        _resumeSelected = true;
      }
    });
    if (GamePreset.autostart) _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _persist();
    _timer?.cancel();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _persist();
  }

  List<int> _board(int level) => widget.kind.boards[level - 1];

  void _start() {
    if (!_loaded || _phase == _Phase.result && !_settled) return;
    _timer?.cancel();
    _feedback.clear();
    _ladder.startIndependentAttempt();
    LessonUsed.reset();
    _time.restart();
    _played = _ladder.level;
    final row = _board(_played);
    setState(() {
      _round = RecallRound(row);
      _draft = null;
      _resumeSelected = false;
      _suit = null;
      _phase = _Phase.show;
      _settled = false;
      _counted = false;
    });
    _armPhase(row.length * 1000);
  }

  void _startFromHome() {
    final draft = _resumeSelected ? _draft : null;
    if (draft == null) {
      _start();
      return;
    }
    _feedback.clear();
    _ladder.startIndependentAttempt();
    // A lesson opened while browsing the home screen did not belong to the draft.
    LessonUsed.reset();
    _ladder.restoreAttemptLevel(draft.level);
    _time.restart(elapsedMs: draft.elapsedMs);
    setState(() {
      _played = draft.level;
      _round = draft.round;
      _suit = draft.suit;
      _phase = switch (draft.stage) {
        RecallStage.study => _Phase.show,
        RecallStage.retention => _Phase.hold,
        RecallStage.recall => _Phase.recall,
      };
      _draft = null;
      _resumeSelected = false;
      _counted = false;
      _settled = false;
    });
    _armPhase(draft.remainingMs);
  }

  void _armPhase(int remainingMs) {
    _timer?.cancel();
    _timer = null;
    if (_phase == _Phase.show || _phase == _Phase.hold) {
      _timer = gameTimeout(Duration(milliseconds: remainingMs), () {
        if (!mounted) return;
        final enteringHold = _phase == _Phase.show;
        setState(() => _phase = enteringHold ? _Phase.hold : _Phase.recall);
        _armPhase(enteringHold ? RecallDraft.retentionMs : 0);
      });
    }
    _persist();
  }

  void _persist() {
    final round = _round;
    if (!_personal || round == null || round.complete) return;
    final stage = switch (_phase) {
      _Phase.show => RecallStage.study,
      _Phase.hold => RecallStage.retention,
      _Phase.recall => RecallStage.recall,
      _ => null,
    };
    if (stage == null) return;
    _resume
        .save(
          RecallDraft(
            level: _played,
            stage: stage,
            round: round,
            elapsedMs: _time.elapsedMs,
            remainingMs: _timer?.remainingMs ?? 0,
            suit: _suit,
          ).snapshot,
        )
        .ignore();
  }

  void _setup() {
    _timer?.cancel();
    _time.stop();
    _feedback.clear();
    setState(() => _phase = _Phase.setup);
  }

  void _pick(int id) {
    final round = _round!;
    if (_phase != _Phase.recall || !round.pick(id)) return;
    setState(() {});
    if (round.complete) {
      unawaited(_finish(round));
    } else {
      // Zero information about the hidden order until the whole row is in.
      _feedback.acceptedInput();
      _persist();
    }
  }

  void _undo() {
    final round = _round;
    if (_phase != _Phase.recall || round == null || round.selected.isEmpty) {
      return;
    }
    setState(round.undo);
    _feedback.acceptedInput();
    _persist();
  }

  Future<void> _finish(RecallRound round) async {
    _time.stop();
    final passed = round.passed;
    final errors = round.sequence.length - round.hits;
    setState(() => _phase = _Phase.result);
    if (_personal) _resume.clear().ignore();
    unawaited(
      _feedback.show('answer', passed ? 'answer' : null, right: passed),
    );
    var counted = false;
    if (passed) {
      counted = await _ladder.win(
        score: round.hits,
        errors: errors,
        timeSeconds: _time.seconds,
      );
    } else {
      await _ladder.fail(
        score: round.hits,
        errors: errors,
        timeSeconds: _time.seconds,
      );
    }
    if (!mounted || !identical(round, _round) || _phase != _Phase.result) {
      return;
    }
    setState(() {
      _counted = counted;
      _settled = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final round = _round;
    final running =
        _phase == _Phase.show ||
        _phase == _Phase.hold ||
        _phase == _Phase.recall;
    final eraseInFooter = running && GameShell.auroraFrameOf(context) != null;
    return GameShell(
      title: _title,
      onLesson: _lesson,
      onRules: _showRules,
      allowPause: running,
      auxRow: !eraseInFooter
          ? null
          : AuxBar(
              children: [
                Visibility(
                  visible: _phase == _Phase.recall,
                  maintainState: true,
                  maintainAnimation: true,
                  maintainSize: true,
                  child: AuxAction(
                    key: const Key('recall-erase'),
                    icon: Icons.undo,
                    label: L.t('a11yErase'),
                    auroraCaptionHeight: 16,
                    onPressed: round!.selected.isEmpty ? null : _undo,
                  ),
                ),
              ],
            ),
      startAction: _phase == _Phase.setup
          ? GameStartAction(
              onTap: _loaded ? _startFromHome : null,
              label: _resumeSelected ? L.t('exitConfirmStay') : null,
            )
          : null,
      hud: _loaded
          ? [
              HudItem(
                label: L.t('level'),
                value:
                    '${_phase == _Phase.setup ? (_resumeSelected ? _draft?.level ?? _ladder.level : _ladder.level) : _played}',
                icon: Icons.flag_outlined,
              ),
            ]
          : const [],
      pauseActions: [
        if (running)
          PauseAction(
            label: L.t('restart'),
            icon: Icons.refresh,
            onPressed: _start,
          ),
      ],
      field: (context, height) => switch (_phase) {
        _Phase.setup =>
          _loaded
              ? SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      GameSetupLead.ranked(
                        slug: widget.kind.slug,
                        icon: _cards
                            ? Icons.style_outlined
                            : Icons.collections_outlined,
                        preview: Center(child: _row(_example)),
                        ladder: _ladder,
                        onPick: (level) => setState(() {
                          _ladder.selectForSetup(level);
                          _resumeSelected = _draft?.level == level;
                        }),
                      ),
                      if (_draft != null)
                        TextButton(
                          key: const Key('recall-resume-choice'),
                          onPressed: () => setState(
                            () => _resumeSelected = !_resumeSelected,
                          ),
                          child: Text(
                            _resumeSelected
                                ? L.t('sdkNewGame')
                                : L.t('exitConfirmStay'),
                          ),
                        ),
                      Text(
                        L.t(widget.kind.ruleKey),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              : const Center(child: CircularProgressIndicator()),
        _Phase.show ||
        _Phase.hold ||
        _Phase.recall => _active(round!, eraseInFooter),
        _Phase.result => SizedBox(
          height: height,
          child: LevelResult.rankedRound(
            passed: round!.passed,
            countedWin: _counted,
            settled: _settled,
            playedLevel: _played,
            ladder: _ladder,
            score: '${round.hits} / ${round.sequence.length}',
            details: _row(round.sequence),
            next: _start,
            nextLabel: round.passed && _played == widget.kind.boards.length
                ? L.t('retry')
                : null,
            settings: _setup,
          ),
        ),
      },
    );
  }

  Future<void> _showRules() async {
    final release = holdGame();
    try {
      await showGameRules(context, title: _title, ruleText: _rules);
    } finally {
      release();
    }
  }

  Future<void> _lesson() async {
    final release = holdGame();
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => LessonPlayerScreen(
            title: _title,
            rule: _rules,
            steps: [
              LessonStep(text: _rules),
              LessonStep(techniqueKey: widget.kind.ruleKey),
              LessonStep(text: L.t('spatialLabSolved')),
            ],
            board: (_, _, step) => Center(
              child: IgnorePointer(
                child: _row(
                  step == 1 ? _example.take(1).toList() : _example,
                  total: _example.length,
                ),
              ),
            ),
          ),
        ),
      );
    } finally {
      release();
    }
  }

  Widget _active(RecallRound round, bool eraseInFooter) => Column(
    key: const Key('order-recall-field'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: 56,
        child: Center(
          child: Text(
            L.t(_phase == _Phase.recall ? widget.kind.ruleKey : 'memorize'),
            textAlign: TextAlign.center,
          ),
        ),
      ),
      Expanded(
        child: Center(
          child: switch (_phase) {
            _Phase.show => _row(round.sequence),
            _Phase.recall => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Column(
                children: [
                  _row(round.selected, total: round.sequence.length),
                  const SizedBox(height: 12),
                  if (_cards) ...[
                    Wrap(
                      spacing: 4,
                      children: [
                        for (final suit in Suit.values)
                          SizedBox(
                            width: 56,
                            height: 52,
                            child: ChoiceChip(
                              key: ValueKey('recall-suit-${suit.index}'),
                              showCheckmark: false,
                              labelPadding: EdgeInsets.zero,
                              label: Text(
                                suit.glyph,
                                style: const TextStyle(fontSize: 23),
                              ),
                              selected: _suit == suit,
                              onSelected: (_) {
                                setState(() => _suit = suit);
                                _persist();
                              },
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_suit case final suit?)
                      _choices([
                        for (var rank = 0; rank < 13; rank++)
                          suit.index * 13 + rank,
                      ], round),
                  ] else
                    _choices(round.pictureChoices, round),
                  if (!eraseInFooter)
                    IconButton(
                      key: const Key('recall-erase'),
                      tooltip: L.t('a11yErase'),
                      onPressed: round.selected.isEmpty ? null : _undo,
                      icon: const Icon(Icons.backspace_outlined),
                    ),
                ],
              ),
            ),
            _ => const Icon(
              Icons.hourglass_empty,
              key: Key('order-retention'),
              size: 36,
            ),
          },
        ),
      ),
    ],
  );

  Widget _choices(List<int> ids, RecallRound round) => Wrap(
    spacing: 4,
    runSpacing: 4,
    alignment: WrapAlignment.center,
    children: [
      for (final id in ids)
        SizedBox.square(
          dimension: _cards ? 48 : 52,
          child: FilledButton(
            key: ValueKey('recall-pick-$id'),
            style: answerControlStyle(context),
            onPressed: round.selected.contains(id) ? null : () => _pick(id),
            child: _token(id, size: _cards ? 33 : 42),
          ),
        ),
    ],
  );

  Widget _row(List<int> ids, {int? total}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: LayoutBuilder(
      builder: (_, constraints) {
        final slots = total ?? ids.length;
        final cell = slots == 0
            ? 44.0
            : ((constraints.maxWidth - (slots - 1) * 6) / slots)
                  .clamp(32.0, _cards ? 54.0 : 66.0)
                  .toDouble();
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < slots; i++)
              SizedBox.square(
                key: ValueKey('recall-slot-$i'),
                dimension: cell,
                child: i < ids.length
                    ? _token(ids[i], size: cell - 8)
                    : _cards
                    ? const Center(child: CardFace.back(width: 32, height: 42))
                    : const Center(
                        child: Icon(Icons.circle_outlined, size: 18),
                      ),
              ),
          ],
        );
      },
    ),
  );

  Widget _token(int id, {required double size}) => Center(
    child: _cards
        ? CardFace(card: recallCard(id), width: size * .8, height: size * 1.13)
        : ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.asset(
              'assets/championship_art/recall-${pictureAssets[id]}.webp',
              key: ValueKey('recall-picture-$id'),
              semanticLabel: pictures[id],
              width: size,
              height: size,
            ),
          ),
  );
}
