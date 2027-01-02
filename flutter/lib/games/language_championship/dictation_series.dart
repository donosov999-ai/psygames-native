import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/app_haptics.dart';
import '../../shell/audio_host.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/listening_prompt.dart';
import '../../shell/shared_state.dart';
import '../../shell/voice.dart';
import 'dictation_rounds.dart';
import 'progress.dart';

enum DictationSeriesKind {
  facts,
  words;

  String get route => '/games/dictation?mode=championship-$name';

  String get title => switch (this) {
    facts => L.t('pgChampDictFacts'),
    words => L.t('pgChampDictWords'),
  };
}

/// Alternative sessions launched from the existing Dictation setup.
/// Their learning cursors belong to the chosen bank and course.
class DictationSeriesScreen extends StatefulWidget {
  const DictationSeriesScreen({
    super.key,
    required this.state,
    required this.kind,
    this.voice,
  });

  final SharedState state;
  final DictationSeriesKind kind;
  final VoiceLayer? voice;

  @override
  State<DictationSeriesScreen> createState() => _DictationSeriesState();
}

class _DictationSeriesState extends State<DictationSeriesScreen>
    with WidgetsBindingObserver {
  late final _voice = widget.voice ?? AudioHost.offlineVoice(widget.state);
  late final _haptics = AppHaptics(widget.state);
  late final _audio = ListeningPromptController(
    isVisible: () =>
        mounted && _foreground && (ModalRoute.of(context)?.isCurrent ?? true),
    onChange: () {
      if (mounted) setState(() {});
    },
  );
  final _entry = TextEditingController();
  late String _language = L.locale == 'en' ? 'es' : 'en';
  late final VoidCallback _removeHoldListener;
  GameTimer? _advanceTimer;
  bool _foreground = true;
  bool _started = false;
  bool _correct = false;
  bool _wrong = false;
  bool _saving = false;
  bool _saveFailed = false;
  int _index = 0;
  bool _roundHadError = false;
  LevelLadder? _ladder;

  bool get _facts => widget.kind == DictationSeriesKind.facts;
  String get _instruction =>
      _facts ? L.t('pgChampEnterFact') : L.t('pgChampEnterWord');
  int get _length => _facts
      ? factDictation[_language]!.length
      : wordDictation[_language]!.length;
  bool get _finished => _index == _length;
  bool get _canAnswer =>
      !_correct && !_saving && _audio.canAnswer && !_audio.failed;

  InputDecoration? _answerDecoration(BuildContext context) {
    if (GameShell.auroraFrameOf(context) == null) return null;
    final inks = GamePlaySurface.boardOf(context);
    OutlineInputBorder border(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      filled: true,
      fillColor: _canAnswer ? inks.cell : inks.cellAlt,
      prefixIcon: Icon(Icons.keyboard_outlined, color: inks.notesInk),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(inks.boardLineStrong),
      enabledBorder: border(_wrong ? inks.wrong : inks.boardLineStrong),
      disabledBorder: border(inks.boardLine),
      focusedBorder: border(_wrong ? inks.wrong : inks.selected, width: 2),
    );
  }

  DictationPrompt get _prompt {
    if (_facts) return factDictation[_language]![_index];
    final word = wordDictation[_language]![_index];
    return (spoken: word, answers: [word]);
  }

  LanguageSeriesProgress get _progress => LanguageSeriesProgress(
    widget.state,
    'dictation_${widget.kind.name}_$_language',
  );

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
    final ladder = await progress.ladder(_length);
    if (!mounted || progress.series != _progress.series) return;
    setState(() => _ladder = ladder);
    if (start) _showRound(ladder.level - 1);
  }

  void _start() {
    final ladder = _ladder;
    if (ladder == null) return;
    _showRound(
      _progress.read(_length) == _length && !ladder.isReplay
          ? _length
          : ladder.level - 1,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncPlayback();
  }

  void _syncPlayback() {
    if (_foreground && !isGameHeld()) {
      _audio.resume(needsPrompt: false);
    } else {
      if (_audio.playing) unawaited(_voice.cancel());
      _audio.suspend();
    }
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _removeHoldListener();
    WidgetsBinding.instance.removeObserver(this);
    if (_audio.playing) unawaited(_voice.cancel());
    _audio.dispose();
    _entry.dispose();
    super.dispose();
  }

  void _showRound(int index) {
    _advanceTimer?.cancel();
    if (_audio.playing) unawaited(_voice.cancel());
    _audio.clear();
    _entry.clear();
    setState(() {
      _index = index;
      _started = true;
      _correct = false;
      _wrong = false;
      _roundHadError = false;
      _saveFailed = false;
    });
  }

  void _play() {
    if (!_foreground || isGameHeld() || _audio.playing) return;
    final spoken = _prompt.spoken;
    _audio.present(
      ListeningPrompt(
        play: (current) => _voice.speak(
          spoken,
          _language,
          stillCurrent: current,
          requireSystemVoice: true,
        ),
        cancelPlayback: _voice.cancel,
      ),
    );
  }

  Future<bool> _save(int cursor) async {
    if (_saving) return false;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      await _progress.record(
        _ladder!,
        cursor,
        _length,
        errors: _roundHadError ? 1 : 0,
      );
      return true;
    } on StateError {
      if (mounted) setState(() => _saveFailed = true);
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _acceptEntry(String text, {bool submitted = false}) {
    if (!_canAnswer || !_foreground || isGameHeld() || text.trim().isEmpty) {
      return;
    }
    final guess = normalizeDictationEntry(text);
    final correct = _prompt.answers
        .map(normalizeDictationEntry)
        .contains(guess);
    // A partial spelling is not a mistake. The keyboard's Done action is an
    // explicit end of input for an incorrect entry; a valid spelling counts on its own.
    if (!correct && !submitted) {
      if (_wrong) setState(() => _wrong = false);
      return;
    }
    setState(() {
      _correct = correct;
      _wrong = !correct;
      _roundHadError |= !correct;
    });
    if (correct) {
      FocusScope.of(context).unfocus();
      unawaited(_haptics.win());
      unawaited(_saveSolved());
    } else {
      unawaited(_haptics.miss());
    }
  }

  Future<void> _saveSolved() async {
    final index = _index;
    if (!_correct || _saving || !await _save(index + 1) || !mounted) return;
    _advanceTimer?.cancel();
    _advanceTimer = gameTimeout(const Duration(milliseconds: 1600), () {
      if (mounted && _correct && _index == index) _showRound(index + 1);
    });
  }

  Future<void> _restart() async {
    if (await _save(0) && mounted) _showRound(0);
  }

  @override
  Widget build(BuildContext context) {
    final playing = _started && !_finished;
    return GameShell(
      title: widget.kind.title,
      allowFavorite: false,
      allowPause: playing,
      levelMap: _ladder != null && !_progress.transient,
      setupLadder: _started ? null : _ladder,
      onSetupLevelChanged: () => setState(() {}),
      playLevel: _started && !_progress.transient && !_saving
          ? (level) async {
              await _ladder!.pick(level);
              if (mounted) _showRound(_ladder!.level - 1);
            }
          : null,
      onBack: () => Navigator.of(context).maybePop(),
      onRules: () async {
        final release = holdGame();
        try {
          await showDialog<void>(
            context: context,
            builder: (dialog) => AlertDialog(
              title: Text(widget.kind.title),
              content: Text(_instruction),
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
              key: const Key('dictation-series-start'),
              onTap: _ladder == null ? null : _start,
            ),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: _restart,
        ),
      ],
      hud: playing
          ? [
              HudItem(
                label: L.t('round'),
                value: '${_index + 1}/$_length',
                icon: Icons.flag_outlined,
              ),
            ]
          : const [],
      auxRow: playing
          ? AuxBar(
              children: [
                AuxAction(
                  key: const Key('dictation-series-play'),
                  onPressed: _audio.playing || _correct ? null : _play,
                  icon: Icons.volume_up_outlined,
                  label: L.t('pgChampListen'),
                ),
                if (_saveFailed && _correct)
                  AuxAction(
                    key: const Key('dictation-series-save-retry'),
                    onPressed: _saveSolved,
                    icon: Icons.refresh,
                    label: L.t('retry'),
                  ),
              ],
            )
          : null,
      field: (context, height) => SizedBox(
        height: height,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: _finished
                  ? [
                      LevelResult(
                        passed: true,
                        score: '$_length / $_length',
                        nextLabel: L.t('restart'),
                        onNext: _restart,
                        auto: false,
                      ),
                    ]
                  : playing
                  ? [
                      Text(_instruction),
                      SizedBox(
                        height: 64,
                        child: Center(
                          child: ListeningPromptStatus(
                            controller: _audio,
                            soundOn: _voice.soundOn(),
                          ),
                        ),
                      ),
                      TextField(
                        key: const Key('dictation-series-input'),
                        decoration: _answerDecoration(context),
                        enabled: _canAnswer,
                        controller: _entry,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.done,
                        // Only an accepted answer dismisses the keyboard. A
                        // submitted mistake can be corrected immediately.
                        onEditingComplete: () {},
                        onChanged: _acceptEntry,
                        onSubmitted: (value) =>
                            _acceptEntry(value, submitted: true),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: MediaQuery.textScalerOf(context).scale(48),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _saveFailed
                                ? L.t('pgChampSaveFailed')
                                : _correct
                                ? _prompt.spoken
                                : _wrong
                                ? L.t('incorrect')
                                : ' ',
                            maxLines: 3,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ]
                  : [
                      Text(
                        _finished
                            ? '$_length / $_length'
                            : L.t('pgChampChooseCourse'),
                      ),
                      if (!_finished) ...[
                        const SizedBox(height: 8),
                        const Icon(Icons.hearing, size: 32),
                        const SizedBox(height: 8),
                        Text(_instruction, textAlign: TextAlign.center),
                      ],
                      if (_saveFailed) Text(L.t('pgChampSaveFailed')),
                      const SizedBox(height: 12),
                      if (_finished)
                        FilledButton(
                          onPressed: _restart,
                          child: Text(L.t('restart')),
                        )
                      else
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
            ),
          ),
        ),
      ),
    );
  }
}
