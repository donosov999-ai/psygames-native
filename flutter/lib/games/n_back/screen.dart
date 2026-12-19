import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/audio_host.dart';
import '../../shell/aux_action.dart';
import '../../shell/boss_round.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_result.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_rules.dart';
import '../../shell/preset_cap.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/voice.dart';
import '../span_hub/trail_seed.dart';
import '../span_hub/trail_checkpoint.dart';
import 'model.dart';

/// N-BACK на общем каркасе — перенос `app/games/n-back.tsx`.
///
/// Проба за пробой загорается клетка (с L9 ещё и звучит буква); человек жмёт
/// «совпадение», когда стимул равен тому, что был N шагов назад. Блок готовится
/// целиком до первого стимула ([NbackGame]), поэтому доля целей и приманок точная.
///
/// 🔴 ЧТО ЧИНИТ ПЕРЕНОС ПОПУТНО (задачи раздела):
///   · 039822b3 — веб писал время партии отметкой Unix (1 789 617 778 с): старт брался
///     из устаревшего замыкания. Здесь длительность — по игровым часам каркаса ([gameNow]),
///     они же стоят на паузе и под разбором; таймеры проб — [gameTimeout];
///   · 177a13df — шаг «Оценки» опознаёт партию по меткам шага дословно и берёт d′ из
///     details: метки и details пишутся ровно как в вебе (`saveSession` n-back.tsx).
enum NbPhase {
  ready,
  playing,
  countEntry,
  countResult,
  done,
  revealed,
  audioUnavailable,
}

enum _NbBeat { first, hide, close }

/// Подписи разбора партии (точность, d′, потоки) — словарь модуля на 12 языков
/// `assets/l10n/n_back.json`, выгрузка `core/i18n.ts` экспортёром эталона.
class NbStrings {
  const NbStrings._(this._map);

  final Map<String, String> _map;

  static const empty = NbStrings._({});

  String t(String key) => _map[key] ?? key;

  /// Для проб: словарь с диска, без rootBundle (ассет, дочитанный в теле пробы, вешает её).
  static NbStrings fromJson(Map<String, dynamic> all, String locale) {
    final one = (all[locale] ?? all['en']) as Map<String, dynamic>?;
    return NbStrings._((one ?? const {}).map((k, v) => MapEntry(k, '$v')));
  }

  static Future<NbStrings> load({AssetBundle? bundle}) async {
    try {
      // Байты, а не loadString: от 50 КБ тот уходит в изолят, и в пробах висит.
      final data = await (bundle ?? rootBundle).load('assets/l10n/n_back.json');
      final all = jsonDecode(
        utf8.decode(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        ),
      ) as Map<String, dynamic>;
      return fromJson(all, L.resolve(L.locale));
    } catch (_) {
      return empty;
    }
  }
}

/// Что видно после партии: точность и d′, в двойном режиме — по каждому потоку порознь.
class NbReadout {
  const NbReadout({
    required this.accuracy,
    required this.dPrime,
    this.audioAccuracy,
    this.audioDPrime,
    this.colorAccuracy,
    this.colorDPrime,
    this.secondAccuracy,
    this.secondDPrime,
  });
  final int accuracy;
  final double dPrime;
  final int? audioAccuracy;
  final double? audioDPrime;
  final int? colorAccuracy;
  final double? colorDPrime;
  final int? secondAccuracy;
  final double? secondDPrime;
}

/// Синий градиента веб-экрана (`#5b86e5`): им горит клетка и подсвечен босс.
const _accent = Color(0xFF5B86E5);
const _nbColors = MemoryStimulusPalette.categories;

/// Личный рекорд серии попаданий — ключ веба (`frontend/src/services/streak.ts`), общий
/// для обеих половин гибрида: `psygames.` хранилище возит (SharedState.extraPrefixes).
const nbBestStreakKey = 'psygames.bestStreak.n_back';

class NBackScreen extends StatefulWidget {
  const NBackScreen({
    super.key,
    required this.state,
    this.voice,
    this.strings,
    this.rng,
  });

  final SharedState state;

  /// Голос второго потока. `null` — общий слой приложения ([AudioHost.voice]).
  final VoiceLayer? voice;

  /// Подписи разбора партии. `null` — из ассета.
  final NbStrings? strings;

  /// Случайность блока и разброса пауз; пробы подставляют семенную.
  final NbRng? rng;

  @override
  State<NBackScreen> createState() => _NBackScreenState();
}

class _NBackScreenState extends State<NBackScreen> with WidgetsBindingObserver {
  late final _answerFeedback = AnswerFeedback(widget.state);
  SpanTrailCheckpoint? _trail;
  int? _seed;
  bool _trailLeaving = false;
  final _trailAnswers = <int>[];

  late LevelLadder _ladder;
  late NbRng _rng;
  VoiceLayer? _voice;
  bool _canSpeak = false;
  NbStrings _strings = NbStrings.empty;

  NbackGame? _game;
  NbPhase _phase = NbPhase.ready;
  int _trials = nbDefaultTrials;
  int _playedLevel = 1;
  bool _outcomeReady = false;
  bool _counted = false;
  int _showMs = 700;
  int _gapMs = 1100;
  bool _lit = false;
  bool _selfPaced = false;
  bool _shapePractice = false;
  bool _colorPractice = false;
  bool _multiPractice = false;
  bool _crossPractice = false;
  bool _reversePractice = false;
  bool _countPractice = false;
  bool _arithmeticPractice = false;
  NbArithmeticGame? _arithmetic;
  int _countAnswer = 0;
  GameTimer? _timer;
  _NbBeat? _beat;
  int? _due;

  /// Начало партии по игровым часам. Длительность — отсюда, а не из отметки старта
  /// в замыкании (039822b3): пауза и разбор в неё не входят.
  int? _startedAt;
  NbPress _lastVisual = NbPress.ignored;
  NbPress _lastAudio = NbPress.ignored;
  NbPress _lastColor = NbPress.ignored;
  NbPress _lastSecond = NbPress.ignored;
  NbReadout? _readout;
  bool? _boss;

  /// Серия попаданий подряд в зрительном потоке и её рекорд — как у веба: попадание +1,
  /// ложная тревога обнуляет, новая партия начинает с нуля, рекорд пишется сразу, а не в
  /// конце партии («побил себя» видно в тот момент, когда это случилось).
  int _streak = 0;
  int? _bestStreak;

  @override
  void initState() {
    super.initState();
    _trail = SpanTrailCheckpoint.capture(widget.state);
    _seed = spanTrailSeed();
    _rng = widget.rng ?? Random().nextDouble;
    if (_trail != null) WidgetsBinding.instance.addObserver(this);
    _ladder = LevelLadder(
      gameId: 'n_back',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  @override
  void dispose() {
    _leaveTrail();
    if (_trail != null) WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _voice?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _saveTrail();
  }

  Future<void> _boot() async {
    await _ladder.load();
    final voice = widget.voice ?? await AudioHost.voice(widget.state);
    // Буквы — английские имена; нечем говорить — двойной режим нечестен: итог берётся
    // по худшему потоку, и немой слуховой поток валил бы уровень ни за что.
    final canSpeak = await voice.hasVoice('en');
    final strings = widget.strings ?? await NbStrings.load();
    if (!mounted) return;
    _voice = voice;
    _canSpeak = canSpeak;
    _strings = strings;
    _bestStreak = int.tryParse(widget.state.get(nbBestStreakKey) ?? '');
    if (GamePreset.isPreset) {
      _trials = GamePreset.num('trials', nbDefaultTrials);
    }
    setState(_reset);
    if (GamePreset.autostart) {
      final saved = _trail?.read();
      if (saved != null && _restoreTrail(saved)) return;
      if (saved != null) {
        _trail?.clear();
        setState(_reset);
      }
      _start();
    }
  }

  /// Правила партии: по уровню, а в шаге зарядки и «Оценки» — по шагу.
  void _reset() {
    _timer?.cancel();
    _beat = null;
    _due = null;
    _trailAnswers.clear();
    if (_seed case final seed?) _rng = Random(seed).nextDouble;
    _answerFeedback.clear();
    final level = _ladder.level;
    _playedLevel = level;
    final p = NbLevelParams.of(level);
    final requestedMode = GamePreset.str('nbMode');
    if (requestedMode.isNotEmpty) {
      _shapePractice = requestedMode == 'shape';
      _colorPractice = requestedMode == 'color';
      _multiPractice = requestedMode == 'multi';
      _crossPractice = requestedMode == 'cross';
      _reversePractice = requestedMode == 'reverse';
      _countPractice = requestedMode == 'count';
      _arithmeticPractice = requestedMode == 'arithmetic';
      _selfPaced = requestedMode == 'self';
    }
    late int n;
    late NbModality modality;
    double? lure;
    int? switchEvery;
    if (GamePreset.isPreset) {
      // Шаг объявляет глубину режимом ('2-back'); пресет — потолок желания: больше
      // освоенного + 1 не даём (presetCap, веб `capPresetByLevel`).
      final want =
          nFromModeParam(GamePreset.str('mode', '')) ??
          GamePreset.num('nLevel', 1);
      n = capPresetByLevel(want: want, atLevel: p.n, atTop: level >= 14);
      final wantDual =
          !GamePreset.isQuiet && GamePreset.str('modality', 'single') == 'dual';
      modality = wantDual && _canSpeak ? NbModality.dual : NbModality.single;
      _showMs = 700;
      _gapMs = 1100;
    } else {
      n = p.n;
      final canUseVoice =
          _canSpeak && (_trail == null || (_voice?.soundOn() ?? false));
      modality =
          p.modality == NbModality.dual && !GamePreset.isQuiet && canUseVoice
          ? NbModality.dual
          : NbModality.single;
      _showMs = p.showMs;
      _gapMs = p.gapMs;
      lure = p.lureRate;
      // Ось 9: глубина меняется внутри партии (с L27). Шаг зарядки играет постоянную N.
      switchEvery = p.switchEvery;
    }
    final personalLevel =
        int.tryParse(
          widget.state.get(
                SharedState.levelKey('n_back', widget.state.activeProfile),
              ) ??
              '',
        ) ??
        1;
    final gridLevel = GamePreset.progressive ? personalLevel : level;
    final gridSize = GamePreset.isPreset
        ? 3
        : NbLevelParams.of(gridLevel).gridSize;
    if (_shapePractice ||
        _multiPractice ||
        _countPractice ||
        _arithmeticPractice) {
      modality = NbModality.single;
    }
    if (_arithmeticPractice) switchEvery = null;
    if (_crossPractice) modality = NbModality.dual;
    if (_reversePractice) {
      n = max(2, n);
      modality = NbModality.single;
      switchEvery = null;
    }
    _game = NbackGame(
      n: n,
      trials: _trials,
      modality: modality,
      gridSize: gridSize,
      colorEnabled: _colorPractice,
      multiEnabled: _multiPractice,
      crossEnabled: _crossPractice,
      reverseEnabled: _reversePractice,
      shapeEnabled: _shapePractice,
      farLures: !_reversePractice && !GamePreset.isPreset && p.farLures,
      lureRate: lure,
      switchEvery: switchEvery,
      rng: _rng,
    );
    _arithmetic = _arithmeticPractice
        ? NbArithmeticGame(n: n, trials: _trials, rng: _rng)
        : null;
    _phase = NbPhase.ready;
    _countAnswer = 0;
    _lit = false;
    _lastVisual = NbPress.ignored;
    _lastAudio = NbPress.ignored;
    _lastColor = NbPress.ignored;
    _lastSecond = NbPress.ignored;
    _readout = null;
    _boss = null;
    _startedAt = null;
    if (_trail != null) LessonUsed.reset();
  }

  bool _introOpen = false;

  /// Мягкий старт: на первом уровне обычного режима «Урок» предлагает пробный
  /// заход — сетка 3×3, «1 шаг назад», в своём темпе, в диалоге. Партия по
  /// «Начать» раздаётся как раньше: обучалка её не подменяет.
  Future<void> _openLesson({required List<DemoTrial> trials}) async {
    final plain =
        !(_shapePractice ||
            _colorPractice ||
            _multiPractice ||
            _crossPractice ||
            _reversePractice ||
            _countPractice ||
            _arithmeticPractice ||
            _selfPaced);
    final canPractice =
        plain &&
        _phase == NbPhase.ready &&
        !GamePreset.isPreset &&
        _ladder.level == 1;
    if (!canPractice) {
      final lesson = openDemoLesson(
        context,
        title: L.t('nBack'),
        trials: trials,
      );
      _saveTrail();
      await lesson;
      return;
    }
    if (_introOpen) return;
    _introOpen = true;
    final choice = await askDemoOrPractice(context, 'nb');
    if (mounted && choice == 'demo') {
      await openDemoLesson(context, title: L.t('nBack'), trials: trials);
    } else if (mounted && choice == 'practice') {
      final begin = await showPracticeDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _NBackIntro(),
      );
      if (mounted && begin == true) _start();
    }
    _introOpen = false;
  }

  int _inputMask(NbackGame game) =>
      (game.visualAnswered ? 1 : 0) | (game.audioAnswered ? 2 : 0);

  String _trialSignature(NbackGame g) =>
      '${g.gridSize}/${g.modality.name}/${g.plan.join(",")}/'
      '${g.visual.items.join(",")}/${g.dual ? g.audio.items.join(",") : ""}';

  void _saveTrail() {
    final g = _game;
    final started = _startedAt;
    final due = _due;
    if (_trail == null ||
        _trailLeaving ||
        g == null ||
        g.finished ||
        _phase != NbPhase.playing ||
        started == null ||
        due == null ||
        _beat == null) {
      return;
    }
    final now = gameNow();
    _trail!.write({
      'level': _playedLevel,
      'stimuli': _trialSignature(g),
      'dual': g.dual,
      'beat': _beat!.name,
      'index': g.index,
      'remaining': max(0, due - now),
      'elapsed': max(0, now - started),
      'closed': _trailAnswers,
      'current': _inputMask(g),
    });
  }

  void _leaveTrail() {
    if (_trail == null || _trailLeaving) return;
    _saveTrail();
    _trailLeaving = true;
    _timer?.cancel();
    _voice?.cancel();
  }

  bool _restoreTrail(Map<String, Object?> saved) {
    final g = _game!;
    if (saved['level'] != _playedLevel) return false;
    if (saved['dual'] == true && !g.dual) {
      // The exact saved challenge needs audio. Do not replace it silently
      // with a different, easier sequence when offline/quiet/without a voice.
      setState(() => _phase = NbPhase.audioUnavailable);
      return true;
    }
    if (saved['stimuli'] != _trialSignature(g)) return false;
    try {
      final beat = _NbBeat.values.byName(saved['beat'] as String);
      final index = saved['index'] as int;
      final remaining = saved['remaining'] as int;
      final elapsed = saved['elapsed'] as int;
      final current = saved['current'] as int;
      final closed = (saved['closed'] as List).cast<int>().toList();
      if (remaining < 0 ||
          elapsed < 0 ||
          index < -1 ||
          index >= g.trials ||
          closed.length != max(0, index) ||
          ((index == -1) != (beat == _NbBeat.first)) ||
          (index == -1 && current != 0)) {
        return false;
      }
      var streak = 0;
      ({NbPress visual, NbPress audio}) apply(int input) {
        if (input < 0 ||
            input > (g.dual ? 3 : 1) ||
            (input != 0 && !g.canMatch)) {
          throw const FormatException('Invalid N-back response');
        }
        final visual = (input & 1) == 1 ? g.pressVisual() : NbPress.ignored;
        final audio = (input & 2) == 2 ? g.pressAudio() : NbPress.ignored;
        if (visual == NbPress.falseAlarm) streak = 0;
        if (visual == NbPress.hit) streak += 1;
        return (visual: visual, audio: audio);
      }

      for (final input in closed) {
        g.next();
        apply(input);
        g.closeTrial();
        // The real game draws exactly one gap when the stimulus is hidden.
        jitteredGapMs(_gapMs, _rng);
      }
      final maxWait = switch (beat) {
        _NbBeat.first => 600,
        _NbBeat.hide => _showMs,
        _NbBeat.close => jitteredGapMs(_gapMs, _rng),
      };
      if (remaining > maxWait) return false;
      if (index >= 0) g.next();
      final answer = apply(current);
      if (saved['lesson'] == true) LessonUsed.mark();
      setState(() {
        _phase = NbPhase.playing;
        _lit = beat == _NbBeat.hide;
        _lastVisual = answer.visual;
        _lastAudio = answer.audio;
        _streak = streak;
        _startedAt = gameNow() - elapsed;
        _trailAnswers.addAll(closed);
      });
      _schedule(beat, remaining);
      return true;
    } on ArgumentError {
      return false;
    } on TypeError {
      return false;
    } on FormatException {
      return false;
    }
  }

  void _restart() {
    _trail?.clear();
    setState(_reset);
    if (_trail != null) _start();
  }

  void _schedule(_NbBeat beat, int ms) {
    _timer?.cancel();
    _beat = beat;
    _due = gameNow() + ms;
    _timer = gameTimeout(Duration(milliseconds: ms), () {
      if (!mounted || _phase != NbPhase.playing || _trailLeaving) return;
      _beat = null;
      _due = null;
      switch (beat) {
        case _NbBeat.first:
          _nextTrial();
        case _NbBeat.hide:
          setState(() => _lit = false);
          if (!_selfPaced) {
            _schedule(_NbBeat.close, jitteredGapMs(_gapMs, _rng));
          }
        case _NbBeat.close:
          final g = _game!;
          if (_trail != null) _trailAnswers.add(_inputMask(g));
          g.closeTrial();
          _nextTrial();
      }
    });
    _saveTrail();
  }

  void _start() {
    if (_phase != NbPhase.ready || _game == null) return;
    setState(() => _phase = NbPhase.playing);
    _startedAt = gameNow();
    _streak = 0;
    if (_arithmeticPractice) {
      setState(() => _arithmetic!.next());
      return;
    }
    _schedule(_NbBeat.first, 600);
  }

  void _nextTrial() {
    final g = _game!;
    if (!mounted || _phase != NbPhase.playing) return;
    if (!g.next()) {
      _finish();
      return;
    }
    setState(() {
      _lit = true;
      _lastVisual = NbPress.ignored;
      _lastAudio = NbPress.ignored;
      _lastColor = NbPress.ignored;
      _lastSecond = NbPress.ignored;
    });
    if (g.dual) {
      if (g.crossEnabled || _trail != null) {
        unawaited(
          _say(g.letter!).then((played) {
            if (!played &&
                mounted &&
                !_trailLeaving &&
                identical(_game, g) &&
                (_phase == NbPhase.playing || _phase == NbPhase.done)) {
              _saveTrail();
              _timer?.cancel();
              setState(() {
                _phase = NbPhase.audioUnavailable;
                _lit = false;
              });
            }
          }),
        );
      } else {
        unawaited(_say(g.letter!));
      }
    }
    _schedule(_NbBeat.hide, _showMs);
  }

  void _advanceSelfPaced() {
    if (!_selfPaced ||
        _phase != NbPhase.playing ||
        _lit ||
        _game?.started != true ||
        isGameHeld()) {
      return;
    }
    _game!.closeTrial();
    _nextTrial();
  }

  /// Буква — записью имени буквы; записи нет — системным голосом, как в вебе
  /// (`speakLetterName` падает на синтез). Молчащая буква сделала бы второй поток немым.
  Future<bool> _say(String letter) async {
    final v = _voice;
    if (v == null) return false;
    try {
      if (await v.speakLetter(letter, rate: 1.0)) return true;
      return await v.speak(letter, 'en', rate: 1.2);
    } catch (_) {
      return false;
    }
  }

  void _press({required bool audio}) {
    final g = _game;
    if (g == null ||
        _phase != NbPhase.playing ||
        _trailLeaving ||
        isGameHeld()) {
      return;
    }
    final r = audio ? g.pressAudio() : g.pressVisual();
    if (r == NbPress.ignored) return;
    if (!audio &&
        !_shapePractice &&
        !_colorPractice &&
        !_multiPractice &&
        !_crossPractice &&
        !_reversePractice &&
        !_countPractice &&
        !_arithmeticPractice &&
        !_selfPaced) {
      _countStreak(r);
    }
    final right = r == NbPress.hit;
    unawaited(
      _answerFeedback.show('answer', right ? 'answer' : null, right: right),
    );
    setState(() => audio ? _lastAudio = r : _lastVisual = r);
    _saveTrail();
  }

  void _pressSecond() {
    final g = _game;
    if (g == null || _phase != NbPhase.playing) return;
    final r = g.pressSecond();
    if (r == NbPress.ignored) return;
    final right = r == NbPress.hit;
    unawaited(
      _answerFeedback.show('answer', right ? 'answer' : null, right: right),
    );
    setState(() => _lastSecond = r);
  }

  void _pressColor() {
    final g = _game;
    if (g == null || _phase != NbPhase.playing) return;
    final r = g.pressColor();
    if (r == NbPress.ignored) return;
    final right = r == NbPress.hit;
    unawaited(
      _answerFeedback.show('answer', right ? 'answer' : null, right: right),
    );
    setState(() => _lastColor = r);
  }

  void _countStreak(NbPress r) {
    if (r == NbPress.falseAlarm) {
      _streak = 0;
      return;
    }
    _streak += 1;
    if (!GamePreset.flag('spanTrail') && _streak > (_bestStreak ?? 0)) {
      _bestStreak = _streak;
      unawaited(widget.state.set(nbBestStreakKey, '$_streak'));
    }
  }

  Future<void> _finish() async {
    _timer?.cancel();
    _trail?.clear();
    final g = _game!;
    if (_countPractice) {
      setState(() {
        _phase = NbPhase.countEntry;
        _lit = false;
      });
      return;
    }
    final seconds = ((gameNow() - (_startedAt ?? gameNow())) / 1000).round();
    final v = nbSignalDetection(g.visualCounts);
    final a = g.dual ? nbSignalDetection(g.audioCounts) : null;
    final c = g.colorEnabled ? nbSignalDetection(g.colorCounts) : null;
    final b = g.multiEnabled ? nbSignalDetection(g.secondCounts) : null;
    setState(() {
      _phase = NbPhase.done;
      _outcomeReady = false;
      _counted = false;
      _lit = false;
      _readout = NbReadout(
        accuracy: g.accuracy,
        dPrime: v.dPrime,
        audioAccuracy: a == null ? null : g.audioAccuracy,
        audioDPrime: a?.dPrime,
        colorAccuracy: c == null ? null : g.colorAccuracy,
        colorDPrime: c?.dPrime,
        secondAccuracy: b == null ? null : g.secondAccuracy,
        secondDPrime: b?.dPrime,
      );
    });
    if (_trail == null &&
        (_shapePractice ||
            _colorPractice ||
            _multiPractice ||
            _crossPractice ||
            _reversePractice ||
            _countPractice ||
            _arithmeticPractice ||
            _selfPaced)) {
      setState(() => _outcomeReady = true);
      return;
    }
    /*
     * 🔴 МЕТКИ И DETAILS — КАК В ВЕБЕ (n-back.tsx, saveSession). В шаге «Оценки» партию
     * опознают дословно по difficulty (diff шага) и mode ('2-back'), а метрику домена
     * берут из details.d_prime; вне шага — свои метки игры.
     */
    final preset = GamePreset.isPreset;
    final difficulty = preset
        ? GamePreset.str('diff', 'medium')
        : '${g.n}-back';
    final mode = preset ? '${g.n}-back' : '${g.trials}t-${g.modality.name}';
    final details = <String, Object?>{
      'level': _playedLevel,
      'n': g.n,
      'n_trials': g.trials,
      'hits': g.hits,
      'misses': g.misses,
      'falseAlarms': g.falseAlarms,
      'correctRejections': g.correctRejections,
      'accuracy': g.accuracy,
      'd_prime': v.dPrime,
      'hit_rate': double.parse(v.hitRate.toStringAsFixed(3)),
      'false_alarm_rate': double.parse(v.falseAlarmRate.toStringAsFixed(3)),
      'modality': g.modality.name,
      if (a != null) ...{
        'audio_hits': g.aHits,
        'audio_misses': g.aMisses,
        'audio_falseAlarms': g.aFalseAlarms,
        'audio_correctRejections': g.aCorrectRejections,
        'audio_d_prime': a.dPrime,
        'audio_accuracy': g.audioAccuracy,
        'combined_accuracy': g.combinedAccuracy,
      },
    };
    var counted = false;
    Future<bool> win() async {
      counted = await _ladder.win(
        score: g.score,
        timeSeconds: seconds,
        errors: g.errors,
        mode: mode,
        difficulty: difficulty,
        details: details,
      );
      return counted;
    }

    if (g.passed) {
      final boss = await BossRound.winThenBoss(
        context,
        _ladder,
        type: BossType.counting,
        color: _accent,
        win: win,
      );
      if (mounted && identical(_game, g) && _phase == NbPhase.done) {
        setState(() {
          _boss = boss;
          _counted = counted;
          _outcomeReady = true;
        });
      }
    } else {
      await _ladder.fail(
        score: g.score,
        timeSeconds: seconds,
        errors: g.errors,
        mode: mode,
        difficulty: difficulty,
        details: details,
      );
      if (mounted && identical(_game, g) && _phase == NbPhase.done) {
        setState(() => _outcomeReady = true);
      }
    }
  }

  void _reportTrailPractice(bool passed) {
    if (_trail == null) return;
    LevelLadder.reportOutcome(
      passed,
      gameId: 'n_back',
      trailRun: GamePreset.str('ladderRun'),
    );
  }

  /// «Показать решение»: партия кончается без зачёта, весь блок раскрыт — где было
  /// совпадение n назад, где приманка.
  void _reveal() {
    _timer?.cancel();
    _trail?.clear();
    _voice?.cancel();
    setState(() {
      _phase = NbPhase.revealed;
      _lit = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final calm =
        _phase == NbPhase.ready ||
        _phase == NbPhase.done ||
        _phase == NbPhase.revealed ||
        _phase == NbPhase.audioUnavailable;
    final shown = _arithmeticPractice
        ? min(_arithmetic!.index + 1, g.trials)
        : (g.index < 0 ? 0 : min(g.index + 1, g.trials));
    final home = showPersonalGameHome(_phase == NbPhase.ready);
    final isPractice =
        _shapePractice ||
        _colorPractice ||
        _multiPractice ||
        _crossPractice ||
        _reversePractice ||
        _countPractice ||
        _arithmeticPractice ||
        _selfPaced;
    final shell = GameShell(
      practice: isPractice ? true : null,
      levelMap: _trail == null && !isPractice,
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      levelRule:
          _shapePractice ||
              _colorPractice ||
              _multiPractice ||
              _crossPractice ||
              _reversePractice ||
              _countPractice ||
              _arithmeticPractice ||
              _selfPaced
          ? null
          : LevelRuleSpot(
              gameId: 'n_back',
              level: _ladder.level,
              state: widget.state,
              calm: calm,
            ),
      title: L.t('nBack'),
      onLesson: () => _openLesson(
        trials: _arithmeticPractice
            ? nBackArithmeticLessonTrials(_strings)
            : _countPractice
            ? nBackCountLessonTrials(_strings)
            : _shapePractice
            ? nBackShapeLessonTrials(_strings)
            : _colorPractice
            ? nBackColorLessonTrials(_strings)
            : _multiPractice
            ? nBackMultiLessonTrials(_strings)
            : _crossPractice
            ? nBackCrossLessonTrials(_strings)
            : _reversePractice
            ? nBackReverseLessonTrials(_strings)
            : nBackLessonTrials(gridSize: g.gridSize),
      ),
      hud: [
        // Aurora renders its HUD directly, so include the shared practice label
        // with priority over optional counters on narrow screens.
        if (isPractice && GameShell.auroraFrameOf(context) != null)
          HudItem(
            label: L.t('sudokuPracticeOnly'),
            value: L.t('sudokuPracticeBadge'),
            widthSample: L.t('sudokuPracticeBadge'),
            icon: Icons.school_outlined,
            priority: HudPriority.essential,
          ),
        // Глубина ТЕКУЩЕЙ пробы: с L27 она меняется внутри партии (ось 9).
        HudItem(label: 'N', value: '${g.nHere}', icon: Icons.layers_outlined),
        HudItem(
          label: L.t('round'),
          value: '$shown/${g.trials}',
          icon: Icons.repeat,
        ),
        if (!_countPractice && !_arithmeticPractice)
          HudItem(
            label: L.t('hud_correct'),
            value: '${g.hits + g.aHits}',
            icon: Icons.check_circle_outline,
          ),
        if (!_shapePractice &&
            !_colorPractice &&
            !_multiPractice &&
            !_crossPractice &&
            !_reversePractice &&
            !_countPractice &&
            !_arithmeticPractice &&
            !_selfPaced &&
            (_bestStreak ?? 0) > 0)
          HudItem(
            label: L.t('hud_best'),
            value: '$_bestStreak',
            icon: Icons.emoji_events_outlined,
          ),
        HudItem(
          label: L.t('level'),
          value: '${_ladder.level}',
          icon: Icons.flag_outlined,
        ),
      ],
      field: (context, h) => switch (_phase) {
        NbPhase.ready => _Ready(
          lead: home
              ? GameSetupLead.ranked(
                  slug: 'n-back',
                  icon: Icons.layers_outlined,
                  ladder: _ladder,
                  preview: _arithmeticPractice
                      ? SizedBox(
                          width: 96,
                          height: 96,
                          child: Center(
                            child: Text(
                              '7',
                              style: Theme.of(context).textTheme.displayMedium,
                            ),
                          ),
                        )
                      : _NBackSetupPreview(
                          level: _ladder.level,
                          dual: g.dual,
                          gridSize: g.gridSize,
                          shapePractice: _shapePractice,
                          colorPractice: _colorPractice,
                          multiPractice: _multiPractice,
                          crossPractice: _crossPractice,
                          strings: _strings,
                        ),
                  onPick: (level) => setState(() {
                    _ladder.selectForSetup(level);
                    _reset();
                  }),
                )
              : null,
          game: g,
          preset: GamePreset.isPreset,
          shapeAvailable:
              !GamePreset.isWarmup &&
              !GamePreset.isTransit &&
              !GamePreset.autostart,
          shapePractice: _shapePractice,
          strings: _strings,
          onShapePractice: (value) => setState(() {
            _shapePractice = value;
            if (value) {
              _colorPractice = false;
              _multiPractice = false;
              _crossPractice = false;
              _reversePractice = false;
              _countPractice = false;
              _arithmeticPractice = false;
              _selfPaced = false;
            }
            _reset();
          }),
          colorPractice: _colorPractice,
          onColorPractice: (value) => setState(() {
            _colorPractice = value;
            if (value) {
              _shapePractice = false;
              _multiPractice = false;
              _crossPractice = false;
              _reversePractice = false;
              _countPractice = false;
              _arithmeticPractice = false;
              _selfPaced = false;
            }
            _reset();
          }),
          multiPractice: _multiPractice,
          onMultiPractice: (value) => setState(() {
            _multiPractice = value;
            if (value) {
              _shapePractice = false;
              _colorPractice = false;
              _crossPractice = false;
              _reversePractice = false;
              _countPractice = false;
              _arithmeticPractice = false;
              _selfPaced = false;
            }
            _reset();
          }),
          crossPractice: _crossPractice,
          crossAvailable:
              _canSpeak && !GamePreset.isQuiet && (_voice?.soundOn() ?? false),
          onCrossPractice: (value) => setState(() {
            _crossPractice = value;
            if (value) {
              _shapePractice = false;
              _colorPractice = false;
              _multiPractice = false;
              _reversePractice = false;
              _countPractice = false;
              _arithmeticPractice = false;
              _selfPaced = false;
            }
            _reset();
          }),
          reversePractice: _reversePractice,
          onReversePractice: (value) => setState(() {
            _reversePractice = value;
            if (value) {
              _shapePractice = false;
              _colorPractice = false;
              _multiPractice = false;
              _crossPractice = false;
              _countPractice = false;
              _arithmeticPractice = false;
              _selfPaced = false;
            }
            _reset();
          }),
          countPractice: _countPractice,
          onCountPractice: (value) => setState(() {
            _countPractice = value;
            if (value) {
              _shapePractice = false;
              _colorPractice = false;
              _multiPractice = false;
              _crossPractice = false;
              _reversePractice = false;
              _arithmeticPractice = false;
              _selfPaced = false;
            }
            _reset();
          }),
          selfPaced: _selfPaced,
          onSelfPaced: (value) => setState(() {
            _selfPaced = value;
            if (value) {
              _shapePractice = false;
              _colorPractice = false;
              _multiPractice = false;
              _crossPractice = false;
              _reversePractice = false;
              _countPractice = false;
              _arithmeticPractice = false;
            }
            _reset();
          }),
          arithmeticPractice: _arithmeticPractice,
          onArithmeticPractice: (value) => setState(() {
            _arithmeticPractice = value;
            if (value) {
              _shapePractice = false;
              _colorPractice = false;
              _multiPractice = false;
              _crossPractice = false;
              _reversePractice = false;
              _countPractice = false;
              _selfPaced = false;
            }
            _reset();
          }),
          trials: _trials,
          onTrials: (t) => setState(() {
            _trials = t;
            _reset();
          }),
          onStart: _start,
        ),
        NbPhase.playing =>
          _arithmeticPractice
              ? _ArithmeticPlaying(
                  game: _arithmetic!,
                  gridSize: g.gridSize,
                  position: _stimulusPosition(
                    g,
                    _arithmetic!.index,
                    _arithmetic!.values[_arithmetic!.index],
                  ),
                  strings: _strings,
                )
              : _Playing(
                  game: g,
                  lit: _lit,
                  shapePractice: _shapePractice,
                  countPractice: _countPractice,
                  selfPaced: _selfPaced,
                  strings: _strings,
                ),
        NbPhase.countEntry => LayoutBuilder(
          builder: (context, box) => Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  NbGrid(side: nbGridSide(box.maxWidth), gridSize: g.gridSize),
                  const SizedBox(height: 16),
                  Text(
                    _strings.t('countQuestion'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
            ),
          ),
        ),
        NbPhase.countResult =>
          _arithmeticPractice
              ? LevelResult.adapt(
                  ReportOutcomeAdapter(
                    title: L.t('pausePracticeComplete'),
                    details: Text(
                      _strings
                          .t('arithmeticScore')
                          .replaceAll(
                            '{correct}',
                            '${_arithmetic!.correctCount}',
                          )
                          .replaceAll(
                            '{total}',
                            '${_arithmetic!.trials - _arithmetic!.n}',
                          ),
                      key: const Key('nb-arithmetic-score'),
                    ),
                    action: GameResultAction(
                      label: L.t('retry'),
                      icon: Icons.replay,
                      onTap: () => setState(_reset),
                    ),
                  ),
                )
              : LevelResult.adapt(
                  ReportOutcomeAdapter(
                    title: L.t('pausePracticeComplete'),
                    details: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          L.t(
                            _countAnswer ==
                                    countMatchesVar(g.visual.items, g.plan)
                                ? 'a11yCorrect'
                                : 'incorrect',
                          ),
                          key: const Key('nb-count-verdict'),
                        ),
                        Text(
                          _strings
                              .t('countYourAnswer')
                              .replaceAll('{n}', '$_countAnswer'),
                          key: const Key('nb-count-given'),
                        ),
                        Text(
                          _strings
                              .t('countCorrectAnswer')
                              .replaceAll(
                                '{n}',
                                '${countMatchesVar(g.visual.items, g.plan)}',
                              ),
                          key: const Key('nb-count-correct'),
                        ),
                      ],
                    ),
                    action: GameResultAction(
                      label: L.t('retry'),
                      icon: Icons.replay,
                      onTap: () => setState(_reset),
                    ),
                  ),
                ),
        NbPhase.done => _Done(
          readout: _readout!,
          strings: _strings,
          boss: _boss,
          playedLevel: _playedLevel,
          ladder: _ladder,
          counted: _counted,
          passed: g.passed,
          ready: _outcomeReady,
          shapePractice:
              _shapePractice ||
              _colorPractice ||
              _multiPractice ||
              _crossPractice ||
              _reversePractice ||
              _countPractice ||
              _arithmeticPractice ||
              _selfPaced,
          crossPractice: _crossPractice,
          onAgain: () => setState(_reset),
          onNext: () {
            setState(_reset);
            _start();
          },
        ),
        NbPhase.revealed =>
          _arithmeticPractice
              ? _ArithmeticReview(
                  game: _arithmetic!,
                  strings: _strings,
                  onAgain: () => setState(_reset),
                )
              : NbSolution(
                  game: g,
                  shapePractice: _shapePractice,
                  strings: _strings,
                  onAgain: () => setState(_reset),
                ),
        NbPhase.audioUnavailable => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                L.t('srsPronunciationUnavailable'),
                key: const Key('nb-audio-unavailable'),
                textAlign: TextAlign.center,
              ),
              FilledButton(onPressed: _restart, child: Text(L.t('restart'))),
            ],
          ),
        ),
      },
      auxRow: AuxBar(
        children: [
          AuxAction(
            icon: Icons.lightbulb_outline,
            label: L.t('puzzleShowSolution'),
            onPressed:
                _phase == NbPhase.playing ||
                    _phase == NbPhase.countResult ||
                    (_phase == NbPhase.done && isPractice)
                ? _reveal
                : null,
          ),
          // В паузе — общее «Заново» каркаса (пересоздаёт экран, новая партия с нуля); под «Авророй» только там.
          AuxAction(
            inPause: true,
            icon: Icons.refresh,
            label: L.t('restart'),
            onPressed: _restart,
          ),
        ],
      ),
      toolbar: _phase == NbPhase.countEntry
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('nb-count-minus'),
                    tooltip: _strings.t('countLess'),
                    onPressed: _countAnswer > 0
                        ? () => setState(() => _countAnswer--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '$_countAnswer',
                      key: const Key('nb-count-answer'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  IconButton(
                    key: const Key('nb-count-plus'),
                    tooltip: _strings.t('countMore'),
                    onPressed: _countAnswer < g.trials
                        ? () => setState(() => _countAnswer++)
                        : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 56,
                      child: FilledButton(
                        key: const Key('nb-count-submit'),
                        onPressed: () {
                          _reportTrailPractice(
                            _countAnswer ==
                                countMatchesVar(g.visual.items, g.plan),
                          );
                          setState(() => _phase = NbPhase.countResult);
                        },
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(_strings.t('countSubmit'), maxLines: 1),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          : _phase == NbPhase.playing && _arithmeticPractice
          ? _ArithmeticButtons(
              game: _arithmetic!,
              strings: _strings,
              onNext: () => setState(() {
                final a = _arithmetic!;
                a.next();
                if (a.finished) {
                  _reportTrailPractice(
                    a.correctCount * 10 >= (a.trials - a.n) * 8,
                  );
                  _phase = NbPhase.countResult;
                }
              }),
              onAnswer: (value) => setState(() {
                final a = _arithmetic!;
                a.answer(value);
                if (a.finished) {
                  _reportTrailPractice(
                    a.correctCount * 10 >= (a.trials - a.n) * 8,
                  );
                  _phase = NbPhase.countResult;
                }
              }),
            )
          : _phase == NbPhase.playing && !_countPractice
          ? AnswerMark(
              feedback: _answerFeedback,
              value: 'answer',
              child: _Buttons(
                game: g,
                selfPaced: _selfPaced,
                canAdvance: !_lit && g.started,
                onAdvance: _advanceSelfPaced,
                lastVisual: _lastVisual,
                lastAudio: _lastAudio,
                lastColor: _lastColor,
                lastSecond: _lastSecond,
                onSecond: _pressSecond,
                strings: _strings,
                onColor: _pressColor,
                onVisual: () => _press(audio: false),
                onAudio: () => _press(audio: true),
              ),
            )
          : null,
    );
    if (_trail == null) return shell;
    return PopScope<void>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _leaveTrail();
      },
      child: shell,
    );
  }
}

class _Ready extends StatelessWidget {
  const _Ready({
    required this.game,
    required this.preset,
    required this.shapeAvailable,
    required this.shapePractice,
    required this.strings,
    required this.onShapePractice,
    required this.colorPractice,
    required this.onColorPractice,
    required this.multiPractice,
    required this.onMultiPractice,
    required this.crossPractice,
    required this.crossAvailable,
    required this.onCrossPractice,
    required this.reversePractice,
    required this.onReversePractice,
    required this.countPractice,
    required this.onCountPractice,
    required this.arithmeticPractice,
    required this.onArithmeticPractice,
    required this.selfPaced,
    required this.onSelfPaced,
    required this.trials,
    required this.onTrials,
    required this.onStart,
    this.lead,
  });

  final NbackGame game;
  final bool preset;
  final bool shapeAvailable;
  final bool shapePractice;
  final NbStrings strings;
  final ValueChanged<bool> onShapePractice;
  final bool colorPractice;
  final ValueChanged<bool> onColorPractice;
  final bool multiPractice;
  final ValueChanged<bool> onMultiPractice;
  final bool crossPractice;
  final bool crossAvailable;
  final ValueChanged<bool> onCrossPractice;
  final bool reversePractice;
  final ValueChanged<bool> onReversePractice;
  final bool countPractice;
  final ValueChanged<bool> onCountPractice;
  final bool arithmeticPractice;
  final ValueChanged<bool> onArithmeticPractice;
  final bool selfPaced;
  final ValueChanged<bool> onSelfPaced;
  final int trials;
  final ValueChanged<int> onTrials;
  final VoidCallback onStart;
  final Widget? lead;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ?lead,
              Text(
                reversePractice
                    ? strings
                          .t('reverseBadge')
                          .replaceAll('{n}', '${game.n}')
                          .replaceAll('{step}', '1')
                    : '${game.n}-back',
                style: text.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                shapePractice
                    ? strings.t('shapeHint').replaceAll('{n}', '${game.n}')
                    : selfPaced
                    ? strings.t('selfPacedHint')
                    : arithmeticPractice
                    ? strings.t('arithmeticHint')
                    : countPractice
                    ? strings.t('countHint')
                    : reversePractice
                    ? strings.t('reverseHint')
                    : crossPractice
                    ? strings.t('crossHint')
                    : multiPractice
                    ? strings.t('multiHint')
                    : colorPractice
                    ? strings.t(game.dual ? 'colorDualHint' : 'colorSingleHint')
                    : game.dual
                    ? L.t('nBackDualHint').replaceAll('{n}', '${game.n}')
                    : L.t('nBackHint'),
                textAlign: TextAlign.center,
              ),
              if (!preset) ...[
                const SizedBox(height: 16),
                Text(L.t('trialsLabel'), style: text.labelLarge),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  key: const Key('nb-trials'),
                  segments: [
                    for (final t in const [15, 20, 30])
                      ButtonSegment(value: t, label: Text('$t')),
                  ],
                  selected: {trials},
                  onSelectionChanged: (s) => onTrials(s.first),
                ),
              ],
              if (shapeAvailable)
                SwitchListTile(
                  key: const Key('nb-shape-practice'),
                  value: shapePractice,
                  title: Text(strings.t('shapeMode')),
                  subtitle: Text(strings.t('shapeModeHint')),
                  onChanged: onShapePractice,
                ),
              if (shapeAvailable)
                SwitchListTile(
                  key: const Key('nb-color-practice'),
                  value: colorPractice,
                  title: Text(strings.t('colorMode')),
                  subtitle: Text(strings.t('colorModeHint')),
                  onChanged: onColorPractice,
                ),
              if (shapeAvailable)
                SwitchListTile(
                  key: const Key('nb-multi-practice'),
                  value: multiPractice,
                  title: Text(strings.t('multiMode')),
                  subtitle: Text(strings.t('multiModeHint')),
                  onChanged: onMultiPractice,
                ),
              if (shapeAvailable)
                SwitchListTile(
                  key: const Key('nb-cross-practice'),
                  value: crossPractice,
                  title: Text(strings.t('crossMode')),
                  subtitle: Text(
                    crossAvailable
                        ? strings.t('crossModeHint')
                        : L.t('srsPronunciationUnavailable'),
                  ),
                  onChanged: crossAvailable ? onCrossPractice : null,
                ),
              if (shapeAvailable)
                SwitchListTile(
                  key: const Key('nb-reverse-practice'),
                  value: reversePractice,
                  title: Text(strings.t('reverseMode')),
                  subtitle: Text(strings.t('reverseModeHint')),
                  onChanged: onReversePractice,
                ),
              if (shapeAvailable)
                SwitchListTile(
                  key: const Key('nb-count-practice'),
                  value: countPractice,
                  title: Text(strings.t('countMode')),
                  subtitle: Text(strings.t('countModeHint')),
                  onChanged: onCountPractice,
                ),
              if (shapeAvailable)
                SwitchListTile(
                  key: const Key('nb-arithmetic-practice'),
                  value: arithmeticPractice,
                  title: Text(strings.t('arithmeticMode')),
                  subtitle: Text(strings.t('arithmeticModeHint')),
                  onChanged: onArithmeticPractice,
                ),
              if (shapeAvailable)
                SwitchListTile(
                  key: const Key('nb-self-paced'),
                  value: selfPaced,
                  title: Text(strings.t('selfPaced')),
                  subtitle: Text(strings.t('selfPacedHint')),
                  onChanged: onSelfPaced,
                ),
              if (lead == null) ...[
                const SizedBox(height: 16),
                FilledButton(onPressed: onStart, child: Text(L.t('start'))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A separate visual sample: never show the first real stimulus or speak here.
class _NBackSetupPreview extends StatelessWidget {
  const _NBackSetupPreview({
    required this.level,
    required this.dual,
    required this.gridSize,
    required this.shapePractice,
    required this.colorPractice,
    required this.multiPractice,
    required this.crossPractice,
    required this.strings,
  });

  final int level;
  final bool dual;
  final int gridSize;
  final bool shapePractice;
  final bool colorPractice;
  final bool multiPractice;
  final bool crossPractice;
  final NbStrings strings;

  @override
  Widget build(BuildContext context) {
    final random = Random(level * 191);
    final cell = random.nextInt(gridSize * gridSize);
    final letter = nbAudioLetters[random.nextInt(nbAudioLetters.length)];
    return LayoutBuilder(
      builder: (_, box) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          NbGrid(
            key: ValueKey('nb-setup-preview-$level'),
            side: min(130.0, min(box.maxHeight - 12, box.maxWidth * .6)),
            keyPrefix: 'setup-',
            gridSize: gridSize,
            activeColor: colorPractice
                ? _nbColors[level % nbColorCount]
                : _accent,
            activeLabel: colorPractice
                ? '${strings.t('colorButton')} ${level % nbColorCount + 1}'
                : null,
            multi: multiPractice,
            secondLit: multiPractice
                ? (cell + 1) % (gridSize * gridSize)
                : null,
            lit: cell,
            activeChild: shapePractice
                ? NbShape(
                    value: cell % nbShapeCount,
                    size: 96 / gridSize,
                    color: Colors.white,
                  )
                : crossPractice
                ? Text(
                    letter,
                    key: const Key('nb-cross-preview'),
                    style: Theme.of(context).textTheme.displayMedium,
                  )
                : null,
          ),
          if (dual && !crossPractice) ...[
            const SizedBox(width: 14),
            Text(
              letter,
              key: const Key('nb-setup-letter'),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ],
      ),
    );
  }
}

class _ArithmeticPlaying extends StatelessWidget {
  const _ArithmeticPlaying({
    required this.game,
    required this.gridSize,
    required this.position,
    required this.strings,
  });
  final NbArithmeticGame game;
  final int gridSize;
  final int position;
  final NbStrings strings;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _DepthRule(steps: game.n),
              NbGrid(
                side: nbGridSide(box.maxWidth),
                gridSize: gridSize,
                lit: position,
                activeChild: Text(
                  '${game.values[game.index]}',
                  key: const Key('nb-arithmetic-value'),
                  style: Theme.of(context).textTheme.displayLarge,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                game.canAnswer
                    ? strings.t(
                        game.addition ? 'arithmeticPlus' : 'arithmeticMinus',
                      )
                    : strings.t('arithmeticRemember'),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Response controls occupy the shared shell's fixed toolbar slot.
class _ArithmeticButtons extends StatelessWidget {
  const _ArithmeticButtons({
    required this.game,
    required this.strings,
    required this.onNext,
    required this.onAnswer,
  });
  final NbArithmeticGame game;
  final NbStrings strings;
  final VoidCallback onNext;
  final ValueChanged<int> onAnswer;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
    child: Row(
      children: [
        if (!game.canAnswer)
          Expanded(
            child: SizedBox(
              height: 56,
              child: FilledButton(
                key: const Key('nb-arithmetic-next'),
                onPressed: onNext,
                child: Text(strings.t('advanceTrial')),
              ),
            ),
          )
        else
          for (var i = 0; i < game.choices.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: SizedBox(
                height: 56,
                child: FilledButton(
                  key: Key('nb-arithmetic-choice-${game.choices[i]}'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  onPressed: () => onAnswer(game.choices[i]),
                  child: Text('${game.choices[i]}'),
                ),
              ),
            ),
          ],
      ],
    ),
  );
}

class _ArithmeticReview extends StatelessWidget {
  const _ArithmeticReview({
    required this.game,
    required this.strings,
    required this.onAgain,
  });
  final NbArithmeticGame game;
  final NbStrings strings;
  final VoidCallback onAgain;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: SingleChildScrollView(
      child: Column(
        children: [
          for (var i = game.n; i < game.trials; i++)
            ListTile(
              title: Text(
                '${game.values[i - game.n]} ${(i - game.n).isEven ? '+' : '−'} ${game.values[i]} = ${(i - game.n).isEven ? game.values[i - game.n] + game.values[i] : game.values[i - game.n] - game.values[i]}',
              ),
              subtitle: Text(
                strings
                    .t('countYourAnswer')
                    .replaceAll('{n}', game.answers[i]?.toString() ?? '–'),
              ),
            ),
          FilledButton(onPressed: onAgain, child: Text(L.t('restart'))),
        ],
      ),
    ),
  );
}

/// Пробный заход «1 шаг назад»: клетки идут в своём темпе, на каждой (кроме
/// первой) — «совпадение» или «нет». Ошибка не двигает шаг. Без лестницы и сохранений.
class _NBackIntro extends StatefulWidget {
  const _NBackIntro();
  @override
  State<_NBackIntro> createState() => _NBackIntroState();
}

class _NBackIntroState extends State<_NBackIntro> {
  static const _cells = [4, 4, 7, 2, 2, 8, 1, 1];
  int _i = 0;
  bool _wrong = false;

  bool get _finished => _i >= _cells.length;

  void _answer(bool? match) {
    if (_i > 0 && match != (_cells[_i] == _cells[_i - 1])) {
      setState(() => _wrong = true);
      return;
    }
    setState(() {
      _wrong = false;
      _i++;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_finished) {
      return AlertDialog(
        title: Text('${L.t('level')} 1'),
        content: Text(L.f('nBackMatchWhenSame', {'match': L.t('match')})),
        actions: practiceFinishActions(
          context,
          'nb',
          onRepeat: () => setState(() {
            _i = 0;
            _wrong = false;
          }),
        ),
      );
    }
    return AlertDialog(
      title: Text(L.t('abName_practice_run')),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _DepthRule(steps: 1),
            NbGrid(
              key: const Key('nb-intro-grid'),
              side: 200,
              gridSize: 3,
              lit: _cells[_i],
            ),
            const SizedBox(height: 8),
            Text(
              _i == 0
                  ? L.t('rememberLast')
                  : L.f('nBackMatchWhenSame', {'match': L.t('match')}),
              key: const Key('nb-intro-instruction'),
              textAlign: TextAlign.center,
            ),
            Text('${_i + 1}/${_cells.length}', key: const Key('nb-intro-step')),
            if (_wrong)
              Text(L.t('incorrect'), key: const Key('nb-intro-wrong')),
          ],
        ),
      ),
      actions: _i == 0
          ? [
              FilledButton(
                key: const Key('nb-intro-go'),
                onPressed: () => _answer(null),
                child: Text(L.t('eyeStereoNext')),
              ),
            ]
          : [
              FilledButton(
                key: const Key('nb-intro-no'),
                onPressed: () => _answer(false),
                child: Text(L.t('no')),
              ),
              FilledButton(
                key: const Key('nb-intro-match'),
                onPressed: () => _answer(true),
                child: Text(L.t('match')),
              ),
            ],
    );
  }
}

class _Playing extends StatelessWidget {
  const _Playing({
    required this.game,
    required this.lit,
    required this.shapePractice,
    required this.countPractice,
    required this.selfPaced,
    required this.strings,
  });

  final NbackGame game;
  final bool lit;
  final bool shapePractice;
  final bool countPractice;
  final bool selfPaced;
  final NbStrings strings;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final side = nbGridSide(c.maxWidth);
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: c.maxWidth,
              minHeight: c.maxHeight,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (game.reverseEnabled)
                  _ReverseBlockRule(
                    text: strings
                        .t('reverseBadge')
                        .replaceAll('{n}', '${game.n}')
                        .replaceAll(
                          '{step}',
                          '${game.index < 0 ? 1 : game.index % game.n + 1}',
                        ),
                  )
                else
                  _DepthRule(steps: game.nHere),
                NbGrid(
                  side: side,
                  gridSize: game.gridSize,
                  lit: lit && game.cell != null
                      ? (shapePractice || game.crossEnabled)
                            ? _stimulusPosition(game, game.index, game.cell!)
                            : game.cell
                      : null,
                  secondLit: lit ? game.secondCell : null,
                  multi: game.multiEnabled,
                  activeColor: lit && game.colorValue != null
                      ? _nbColors[game.colorValue!]
                      : _accent,
                  activeLabel: lit && game.colorValue != null
                      ? '${strings.t('colorButton')} ${game.colorValue! + 1}'
                      : null,
                  activeChild: shapePractice && lit && game.cell != null
                      ? NbShape(
                          value: game.cell,
                          size: side / game.gridSize,
                          color: Colors.white,
                        )
                      : game.crossEnabled && lit && game.visualLetter != null
                      ? Text(
                          game.visualLetter!,
                          key: const Key('nb-cross-visual'),
                          style: Theme.of(context).textTheme.displayLarge,
                        )
                      : null,
                ),
                if (game.dual && !game.crossEnabled)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SizedBox(
                      height: 48,
                      // Букву видно и глазами — для тех, у кого звук приглушён.
                      child: lit && game.letter != null
                          ? Text(
                              game.letter!,
                              key: const Key('nb-letter'),
                              style: Theme.of(context).textTheme.headlineMedium,
                            )
                          : null,
                    ),
                  ),
                // Смена глубины объявляется на той пробе, где случилась (ось 9): иначе человек
                // сравнивал бы по прежнему N, не зная, что правило поменялось. Объявление встаёт НА
                // МЕСТО подсказки, а не лишней строкой: поле ниже не должно прыгать посреди партии.
                // Подсказка — до трёх строк. В двух на 360 пт двойная обрывалась на всех языках с латиницей и
                // кириллицей (кадр 2.56.15 на эмуляторе, 07.10: «…You can tap bo…», «…повторяет 2 на…»), и
                // терялось главное — «можно жать обе». Высота трёх строк держится и под объявлением смены
                // глубины: невидимая заготовка в три строки — поле не прыгает, когда текст меняется.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const ExcludeSemantics(child: Text('\n\n', maxLines: 3)),
                      game.switchedHere
                          ? Text(
                              L
                                  .t('nBackSwitchNow')
                                  .replaceAll('{n}', '${game.nHere}'),
                              key: const Key('nb-switch-note'),
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            )
                          : Text(
                              selfPaced
                                  ? strings
                                        .t(
                                          game.dual
                                              ? 'selfPacedDualHint'
                                              : 'selfPacedHint',
                                        )
                                        .replaceAll('{n}', '${game.nHere}')
                                  : countPractice
                                  ? strings.t('countHint')
                                  : game.reverseEnabled
                                  ? strings.t('reverseHint')
                                  : game.crossEnabled
                                  ? strings.t('crossHint')
                                  : shapePractice
                                  ? strings
                                        .t('shapeHint')
                                        .replaceAll('{n}', '${game.nHere}')
                                  : game.multiEnabled
                                  ? strings.t('multiHint')
                                  : game.colorEnabled
                                  ? strings
                                        .t(
                                          game.dual
                                              ? 'colorDualHint'
                                              : 'colorSingleHint',
                                        )
                                        .replaceAll('{n}', '${game.nHere}')
                                  : game.dual
                                  ? L.f('nBackDualHint', {'n': '${game.nHere}'})
                                  : L.f('nBackMatchWhenSame', {
                                      'match': L.t('match'),
                                    }),
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Reverse blocks have a different rule; use the same visual treatment while
/// keeping the standard N-back depth badge unchanged.
class _ReverseBlockRule extends StatelessWidget {
  const _ReverseBlockRule({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Semantics(
        liveRegion: true,
        child: DecoratedBox(
          key: const Key('nb-reverse-badge'),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            border: Border.all(color: scheme.primary, width: 1.5),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Same rule badge for personal play, warmups and fixed assessment rounds.
class _DepthRule extends StatelessWidget {
  const _DepthRule({required this.steps});

  final int steps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = L.t('nBackStepsBack');
    final marker = text.indexOf('{n}');
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Semantics(
        liveRegion: true,
        child: DecoratedBox(
          key: const Key('nb-depth-rule'),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            border: Border.all(color: scheme.primary, width: 1.5),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: marker < 0 ? '$text ' : text.substring(0, marker),
                    ),
                    TextSpan(
                      text: '$steps',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (marker >= 0) TextSpan(text: text.substring(marker + 3)),
                  ],
                ),
                key: const Key('nb-steps-back'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _shapeIcons = <IconData>[
  Icons.circle,
  Icons.square,
  Icons.change_history,
  Icons.diamond,
  Icons.star,
  Icons.favorite,
  Icons.pentagon,
  Icons.hexagon,
  Icons.add,
];

class NbShape extends StatelessWidget {
  const NbShape({
    super.key,
    required this.value,
    required this.size,
    this.color = _accent,
  });
  final int? value;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const Key('nb-shape'),
    width: size,
    height: size,
    child: Center(
      child: value == null
          ? null
          : Icon(_shapeIcons[value!], size: size * .5, color: color),
    ),
  );
}

int _stimulusPosition(NbackGame game, int index, int value) {
  final cells = game.gridSize * game.gridSize;
  return (value * game.gridSize + max<int>(0, index)) % cells;
}

double nbGridSide(double width) => max(64.0, width - 40);

/// Сетка игры — размер совпадает с генератором партии.
class NbGrid extends StatelessWidget {
  const NbGrid({
    super.key,
    required this.side,
    this.gridSize = 3,
    this.lit,
    this.keyPrefix = '',
    this.mark,
    this.activeColor = _accent,
    this.activeLabel,
    this.secondLit,
    this.multi = false,
    this.activeChild,
  });

  final double side;
  final int gridSize;
  final Color activeColor;
  final String? activeLabel;
  final int? secondLit;
  final bool multi;
  final Widget? activeChild;

  /// Какая клетка горит (0 до gridSize² − 1); `null` — ни одна.
  final int? lit;

  /// У сетки разбора свои ключи: разбор открывается поверх партии.
  final String keyPrefix;

  /// Обвести клетку (в разборе — та, с которой сравнивают).
  final int? mark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final gap = gridSize <= 3 ? 6.0 : 2.0;
    final cellSide = (side - (gridSize - 1) * gap) / gridSize;
    return SizedBox(
      width: side,
      height: side,
      child: Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var i = 0; i < gridSize * gridSize; i++)
            Semantics(
              label: lit == i ? activeLabel : null,
              child: Container(
                key: Key('${keyPrefix}nb-cell-$i'),
                width: cellSide,
                height: cellSide,
                decoration: BoxDecoration(
                  color: lit == i
                      ? activeColor
                      : secondLit == i
                      ? MemoryStimulusPalette.secondaryMarker
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(cellSide * 0.12),
                  border: mark == i
                      ? Border.all(color: scheme.primary, width: 3)
                      : lit == i && activeLabel != null
                      ? Border.all(color: scheme.onSurface, width: 1.5)
                      : null,
                ),
                child: lit == i && activeChild != null
                    ? Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: activeChild,
                        ),
                      )
                    : multi && (lit == i || secondLit == i)
                    ? Icon(
                        lit == i ? Icons.circle : Icons.star,
                        color: Colors.white,
                        size: cellSide * .7,
                      )
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _Buttons extends StatelessWidget {
  const _Buttons({
    required this.game,
    required this.selfPaced,
    required this.canAdvance,
    required this.onAdvance,
    required this.lastVisual,
    required this.lastAudio,
    required this.lastColor,
    required this.lastSecond,
    required this.onSecond,
    required this.strings,
    required this.onColor,
    required this.onVisual,
    required this.onAudio,
  });

  final NbackGame game;
  final bool selfPaced;
  final bool canAdvance;
  final VoidCallback onAdvance;
  final NbPress lastVisual;
  final NbPress lastAudio;
  final NbPress lastColor;
  final NbPress lastSecond;
  final VoidCallback onSecond;
  final NbStrings strings;
  final VoidCallback onColor;
  final VoidCallback onVisual;
  final VoidCallback onAudio;

  Color? _tint(NbPress p) => switch (p) {
    NbPress.hit => const Color(0xFF2E9E5B),
    NbPress.falseAlarm => const Color(0xFFD9534F),
    NbPress.ignored => null,
  };

  @override
  Widget build(BuildContext context) {
    final open = game.canMatch;
    final answerInk = Theme.of(context).colorScheme.onPrimary;
    Widget button(
      Key key,
      String label,
      IconData icon,
      bool answered,
      NbPress last,
      VoidCallback onTap,
    ) {
      final tint = _tint(last);
      final style = FilledButton.styleFrom(
        backgroundColor: tint,
        foregroundColor: game.colorEnabled || game.crossEnabled
            ? answerInk
            : null,
        iconColor: game.colorEnabled || game.crossEnabled ? answerInk : null,
        disabledBackgroundColor: tint,
        disabledForegroundColor: tint == null ? null : Colors.white,
        disabledIconColor: tint == null ? null : Colors.white,
        padding: game.colorEnabled || selfPaced
            ? const EdgeInsets.symmetric(horizontal: 4)
            : null,
      );
      final enabled = open && !answered;
      final text = Text(
        game.colorEnabled || selfPaced || open ? label : L.t('warmup'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: enabled && (game.colorEnabled || game.crossEnabled)
            ? TextStyle(color: answerInk)
            : null,
      );
      // A three-stream block shares one compact row, leaving room for the grid
      // inside the actual Aurora frame on narrow phones.
      final control = game.colorEnabled || selfPaced
          ? FilledButton(
              key: key,
              style: style,
              onPressed: enabled ? onTap : null,
              child: text,
            )
          : FilledButton.icon(
              key: key,
              style: style,
              onPressed: enabled ? onTap : null,
              icon: Icon(
                icon,
                color: enabled && game.crossEnabled ? answerInk : null,
              ),
              label: text,
            );
      return Expanded(child: SizedBox(height: 56, child: control));
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (game.crossEnabled) ...[
            Row(
              children: [
                button(
                  const Key('nb-cross-visual-answer'),
                  strings.t('crossVisualButton'),
                  Icons.visibility_outlined,
                  game.visualAnswered,
                  lastVisual,
                  onVisual,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                button(
                  const Key('nb-cross-audio-answer'),
                  strings.t('crossAudioButton'),
                  Icons.volume_up_outlined,
                  game.audioAnswered,
                  lastAudio,
                  onAudio,
                ),
              ],
            ),
          ] else if (selfPaced)
            Row(
              children: [
                button(
                  Key(game.dual ? 'nb-position' : 'nb-match'),
                  game.dual ? L.t('suiteModeSimon') : L.t('match'),
                  Icons.check,
                  game.visualAnswered,
                  lastVisual,
                  onVisual,
                ),
                const SizedBox(width: 6),
                if (game.dual) ...[
                  button(
                    const Key('nb-sound'),
                    L.t('label_sound'),
                    Icons.volume_up_outlined,
                    game.audioAnswered,
                    lastAudio,
                    onAudio,
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: FilledButton(
                      key: const Key('nb-next-trial'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onSurface,
                      ),
                      onPressed: canAdvance ? onAdvance : null,
                      child: Text(
                        strings.t('advanceTrial'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ],
            )
          else if (game.colorEnabled)
            Row(
              children: [
                button(
                  const Key('nb-position'),
                  L.t('suiteModeSimon'),
                  Icons.grid_view,
                  game.visualAnswered,
                  lastVisual,
                  onVisual,
                ),
                const SizedBox(width: 6),
                if (game.dual) ...[
                  button(
                    const Key('nb-sound'),
                    L.t('label_sound'),
                    Icons.volume_up_outlined,
                    game.audioAnswered,
                    lastAudio,
                    onAudio,
                  ),
                  const SizedBox(width: 6),
                ],
                button(
                  const Key('nb-color'),
                  strings.t('colorButton'),
                  Icons.palette_outlined,
                  game.colorAnswered,
                  lastColor,
                  onColor,
                ),
              ],
            )
          else
            Row(
              children: game.multiEnabled
                  ? [
                      button(
                        const Key('nb-position'),
                        'A',
                        Icons.circle,
                        game.visualAnswered,
                        lastVisual,
                        onVisual,
                      ),
                      const SizedBox(width: 12),
                      button(
                        const Key('nb-second'),
                        'B',
                        Icons.star,
                        game.secondAnswered,
                        lastSecond,
                        onSecond,
                      ),
                    ]
                  : game.dual
                  ? [
                      // Подписи — на языке интерфейса (приёмка 6596a00d, 01.10.2026): английское слово в
                      // русском экране — тот же класс дефекта, что зашитый текст. Ключи уже есть в словаре
                      // с нужным переводом на 12 языках (suiteModeSimon «Позиция», label_sound «Звук»);
                      // подсказка nBackDualHint называет кнопки теми же словами.
                      button(
                        const Key('nb-position'),
                        L.t('suiteModeSimon'),
                        Icons.grid_view,
                        game.visualAnswered,
                        lastVisual,
                        onVisual,
                      ),
                      const SizedBox(width: 12),
                      button(
                        const Key('nb-sound'),
                        L.t('label_sound'),
                        Icons.volume_up_outlined,
                        game.audioAnswered,
                        lastAudio,
                        onAudio,
                      ),
                    ]
                  : [
                      button(
                        Key(game.colorEnabled ? 'nb-position' : 'nb-match'),
                        game.colorEnabled
                            ? L.t('suiteModeSimon')
                            : L.t('match'),
                        Icons.check,
                        game.visualAnswered,
                        lastVisual,
                        onVisual,
                      ),
                    ],
            ),
        ],
      ),
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({
    required this.readout,
    required this.strings,
    required this.boss,
    required this.playedLevel,
    required this.ladder,
    required this.counted,
    required this.passed,
    required this.ready,
    required this.shapePractice,
    required this.crossPractice,
    required this.onAgain,
    required this.onNext,
  });

  final NbReadout readout;
  final NbStrings strings;
  final bool? boss;
  final int playedLevel;
  final LevelLadder ladder;
  final bool counted;
  final bool passed;
  final bool ready;
  final bool shapePractice;
  final bool crossPractice;
  final VoidCallback onAgain;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dual = readout.audioAccuracy != null;
    Widget metric(Key key, String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: ', style: text.bodyLarge),
          Text(value, key: key, style: text.titleMedium),
        ],
      ),
    );
    String ch(String metricKey, String channelKey) => dual
        ? '${strings.t(metricKey)} · ${strings.t(crossPractice ? (channelKey == 'channelVisual' ? 'crossVisualButton' : 'crossAudioButton') : channelKey)}'
        : strings.t(metricKey);
    final details = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        metric(
          const Key('nb-accuracy'),
          ch('accuracy', 'channelVisual'),
          '${readout.accuracy}%',
        ),
        metric(
          const Key('nb-dprime'),
          ch('dPrime', 'channelVisual'),
          readout.dPrime.toStringAsFixed(2),
        ),
        if (dual) ...[
          metric(
            const Key('nb-audio-accuracy'),
            ch('accuracy', 'channelAudio'),
            '${readout.audioAccuracy}%',
          ),
          metric(
            const Key('nb-audio-dprime'),
            ch('dPrime', 'channelAudio'),
            readout.audioDPrime!.toStringAsFixed(2),
          ),
        ],
        if (readout.secondAccuracy != null) ...[
          metric(
            const Key('nb-second-accuracy'),
            '${strings.t('accuracy')} · B',
            '${readout.secondAccuracy}%',
          ),
          metric(
            const Key('nb-second-dprime'),
            '${strings.t('dPrime')} · B',
            readout.secondDPrime!.toStringAsFixed(2),
          ),
        ],
        if (readout.colorAccuracy != null) ...[
          metric(
            const Key('nb-color-accuracy'),
            '${strings.t('accuracy')} · ${strings.t('colorButton')}',
            '${readout.colorAccuracy}%',
          ),
          metric(
            const Key('nb-color-dprime'),
            '${strings.t('dPrime')} · ${strings.t('colorButton')}',
            readout.colorDPrime!.toStringAsFixed(2),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          strings.t('dPrimeHint'),
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
        Text(
          strings.t('dPrimeWhy'),
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
        BossOutcomeLine(boss),
      ],
    );
    if (shapePractice) {
      return LevelResult.adapt(
        ReportOutcomeAdapter(
          title: L.t('pausePracticeComplete'),
          details: details,
          action: GameResultAction(
            label: L.t('retry'),
            icon: Icons.replay,
            onTap: onAgain,
          ),
        ),
      );
    }
    final unlock = ladder.lastUnlock;
    final advanced = counted && unlock?.from == playedLevel;
    return LevelResult.rankedRound(
      passed: passed,
      countedWin: counted,
      playedLevel: playedLevel,
      ladder: ladder,
      settled: ready,
      next: advanced ? onNext : onAgain,
      nextLabel: advanced
          ? L.f('nextLevelBtn', {'n': '${unlock!.to}'})
          : L.t('retry'),
      details: details,
    );
  }
}

/// РЕШЕНИЕ: весь блок по пробам — какая клетка горела, где было совпадение n назад
/// (зелёным) и где приманка (янтарным). Данные — из самой партии, не копия.
class NbSolution extends StatelessWidget {
  const NbSolution({
    super.key,
    required this.game,
    required this.onAgain,
    this.shapePractice = false,
    this.strings = NbStrings.empty,
  });

  final NbackGame game;
  final bool shapePractice;
  final NbStrings strings;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    if (game.crossEnabled) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(strings.t('crossExample')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < game.trials; i++)
                  Container(
                    key: Key('nb-cross-sol-$i'),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      border:
                          game.visual.matchAt.contains(i) ||
                              game.audio.matchAt.contains(i)
                          ? Border.all(
                              color: Theme.of(context).colorScheme.primary,
                              width: 3,
                            )
                          : null,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${i + 1} ← ${i >= game.plan[i] ? '${i - game.plan[i] + 1}' : '—'}',
                          key: Key('nb-cross-target-$i'),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        Text(
                          '👁 ${nbAudioLetters[game.visual.items[i]]} / 🔊 ${nbAudioLetters[game.audio.items[i]]}\n${game.visual.matchAt.contains(i) ? '✓👁' : '–👁'}  ${game.audio.matchAt.contains(i) ? '✓🔊' : '–🔊'}',
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: onAgain, child: Text(L.t('restart'))),
          ],
        ),
      );
    }
    final items = game.visual.items;
    // Глубина — по плану партии: с L27 она у каждой пробы своя (ось 9).
    final plan = game.plan;
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          if (game.reverseEnabled)
            Text(strings.t('reverseExample'), textAlign: TextAlign.center),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < items.length; i++)
                if (game.reverseEnabled)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _solutionChip(context, scheme, i, items, plan[i]),
                      Text(
                        '${i + 1} ← ${nbReverseTargetIndex(i, game.n) == null ? '—' : nbReverseTargetIndex(i, game.n)! + 1}',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  )
                else
                  _solutionChip(context, scheme, i, items, plan[i]),
            ],
          ),
          if (game.multiEnabled) ...[
            const SizedBox(height: 12),
            const Text('B'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < game.trials; i++)
                  _solutionChip(
                    context,
                    scheme,
                    i,
                    game.secondVisual!.items,
                    plan[i],
                    prefix: 'b-',
                  ),
              ],
            ),
          ],
          if (game.colorEnabled) ...[
            const SizedBox(height: 12),
            Text(strings.t('colorButton')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < game.trials; i++)
                  Semantics(
                    label:
                        '${strings.t('colorButton')} ${game.color!.items[i] + 1} · ${i + 1}',
                    child: Container(
                      key: Key('nb-color-sol-$i'),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: _nbColors[game.color!.items[i]],
                        borderRadius: BorderRadius.circular(8),
                        border:
                            i >= plan[i] &&
                                game.color!.items[i] ==
                                    game.color!.items[i - plan[i]]
                            ? Border.all(color: scheme.onSurface, width: 3)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(onPressed: onAgain, child: Text(L.t('restart'))),
        ],
      ),
    );
  }

  Widget _solutionChip(
    BuildContext context,
    ColorScheme scheme,
    int i,
    List<int> items,
    int n, {
    String prefix = '',
  }) {
    final target = game.reverseEnabled
        ? nbReverseTargetIndex(i, n)
        : (i >= n ? i - n : null);
    final match = target != null && items[i] == items[target];
    final lure =
        !game.reverseEnabled &&
        nbIsLureAt(items, i, n, farLures: game.farLures);
    final color = match
        ? const Color(0xFF2E9E5B)
        : (lure ? const Color(0xFFE0A030) : scheme.surfaceContainerHighest);
    final kind = match ? 'match' : (lure ? 'lure' : 'plain');
    return Semantics(
      label: 'nb-sol-$prefix$i-$kind',
      child: Container(
        key: Key('nb-sol-$prefix$i'),
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
        // Номер клетки слева направо, сверху вниз.
        child: shapePractice
            ? Icon(_shapeIcons[items[i]], size: 24)
            : Text(
                '${items[i] + 1}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
      ),
    );
  }
}

/// Пример разбора: короткий отрезок ряда на сетке игры и клетка, с которой сравнивают.
class NbLessonArt extends StatelessWidget {
  const NbLessonArt({
    super.key,
    required this.cells,
    required this.n,
    this.gridSize = 3,
  });

  /// Отрезок ряда; последняя клетка — та, на которой решают «жать или нет».
  final List<int> cells;
  final int gridSize;
  final int n;

  /// Совпадение ли последняя клетка с той, что n назад, — по правилу самой игры.
  bool get isMatch =>
      cells.length > n && cells.last == cells[cells.length - 1 - n];

  @override
  Widget build(BuildContext context) {
    final compareAt = cells.length - 1 - n;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (var i = 0; i < cells.length; i++)
          NbGrid(
            key: Key('nb-lesson-step-$i'),
            side: gridSize > 5 ? 116 : 72,
            lit: cells[i],
            keyPrefix: 'lesson-$i-',
            gridSize: gridSize,
            mark: i == compareAt || i == cells.length - 1 ? cells[i] : null,
          ),
      ],
    );
  }
}

/// Отрезок блока длиной `n + 2`, кончающийся на позиции, где генератор игры поставил
/// [want] — совпадение или приманку. Примеры берутся из того же генератора, что партия.
List<int> _windowFor(
  int n,
  bool Function(List<int> items, int i) want,
  int seed,
  int gridSize, {
  int? alphabet,
}) {
  for (var s = seed; s < seed + 50; s++) {
    // Поток на ЦЕЛОМ состоянии: на дроби он сходится к ≈0,22 и выдаёт почти одно и то же (01.10.2026).
    var st = s;
    double rng() {
      st = (st * 9301 + 49297) % 233280;
      return st / 233280;
    }

    final seq = buildNbackSequence(
      20,
      n,
      alphabet ?? gridSize * gridSize,
      rng,
      n > 1 ? 0.3 : null,
    );
    for (var i = n + 1; i < seq.items.length; i++) {
      if (want(seq.items, i)) return seq.items.sublist(i - n - 1, i + 1);
    }
  }
  throw StateError('n-back: generator gave no example for the lesson');
}

List<DemoTrial> nBackArithmeticLessonTrials(NbStrings strings) {
  final game = NbArithmeticGame(n: 1, trials: 15, rng: Random(17).nextDouble);
  game.next();
  game.next();
  final examples = <DemoTrial>[];
  for (var i = 1; i <= 2; i++) {
    final previous = game.values[i - 1], current = game.values[i];
    final operation = game.addition ? '+' : '−';
    final answer = game.correct;
    examples.add(
      DemoTrial(
        text: '$previous → $current',
        rule:
            '${L.t('nBackStepsBack').replaceAll('{n}', '1')} · ${strings.t(game.addition ? 'arithmeticPlus' : 'arithmeticMinus')}',
        answer: '$previous $operation $current = $answer',
      ),
    );
    game.answer(answer);
  }
  return examples;
}

List<DemoTrial> nBackCountLessonTrials(NbStrings strings) {
  final items = _windowFor(1, (it, i) => it[i] == it[i - 1], 11, 3);
  final count = countMatches(items, 1);
  return [
    DemoTrial(
      text: '',
      rule: strings.t('countHint'),
      answer: strings.t('countCorrectAnswer').replaceAll('{n}', '$count'),
      art: NbLessonArt(cells: items, n: 1),
    ),
  ];
}

List<DemoTrial> nBackReverseLessonTrials(NbStrings strings) {
  for (var seed = 0; seed < 100; seed++) {
    final game = NbackGame(
      n: 3,
      trials: 20,
      modality: NbModality.single,
      reverseEnabled: true,
      rng: Random(seed).nextDouble,
    );
    if (game.visual.matchAt.contains(3)) {
      return [
        DemoTrial(
          text: '',
          sub: L.t('match'),
          rule: strings.t('reverseExample'),
          art: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i <= 3; i++)
                NbGrid(
                  side: 65,
                  lit: game.visual.items[i],
                  keyPrefix: 'reverse-lesson-$i-',
                  mark: i == 2 || i == 3 ? game.visual.items[i] : null,
                ),
            ],
          ),
        ),
      ];
    }
  }
  throw StateError('n-back: unable to build reverse lesson');
}

List<DemoTrial> nBackCrossLessonTrials(NbStrings strings) {
  final examples = <DemoTrial>[];
  for (var seed = 0; seed < 100 && examples.length < 2; seed++) {
    final game = NbackGame(
      n: 1,
      trials: 20,
      modality: NbModality.dual,
      crossEnabled: true,
      rng: Random(seed).nextDouble,
    );
    for (final visual in [true, false]) {
      if (examples.any(
        (trial) =>
            trial.sub ==
            strings.t(visual ? 'crossVisualButton' : 'crossAudioButton'),
      )) {
        continue;
      }
      for (var i = 1; i < game.trials; i++) {
        final visualMatch = game.visual.items[i] == game.audio.items[i - 1];
        final audioMatch = game.audio.items[i] == game.visual.items[i - 1];
        if (visualMatch != visual || audioMatch == visual) continue;
        final label = strings.t(
          visual ? 'crossVisualButton' : 'crossAudioButton',
        );
        examples.add(
          DemoTrial(
            text: '',
            sub: label,
            answer: label,
            rule: strings.t('crossHint'),
            art: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(strings.t('crossExample'), textAlign: TextAlign.center),
                for (final step in [i - 1, i])
                  Text(
                    '👁 ${nbAudioLetters[game.visual.items[step]]} / 🔊 ${nbAudioLetters[game.audio.items[step]]}',
                  ),
              ],
            ),
          ),
        );
        break;
      }
    }
  }
  if (examples.length != 2) {
    throw StateError('n-back: unable to build cross-modal lesson');
  }
  return examples;
}

List<DemoTrial> nBackMultiLessonTrials(NbStrings strings) {
  final examples = <DemoTrial>[];
  for (var seed = 0; seed < 100 && examples.length < 2; seed++) {
    final game = NbackGame(
      n: 1,
      trials: 20,
      modality: NbModality.single,
      multiEnabled: true,
      rng: Random(seed).nextDouble,
    );
    for (final label in ['A', 'B']) {
      if (examples.any((trial) => trial.sub == label)) continue;
      for (var i = 1; i < game.trials; i++) {
        final first = game.visual.items[i] == game.visual.items[i - 1];
        final second =
            game.secondVisual!.items[i] == game.secondVisual!.items[i - 1];
        if (first != (label == 'A') || second != (label == 'B')) continue;
        examples.add(
          DemoTrial(
            text: '',
            sub: label,
            answer: label,
            rule: strings.t('multiHint'),
            art: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                for (final step in [i - 1, i])
                  NbGrid(
                    side: 96,
                    lit: game.visual.items[step],
                    secondLit: game.secondVisual!.items[step],
                    multi: true,
                    keyPrefix: 'multi-lesson-$label-$step-',
                  ),
              ],
            ),
          ),
        );
        break;
      }
    }
  }
  if (examples.length != 2) {
    throw StateError('n-back: unable to build two-object lesson');
  }
  return examples;
}

List<DemoTrial> nBackColorLessonTrials(NbStrings strings) {
  return [
    for (final n in [1, 2])
      DemoTrial(
        text: '',
        sub: strings.t('colorButton'),
        rule: strings.t('colorLesson').replaceAll('{n}', '$n'),
        art: Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            for (final value in _windowFor(
              n,
              (it, i) => it[i] == it[i - n],
              31 + n,
              3,
              alphabet: nbColorCount,
            ))
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _nbColors[value],
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
          ],
        ),
      ),
  ];
}

List<DemoTrial> nBackShapeLessonTrials(NbStrings strings) {
  return [
    for (final n in [1, 2])
      DemoTrial(
        text: '',
        sub: L.t('match'),
        rule: strings.t('shapeHint').replaceAll('{n}', '$n'),
        art: Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            for (final value in _windowFor(
              n,
              (it, i) => it[i] == it[i - n],
              11 + n,
              3,
            ))
              NbShape(value: value, size: 60),
          ],
        ),
      ),
  ];
}

/// РАЗБОР ПО ШАГАМ: три приёма n-back на сетке самой игры.
///   · совпадение на 1-back — та же клетка, что прошлая: жми;
///   · глубина 2-back — держи две последние, сравнивай с той, что две назад;
///   · приманка — повтор на лаге n−1: похоже, но это не совпадение, не жми.
/// Ответ каждого примера — по правилу партии (`NbLessonArt.isMatch`), примеры — из генератора.
List<DemoTrial> nBackLessonTrials({int gridSize = 3}) {
  final one = _windowFor(1, (it, i) => it[i] == it[i - 1], 11, gridSize);
  final two = _windowFor(2, (it, i) => it[i] == it[i - 2], 23, gridSize);
  final lure = _windowFor(
    2,
    (it, i) => it[i] == it[i - 1] && it[i] != it[i - 2],
    37,
    gridSize,
  );
  return [
    DemoTrial(
      text: '',
      sub: L.t('match'),
      rule: L.t('teachNbackMatch'),
      art: NbLessonArt(cells: one, n: 1, gridSize: gridSize),
    ),
    DemoTrial(
      text: '',
      sub: L.t('match'),
      rule: L.t('teachNbackDepth'),
      art: NbLessonArt(cells: two, n: 2, gridSize: gridSize),
    ),
    DemoTrial(
      text: '',
      rule: L.t('teachNbackLure'),
      art: NbLessonArt(cells: lure, n: 2, gridSize: gridSize),
    ),
  ];
}
