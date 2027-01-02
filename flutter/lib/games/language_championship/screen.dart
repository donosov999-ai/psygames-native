import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/app_haptics.dart';
import '../../shell/attention_controls.dart';
import '../../shell/audio_host.dart';
import '../../shell/aux_action.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/listening_prompt.dart';
import '../../shell/shared_state.dart';
import '../../shell/voice.dart';
import 'rounds.dart';
import 'progress.dart';

enum ChampionshipGame {
  rule('/games/language-rule'),
  meaning('/games/meaning-sets'),
  scene('/games/listen-scene');

  const ChampionshipGame(this.route);
  final String route;

  String get title => switch (this) {
    rule => L.t('pgChampRule'),
    meaning => L.t('pgChampMeaning'),
    scene => L.t('pgChampScene'),
  };

  String get description => switch (this) {
    rule => L.t('pgChampRuleDesc'),
    meaning => L.t('pgChampMeaningDesc'),
    scene => L.t('pgChampSceneDesc'),
  };
}

class LanguageChampionshipScreen extends StatefulWidget {
  const LanguageChampionshipScreen({
    super.key,
    required this.state,
    required this.game,
    this.voice,
  });

  final SharedState state;
  final ChampionshipGame game;
  final VoiceLayer? voice;

  @override
  State<LanguageChampionshipScreen> createState() =>
      _LanguageChampionshipState();
}

class _LanguageChampionshipState extends State<LanguageChampionshipScreen>
    with WidgetsBindingObserver {
  LanguageChampionshipContent? _content;
  List<RuleRound> get _rules => _content?.rules ?? const [];
  List<MeaningRound> get _meanings => _content?.meanings ?? const [];
  final _selected = <int>[];
  late final _haptics = AppHaptics(widget.state);
  late final _voice = widget.voice ?? AudioHost.offlineVoice(widget.state);
  late final _audio = ListeningPromptController(
    isVisible: () =>
        mounted && _foreground && (ModalRoute.of(context)?.isCurrent ?? true),
    onChange: () {
      if (mounted) setState(() {});
    },
  );

  late String _language = switch (L.locale) {
    'en' => 'es',
    'es' => 'en',
    'de' => 'en',
    _ => 'en',
  };
  late final VoidCallback _removeHoldListener;
  bool _foreground = true;
  bool _started = false;
  bool _saving = false;
  bool _loadFailed = false;
  bool _saveFailed = false;
  bool _solved = false;
  bool _mistake = false;
  bool _roundHadMistake = false;
  int _index = 0;
  LevelLadder? _ladder;
  GameTimer? _advanceTimer;

  bool get _isAudio => widget.game == ChampionshipGame.scene;
  LanguageSeriesProgress get _progress => LanguageSeriesProgress(
    widget.state,
    _isAudio ? '${widget.game.name}_$_language' : widget.game.name,
  );
  int get _total => switch (widget.game) {
    ChampionshipGame.rule => _rules.length,
    ChampionshipGame.meaning => _meanings.length,
    ChampionshipGame.scene => sceneRounds[_language]!.length,
  };
  bool get _finished => _started && _index == _total;
  String _gloss(Gloss text) => localizedGloss(text, L.locale);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _removeHoldListener = onGameHold((_) {
      scheduleMicrotask(() {
        if (mounted) _syncPlayback();
      });
    });
    unawaited(_loadCourse(start: GamePreset.autostart || _progress.transient));
  }

  Future<void> _loadCourse({bool start = false}) async {
    final progress = _progress;
    late final LevelLadder ladder;
    try {
      if (!_isAudio) _content = await LanguageChampionshipContent.load();
      if (!mounted || _progress.series != progress.series) return;
      ladder = await progress.ladder(_total);
    } on FormatException {
      if (mounted) setState(() => _loadFailed = true);
      return;
    } on TypeError {
      if (mounted) setState(() => _loadFailed = true);
      return;
    } on FlutterError {
      if (mounted) setState(() => _loadFailed = true);
      return;
    }
    if (!mounted || _progress.series != progress.series) return;
    setState(() {
      _loadFailed = false;
      _ladder = ladder;
    });
    if (start) await _start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncPlayback();
  }

  void _syncPlayback() {
    if (!_isAudio) return;
    if (_foreground && !isGameHeld()) {
      _audio.resume(needsPrompt: false);
    } else {
      _stopAudio();
    }
  }

  void _stopAudio() {
    final wasPlaying = _audio.playing;
    _audio.suspend();
    if (wasPlaying) unawaited(_voice.cancel());
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _removeHoldListener();
    WidgetsBinding.instance.removeObserver(this);
    if (_isAudio) {
      if (_audio.playing) unawaited(_voice.cancel());
      _audio.dispose();
    }
    super.dispose();
  }

  Future<void> _start({bool restart = false}) async {
    final ladder = _ladder;
    if (_saving || ladder == null) return;
    _advanceTimer?.cancel();
    if (restart && !await _save(0)) return;
    if (!mounted) return;
    if (_isAudio) {
      if (_audio.playing) unawaited(_voice.cancel());
      _audio.clear();
      _audio.resume(needsPrompt: false);
    }
    setState(() {
      _started = true;
      final cursor = _progress.read(_total);
      _index = _progress.transient || ladder.isReplay || cursor < _total
          ? ladder.level - 1
          : _total;
      _selected.clear();
      _solved = false;
      _mistake = false;
      _roundHadMistake = false;
    });
  }

  void _play(SceneRound round) {
    if (_audio.playing || !_foreground || isGameHeld()) return;
    _audio.present(
      ListeningPrompt(
        play: (current) => _voice.speak(
          round.phrase,
          _language,
          stillCurrent: current,
          requireSystemVoice: true,
        ),
        cancelPlayback: _voice.cancel,
      ),
    );
  }

  Future<bool> _save(int cursor) async {
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      await _progress.record(
        _ladder!,
        cursor,
        _total,
        errors: _roundHadMistake ? 1 : 0,
      );
      return true;
    } on StateError {
      if (mounted) setState(() => _saveFailed = true);
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _answer(bool correct) {
    if (_solved || !_foreground || isGameHeld()) return;
    setState(() {
      _solved = correct;
      _mistake = !correct;
      _roundHadMistake |= !correct;
    });
    unawaited(correct ? _haptics.win() : _haptics.miss());
    if (!correct) return;
    unawaited(_saveSolved());
  }

  void _chooseToken(RuleRound round, int token) {
    if (_solved || _selected.contains(token)) return;
    if (round.tokens[token] != round.answer[_selected.length]) {
      _answer(false);
      return;
    }
    setState(() {
      _selected.add(token);
      _mistake = false;
    });
    if (_selected.length == round.answer.length) {
      _answer(true);
    } else {
      unawaited(_haptics.hit());
    }
  }

  Future<void> _saveSolved() async {
    final index = _index;
    if (!_solved || _saving || !await _save(index + 1) || !mounted) return;
    _advanceTimer?.cancel();
    _advanceTimer = gameTimeout(const Duration(milliseconds: 1600), () {
      if (mounted && _solved && _index == index) _next();
    });
  }

  void _next() {
    if (_isAudio) {
      if (_audio.playing) unawaited(_voice.cancel());
      _audio.clear();
    }
    setState(() {
      _index++;
      _selected.clear();
      _solved = false;
      _mistake = false;
      _roundHadMistake = false;
    });
  }

  @override
  Widget build(BuildContext context) => GameShell(
    title: widget.game.title,
    onLesson: !_started && _ladder != null ? _openLesson : null,
    levelMap: _ladder != null && !_progress.transient,
    setupLadder: _started ? null : _ladder,
    onSetupLevelChanged: () => setState(() {}),
    playLevel: _started && !_progress.transient && !_saving
        ? (level) async {
            await _ladder!.pick(level);
            if (!mounted) return;
            await _start();
          }
        : null,
    allowFavorite: false,
    allowPause: _started && !_finished,
    onBack: () => Navigator.of(context).maybePop(),
    onRules: () async {
      final release = holdGame();
      try {
        await showDialog<void>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(widget.game.title),
            content: Text(widget.game.description),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialog).pop(),
                child: Text(L.t('close')),
              ),
            ],
          ),
        );
      } finally {
        release();
      }
    },
    startAction: _started
        ? null
        : GameStartAction(
            key: const Key('language-champ-start'),
            onTap: _ladder == null ? null : () => _start(),
          ),
    pauseActions: [
      PauseAction(
        label: L.t('restart'),
        icon: Icons.refresh,
        onPressed: () => _start(restart: true),
      ),
    ],
    hud: _started && !_finished
        ? [
            HudItem(
              label: L.t('round'),
              value: '${_index + 1}/$_total',
              icon: Icons.flag_outlined,
            ),
          ]
        : const [],
    auxRow: _started && !_finished && (_isAudio || _saveFailed)
        ? AuxBar(
            children: [
              if (_isAudio)
                AuxAction(
                  key: const Key('language-champ-play'),
                  onPressed: _audio.playing || _solved
                      ? null
                      : () => _play(sceneRounds[_language]![_index]),
                  icon: Icons.volume_up_outlined,
                  label: L.t('pgChampListen'),
                ),
              if (_saveFailed && _solved)
                AuxAction(
                  key: const Key('language-champ-save-retry'),
                  icon: Icons.refresh,
                  label: L.t('retry'),
                  onPressed: _saveSolved,
                ),
            ],
          )
        : null,
    field: (context, height) => SizedBox(
      height: height,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: _board(context),
        ),
      ),
    ),
  );

  Future<void> _openLesson() {
    final language = _language;
    final level = _ladder?.level ?? 1;
    DemoTrial languageExample(RuleRound round) => DemoTrial(
      text: '',
      art: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final example in round.examples)
            Text('${_gloss(example.meaning)} → ${example.form}'),
          const SizedBox(height: 8),
          Text(_gloss(round.prompt)),
        ],
      ),
      rule: _gloss(round.rule),
      answer: round.answer.join(' '),
    );
    DemoTrial meaningExample(MeaningRound round) => DemoTrial(
      text: '',
      art: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('A · ${_gloss(round.a)}'),
          Text('B · ${_gloss(round.b)}'),
          _Diagram(round.answer),
        ],
      ),
      rule: widget.game.description,
      answer: _relationLabel(round.answer),
    );
    DemoTrial listeningExample(SceneRound round) => DemoTrial(
      text: '',
      art: _ScenePicture(round.answer),
      rule: widget.game.description,
      playAudio: (current) async {
        final played = await _voice.speak(
          round.phrase,
          language,
          stillCurrent: current,
          requireSystemVoice: true,
        );
        return played || !current() ? null : round.phrase;
      },
      stopAudio: _voice.cancel,
    );
    return openDemoLesson(
      context,
      title: widget.game.title,
      markRound: false,
      trials: switch (widget.game) {
        ChampionshipGame.rule => [
          languageExample(_rules[level % _rules.length]),
        ],
        ChampionshipGame.meaning => [
          meaningExample(_meanings[level % _meanings.length]),
        ],
        ChampionshipGame.scene => [
          listeningExample(
            sceneRounds[language]![level % sceneRounds[language]!.length],
          ),
        ],
      },
    );
  }

  Widget _board(BuildContext context) {
    if (_loadFailed) {
      return Text(L.t('languageTrailLoadError'), textAlign: TextAlign.center);
    }
    if (_finished) {
      return LevelResult(
        passed: true,
        score: '$_total / $_total',
        onNext: () => _start(restart: true),
        nextLabel: L.t('restart'),
        auto: false,
      );
    }
    if (!_started || _finished) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _finished ? L.t('done') : widget.game.description,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (!_finished) ...[
            const SizedBox(height: 16),
            Center(
              child: switch (widget.game) {
                ChampionshipGame.rule => const Text('vek  ·  ▢  ·  lum'),
                ChampionshipGame.meaning => const _Diagram(Relation.overlap),
                ChampionshipGame.scene => const _ScenePicture(Scene.trainRain),
              },
            ),
          ],
          if (_saveFailed)
            Text(L.t('pgChampSaveFailed'), textAlign: TextAlign.center),
          if (_finished) ...[
            const SizedBox(height: 12),
            Text('$_total / $_total', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => _start(restart: true),
              child: Text(L.t('restart')),
            ),
          ] else if (_isAudio) ...[
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'de', label: Text('Deutsch')),
                ButtonSegment(value: 'es', label: Text('Español')),
              ],
              selected: {_language},
              onSelectionChanged: (choice) {
                setState(() {
                  _language = choice.single;
                  _ladder = null;
                });
                unawaited(_loadCourse());
              },
            ),
          ],
        ],
      );
    }
    final parts = switch (widget.game) {
      ChampionshipGame.rule => _ruleBoard(_rules[_index]),
      ChampionshipGame.meaning => _meaningBoard(_meanings[_index]),
      ChampionshipGame.scene => _sceneBoard(sceneRounds[_language]![_index]),
    };
    final status = _saveFailed
        ? L.t('pgChampSaveFailed')
        : _solved
        ? L.t('a11yCorrect')
        : (_mistake ? L.t('incorrect') : '');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...parts,
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            status.isEmpty ? ' ' : status,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  Widget _roundExplanation(String text) => SizedBox(
    height: MediaQuery.textScalerOf(context).scale(48),
    child: _solved
        ? Center(child: Text(text, textAlign: TextAlign.center, maxLines: 3))
        : null,
  );

  // These are equivalent answer choices. Use the shared neutral glass treatment
  // in Aurora, without making any option appear more important than the rest.
  ButtonStyle? _choiceStyle({double height = 48}) {
    if (GameShell.auroraFrameOf(context) == null) return null;
    return attentionControlStyle(context).copyWith(
      minimumSize: WidgetStatePropertyAll(Size(64, height)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 8),
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
    );
  }

  List<Widget> _ruleBoard(RuleRound round) => [
    for (final example in round.examples)
      Text(
        '${_gloss(example.meaning)} → ${example.form}',
        textAlign: TextAlign.center,
      ),
    const SizedBox(height: 14),
    Text(_gloss(round.prompt), textAlign: TextAlign.center),
    const SizedBox(height: 8),
    Text(
      List.generate(
        round.answer.length,
        (i) => i < _selected.length ? round.tokens[_selected[i]] : '▢',
      ).join('  '),
      key: const Key('language-rule-response'),
      textAlign: TextAlign.center,
    ),
    Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (i, token) in round.tokens.indexed)
          OutlinedButton(
            key: ValueKey('language-rule-$token'),
            style: _choiceStyle(),
            onPressed: _solved || _selected.contains(i)
                ? null
                : () => _chooseToken(round, i),
            child: Text(token),
          ),
      ],
    ),
    _roundExplanation(_gloss(round.rule)),
  ];

  List<Widget> _meaningBoard(MeaningRound round) => [
    Text('A · ${_gloss(round.a)}', textAlign: TextAlign.center),
    Text('B · ${_gloss(round.b)}', textAlign: TextAlign.center),
    const SizedBox(height: 8),
    Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final relation in round.choices)
          OutlinedButton(
            key: ValueKey('language-meaning-${relation.name}'),
            style: _choiceStyle(height: 60),
            onPressed: _solved ? null : () => _answer(relation == round.answer),
            child: Semantics(
              label: _relationLabel(relation),
              child: ExcludeSemantics(child: _Diagram(relation)),
            ),
          ),
      ],
    ),
    _roundExplanation(_relationLabel(round.answer)),
  ];

  List<Widget> _sceneBoard(SceneRound round) => [
    const Icon(Icons.hearing, size: 32),
    SizedBox(
      height: 72,
      child: Center(
        child: ListeningPromptStatus(
          controller: _audio,
          soundOn: _voice.soundOn(),
        ),
      ),
    ),
    Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final scene in round.choices)
          OutlinedButton(
            key: ValueKey('language-scene-${scene.name}'),
            style: _choiceStyle(height: 86),
            onPressed: _solved || !_audio.canAnswer || _audio.failed
                ? null
                : () => _answer(scene == round.answer),
            child: _ScenePicture(scene),
          ),
      ],
    ),
    _roundExplanation(round.phrase),
  ];
}

String _relationLabel(Relation relation) => switch (relation) {
  Relation.inside => L.t('pgChampInside'),
  Relation.apart => L.t('pgChampApart'),
  Relation.overlap => L.t('pgChampOverlap'),
  Relation.same => L.t('pgChampSame'),
};

class _Diagram extends StatelessWidget {
  const _Diagram(this.relation);
  final Relation relation;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    Widget circle(String label, double size, double x, double y, Color color) =>
        Positioned(
          left: x,
          top: y,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
              color: color.withValues(alpha: .14),
            ),
            child: Text(label),
          ),
        );
    return SizedBox(
      width: 76,
      height: 60,
      child: Stack(
        children: switch (relation) {
          Relation.inside => [
            circle('', 54, 11, 3, colors.correct),
            circle('A', 24, 26, 18, colors.inkPlaced),
            const Positioned(top: 4, left: 22, child: Text('B')),
          ],
          Relation.apart => [
            circle('A', 32, 3, 14, colors.inkPlaced),
            circle('B', 32, 41, 14, colors.correct),
          ],
          Relation.overlap => [
            circle('A', 42, 3, 9, colors.inkPlaced),
            circle('B', 42, 31, 9, colors.correct),
          ],
          Relation.same => [circle('A=B', 54, 11, 3, colors.inkPlaced)],
        },
      ),
    );
  }
}

class _ScenePicture extends StatelessWidget {
  const _ScenePicture(this.scene);
  final Scene scene;

  @override
  Widget build(BuildContext context) {
    final label = switch (scene) {
      Scene.redCup => L.t('pgChampRedCup'),
      Scene.blueCup => L.t('pgChampBlueCup'),
      Scene.redBowl => L.t('pgChampRedBowl'),
      Scene.blueBowl => L.t('pgChampBlueBowl'),
      Scene.trainRain => L.t('pgChampTrainRain'),
      Scene.trainSun => L.t('pgChampTrainSun'),
      Scene.busRain => L.t('pgChampBusRain'),
      Scene.busSun => L.t('pgChampBusSun'),
      Scene.catUnder => L.t('pgChampCatUnder'),
      Scene.catOn => L.t('pgChampCatOn'),
      Scene.dogUnder => L.t('pgChampDogUnder'),
      Scene.dogOn => L.t('pgChampDogOn'),
    };
    return SizedBox(
      width: 78,
      height: 78,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset(
          'assets/championship_art/scene-${scene.name}.webp',
          key: ValueKey('language-scene-art-${scene.name}'),
          semanticLabel: label,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
