import 'package:flutter/material.dart';

import '../../../shell/audio_host.dart';
import '../../../shell/authored_hub_trail.dart';
import '../../../shell/game_shell.dart';
import '../../../shell/game_preset.dart';
import '../../../shell/hub_trail_setup.dart';
import '../../../shell/l10n.dart';
import '../../../shell/level_ladder.dart';
import '../../../shell/level_result.dart';
import '../../../shell/shared_state.dart';
import '../../../shell/trail_step_preview.dart';
import '../../../shell/voice.dart';
import '../../../shell/voice_system.dart';
import '../../anagrams/board.dart';
import '../../anagrams/hub_group.dart';
import '../../vocab_srs/model.dart';
import '../../vocab_srs/shared_deck_store.dart';
import '../../words_hub/championship/screen.dart' show championshipWordGroup;
import '../bilingual.dart';
import '../lang_names.dart';
import '../learning_profile.dart';
import 'course.dart';
import 'progress.dart';
import 'words_steps.dart';

typedef _TrailResult = ({int level, int stars, RecordedLevelJourney? journey});

class LanguageTrailScreen extends StatefulWidget {
  const LanguageTrailScreen({
    super.key,
    required this.state,
    this.course,
    this.voice,
    this.initialTarget,
    this.initialBase,
    this.modePicker,
    this.standalone = false,
    this.fixedTask,
  });
  final SharedState state;
  final LanguageTrailCourse? course;
  final VoiceLayer? voice;
  final String? initialTarget;
  final String? initialBase;
  final Widget? modePicker;
  final bool standalone;
  final String? fixedTask;

  @override
  State<LanguageTrailScreen> createState() => _LanguageTrailScreenState();
}

class _LanguageTrailScreenState extends State<LanguageTrailScreen> {
  late final _profile = widget.state.activeProfile;
  late final _interfaceLanguage = widget.state.language;
  VoiceLayer? _voice;
  VoiceLayer get _narrator => _voice ??=
      widget.voice ??
      VoiceLayer(
        soundOn: () => appSoundOn(widget.state),
        backend: SystemVoiceBackend(),
      );
  late final _learning = LearningStore(widget.state, now: DateTime.now);
  late final Future<LanguageTrailCourse> _loaded = widget.course == null
      ? LanguageTrailCourse.load()
      : Future.value(widget.course);
  late final Future<LangNames> _names = LangNames.load();
  late final _oldSelectionKey = SharedState.gamePreferenceKey(
    'language_trail_selection_v1',
  );
  late final _selectionKey = widget.standalone
      ? SharedState.gamePreferenceKey('words_trail_selection_v1')
      : _oldSelectionKey;
  late final _bilingualKey = SharedState.gamePreferenceKey(
    'words_trail_bilingual_v1',
  );
  late final _secondKey = SharedState.gamePreferenceKey(
    'words_trail_second_v1',
  );
  late List<String> _selection =
      (widget.state.get(_selectionKey) ?? widget.state.get(_oldSelectionKey))
          ?.split(':') ??
      const [];
  late bool _bilingual = widget.state.get(_bilingualKey) == '1';
  late String? _wantedSecond = widget.state.get(_secondKey);
  LanguageTrailProgress? _progress;
  _TrailResult? _result;
  String get _title => widget.standalone ? L.t('wordsGroup') : L.t('vocabSrs');
  bool get _graded => widget.standalone || widget.fixedTask != null;
  bool _playing = false;
  bool _busy = false;
  bool _saveFailed = false;
  bool _soundFailed = false;

  String _target(LanguageTrailCourse course) {
    final fixed = widget.fixedTask == null ? '' : GamePreset.str('targetLang');
    if (course.targets.contains(fixed)) return fixed;
    if (_selection.length == 2 && course.targets.contains(_selection[1])) {
      return _selection[1];
    }
    final initial = widget.initialTarget;
    if (initial != null &&
        course.targets.contains(initial) &&
        initial != widget.initialBase) {
      return initial;
    }
    return course.targets.firstWhere((lang) => lang != _interfaceLanguage);
  }

  String _defaultBase(LanguageTrailCourse course, String target) {
    final anchor =
        widget.initialBase ??
        (languageLearningPilot
            ? learningAnchor(widget.state)
            : _interfaceLanguage);
    if (anchor != target && L.locales.contains(anchor)) return anchor;
    return course.targets.firstWhere((lang) => lang != target);
  }

  String _base(LanguageTrailCourse course) {
    final fixed = widget.fixedTask == null ? '' : GamePreset.str('sourceLang');
    if (L.locales.contains(fixed) && fixed != _target(course)) return fixed;
    return _selection.length == 2 &&
            L.locales.contains(_selection[0]) &&
            _selection[0] != _target(course)
        ? _selection[0]
        : _defaultBase(course, _target(course));
  }

  String _secondFor(LanguageTrailCourse course, String base, String target) {
    for (final lang in [_wantedSecond, ...pairFor(base), ...course.targets]) {
      if (lang != null &&
          course.targets.contains(lang) &&
          lang != base &&
          lang != target) {
        return lang;
      }
    }
    throw StateError('No second language for $base/$target');
  }

  String _second(LanguageTrailCourse course) =>
      _secondFor(course, _base(course), _target(course));

  Future<void> _select(LanguageTrailCourse course, String target) async {
    if (_busy || widget.state.activeProfile != _profile) return;
    final pair = [_defaultBase(course, target), target];
    final second = _secondFor(course, pair[0], target);
    setState(() {
      _busy = true;
      _saveFailed = false;
    });
    try {
      await widget.state.set(_selectionKey, pair.join(':'));
      if (widget.standalone) await widget.state.set(_secondKey, second);
      if (!mounted) return;
      setState(() {
        _selection = pair;
        _wantedSecond = second;
        _progress = null;
      });
    } catch (error, stack) {
      debugPrint('Language trail selection: $error\n$stack');
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _selectSecond(LanguageTrailCourse course, String second) async {
    if (_busy || widget.state.activeProfile != _profile) return;
    if (second == _base(course) || second == _target(course)) return;
    setState(() {
      _busy = true;
      _saveFailed = false;
    });
    try {
      await widget.state.set(_secondKey, second);
      if (!mounted) return;
      setState(() => _wantedSecond = second);
    } catch (error, stack) {
      debugPrint('Language trail second language: $error\n$stack');
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeBilingual(LanguageTrailCourse course, bool value) async {
    if (_busy || widget.state.activeProfile != _profile) return;
    final second = _second(course);
    setState(() {
      _busy = true;
      _saveFailed = false;
    });
    try {
      await widget.state.set(_bilingualKey, value ? '1' : '0');
      if (value) await widget.state.set(_secondKey, second);
      if (!mounted) return;
      setState(() {
        _bilingual = value;
        _wantedSecond = second;
      });
    } catch (error, stack) {
      debugPrint('Language trail bilingual: $error\n$stack');
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _storageKey(LanguageTrailCourse course) {
    final personal = LanguageTrailProgress.keyFor(
      _profile,
      _base(course),
      _target(course),
    );
    final task = widget.fixedTask;
    return task == null
        ? personal
        : LanguageTrailProgress.guestKey(
            _profile,
            _base(course),
            _target(course),
            GamePreset.str('ladderGame'),
            task,
          );
  }

  @override
  void initState() {
    super.initState();
    if (widget.fixedTask != null) _openFixed();
  }

  Future<void> _openFixed() async {
    try {
      final course = await _loaded;
      if (!mounted || widget.state.activeProfile != _profile) return;
      final stage = course.stages.firstWhere((s) => s.key == widget.fixedTask);
      await _begin(course, _read(course), stage);
    } on StateError {
      if (mounted) setState(() => _saveFailed = true);
    }
  }

  LanguageTrailProgress _read(LanguageTrailCourse course) =>
      _progress ??
      LanguageTrailProgress.read(widget.state, _storageKey(course));

  Future<void> _save(
    LanguageTrailCourse course,
    LanguageTrailProgress next, {
    required bool playing,
    Future<void> Function()? beforeSave,
    _TrailResult? result,
  }) async {
    if (_busy || widget.state.activeProfile != _profile) return;
    final storage = _storageKey(course);
    setState(() {
      _busy = true;
      _saveFailed = false;
      _soundFailed = false;
    });
    try {
      await _voice?.cancel();
      if (!mounted || widget.state.activeProfile != _profile) return;
      await beforeSave?.call();
      await next.save(widget.state, storage);
      if (!mounted || widget.state.activeProfile != _profile) return;
      setState(() {
        _progress = next;
        _playing = playing;
        _result = result;
      });
      if (widget.fixedTask != null && result != null) {
        LevelLadder.reportOutcome(
          result.stars > 0,
          stars: result.stars,
          gameId: 'language_trail',
        );
      }
    } catch (error, stack) {
      debugPrint('Language trail save: $error\n$stack');
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _begin(
    LanguageTrailCourse course,
    LanguageTrailProgress progress,
    TrailStage stage,
  ) async {
    if (progress.attempt != null) {
      setState(() => _playing = true);
      return;
    }
    await _save(
      course,
      progress.withAttempt(
        TrailAttempt(
          key: stage.key,
          prompts: course.prompts(stage, _target(course), _base(course)),
        ),
      ),
      playing: true,
      beforeSave: widget.fixedTask != null
          ? null
          : () => widget.state.set(
              _selectionKey,
              '${_base(course)}:${_target(course)}',
            ),
    );
  }

  Future<void> _answer(
    LanguageTrailCourse course,
    LanguageTrailProgress progress,
    TrailAttempt attempt,
    String choice,
  ) async {
    final correct = choice == attempt.current.answer;
    if (_graded && !correct && attempt.misses >= 2) {
      final index = course.stages.indexWhere(
        (stage) => stage.key == attempt.key,
      );
      await _save(
        course,
        LanguageTrailProgress(stars: progress.stars),
        playing: false,
        result: (level: index + 1, stars: 0, journey: null),
      );
      return;
    }
    final next = progress.withAttempt(attempt.answer(correct));
    final card = attempt.current.cardId;
    final result = next.attempt == null
        ? _completed(course, next, attempt)
        : null;
    await _save(
      course,
      widget.fixedTask != null && result != null
          ? const LanguageTrailProgress()
          : next,
      playing: next.attempt != null,
      result: result,
      beforeSave: widget.fixedTask == null && correct && card != null
          ? () => _registerFirstAnswer(course, card)
          : null,
    );
  }

  _TrailResult _completed(
    LanguageTrailCourse course,
    LanguageTrailProgress progress,
    TrailAttempt played,
  ) {
    final index = course.stages.indexWhere((stage) => stage.key == played.key);
    final nextKey = progress.nextIn(course)?.key;
    final stars = progress.stars[played.key]!;
    final opensNext =
        index + 1 < course.stages.length &&
        course.stages[index + 1].key == nextKey;
    return (
      level: index + 1,
      stars: stars,
      // An inserted board may still be pending before the completed one.
      // In that case show the actual credits without inventing a forward unlock.
      journey: opensNext
          ? RecordedLevelJourney(
              from: index + 1,
              to: index + 2,
              last: course.stages.length,
              earnedStars: stars,
              stars: {
                for (final (position, stage) in course.stages.indexed)
                  if (progress.stars[stage.key] case final int count)
                    position + 1: count,
              },
            )
          : null,
    );
  }

  void _returnToMap() => setState(() => _result = null);

  Future<void> _registerFirstAnswer(
    LanguageTrailCourse course,
    String card,
  ) async {
    final target = _target(course);
    final base = _base(course);
    final srs = VocabSrs(
      vocab: course.vocabulary,
      baseLang: base,
      targetLang: target,
      store: languageLearningPilot
          ? _learning.decks
          : SharedDeckStore(widget.state),
    );
    if (languageLearningPilot) await _learning.loadCourse();
    final queue = await srs.buildQueue(1, includeAllNew: true);
    // A replay, a restored answer or an already scheduled card must not
    // postpone its due date just because it appeared on a fixed board.
    if (!queue.fresh.any((entry) => entry.id == card)) return;
    final word = (lang: target, id: studyCardId(base, card));
    if (languageLearningPilot) {
      if (!await _learning.show(word)) return;
      await _learning.answer(word, WordEvidence.recognition, true);
    }
    await srs.gradeCard(card, Grade.good);
  }

  Future<void> _listen(LanguageTrailCourse course, TrailAttempt attempt) async {
    final voice = _narrator;
    await voice.cancel();
    final text = attempt.current.spoken;
    if (text == null || !mounted || _progress?.attempt != attempt) return;
    final ok = await voice.speak(
      text,
      _target(course),
      requireSystemVoice: true,
      stillCurrent: () => mounted && _playing && _progress?.attempt == attempt,
    );
    if (mounted && _progress?.attempt == attempt) {
      setState(() => _soundFailed = !ok);
    }
  }

  void _back() {
    if (_busy) return;
    if (widget.fixedTask != null) {
      Navigator.of(context).pop();
      return;
    }
    if (!_playing) {
      Navigator.of(context).maybePop();
      return;
    }
    _voice?.cancel();
    setState(() {
      _playing = false;
      _soundFailed = false;
      _saveFailed = false;
    });
  }

  @override
  void dispose() {
    _voice?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _loaded,
    builder: (context, snapshot) {
      final course = snapshot.data;
      if (snapshot.hasError) return _broken();
      if (course == null) {
        return GameShell(
          title: _title,
          allowPause: false,
          field: (_, _) => const Center(child: CircularProgressIndicator()),
        );
      }
      try {
        if (widget.standalone && widget.fixedTask == null) {
          return _words(course);
        }
        final progress = _read(course);
        if (_result case final result?) {
          return _outcome(course, progress, result);
        }
        final current = widget.fixedTask == null
            ? progress.nextIn(course)
            : course.stages.where((s) => s.key == widget.fixedTask).firstOrNull;
        final attempt = progress.attempt;
        if (_playing && current != null && attempt != null) {
          return _game(course, progress, current, attempt);
        }
        if (widget.fixedTask != null) {
          return _saveFailed || current == null
              ? _broken()
              : GameShell(
                  title: _title,
                  allowPause: false,
                  field: (_, _) =>
                      const Center(child: CircularProgressIndicator()),
                );
        }
        return _map(course, progress, current);
      } on FormatException {
        return _broken();
      } on TypeError {
        return _broken();
      } on StateError {
        return _broken();
      }
    },
  );

  Widget _words(LanguageTrailCourse course) {
    final base = _base(course);
    final target = _target(course);
    final second = _second(course);
    final host =
        'words_hub_trail_${base}_$target${_bilingual ? '_$second' : ''}';
    final anagrams = anagramHubGroup(
      widget.state.activeProfile,
      language: base,
      includeHexa: widget.state.wordLanguage == base,
    );
    final semantic = semanticSortHubGroup(base);
    return AuthoredHubTrail(
      key: ValueKey(host),
      state: widget.state,
      host: host,
      title: _title,
      startKey: const Key('language-trail-start'),
      setupOptions: _languageOptions(course),
      composition: AuthoredTrailComposition(
        hubRoute: '/games/words-hub',
        trailRoute: '/games/words-trail',
        // Let a newly selected language pair begin with an exercise that uses
        // both languages. Saved steps and profile exclusions still win.
        preferredFirst: _bilingual ? '/games/vocab-srs' : null,
        additionalCards: wordsHubCards(widget.state.wordLanguage, trailLanguage: base),
        modeGroups: [
          anagrams,
          semantic,
          ?championshipWordGroup(widget.state.wordLanguage),
        ],
        displayGroups: {
          for (final route in anagrams.routes)
            route: (id: '/games/anagrams', label: L.t('anagrams')),
          for (final route in semantic.routes)
            route: (id: '/games/semantic-sort', label: L.t('semanticSort')),
        },
        nonDefaultGames: const {'/games/phonemic-fluency', '/games/story-recall'},
      ),
      hasResume: (id) => languageCourseHasAttempt(
        widget.state,
        _profile,
        host,
        id,
        languages: {base, target, if (_bilingual) second},
      ),
      adaptive: true,
      load: () async {
        final additional = await additionalWordGames(target: target);
        await importWordsTrail(
          widget.state,
          course,
          profile: _profile,
          host: host,
          base: base,
          target: target,
        );
        return collectWordsPlaylists(
          course,
          base: base,
          target: target,
          secondTarget: _bilingual ? second : null,
          bilingual: _bilingual,
          optionalGames: additional,
        );
      },
    );
  }

  Widget _outcome(
    LanguageTrailCourse course,
    LanguageTrailProgress progress,
    _TrailResult result,
  ) {
    final passed = result.stars > 0;
    if (widget.fixedTask != null) {
      return GameShell(
        title: L.t(course.stages[result.level - 1].mode.title),
        allowPause: false,
        onBack: _back,
        field: (_, _) => LevelResult.adapt(
          LevelOutcomeAdapter(
            passed: passed,
            playedLevel: result.level,
            earnedStars: passed ? result.stars : null,
            playNext: _back,
            auto: false,
          ),
        ),
      );
    }
    final next = passed
        ? progress.nextIn(course)
        : course.stages[result.level - 1];
    final finished = widget.standalone && next == null;
    return GameShell(
      title: _title,
      allowPause: false,
      onBack: _returnToMap,
      field: (_, _) => LevelResult.adapt(
        LevelOutcomeAdapter(
          passed: passed,
          playedLevel: result.level,
          earnedStars: passed ? result.stars : null,
          recordedJourney: result.journey,
          playNext: finished
              ? null
              : widget.standalone
              ? () => _begin(course, progress, next!)
              : _returnToMap,
          unavailable: finished
              ? (message: L.t('outcomeAllLevelsComplete'), detail: null)
              : null,
          leave: _returnToMap,
        ),
      ),
    );
  }

  Widget _broken() => GameShell(
    title: _title,
    allowPause: false,
    field: (_, _) => Column(
      children: [
        ?widget.modePicker,
        Expanded(child: Center(child: Text(L.t('languageTrailLoadError')))),
      ],
    ),
  );

  Widget _map(
    LanguageTrailCourse course,
    LanguageTrailProgress progress,
    TrailStage? current,
  ) => HubTrailSetup(
    title: _title,
    startKey: const Key('language-trail-start'),
    last: course.stages.length,
    current: current == null ? null : course.stages.indexOf(current) + 1,
    stars: {
      for (final (index, stage) in course.stages.indexed)
        index + 1: ?progress.stars[stage.key],
    },
    allowReplay: false,
    busy: _busy,
    onStart: (number) => _begin(course, progress, course.stages[number - 1]),
    previewAt: (number) {
      final stage = course.stages[number - 1];
      return TrailStepPreview(
        taskId: stage.key,
        route: '/games/${stage.mode.id}',
      );
    },
    status: _saveFailed ? Text(L.t('languageTrailSaveError')) : null,
    settings: _languageOptions(course),
  );

  Widget _languageOptions(LanguageTrailCourse course) => Column(
    children: [
      ?widget.modePicker,
      FutureBuilder(
        future: _names,
        builder: (_, snapshot) {
          final names = snapshot.data ?? LangNames.empty;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                key: ValueKey('trail-language-${_target(course)}'),
                initialValue: _target(course),
                decoration: InputDecoration(labelText: L.t('language')),
                items: [
                  for (final lang in course.targets)
                    DropdownMenuItem(
                      value: lang,
                      child: Text(names.name(lang)),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (value) {
                        if (value != null) _select(course, value);
                      },
              ),
              if (widget.standalone) ...[
                SwitchListTile(
                  key: const Key('words-trail-bilingual'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(L.t('bilingualMode')),
                  subtitle: Text(
                    names.bilingualDesc(_target(course), _second(course)),
                  ),
                  value: _bilingual,
                  onChanged: _busy
                      ? null
                      : (value) => _changeBilingual(course, value),
                ),
                if (_bilingual)
                  DropdownButtonFormField<String>(
                    key: ValueKey('words-trail-lang2-${_second(course)}'),
                    initialValue: _second(course),
                    decoration: InputDecoration(
                      labelText: '${L.t('language')} 2',
                    ),
                    items: [
                      for (final lang in course.targets.where(
                        (lang) =>
                            lang != _target(course) && lang != _base(course),
                      ))
                        DropdownMenuItem(
                          value: lang,
                          child: Text(names.name(lang)),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) {
                            if (value != null) _selectSecond(course, value);
                          },
                  ),
              ],
            ],
          );
        },
      ),
    ],
  );

  String _instruction(TrailMode mode) => switch (mode) {
    TrailMode.vocabulary => L.t('vocabSrsHint'),
    TrailMode.sorting => L.t('languageTrailSortHint'),
    TrailMode.anagrams => L.t('anagramClassicHint'),
    TrailMode.lexical => L.t('ldHint'),
    TrailMode.cloze => L.t('clozeHint'),
  };

  String _choice(TrailMode mode, String value) => switch (mode) {
    TrailMode.sorting =>
      value == 'goodsSet_food' ? L.t('goodsSet_food') : L.t('goodsSet_drinks'),
    TrailMode.lexical =>
      value == 'ldWordBtn' ? L.t('ldWordBtn') : L.t('ldNonwordBtn'),
    _ => value,
  };

  Widget _game(
    LanguageTrailCourse course,
    LanguageTrailProgress progress,
    TrailStage stage,
    TrailAttempt attempt,
  ) {
    final prompt = attempt.current;
    final isAnagram = stage.mode == TrailMode.anagrams;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: GameShell(
        title: L.t(stage.mode.title),
        allowPause: false,
        onBack: _back,
        hud: [
          HudItem(
            label: L.t('round'),
            value: '${attempt.index + 1}/${attempt.prompts.length}',
            icon: Icons.tag,
          ),
          if (_graded)
            HudItem(
              label: L.t('errors'),
              value: '${attempt.misses}/3',
              icon: Icons.error_outline,
            ),
        ],
        field: (context, h) => SizedBox(
          height: h,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_instruction(stage.mode), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                if (isAnagram)
                  Text(
                    L.t('languageTrailTranslation'),
                    textAlign: TextAlign.center,
                  ),
                Text(
                  prompt.text,
                  key: const Key('trail-stimulus'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                if (prompt.spoken != null && stage.mode != TrailMode.lexical)
                  IconButton(
                    tooltip: L.t('srsListen'),
                    icon: const Icon(Icons.volume_up_outlined),
                    onPressed: _busy ? null : () => _listen(course, attempt),
                  ),
                if (stage.mode == TrailMode.vocabulary ||
                    prompt.translation != null)
                  ExpansionTile(
                    key: ValueKey((stage.key, attempt.index)),
                    title: Text(L.t('languageTrailTranslation')),
                    children: [Text(prompt.translation ?? prompt.answer)],
                  ),
                if (_soundFailed) Text(L.t('listeningPromptFailed')),
                if (_saveFailed) Text(L.t('languageTrailSaveError')),
                if (attempt.wrong && !isAnagram)
                  Text(L.t('retry'), key: const Key('trail-wrong')),
                if (isAnagram)
                  AnagramBoard(
                    target: prompt.answer,
                    letters: prompt.options,
                    picked: attempt.tiles,
                    fieldHeight: 230,
                    wrong: attempt.wrong,
                    onPick: (index) {
                      if (_busy || attempt.tiles.contains(index)) return;
                      _save(
                        course,
                        progress.withAttempt(
                          attempt.select([...attempt.tiles, index]),
                        ),
                        playing: true,
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
        toolbar: Padding(
          padding: const EdgeInsets.all(12),
          child: isAnagram
              ? Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('trail-clear'),
                        onPressed: _busy || attempt.tiles.isEmpty
                            ? null
                            : () => _save(
                                course,
                                progress.withAttempt(attempt.select(const [])),
                                playing: true,
                              ),
                        child: Text(L.t('clear')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        key: const Key('trail-submit'),
                        onPressed:
                            _busy ||
                                attempt.tiles.length != prompt.options.length
                            ? null
                            : () => _answer(
                                course,
                                progress,
                                attempt,
                                attempt.tiles
                                    .map((index) => prompt.options[index])
                                    .join(),
                              ),
                        child: Text(L.t('check')),
                      ),
                    ),
                  ],
                )
              : LayoutBuilder(
                  builder: (_, constraints) => Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (index, option) in prompt.options.indexed)
                        SizedBox(
                          width: (constraints.maxWidth - 8) / 2,
                          child: FilledButton(
                            key: ValueKey('trail-answer-$index'),
                            onPressed: _busy
                                ? null
                                : () => _answer(
                                    course,
                                    progress,
                                    attempt,
                                    option,
                                  ),
                            child: Text(
                              _choice(stage.mode, option),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
