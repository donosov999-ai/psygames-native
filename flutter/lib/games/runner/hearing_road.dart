import 'dart:math';
import 'dart:ui' show clampDouble;

import '../chinese_tones/model.dart';
import '../cloze/phrase_bank.dart';
import '../dictation/model.dart';
import '../languages/json_asset.dart';
import '../lexical_decision/model.dart';
import '../listening_span/model.dart';
import '../pseudoword_echo/model.dart';
import '../rhythm_pitch/core.dart';
import '../vocab_srs/typing.dart';
import 'open_response_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

typedef RoadSpeech = ({String text, String lang, double rate, String? asset});

abstract class HearingRoad extends OpenResponseRunner {
  HearingRoad(super.levelId);

  int _prompt = 0;
  bool heard = false;
  double showUntil = 0;
  String? feedback;
  int get promptId => _prompt;
  bool get hasPrompt => phase == RunnerPhase.running && elapsed >= showUntil;
  RoadSpeech? get speech => null;
  bool get canReplayPrompt => true;
  bool get needsSoundAfterPrompt => true;
  RpRound? get tones => null;
  @override
  bool get inputUnlocked => heard && hasPrompt;
  @override
  bool get acceptingDraft => false;
  @override
  bool get multiline => false;
  @override
  String get editorHintKey => 'runnerOpenEditor';
  @override
  bool get canEdit => inputUnlocked && super.canEdit;

  void newSound({String? recap, double delay = 0}) {
    _prompt++;
    heard = false;
    showUntil = elapsed + delay;
    feedback = recap;
  }

  void lockSound() {
    heard = false;
    if (aimedGate != null) {
      aimedGate = null;
      timeoutStation(null);
    }
  }

  void confirmSound(int ticket) {
    if (!hasPrompt || ticket != _prompt) return;
    heard = true;
  }

  @override
  bool tick(double seconds) => inputUnlocked;
}

typedef HearingTrial = ({
  String stimulus,
  List<String> choices,
  int answer,
  String recap,
});

Future<List<Map<String, String>>> _translationBank() async => [
  for (final e
      in await loadJsonAsset('assets/vocab/translation-vocab.json') as List)
    (e as Map).map((k, v) => MapEntry('$k', '$v')),
];

/// The original listening-span source owns chosen words, distractors,
/// irreversible order errors and qualification across both rounds.
class ListeningSpanRoad extends HearingRoad {
  ListeningSpanRoad({
    required this.seed,
    required this.lang,
    required this.pool,
    required this.localRecordings,
  }) : super(822) {
    restart();
  }

  static Future<ListeningSpanRoad> load(
    int seed,
    String locale, {
    String? target,
    required Future<Map<String, String>> Function(String lang) recordingsFor,
  }) async {
    final vocab = await _translationBank();
    final available = lspanVocabLangs(vocab).where((l) => l != locale);
    final fallback = locale == 'en' ? 'es' : 'en';
    final lang = available.contains(target)
        ? target!
        : available.contains(fallback)
        ? fallback
        : available.first;
    final recordings = await recordingsFor(lang);
    final pool = lspanWordPool(vocab, lang, recordings.containsKey);
    return ListeningSpanRoad(
      seed: seed,
      lang: lang,
      pool: pool,
      localRecordings: recordings,
    );
  }

  final int seed;
  final String lang;
  final List<String> pool;
  final Map<String, String> localRecordings;
  static final settings = LspanLevelParams.of(1);
  late ListeningSpanGame _game;
  late Random _random;
  List<String> _seen = const [];
  int wonRounds = 0;
  int spokenCount = 0;
  double _settle = 0;

  int get round => _game.round;
  int get errors => _game.errors;
  int get pickedCount => _game.picked.length;
  int get sourceScore => _game.score;
  bool? lastRoundCorrect;

  @override
  int get score => wonRounds;
  @override
  int get goal => lspanRounds - 1;
  @override
  int get possible => lspanRounds;
  @override
  double get progress => clampDouble(
    (round - 1 + (lastRoundCorrect != null ? 1 : pickedCount / settings.span)) /
        possible,
    0,
    1,
  );
  @override
  double get stationGap => 8;
  @override
  bool get hasPrompt => super.hasPrompt && !_game.locked;
  @override
  bool get canReplayPrompt => !heard && pickedCount == 0 && !_game.locked;
  @override
  bool get needsSoundAfterPrompt => false;
  @override
  bool canAim(int lane) => inputUnlocked && super.canAim(lane);

  /// Supplied only to the native sound controller; no spoken word is
  /// rendered until the whole prompt and every prescribed gap finish.
  List<RoadSpeech> get lines => [
    for (final word in _game.spoken)
      (text: word, lang: lang, rate: .9, asset: localRecordings[word]),
  ];
  Duration get wordGap => Duration(milliseconds: settings.gapMs);
  Duration get retention => Duration(milliseconds: settings.holdMs);

  void noteSpoken(int ticket, int count) {
    if (ticket != promptId || !hasPrompt) return;
    spokenCount = count;
  }

  @override
  void confirmSound(int ticket) {
    if (heard || spokenCount != settings.span || ticket != promptId) return;
    super.confirmSound(ticket);
    if (heard) replaceStation(nextStation());
  }

  @override
  void lockSound() {
    super.lockSound();
    if (phase == RunnerPhase.running) replaceStation(nextStation());
  }

  @override
  void resetBoard() {
    resetClock();
    _random = Random(seed);
    _seen = const [];
    _game = ListeningSpanGame(level: 1, params: settings);
    wonRounds = 0;
    _newRound(delay: lspanLeadInMs / 1000);
  }

  void _newRound({double delay = 0}) {
    final deal = lspanDealRound(
      pool,
      _seen,
      settings.span,
      settings.similarShare,
      _random.nextDouble,
    );
    _seen = deal.seen;
    _game.deal(deal.spoken, deal.grid);
    spokenCount = 0;
    lastRoundCorrect = null;
    newSound(delay: delay);
  }

  @override
  RunnerQuestion nextStation() {
    final playable = inputUnlocked;
    return RunnerQuestion('', [
      for (final (i, word) in _game.grid.indexed)
        playable && !_game.picked.contains(i) ? word : OpenResponseRunner.empty,
    ], playable ? _game.grid.indexOf(_game.spoken[pickedCount]) : -1);
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final response = _game.tap(lane);
    if (response == LspanTap.ignored) return null;
    final correct = response != LspanTap.roundLost;
    emitCue(correct ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    if (response == LspanTap.progress) return null;
    lastRoundCorrect = correct;
    if (correct) wonRounds++;
    _settle = (correct ? lspanAfterWinMs : lspanAfterMissMs) / 1000;
    return null;
  }

  @override
  bool tick(double seconds) {
    if (!_game.locked) return inputUnlocked;
    _settle -= seconds;
    if (_settle > 1e-8) return false;
    if (_game.lastRound) {
      timeoutStation(finish(_game.passed));
    } else {
      _game.round++;
      _newRound();
      timeoutStation(null);
    }
    return false;
  }
}

class HearingChoiceRoad extends HearingRoad {
  HearingChoiceRoad.tones(this.trials, this.localRecordings)
    : chinese = true,
      lang = 'zh',
      super(793) {
    restart();
  }

  HearingChoiceRoad.echo(this.trials, this.lang)
    : chinese = false,
      localRecordings = const {},
      super(794) {
    restart();
  }

  static Future<HearingChoiceRoad> loadTones(
    int seed, {
    Map<String, String> recordings = const {},
    bool preferRecorded = false,
  }) async {
    final params = ctLevelParams(1);
    final bank = zhBankFromJson(
      await loadJsonAsset('assets/vocab/zh-tone-bank.json') as Map,
    );
    final recorded = ctPlayableBank(
      bank,
      systemVoice: false,
      hasRecording: recordings.containsKey,
    );
    final use =
        preferRecorded && recorded.values.every((group) => group.isNotEmpty)
        ? recorded
        : bank;
    final trials = buildCtTrials(
      use,
      params.trials,
      params.pinyinMode,
      Random(seed).nextDouble,
    );
    return HearingChoiceRoad.tones([
      for (final t in trials)
        (
          stimulus: t.syll.zh,
          choices: t.options,
          answer: t.correctIdx,
          recap: '${t.syll.zh} · ${t.syll.pinyin}',
        ),
    ], recordings);
  }

  static Future<HearingChoiceRoad> loadEcho(int seed, String locale) async {
    final lang = locale == 'en' ? 'es' : 'en';
    final p = echoLevelParams(1);
    final letters = LdLetters.fromJson(
      await loadJsonAsset('assets/vocab/pseudoword-letters.json') as Map,
    );
    final trials = buildEchoRounds(
      vocab: await _translationBank(),
      letters: letters,
      lang: lang,
      count: p.trials,
      lenMin: p.lenMin,
      lenMax: p.lenMax,
      hardShare: p.hardShare,
      rng: Random(seed).nextDouble,
    );
    return HearingChoiceRoad.echo([
      for (final t in trials)
        (
          stimulus: t.speech,
          choices: t.options,
          answer: t.options.indexOf(t.word),
          recap: t.word,
        ),
    ], lang);
  }

  final bool chinese;
  final String lang;
  final List<HearingTrial> trials;
  final Map<String, String> localRecordings;
  late int index, correct;
  HearingTrial get trial => trials[index];
  @override
  RoadSpeech? get speech => index >= trials.length
      ? null
      : (
          text: trial.stimulus,
          lang: lang,
          rate: chinese ? ctLevelParams(1).rate : echoLevelParams(1).rate,
          asset: localRecordings[trial.stimulus],
        );
  @override
  int get score => correct;
  @override
  int get possible => trials.length;
  @override
  int get goal => trials.length - (chinese ? ctLevelParams(1).maxErrors : 1);
  @override
  double get progress => index / trials.length;

  @override
  void resetBoard() {
    resetClock();
    index = correct = 0;
    newSound();
  }

  @override
  RunnerQuestion nextStation() => RunnerQuestion('', trial.choices, -1);

  @override
  RoadStatus? submitGate(int lane) {
    final previous = trial;
    final match = lane == previous.answer;
    if (match) correct++;
    emitCue(match ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    index++;
    if (index == trials.length) {
      feedback = previous.recap;
      return finish(
        chinese
            ? index - correct <= ctLevelParams(1).maxErrors
            : echoPassed(index - correct),
      );
    }
    newSound(recap: previous.recap, delay: chinese ? 1.1 : (match ? .6 : 1.3));
    return null;
  }
}

class DictationRoad extends HearingRoad {
  DictationRoad(this.phrases, this.lang, this.vowels) : super(795) {
    restart();
  }

  static Future<DictationRoad> load(int seed, String locale) async {
    final bank = await loadClozePhrases(pilot: false);
    final vocab = await _translationBank();
    final lang = locale == 'en' ? 'es' : 'en';
    final phrases = levelPhrases(
      buildDictationPhrases(bank, vocab, lang),
      1,
    ).toList();
    final rng = Random(seed);
    for (var i = phrases.length - 1; i > 0; i--) {
      final j = (rng.nextDouble() * (i + 1)).floor();
      final saved = phrases[i];
      phrases[i] = phrases[j];
      phrases[j] = saved;
    }
    final rules = await loadJsonAsset('assets/vocab/dictation.json') as Map;
    return DictationRoad(
      phrases.take(dictationLevelParams(1).count).toList(),
      lang,
      (rules['vowels'] as List).cast<String>().toSet(),
    );
  }

  final List<DictationPhrase> phrases;
  final String lang;
  final Set<String> vowels;
  late int index, chars, typos, reveal, streak;
  late TypingState typing;
  ({int cpm, int accuracy, bool passed}) get metrics =>
      dictationSummary(chars, typos, elapsed);
  int get currentTypos => typos + (index == phrases.length ? 0 : typing.errors);
  @override
  bool get acceptingDraft => true;
  @override
  String get editorHintKey => 'runnerDictationWrite';
  @override
  RoadSpeech? get speech => index >= phrases.length
      ? null
      : (
          text: phrases[index].text,
          lang: lang,
          rate: dictationLevelParams(1).rate,
          asset: null,
        );
  @override
  int get score => index;
  @override
  int get possible => phrases.length;
  @override
  int get goal => phrases.length;
  @override
  double get progress => index / phrases.length;

  String get mask {
    final pattern = typing.pattern;
    return [
      for (var i = 0; i < pattern.length; i++)
        if (i < max(typing.pos, reveal) ||
            isPunct(pattern[i]) ||
            pattern[i] == ' ')
          pattern[i]
        else
          '•',
    ].join();
  }

  void _presentPhrase() {
    typing = TypingState.create(
      [phrases[index].text],
      lenient: true,
      nowMs: () => (elapsed * 1000).round(),
    );
    reveal = streak = 0;
    newSound();
  }

  @override
  void resetBoard() {
    resetClock();
    draft = '';
    index = chars = typos = 0;
    _presentPhrase();
  }

  void undoChar() {
    if (!canEdit || typing.pos == 0) return;
    // The source skips punctuation at input; rewind to the last typed sign.
    do {
      typing.backspace();
    } while (typing.pos > 0 && isPunct(typing.pattern[typing.pos]));
    streak = 0;
  }

  @override
  RunnerQuestion nextStation() => RunnerQuestion('', [
    OpenResponseRunner.empty,
    draft.isEmpty ? OpenResponseRunner.empty : '→',
    OpenResponseRunner.empty,
  ], -1);

  @override
  RoadStatus? submitGate(int lane) {
    var wrong = false;
    var done = false;
    final keys = draft.runes.toList();
    var consumed = 0;
    for (final rune in keys) {
      consumed++;
      final key = String.fromCharCode(rune);
      // Most keyboard punctuation is optional in the source input.
      if (isPunct(key)) continue;
      final result = typing.pressChar(key, blockOnError: true, lenient: true);
      wrong = result.wrong;
      done = result.finished;
      if (wrong || done) break;
      streak = 0;
      if (key == ' ' || consumed == 6) break;
    }
    draft = wrong || done ? '' : String.fromCharCodes(keys.skip(consumed));
    if (wrong && ++streak >= dictationErrorsBeforeHint) {
      reveal = max(reveal, syllableEnd(typing.pattern, typing.pos, vowels));
    }
    emitCue(wrong ? RunnerCueKind.gateWrong : RunnerCueKind.gateCorrect);
    if (!done) return null;
    chars += phrases[index].length;
    typos += typing.errors;
    index++;
    if (index == phrases.length) return finish(metrics.passed);
    _presentPhrase();
    return null;
  }
}

class RhythmRoad extends HearingRoad {
  RhythmRoad() : super(796) {
    restart();
  }

  late RpSession session;
  double get _ms => elapsed * 1000;
  RhythmEchoRound get round => session.round as RhythmEchoRound;
  RpMetrics? get metrics => session.result;
  int get taps => session.rhythmTaps.length;
  @override
  RpRound get tones => round;
  @override
  int get score => ((metrics?.accuracy ?? 0) * 100).round();
  @override
  int get possible => 100;
  @override
  int get goal => 70;
  @override
  double get progress => (taps / round.beatCount).clamp(0, 1);

  @override
  void resetBoard() {
    resetClock();
    session = RpSession.create(
      seed: 'rhythm-pitch-1',
      level: 1,
    ).start(_ms).skipCalibration().startPlayback();
    newSound();
  }

  @override
  void lockSound() {
    super.lockSound();
    if (session.phase == 'response') session = session.replayTutorial();
  }

  @override
  void confirmSound(int ticket) {
    final wasHeard = heard;
    super.confirmSound(ticket);
    if (heard && !wasHeard) session = session.completePlayback(_ms);
  }

  void tap() {
    if (!inputUnlocked || aimedGate != null) return;
    session = session.recordRhythmTap(_ms);
    replaceStation(nextStation());
  }

  @override
  RunnerQuestion nextStation() => RunnerQuestion('', [
    OpenResponseRunner.empty,
    taps == 0 ? OpenResponseRunner.empty : '→',
    OpenResponseRunner.empty,
  ], -1);

  @override
  RoadStatus? submitGate(int lane) {
    session = session.submitRhythm(_ms);
    return finish(rpPassed(session.result!));
  }
}
