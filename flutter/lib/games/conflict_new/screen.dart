import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/attention_controls.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/direction_pad.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/level_ladder.dart';
import '../../shell/l10n.dart';
import '../../shell/resume_store.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import 'model.dart';

const conflictGameRoutes = <ConflictGame, String>{
  ConflictGame.numberSize: '/games/conflict-number-size',
  ConflictGame.nestedShapes: '/games/conflict-nested-shapes',
  ConflictGame.opposite: '/games/conflict-opposite',
  ConflictGame.oddDigit: '/games/conflict-odd-digit',
};

const conflictGameKeys = <ConflictGame, String>{
  ConflictGame.numberSize: 'conflictNumberSize',
  ConflictGame.nestedShapes: 'conflictNestedShapes',
  ConflictGame.opposite: 'conflictOpposite',
  ConflictGame.oddDigit: 'conflictOddDigit',
};

// Explicit list for the generated Flutter dictionaries: rules are selected dynamically.
const conflictNewKeys = <String>[
  'conflictNumberSize',
  'conflictNestedShapes',
  'conflictOpposite',
  'conflictOddDigit',
  'conflictRuleValue',
  'conflictRuleSize',
  'conflictRuleOuter',
  'conflictRuleInner',
  'conflictRuleDirect',
  'conflictRuleReverse',
  'conflictRuleUnique',
  'conflictTryAgain',
  'stroopExtended',
  'flankerExtended',
  'simonExtended',
  'switchingExtended',
];

const _ruleKeys = <ConflictRule, String>{
  ConflictRule.value: 'conflictRuleValue',
  ConflictRule.size: 'conflictRuleSize',
  ConflictRule.outer: 'conflictRuleOuter',
  ConflictRule.inner: 'conflictRuleInner',
  ConflictRule.direct: 'conflictRuleDirect',
  ConflictRule.reverse: 'conflictRuleReverse',
  ConflictRule.unique: 'conflictRuleUnique',
};

const _symbols = <String, String>{
  'circle': '●',
  'square': '■',
  'triangle': '▲',
  'left': '←',
  'right': '→',
  'up': '↑',
  'down': '↓',
};

class ConflictNewScreen extends StatefulWidget {
  const ConflictNewScreen({
    super.key,
    required this.state,
    required this.game,
    this.seed,
  });

  final SharedState state;
  final ConflictGame game;
  final int? seed;

  @override
  State<ConflictNewScreen> createState() => _ConflictNewScreenState();
}

class _ConflictNewScreenState extends State<ConflictNewScreen> {
  static const _rounds = 8;
  bool get _shapes => widget.game == ConflictGame.nestedShapes;
  bool get _arrows => widget.game == ConflictGame.opposite;
  bool get _useHudCue => (_shapes || _arrows) && !GamePreset.isWarmup;

  late final _gameId = 'conflict_${widget.game.name}';
  late final _ladder = LevelLadder(
    gameId: _gameId,
    store: SharedLevelStore(widget.state),
    maxLevel: conflictLevelCounts[widget.game]!,
  );
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  late final _feedback = AnswerFeedback(
    widget.state,
    adapter: StandardAnswerFeedbackAdapter(
      position: _useHudCue ? AnswerCuePosition.hud : AnswerCuePosition.center,
    ),
  );
  late final _resume = ResumeStore(widget.state, _gameId, 1);
  late final _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
  bool _ready = false;
  bool _playing = false;
  bool _wrong = false;
  bool _busy = false;
  bool _won = false;
  int _level = 1;
  int _index = 0;
  int _mistakes = 0;
  int _seed = 0;
  Future<void> _writes = Future.value();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    final saved = _personal ? _resume.peek() : null;
    final savedLevel = saved?['level'];
    if (savedLevel is int &&
        savedLevel >= 1 &&
        savedLevel <= _ladder.best &&
        savedLevel <= _ladder.maxLevel) {
      _ladder.restoreAttemptLevel(savedLevel);
    }
    setState(() {
      _level = _completion.playingLevel;
      _ready = true;
    });
  }

  void _start({bool restore = true}) {
    _completion.reset();
    final saved = restore && _personal ? _resume.peek() : null;
    final savedIndex = saved?['index'];
    final savedMistakes = saved?['mistakes'];
    final savedSeed = saved?['seed'];
    setState(() {
      _level = _completion.playingLevel;
      _index =
          saved?['level'] == _level &&
              savedIndex is int &&
              savedIndex >= 0 &&
              savedIndex < _rounds
          ? savedIndex
          : 0;
      _playing = true;
      _wrong = false;
      _busy = false;
      _won = false;
      _mistakes =
          saved?['level'] == _level &&
              savedMistakes is int &&
              savedMistakes >= 0
          ? savedMistakes
          : 0;
      _seed =
          saved?['level'] == _level &&
              savedSeed is int &&
              savedSeed >= 0 &&
              savedSeed < 36
          ? savedSeed
          : (widget.seed ?? Random().nextInt(36)) % 36;
    });
    if (_personal && !restore) _writes = _writes.then((_) => _resume.clear());
  }

  Future<void> _answer(String answer) async {
    if (_busy || !_playing || _won) return;
    final trial = _trial(_index + 1);
    final isRight = answer == trial.correct;
    final finishesLevel = isRight && _index + 1 == _rounds;
    setState(() => _busy = true);
    // The final correct answer keeps its visual cue; the completion owns
    // the only haptic for that tap, as with other auto-credited boards.
    await _feedback.show(answer, trial.correct, haptic: !finishesLevel);
    if (!mounted) return;
    if (!isRight) {
      setState(() {
        _wrong = true;
        _mistakes++;
        _busy = false;
      });
      _saveProgress();
      return;
    }
    if (_index + 1 < _rounds) {
      setState(() {
        _index++;
        _wrong = false;
        _busy = false;
      });
      _saveProgress();
      return;
    }
    await _writes;
    if (_personal) await _resume.clear();
    if (!mounted) return;
    final stars = _mistakes <= 1 ? 3 : (_mistakes <= 3 ? 2 : 1);
    await _completion.saveInlineWin(stars: stars);
    if (!mounted) return;
    setState(() {
      _won = true;
      _busy = false;
    });
  }

  void _saveProgress() {
    if (!_personal) return;
    final snapshot = <String, Object?>{
      'level': _level,
      'index': _index,
      'mistakes': _mistakes,
      'seed': _seed,
    };
    _writes = _writes.then((_) => _resume.save(snapshot));
  }

  ConflictTrial _trial(int index) =>
      conflictTrial(widget.game, _level, (index + _seed) % 36);

  @override
  void dispose() {
    _completion.dispose();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Center(child: CircularProgressIndicator());
    final trial = _trial(_playing ? _index + 1 : 0);
    final rules = switch (widget.game) {
      ConflictGame.numberSize => [ConflictRule.value, ConflictRule.size],
      ConflictGame.nestedShapes => [ConflictRule.outer, ConflictRule.inner],
      ConflictGame.opposite => [ConflictRule.direct, ConflictRule.reverse],
      ConflictGame.oddDigit => [ConflictRule.unique],
    };
    return GameRuleText(
      text: rules.map((rule) => L.t(_ruleKeys[rule]!)).join('\n'),
      child: _shell(trial),
    );
  }

  Widget _shell(ConflictTrial trial) {
    return GameShell(
      title: L.t(conflictGameKeys[widget.game]!),
      onLesson: !_playing ? _openLesson : null,
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$_level/${conflictLevelCounts[widget.game]}',
          icon: Icons.trending_up,
        ),
        if (_playing)
          HudItem(
            label: L.t('round'),
            value: '${_index + 1}/$_rounds',
            icon: Icons.layers_outlined,
          ),
      ],
      allowPause: _playing,
      attentionPlayfield: true,
      attentionPlayfieldMaxSize: _playing && _shapes
          ? const Size(344, 336)
          : null,
      hudTrailing: _playing && _useHudCue
          ? AnswerFeedbackHudCue(feedback: _feedback)
          : null,
      setupLadder: _playing ? null : _ladder,
      onSetupLevelChanged: _playing
          ? null
          : () => setState(() => _level = _completion.playingLevel),
      startAction: _playing
          ? null
          : GameStartAction(key: const Key('conflict-start'), onTap: _start),
      field: (context, height) => _playing
          ? _playField(context, trial)
          : SetupScroll(
              height: height,
              shellOwnsStart: true,
              onStart: null,
              children: [
                GameSetupLead.ranked(
                  slug: Uri.parse(conflictGameRoutes[widget.game]!)
                      .pathSegments
                      .last,
                  icon: Icons.psychology_alt,
                  preview: _stimulus(trial),
                  ladder: _ladder,
                  onPick: (level) => setState(() {
                    _ladder.selectForSetup(level);
                    _level = _completion.playingLevel;
                  }),
                ),
                Text(L.t(_ruleKeys[trial.rule]!), textAlign: TextAlign.center),
              ],
            ),
      toolbar: !_playing
          ? null
          : _won
          ? _completion.inlineResult(
              context,
              playNext: () => _start(restore: false),
            )
          : _answerBar(trial),
    );
  }

  Future<void> _openLesson() {
    final examples = switch (widget.game) {
      ConflictGame.numberSize || ConflictGame.nestedShapes => [(4, 0), (5, 1)],
      ConflictGame.opposite => [(1, 0), (5, 2)],
      ConflictGame.oddDigit => [(1, 0), (4, 3)],
    };
    return openDemoLesson(
      context,
      title: L.t(conflictGameKeys[widget.game]!),
      markRound: false,
      trials: [
        for (final (level, index) in examples)
          _lessonTrial(conflictTrial(widget.game, level, index)),
      ],
    );
  }

  DemoTrial _lessonTrial(ConflictTrial trial) => DemoTrial(
    text: '',
    art: _stimulus(trial),
    ruleKey: _ruleKeys[trial.rule],
    answer: _symbols[trial.correct] ?? trial.correct,
  );

  Widget _playField(BuildContext context, ConflictTrial trial) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          L.t(_ruleKeys[trial.rule]!),
          key: const Key('conflict-rule'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Center(
            key: const Key('conflict-stimulus'),
            child: _shapes
                ? LayoutBuilder(
                    builder: (context, slot) => FittedBox(
                      fit: BoxFit.scaleDown,
                      child: KeyedSubtree(
                        key: const Key('conflict-shape-pattern'),
                        child: _nested(
                          trial,
                          scale: (slot.biggest.shortestSide * .85 / 135)
                              .clamp(.85, 1.42)
                              .toDouble(),
                        ),
                      ),
                    ),
                  )
                : _stimulus(trial),
          ),
        ),
        Visibility(
          visible: _wrong,
          maintainState: true,
          maintainAnimation: true,
          maintainSize: true,
          child: Semantics(
            liveRegion: true,
            child: Text(L.t('conflictTryAgain'), textAlign: TextAlign.center),
          ),
        ),
      ],
    ),
  );

  Widget _stimulus(ConflictTrial trial) {
    if (widget.game == ConflictGame.nestedShapes) return _nested(trial);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (trial.distractors.isNotEmpty)
            Text(
              _symbols[trial.distractors.first]!,
              style: const TextStyle(fontSize: 32),
            ),
          for (final (index, value) in trial.items.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                _symbols[value] ?? value,
                style: TextStyle(
                  fontSize:
                      54 * (trial.emphasis.isEmpty ? 1 : trial.emphasis[index]),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          if (trial.distractors.isNotEmpty)
            Text(
              _symbols[trial.distractors.last]!,
              style: const TextStyle(fontSize: 32),
            ),
        ],
      ),
    );
  }

  Widget _nested(ConflictTrial trial, {double scale = 1}) {
    final outer = trial.items[0];
    final inner = trial.items[1];
    if (!trial.showInner) {
      return Text(_symbols[outer]!, style: TextStyle(fontSize: 110 * scale));
    }
    if (!trial.showOuter) {
      return Text(_symbols[inner]!, style: TextStyle(fontSize: 40 * scale));
    }
    bool visible(int row, int col) => switch (outer) {
      'circle' => (row - 2) * (row - 2) + (col - 2) * (col - 2) <= 5,
      'triangle' => (col - 2).abs() <= row ~/ 2,
      _ => true,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < 5; row++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var col = 0; col < 5; col++)
                SizedBox(
                  width: 27 * scale,
                  height: 27 * scale,
                  child: Center(
                    child: Text(
                      visible(row, col) ? _symbols[inner]! : '',
                      style: TextStyle(fontSize: 21 * scale),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _answerBar(ConflictTrial trial) => SafeArea(
    top: false,
    child: _arrows
        ? Builder(builder: (context) => _directionPad(context, trial))
        : AttentionActionRow(
            children: [
              for (final option in trial.options)
                AnswerMark(
                  radius: attentionControlRadius,
                  feedback: _feedback,
                  value: option,
                  child: AttentionAction(
                    buttonKey: ValueKey('conflict-answer-$option'),
                    onPressed: _busy ? null : () => _answer(option),
                    label: _symbols[option] ?? option,
                  ),
                ),
            ],
          ),
  );

  Widget _directionPad(BuildContext context, ConflictTrial trial) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
    child: DirectionPad(
      buttonStyle: attentionControlStyle(context),
      cell: attentionActionHeightOf(context),
      gap: 8,
      rowGap: 8,
      emptyKey: const Key('conflict-empty-direction'),
      buttonWrapper: (direction, button) => AnswerMark(
        radius: attentionControlRadius,
        feedback: _feedback,
        value: direction.name,
        child: button,
      ),
      slots: {
        for (final option in trial.options)
          PadDirection.values.byName(option): DirectionPadAction(
            key: ValueKey('conflict-answer-$option'),
            onPressed: _busy ? null : () => _answer(option),
          ),
      },
    ),
  );
}
