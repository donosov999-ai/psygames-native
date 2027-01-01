import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/game_colors.dart';
import '../../shell/audio_host.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_map.dart';
import '../../shell/level_result.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/voice.dart';
import '../languages/bilingual.dart';
import '../languages/lang_names.dart';
import '../languages/lang_picker.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_setup.dart';
import '../languages/pronunciation.dart';
import '../languages/trail/screen.dart';
import '../languages/word_bank.dart';
import 'appearance.dart';
import 'model.dart';
import 'shared_deck_store.dart';
import 'typing.dart';

export 'shared_deck_store.dart';

const _pilot =
    languageLearningPilot &&
    !bool.fromEnvironment('PSYGAMES_LANGUAGE_SKIP_VOCAB_SRS');

/// «Словарь SRS» — первый экран раздела «Языки» на Flutter.
///
/// На исходном экране был блокер на iOS (отчёт e0ad9f91, 18.09.2026): правая колонка
/// шапки и нижний ряд ответов уходили за край экрана, и партию нельзя было
/// закончить. Здесь этого класса беды нет по устройству каркаса: счётчики живут
/// в `Wrap` (переносятся, а не вылезают), название — в `Expanded` с многоточием,
/// а ряд ответов прибит снизу самим `GameShell`.
///
/// Правила и их сверка с живым TS — в `model.dart` и `test/vocab_srs_test.dart`.

/// Направление опроса.
///
/// 🔴 ЗАЧЕМ ТРЕТЬЕ. Выбор из вариантов меряет УЗНАВАНИЕ: правильный ответ лежит
/// на экране, его надо опознать. Печать меряет извлечение из памяти — тот самый
/// testing effect (Roediger & Karpicke 2006: через неделю вспоминают примерно на
/// половину больше). Это же структурное отличие от Duolingo.
///
/// ⚠️ ОТЛИЧИЕ ОТ ВЕБ-ВЕРСИИ, НАМЕРЕННОЕ И ЗАМЕТНОЕ. В вебе печать показывается
/// только при ФИЗИЧЕСКОЙ клавиатуре (`hasPhysicalKeyboard`, проверка
/// `pointer: fine`): там та же сборка открывается и на макбуке, и метод Шестова
/// без настоящих клавиш не метод. Здесь сборка мобильная, и экранная клавиатура —
/// это и есть клавиатура телефона; печать слова меряет ПРИПОМИНАНИЕ, а не
/// слепой набор, поэтому запрет не переносится. Если решим иначе — вернуть
/// проверку одной строкой.
const _introWords = {
  'book',
  'water',
  'bread',
  'milk',
  'apple',
  'house',
  'dog',
  'cat',
  'sun',
  'door',
  'hand',
  'table',
  'rain',
  'tree',
  'flower',
  'school',
};

enum VocabDirection { recognize, recall, typing }

enum VocabPhase { config, playing, result }

typedef _SessionQueue = ({
  List<CardRef> cards,
  Map<String, List<({String base, String target})>> pools,
  int switches,
});
typedef _SpokenWord = ({String text, String lang});

/// Сколько новых слов за подход — те же четыре значения, что в веб-версии.
const List<int> vocabNewLimits = [5, 10, 20, 30];

/// Пауза перед следующей карточкой. На ошибке дольше: верный ответ надо успеть
/// прочитать, иначе ошибка ничему не учит (числа из веб-версии).
const int vocabNextDelayOkMs = 450;
const int vocabNextDelayWrongMs = 1100;

class VocabSrsScreen extends StatefulWidget {
  const VocabSrsScreen({
    super.key,
    required this.state,
    this.clock,
    this.vocabOverride,
    this.storeOverride,
    this.random,
    this.voice,
  });

  final SharedState state;

  /// Часы партии. Не заданы — настоящие. Задаются пробой и замером.
  final int Function()? clock;

  /// Словарь мимо ассетов — только для проб.
  final List<VocabEntry>? vocabOverride;

  /// Колода мимо общей памяти — только для проб.
  final DeckStore? storeOverride;

  final double Function()? random;
  final VoiceLayer? voice;

  @override
  State<VocabSrsScreen> createState() => _VocabSrsScreenState();
}

class _VocabSrsScreenState extends State<VocabSrsScreen> {
  late LevelLadder _runs;
  late final SharedPreferences _preferences;
  late final String _settingsKey;
  late final Map<String, String> _preset;
  late final bool _autostart;
  late final _homeModeKey =
      SharedState.gamePreferenceKey('vocab_srs_home_mode');
  late bool _showLevels = _preset.isEmpty &&
      widget.state.get(_homeModeKey) == 'levels';
  late final bool _temporarySettings;
  late final _feedback = AnswerFeedback(
    widget.state,
    adapter: spokenAnswerFeedback,
  );
  WordBank? _wordBank;
  List<VocabEntry> get _vocab => _wordBank?.core ?? const [];
  LangNames _names = LangNames.empty;

  VocabPhase _phase = VocabPhase.config;
  String _targetLang = 'es';
  int _newLimit = 10;
  String? _learningRun;
  late final _learning = LearningStore(
    widget.state,
    now: () => DateTime.fromMillisecondsSinceEpoch(_now),
  );
  VocabDirection _direction = VocabDirection.recognize;

  /// Режим билингво: две колоды вперемешку в одной партии.
  bool _bilingual = false;

  /// Второй язык, КАК ЕГО ВЫБРАЛ человек. Настоящий второй — [_second]: он
  /// гарантированно не совпадает ни с первым, ни с родным.
  String _wantedSecond = 'es';
  bool _autoPronounce = false;
  bool _pronounceBoth = false;

  List<CardRef> _queue = [];
  int _idx = 0;
  List<String> _options = [];
  String? _picked;
  int _correct = 0;
  int _wrong = 0;
  int _shownAtMs = 0;
  SrsStats? _stats;
  Future<CardRef?>? _setupCard;
  bool _starting = false;
  Map<String, int> _familiarDistractors = const {};
  bool _finishing = false;
  bool _hasNext = false;
  int? _completedLevel;
  bool _countedWin = false;
  int? _nextReviewAt;
  WordPronunciations _ipa = const {};
  VoiceLayer? _voice;
  int _voiceTicket = 0;
  int? _speakingTicket;
  Future<void>? _voiceStop;
  String? _voiceMessage;
  bool _reviewReady = false;

  /// Набор ответа: живёт ровно одну карточку.
  TypingState? _typing;
  int _typos = 0;

  /// 🔴 КОЛОДА ЖИВЁТ НА ПАРЕ ЯЗЫКОВ, А В БИЛИНГВО ПАР ДВЕ. Движок и пул
  /// отвлекающих — по языку карточки: у английского и испанского расписание
  /// повторов своё, и оценка, ушедшая не в ту колоду, вернула бы карточку по
  /// чужому графику. Отвлекающие из чужого языка сделали бы ответ очевидным.
  final Map<(String, String?), VocabSrs> _engines = {};
  int _statsRequest = 0;
  Map<String, List<({String base, String target})>> _pools = const {};

  /// Сколько раз язык НА САМОМ ДЕЛЕ сменился за партию (0 вне билингво).
  int _switches = 0;

  // Замеры партии — те же поля, что пишет веб-версия в `details`.
  int _startMs = 0;
  int _answers = 0;
  int _rtSum = 0;
  int _typosTotal = 0;
  int _reviewsDone = 0;
  final Set<WordId> _newLearned = {};
  final Set<WordId> _retried = {};

  int get _now =>
      (widget.clock ?? () => DateTime.now().millisecondsSinceEpoch)();

  /// Learning profiles can change the translation language independently of
  /// the interface; legacy decks still use the interface language.
  String get _baseLang =>
      _pilot ? learningAnchor(widget.state) : widget.state.language;

  String? get _second {
    final choices = _langs.where((l) => l != _targetLang);
    if (choices.contains(_wantedSecond)) return _wantedSecond;
    return choices.firstOrNull;
  }

  List<String> get _langsInPlay =>
      _bilingual ? [_targetLang, _second!] : [_targetLang];
  bool get _dualRecognition =>
      _bilingual && _direction == VocabDirection.recognize;

  String? get _bilingualCaption {
    final second = _second;
    if (second == null) return null;
    final firstName = _names.name(_targetLang);
    final secondName = _names.name(second);
    final baseName = _names.name(_baseLang);
    return _direction == VocabDirection.recognize
        ? '$firstName + $secondName → $baseName'
        : '$baseName → $firstName / $secondName';
  }

  @override
  void initState() {
    super.initState();
    // Shared across profiles and included in the ordinary application snapshot.
    _settingsKey = SharedState.gamePreferenceKey('vocab_srs_settings');
    _preset = GamePreset.params;
    _autostart = GamePreset.autostart;
    _temporarySettings =
        _autostart ||
        [
          'targetLang',
          'newLimit',
          'direction',
          bilingualKey,
          'lang2',
        ].any(_preset.containsKey);
    _runs = LevelLadder(
      gameId: 'vocab_srs',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  @override
  void dispose() {
    _stopVoice();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    _preferences = await SharedPreferences.getInstance();
    await _runs.load();
    final override = widget.vocabOverride;
    final legacy = override == null
        ? await loadWordBank()
        : WordBank(core: override);
    final WordBank bank;
    if (_pilot && override == null) {
      await _learning.loadCourse();
      bank = WordBank(
        core: await loadLearningVocabulary(),
        extension: legacy.extension,
      );
    } else {
      bank = legacy;
    }
    final names = await LangNames.load();
    final ipa = await loadWordPronunciations();
    if (!mounted) return;
    // Preview/deep-link options override only the fields they specify.
    // They are not saved back, but must not turn off the player's voice setting.
    final saved = _autostart
        ? const <String, Object?>{}
        : _loadSettings();
    setState(() {
      _names = names;
      _wordBank = bank;
      _ipa = ipa;
      // 🔴 НАСТРОЙКИ ШАГА ЗАРЯДКИ — ИЗ АДРЕСА, КАК В ВЕБЕ (`useGamePreset`).
      // Языковая зарядка открывает словарь с `?targetLang=…&bilingual=1&lang2=…`;
      // без этого шаг зарядки открылся бы с настройками по умолчанию, и «два языка
      // вперемешку» молча стали бы одним. Умолчание языка — как в веб-версии:
      // англичанину испанский, остальным английский.
      final defaultLang = _baseLang == 'en' ? 'es' : 'en';
      final target = _preset['targetLang'] ?? saved['targetLang'];
      _targetLang = target is String && _langs.contains(target)
          ? target
          : _langs.contains(defaultLang)
          ? defaultLang
          : _langs.firstOrNull ?? defaultLang;
      final limit = _preset.containsKey('newLimit')
          ? int.tryParse(_preset['newLimit']!)
          : saved['newLimit'];
      _newLimit = limit is int && vocabNewLimits.contains(limit) ? limit : 10;
      _direction = switch (_preset['direction'] ?? saved['direction']) {
        'recall' => VocabDirection.recall,
        'typing' => VocabDirection.typing,
        _ => VocabDirection.recognize,
      };
      final second = _preset['lang2'] ?? saved['lang2'];
      _wantedSecond = second is String && _langs.contains(second)
          ? second
          : pairFor(_baseLang)[1];
      final bilingual = _preset[bilingualKey] ?? saved[bilingualKey];
      _bilingual =
          _second != null &&
          (bilingual == true || bilingual == 'true' || bilingual == '1');
      // Билингво из каталога работает только в режиме узнавания: на экране оба
      // иностранных слова, ответ — на родном. Явный direction адреса задаёт шаг зарядки.
      if (_bilingual && !_preset.containsKey('direction')) {
        _direction = VocabDirection.recognize;
      }
      _autoPronounce = saved['autoPronounce'] == true;
      _pronounceBoth = saved['pronounceBoth'] == true;
    });
    _refreshSetupPreview();
    await _refreshStats();
    // Уровень уже загружен — только теперь можно стартовать сам: иначе автостарт
    // («Вызов дня», шаг зарядки) сыграл бы первый подход человеку с двенадцатым.
    if (mounted && _autostart) await _start();
  }

  void _stopVoice() {
    _voiceTicket++;
    final wasSpeaking = _speakingTicket != null;
    _speakingTicket = null;
    final voice = _voice;
    if (wasSpeaking && voice != null) {
      final previous = _voiceStop;
      _voiceStop = _cancelVoice(voice, previous);
    }
  }

  Future<void> _cancelVoice(VoiceLayer voice, Future<void>? previous) async {
    try {
      await previous;
      await voice.cancel().timeout(const Duration(milliseconds: 750));
    } catch (_) {
      // Cancelling an optional audio aid must not stop a round.
    }
  }

  Future<void> _speak(String word, String lang) =>
      _speakWords([(text: word, lang: lang)]);

  Future<void> _speakWords(List<_SpokenWord> words) async {
    _stopVoice();
    final ticket = _voiceTicket;
    final route = ModalRoute.of(context);
    bool current() =>
        mounted && ticket == _voiceTicket && (route?.isCurrent ?? true);
    setState(() => _voiceMessage = null);
    try {
      final voice = _voice ??=
          widget.voice ?? await AudioHost.voice(widget.state);
      if (!current()) return;
      await _voiceStop;
      if (!current()) return;
      _speakingTicket = ticket;
      var missed = false;
      for (final word in words) {
        if (!current()) return;
        final spoken = await voice.speak(
          word.text,
          word.lang,
          stillCurrent: current,
          requireSystemVoice: true,
        );
        missed |= !spoken;
      }
      if (missed && current()) {
        setState(
          () => _voiceMessage = L.t(
            voice.soundOn() ? 'srsPronunciationUnavailable' : 'voiceSoundOff',
          ),
        );
      }
    } catch (_) {
      if (current()) {
        setState(() => _voiceMessage = L.t('srsPronunciationUnavailable'));
      }
    } finally {
      if (_speakingTicket == ticket) _speakingTicket = null;
    }
  }

  void _scheduleAutoVoice(CardRef card) {
    if (!_autoPronounce || _autostart || GamePreset.isWarmup ||
        GamePreset.isTransit || GamePreset.flag('quiet') || !appSoundOn(widget.state)) {
      return;
    }
    final first = _langOf(card);
    final words = <_SpokenWord>[
      if (wordPronunciationLanguages.contains(first) &&
          (_pronounceBoth || first == _targetLang))
        (text: card.target, lang: first),
      if (_pronounceBoth &&
          card.secondTarget != null &&
          wordPronunciationLanguages.contains(card.secondLang))
        (text: card.secondTarget!, lang: card.secondLang!),
    ];
    if (words.isEmpty) return;
    final ticket = _voiceTicket;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          ticket == _voiceTicket &&
          _phase == VocabPhase.playing &&
          _idx < _queue.length &&
          identical(_queue[_idx], card) &&
          (ModalRoute.of(context)?.isCurrent ?? true)) {
        unawaited(_speakWords(words));
      }
    });
  }

  Map<String, Object?> _loadSettings() {
    final raw = _preferences.getString(_settingsKey);
    if (raw == null) return const {};
    try {
      final value = jsonDecode(raw);
      return value is Map<String, Object?> ? value : const {};
    } on FormatException {
      return const {};
    }
  }

  void _changeSettings(
    VoidCallback change, {
    bool affectsBank = false,
    bool affectsQueue = false,
  }) {
    if (_starting) return;
    setState(change);
    if (affectsBank) unawaited(_refreshStats());
    if (affectsBank || affectsQueue) _refreshSetupPreview();
    if (_temporarySettings) return;
    unawaited(_saveSettings());
  }

  Future<void> _saveSettings() async {
    try {
      final written = await _preferences.setString(
        _settingsKey,
        jsonEncode({
          'targetLang': _targetLang,
          'lang2': _wantedSecond,
          bilingualKey: _bilingual,
          'newLimit': _newLimit,
          'direction': _direction.name,
          'autoPronounce': _autoPronounce,
          'pronounceBoth': _pronounceBoth,
        }),
      );
      if (!written) throw StateError('SRS preferences were not saved');
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'SRS settings',
        ),
      );
    }
  }

  List<String> get _langs {
    final v = _wordBank?.core;
    if (v == null || v.isEmpty) return const [];
    return [
      for (final k in v.first.keys)
        if (L.locales.contains(k) && k != _baseLang) k,
    ];
  }

  VocabSrs _engineFor(String lang) {
    final paired = _dualRecognition
        ? (lang == _targetLang ? _second : _targetLang)
        : null;
    return _engines.putIfAbsent(
      (lang, paired),
      () => VocabSrs(
        vocab:
            _wordBank
                ?.forLanguages({_baseLang, lang, ?paired}, interleave: true)
                .where(
                  (row) =>
                      row[_baseLang] != row[lang] &&
                      (paired == null || row[_baseLang] != row[paired]),
                )
                .toList() ??
            const [],
        baseLang: _baseLang,
        targetLang: lang,
        store:
            widget.storeOverride ??
            (_pilot ? _learning.decks : SharedDeckStore(widget.state)),
        nowMs: () => _now,
        random: widget.random,
      ),
    );
  }

  String? get _learningStatus {
    if (!_pilot) return null;
    final profile = _learning.read(_targetLang);
    final now = DateTime.fromMillisecondsSinceEpoch(_now);
    final active = profile.activeCount;
    final fresh = profile.introducedToday(now);
    final due = profile.pilotSummary(now).due;
    return [
      ?learningBandStatus(_learning, _targetLang, profile),
      L.f('pgStudyLearningDueNewToday', {
        'value1': '$active',
        'value2': '$due',
        'value3': '$fresh',
        'value4': '$dailyWordLimit',
      }),
    ].join('\n');
  }

  Future<void> _refreshStats() async {
    final request = ++_statsRequest;
    final lang = _targetLang;
    final s = await _engineFor(lang).getStats();
    if (mounted && request == _statsRequest) setState(() => _stats = s);
  }

  /// «Мои слова»: окно с полем, по строке на пару. Слова ложатся в колоду ВЫБРАННОГО языка
  /// и приходят в занятие вместе со словарными. Счётчик «своих» был и раньше, а завести
  /// слово было негде: у `addCustomWords` не было ни одного вызова (7131da25).
  Future<void> _openMyWords() async {
    if (_starting) return;
    final lang = _targetLang;
    await showDialog<void>(
      context: context,
      builder: (context) => _MyWordsDialog(
        example: '${_names.name(_baseLang)} = ${_names.name(lang)}',
        add: _engineFor(lang).addCustomWords,
      ),
    );
    if (!mounted) return;
    await _refreshStats();
    if (mounted) _refreshSetupPreview();
  }

  void _refreshSetupPreview() {
    if (!showPersonalGameHome(_wordBank != null)) return;
    // Read the same queue as Start. Do not prepare/grade its first card,
    // reserve a learning slot, run pronunciation or start session clocks.
    final preview = _buildSessionQueue().then(
      (queue) => queue.cards.firstOrNull,
    );
    setState(() {
      _setupCard = preview;
    });
  }

  Future<_SessionQueue> _buildSessionQueue({String? learningRun}) async {
    // Freeze the settings of this read. A new preview may be requested while
    // this one is still awaiting the saved deck.
    final langs = _langsInPlay;
    final primary = _targetLang;
    final baseLang = _baseLang;
    final limit = _newLimit;
    final vocabulary = _vocab;
    final engines = {for (final lang in langs) lang: _engineFor(lang)};
    final pairedWords = _dualRecognition
        ? {for (final word in engines[primary]!.vocab) 'v:${word['en']}': word}
        : null;
    final byLang = <String, List<CardRef>>{};
    final pools = <String, List<({String base, String target})>>{};
    for (final (index, l) in langs.indexed) {
      final engine = engines[l]!;
      final q = await engine.buildQueue(limit, includeAllNew: _pilot);
      pools[l] = q.pool;
      if (_pilot) {
        // Personal cards have one target language, not a translated pair.
        // Leave them in the single-language decks without taking pair slots.
        final due = [
          for (final card in q.due)
            if (pairedWords?.containsKey(card.id) ?? true) card,
        ];
        final all = {
          for (final card in await engine.learningCards())
            if (pairedWords?.containsKey(card.id) ?? true)
              studyCardId(baseLang, card.id): card,
        };
        // The shared curriculum may recommend an active word from another
        // game, but must not pull a card forward in this pair's SRS schedule.
        final eligible = {
          for (final card in [...due, ...q.fresh])
            if (pairedWords?.containsKey(card.id) ?? true)
              studyCardId(baseLang, card.id),
        };
        var ids = _learning.select(
          l,
          vocabulary,
          eligible: eligible,
          personal: all.keys.where((id) => id.startsWith('own:')),
          newLimit: _learning.newWordLimit(langs.length, index, learningRun),
        );
        // A direction-specific review may be due even if that word was
        // practiced more recently through a different translation language.
        ids = {
          ...due.map((card) => studyCardId(baseLang, card.id)),
          ...ids,
        }.toList();
        final profile = _learning.read(l);
        byLang[l] = [
          for (final id in ids.take(12))
            CardRef(
              id: all[id]!.id,
              base: all[id]!.base,
              target: all[id]!.target,
              isNew: !profile.words.containsKey(id),
              lang: l,
            ),
        ];
        continue;
      }
      byLang[l] = [
        for (final c in [...q.due, ...q.fresh]) c.withLang(l),
      ];
    }

    List<CardRef> cards;
    var switches = 0;
    if (pairedWords != null) {
      final paired = _combineDual(
        byLang,
        pairedWords,
        primary: primary,
        secondLang: langs[1],
        baseLang: baseLang,
      );
      cards = _pilot ? paired.take(12).toList() : paired;
    } else if (langs.length > 1) {
      final total = byLang.values.fold<int>(0, (n, v) => n + v.length);
      final spread = spreadByRow(
        byLang,
        _pilot && total > 12 ? 12 : total,
        langs,
      );
      cards = [for (final x in spread.items) x.item];
      switches = spread.switches;
    } else {
      cards = byLang[primary] ?? const [];
    }

    return (cards: cards, pools: pools, switches: switches);
  }

  bool get _canOfferGentleStart =>
      _pilot &&
      !_autostart &&
      !GamePreset.isPreset &&
      _direction == VocabDirection.recognize &&
      _langsInPlay.every((lang) {
        final progress = _learning.read(lang);
        return progress.startGroup == null &&
            progress.words.isEmpty &&
            _learning.readDeck(_baseLang, lang) == null &&
            _learning.course.bands.containsKey(lang);
      });

  Future<bool?> _offerGentleStart() async {
    final langs = _langsInPlay;
    final preview = await _buildSessionQueue();
    if (!mounted || widget.state.activeProfile != _learning.profile) {
      return null;
    }
    final planned = preview.cards.map((card) => card.id).toSet();
    final rows = _vocab.where((row) {
      final word = row['en'];
      return _introWords.contains(word) &&
          !planned.contains('v:$word') &&
          [_baseLang, ...langs].every((lang) => (row[lang] ?? '').isNotEmpty);
    });
    final example = rows.firstOrNull;
    if (example == null) return false;
    final target = example[langs.first]!;
    final trial = DemoTrial(
      text: langs.map((lang) => example[lang]!).join(' / '),
      answer: example[_baseLang]!,
      playAudio: wordPronunciationLanguages.contains(langs.first)
          ? (current) => _listenLesson(target, langs.first, current)
          : null,
      stopAudio: () async {
        final voice = _voice;
        if (voice != null) {
          _voiceStop = _cancelVoice(voice, _voiceStop);
          await _voiceStop;
        }
      },
    );
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('vocab-gentle-intro'),
        scrollable: true,
        title: Text(L.t('pgStudyLevelBeginner')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(L.t('vocabSrsHint'), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            DemoCard(trial: trial, side: 208),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('vocab-gentle-choose'),
            onPressed: () => Navigator.pop(context, false),
            child: Text(L.t('pgStudyChooseASetManually')),
          ),
          FilledButton(
            key: const Key('vocab-gentle-play'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(L.t('start')),
          ),
        ],
      ),
    );
  }

  Future<void> _start() async {
    if (_starting || _phase == VocabPhase.playing) return;
    setState(() => _starting = true);
    try {
      _feedback.clear();
      _engines.clear();
      _learningRun = _pilot ? learningWorkoutId(_bilingual) : null;
      final gentle = _canOfferGentleStart ? await _offerGentleStart() : false;
      if (!mounted || gentle == null) return;
      if (gentle) {
        for (final lang in _langsInPlay) {
          if (widget.state.activeProfile != _learning.profile) return;
          await _learning.setStart(lang, 0);
          if (!mounted) return;
        }
      } else if (_pilot &&
          !await prepareLearning(
            context: context,
            store: _learning,
            languages: _langsInPlay,
            anchor: _baseLang,
            vocabulary: _vocab,
            names: _names,
            auto: _autostart,
          )) {
        return;
      }
      if (!mounted) return;
      final q = await _buildSessionQueue(learningRun: _learningRun);
      if (!mounted) return;
      if (q.cards.isEmpty) {
        if (_pilot) showLearningEmpty(context);
        await _showResult(hasNext: false);
        // Слова на сегодня кончились — дневная норма выполнена, шаг тропы пройден. Без
        // итога тропа стояла на «Словаре» до завтра: играть нечего, а дальше не пускает.
        if (_pilot && mounted && GamePreset.isTransit) {
          await _runs.win(advance: false, report: false);
        }
        return;
      }
      setState(() {
        // Key by concept so a retry uses the same step. Leave the last
        // question on the existing path even in a short bilingual queue.
        _familiarDistractors = gentle
            ? {
                for (final (index, card) in q.cards.indexed)
                  if (index < 3 && (index == 0 || index < q.cards.length - 1))
                    card.id: 3 - index,
              }
            : const {};
        _pools = q.pools;
        _switches = q.switches;
        _queue = q.cards;
        _idx = 0;
        _correct = 0;
        _wrong = 0;
        _picked = null;
        _answers = 0;
        _rtSum = 0;
        _typosTotal = 0;
        _reviewsDone = 0;
        _newLearned.clear();
        _retried.clear();
        _startMs = _now;
        _phase = VocabPhase.playing;
        _prepare(q.cards.first);
        _shownAtMs = _now;
      });
      if (_direction == VocabDirection.recognize) {
        _scheduleAutoVoice(q.cards.first);
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _showResult({
    int? completedLevel,
    required bool hasNext,
    bool countedWin = false,
  }) async {
    final stats = await Future.wait([
      for (final lang in _langsInPlay) _engineFor(lang).getStats(),
    ]);
    if (!mounted) return;
    final dates = stats.map((s) => s.nextDueAt).whereType<int>();
    final next = dates.isEmpty ? null : dates.reduce((a, b) => a < b ? a : b);
    setState(() {
      _stats = stats.first;
      _nextReviewAt = next;
      _hasNext = hasNext;
      _completedLevel = completedLevel;
      _countedWin = countedWin;
      _phase = VocabPhase.result;
    });
  }

  List<CardRef> _combineDual(
    Map<String, List<CardRef>> byLang,
    Map<String, VocabEntry> pairedWords, {
    required String primary,
    required String secondLang,
    required String baseLang,
  }) {
    final first = byLang[primary] ?? const [];
    final second = byLang[secondLang] ?? const [];
    final firstById = {for (final c in first) c.id: c};
    final secondById = {for (final c in second) c.id: c};
    final ids = _pilot
        ? {
            for (final row in spreadByRow(
              byLang,
              first.length + second.length,
              [primary, secondLang],
            ).items)
              row.item.id,
          }
        : {...firstById.keys, ...secondById.keys};
    final out = <CardRef>[];
    for (final id in ids) {
      final a = firstById[id], b = secondById[id];
      final pair = pairedWords[id];
      final base = pair?[baseLang] ?? a?.base ?? b?.base ?? '';
      final firstTarget = pair?[primary] ?? a?.target ?? '';
      final secondTarget = pair?[secondLang] ?? b?.target ?? '';
      if (base.isEmpty || firstTarget.isEmpty || secondTarget.isEmpty) continue;
      out.add(
        CardRef(
          id: id,
          base: base,
          target: firstTarget,
          isNew: (a?.isNew ?? false) || (b?.isNew ?? false),
          lang: primary,
          secondTarget: secondTarget,
          secondLang: secondLang,
          // A displayed translation does not pull a future SRS review
          // forward or consume a second language's new-word budget.
          reviewLanguages: _pilot
              ? {if (a != null) primary, if (b != null) secondLang}
              : null,
        ),
      );
    }
    return out;
  }

  String _langOf(CardRef card) => card.lang ?? _targetLang;

  WordId _studyWord(CardRef card, [String? lang]) =>
      (lang: lang ?? _langOf(card), id: studyCardId(_baseLang, card.id));

  Set<String> _reviewLanguages(CardRef card) =>
      card.reviewLanguages ?? {_langOf(card), ?card.secondLang};

  /// Что показать под карточкой: варианты ответа или поле набора.
  void _prepare(CardRef card) {
    _reviewReady = false;
    _voiceMessage = null;
    if (_pilot) {
      for (final lang in _reviewLanguages(card)) {
        unawaited(_learning.show(_studyWord(card, lang), runId: _learningRun));
      }
    }
    if (_direction == VocabDirection.typing) {
      _typing = _pilot
          ? null
          : TypingState.create([card.target], nowMs: () => _now);
      _typos = 0;
      _options = const [];
    } else {
      _typing = null;
      _options = _optionsFor(card);
    }
  }

  List<String> _optionsFor(CardRef card) {
    final pool = _pools[_langOf(card)] ?? const [];
    final right = _direction == VocabDirection.recognize
        ? card.base
        : card.target;
    final alternateAnswers = <String>{};
    final secondLang = card.secondLang;
    if (secondLang != null) {
      for (final p in _pools[secondLang] ?? const []) {
        if (p.target == card.secondTarget) alternateAnswers.add(p.base);
      }
    }
    final words = [
      for (final p in pool)
        // Several words can have the same translation. Do not offer a second
        // valid answer just because the bank stores it on another card.
        if (_direction == VocabDirection.recognize
            ? p.target != card.target && !alternateAnswers.contains(p.base)
            : p.base != card.base)
          _direction == VocabDirection.recognize ? p.base : p.target,
    ];
    final engine = _engineFor(_langOf(card));
    final familiarCount = _familiarDistractors[card.id];
    if (familiarCount == null) return engine.buildOptions(right, words);

    final familiar = {
      for (final row in _vocab)
        if (_introWords.contains(row['en'])) row[_baseLang],
    };
    final simple = words.where(familiar.contains).toSet()..remove(right);
    if (familiarCount == 3 && simple.length >= 3) {
      return engine.buildOptions(right, simple.toList());
    }

    final otherCount = 3 - familiarCount;
    final other = words.where((word) => !familiar.contains(word)).toSet()
      ..remove(right);
    if (simple.length < familiarCount || other.length < otherCount) {
      return engine.buildOptions(right, words);
    }

    Iterable<String> pick(Set<String> pool, int count) => engine
        .buildOptions(right, pool.toList())
        .where((word) => word != right)
        .take(count);
    return engine.buildOptions(right, [
      ...pick(simple, familiarCount),
      ...pick(other, otherCount),
    ]);
  }

  void _countAnswer(CardRef card, {required bool correct, required int rt}) {
    _answers += 1;
    _rtSum += rt;
    if (!correct) return;
    if (card.isNew) {
      _newLearned.add((lang: _pilot ? _langOf(card) : '', id: card.id));
    } else {
      _reviewsDone += 1;
    }
  }

  Future<void> _pick(String option) async {
    if (_picked != null || _feedback.busy || _phase != VocabPhase.playing) {
      return;
    }
    final card = _queue[_idx];
    final right = _direction == VocabDirection.recognize
        ? card.base
        : card.target;
    final rt = _now - _shownAtMs;
    final correct = option == right;
    _stopVoice();

    setState(() {
      _picked = option;
      if (correct) {
        _correct += 1;
      } else {
        _wrong += 1;
      }
    });
    _countAnswer(card, correct: correct, rt: rt);

    var queue = _queue;
    if (!correct &&
        (!_pilot || _retried.add((lang: _langOf(card), id: card.id)))) {
      queue = [..._queue];
      queue.insert(
        (_idx + vocabRetryOffset).clamp(0, queue.length),
        card.withLang(_langOf(card)),
      );
      if (mounted) setState(() => _queue = queue);
    }

    final grade = gradeFromAnswer(correct: correct, rtMs: rt);
    final languages = _reviewLanguages(card);
    final grading = Future.wait([
      for (final lang in languages) _engineFor(lang).gradeCard(card.id, grade),
    ]);
    await _feedback.show(option, right, right: correct);
    await grading;
    if (_pilot) {
      for (final lang in languages) {
        await _learning.answer(
          _studyWord(card, lang),
          WordEvidence.recognition,
          correct,
        );
      }
    }
    if (!mounted || _picked != option) return;
    await _answerChecked(card);
  }

  /// Нажатие клавиши при печати ответа.
  ///
  /// Проводка та же, что у выбора, — карточка, оценка SM-2, переход; отличий
  /// ровно два, и оба по ТЗ веб-версии:
  ///   · дойти до конца можно только набрав слово ЦЕЛИКОМ верно, значит ответ
  ///     всегда верный;
  ///   · опечатки НЕ идут в ошибки сессии — они блокировали курсор и уже
  ///     исправлены, считать их провалом значило бы наказывать за то, чему
  ///     упражнение учит. Они уходят в ОЦЕНКУ карточки: без единой опечатки
  ///     «easy», с опечатками «good».
  Future<void> _type(String ch) async {
    final st = _typing;
    if (st == null ||
        _picked != null ||
        _feedback.busy ||
        _phase != VocabPhase.playing) {
      return;
    }
    final r = st.pressChar(ch, blockOnError: true);
    if (r.wrong) _typos += 1;
    setState(() {});
    if (!r.finished) return;

    await _completeTypedAnswer(true);
  }

  Future<void> _submitRecall(String? response) async {
    if (_picked != null || _feedback.busy || _phase != VocabPhase.playing) {
      return;
    }
    String comparable(String text) =>
        text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    if (response != null && comparable(response).isEmpty) return;
    await _completeTypedAnswer(
      response != null &&
          comparable(response) == comparable(_queue[_idx].target),
    );
  }

  Future<void> _completeTypedAnswer(bool correct) async {
    final card = _queue[_idx];
    final rt = _now - _shownAtMs;
    setState(() {
      _picked = card.target;
      if (correct) {
        _correct += 1;
      } else {
        _wrong += 1;
      }
    });
    _countAnswer(card, correct: correct, rt: rt);
    _typosTotal += _typos;
    final grade = !correct
        ? Grade.again
        : (_typos == 0 && rt < vocabEasyRtMs * 3 ? Grade.easy : Grade.good);
    final grading = _engineFor(_langOf(card)).gradeCard(card.id, grade);
    await _feedback.show('typing', 'typing', right: correct);
    await grading;
    if (_pilot) {
      await _learning.answer(_studyWord(card), WordEvidence.recall, correct);
    }
    if (!mounted || _picked != card.target) return;
    await _answerChecked(card);
  }

  Future<void> _answerChecked(CardRef card) async {
    // In an ordinary recall/typing round the answer stays readable and
    // replayable after grading. Timed/playlist launches keep their cadence.
    if (_direction != VocabDirection.recognize &&
        !_autostart &&
        wordPronunciationLanguages.contains(_langOf(card))) {
      setState(() => _reviewReady = true);
      _scheduleAutoVoice(card);
      return;
    }
    await _advanceCard();
  }

  Future<void> _advanceCard() async {
    _stopVoice();
    if (_reviewReady) setState(() => _reviewReady = false);
    final next = _idx + 1;
    if (next >= _queue.length) {
      await _finish();
      return;
    }
    setState(() {
      _idx = next;
      _picked = null;
      _prepare(_queue[next]);
      _shownAtMs = _now;
    });
    if (_direction == VocabDirection.recognize) {
      _scheduleAutoVoice(_queue[next]);
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    try {
      final played = _runs.level;
      final counted = await _recordRound(played);
      if (!mounted) return;
      final justPlayed = {for (final card in _queue) (card.id, _langOf(card))};
      final next = await _buildSessionQueue(learningRun: _learningRun);
      if (!mounted) return;
      await _showResult(
        completedLevel: played,
        // Слово с ошибкой сразу снова «к повтору». Если кроме только что сыгранных карточек
        // дать нечего, «Продолжить» гоняло бы то же слово по кругу без уровня.
        hasNext: next.cards.any(
          (card) => !justPlayed.contains((card.id, _langOf(card))),
        ),
        countedWin: counted,
      );
    } finally {
      _finishing = false;
    }
  }

  Future<bool> _recordRound(int doneRun) {
    // 🔴 ОТЧЁТ О ПАРТИИ — ОДИН, И ШЛЁТ ЕГО ЛЕСТНИЦА. `LevelLadder.win()` сама
    // отдаёт партию в веб-половину (шаг зарядки, статистика, токены, серия дней).
    // Первая редакция слала ещё и свой отчёт — проба поймала ДВЕ партии на одну
    // игру: шаг зарядки двигался бы дважды, статистика удваивалась.
    //
    // Повтор и изучение одинаково попадают в статистику и сохраняют расписание
    // карточек, но обычный повтор не открывает уровень и не начисляет звёзды.
    // У отдельной лестницы прогрессивной зарядки сохраняется прежний контракт.
    //
    // Поля `details` — те же, что пишет веб-версия, до имени. `passed` не пишем
    // НАМЕРЕННО, как и веб: провала у подхода нет.
    return _runs.win(
      score: _correct,
      timeSeconds: ((_now - _startMs) / 1000).round(),
      errors: _wrong,
      advance: _newLearned.isNotEmpty || GamePreset.progressive,
      mode: _direction.name,
      difficulty: '$_baseLang→$_targetLang',
      details: {
        'level': doneRun,
        'base_lang': _baseLang,
        // В билингво цель не одна — пишем пару и ЧИСЛО НАСТОЯЩИХ СМЕН: по флагу
        // не видно, что материал одного языка кончился на середине.
        'target_lang': _bilingual ? _langsInPlay.join('+') : _targetLang,
        if (_bilingual) 'lang_switches': _switches,
        'cards_total': _queue.length,
        // Keep the legacy concept count. The pilot tracks each target language
        // separately, so two successful translations can be two new cards.
        'new_learned': _newLearned.length,
        'reviews_done': _reviewsDone,
        'accuracy': _answers > 0 ? _correct / _answers : 0,
        'mean_rt_ms': _answers > 0 ? (_rtSum / _answers).round() : 0,
        'new_limit': _newLimit,
        'typos': _typosTotal,
      },
    );
  }

  Widget _result(double height) {
    final completed = _completedLevel;
    final owned = GamePreset.isWarmup || GamePreset.isTransit;
    final unavailable = _hasNext
        ? null
        : (
            message: L.t('srsAllDone'),
            detail: _nextReviewAt == null
                ? null
                : '${L.t('srsNextDue')}: ${_when(_nextReviewAt!)}',
          );
    void openSettings() {
      setState(() => _phase = VocabPhase.config);
      _refreshSetupPreview();
    }

    final settings = GameResultAction(
      key: const Key('level-result-settings'),
      label: L.t('settings'),
      icon: Icons.tune_rounded,
      onTap: openSettings,
    );
    final score =
        '${L.t('hud_correct')}: $_correct · ${L.t('hud_errors')}: $_wrong';
    if (completed == null || !_countedWin || owned) {
      return SizedBox(
        height: height,
        child: LevelResult.adapt(
          ReportOutcomeAdapter(
            title: unavailable?.message ?? L.t('done'),
            score: completed == null ? null : score,
            details: unavailable?.detail == null
                ? null
                : Text(unavailable!.detail!),
            action: owned
                ? null
                : _hasNext
                ? GameResultAction(
                    key: const Key('level-result-next'),
                    label: L.t('exitConfirmStay'),
                    icon: Icons.arrow_forward,
                    onTap: _start,
                  )
                : settings,
            moreActions: !owned && _hasNext ? [settings] : const [],
          ),
        ),
      );
    }
    final stats = _stats;
    return SizedBox(
      height: height,
      child: LevelResult.adapt(
        LevelOutcomeAdapter(
          passed: true,
          playedLevel: completed,
          advanceLadder: _runs,
          score: score,
          details: _learningStatus != null
              ? Text(_learningStatus!)
              : stats == null
              ? null
              : Text(
                  '${L.t('srsLearnedLabel')}: ${stats.learned}/${stats.totalWords}',
                ),
          playNext: _hasNext ? _start : null,
          unavailable: unavailable,
          nextLabel: _runs.lastUnlock?.from == completed
              ? '${L.t('sdkNextLevel')} · ${_runs.lastUnlock!.to}'
              : L.t('retry'),
          settings: openSettings,
        ),
      ),
    );
  }

  static String _when(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
  }

  /// 🔴 РАЗБОР — ДО ПАРТИИ И НА ДАННЫХ САМОЙ ИГРЫ.
  ///
  /// Цель Дениса 24.09.2026: разбор у каждой игры; гейт `test/lesson_census_test.dart`
  /// не пустит нативный экран без кнопки `game-lesson`. Кнопка стоит во всех фазах,
  /// а не только в партии: разбор, привязанный к начатой партии, до первого раунда
  /// не виден вовсе, а нужен он именно тогда.
  ///
  /// Примеры — первое слово колоды ЭТОЙ пары языков из того же словаря, а не
  /// выдуманные: разбор на «похожем» слове учил бы не этой колоде. Правило —
  /// готовые ключи веб-версии (`vocabSrsIntroDesc` — как игра засчитывает ответ и
  /// двигает интервал; `srsTypingHint` — чем печать отличается), они уже
  /// переведены на все двенадцать языков, новых строк не заведено.
  Future<String?> _listenLesson(
    String word,
    String lang,
    bool Function() current,
  ) async {
    await _voiceStop;
    if (!current()) return null;
    final voice = _voice ??=
        widget.voice ?? await AudioHost.voice(widget.state);
    if (!current()) return null;
    if (await voice.speak(word, lang, stillCurrent: current)) return null;
    return voice.soundOn()
        ? L.t('srsPronunciationUnavailable')
        : L.t('voiceSoundOff');
  }

  List<DemoTrial> _demoTrials() {
    final v = _wordBank?.core ?? const <VocabEntry>[];
    final w = v.firstWhere(
      (e) =>
          (e[_baseLang] ?? '').isNotEmpty && (e[_targetLang] ?? '').isNotEmpty,
      orElse: () => const <String, String>{},
    );
    final base = w[_baseLang] ?? '';
    final target = w[_targetLang] ?? '';
    final lang = _targetLang;
    final audio = target.isNotEmpty && wordPronunciationLanguages.contains(lang)
        ? (bool Function() current) => _listenLesson(target, lang, current)
        : null;
    Future<void> stop() async => await _voice?.cancel();
    return [
      DemoTrial(
        text: target,
        sub: L.t('vocabSrsHint'),
        answer: base,
        rule: L.t('vocabSrsIntroDesc'),
        playAudio: audio,
        stopAudio: stop,
      ),
      DemoTrial(
        text: base,
        sub: L.t('srsTypingTask'),
        answer: target,
        rule: L.t('srsTypingHint'),
        playAudio: audio,
        stopAudio: stop,
      ),
    ];
  }

  Future<void> _selectHomeMode(bool levels) async {
    if (_showLevels == levels || _starting) return;
    _stopVoice();
    await widget.state.set(_homeModeKey, levels ? 'levels' : 'free');
    if (!mounted) return;
    setState(() => _showLevels = levels);
    if (!levels) {
      await _refreshStats();
      if (mounted) _refreshSetupPreview();
    }
  }

  Widget _homeModePicker() => SetupChoice<bool>(
    label: L.t('mode'),
    value: _showLevels,
    options: [
      (false, L.t('sudokuModeFree'), 'srs-mode-free'),
      (true, L.t('sudokuModeLevels'), 'srs-mode-levels'),
    ],
    onPick: _selectHomeMode,
  );

  @override
  Widget build(BuildContext context) {
    if (_wordBank == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_showLevels) {
      return LanguageTrailScreen(
        state: widget.state,
        initialTarget: _targetLang,
        initialBase: _baseLang,
        modePicker: _homeModePicker(),
      );
    }
    final card = _phase == VocabPhase.playing ? _queue[_idx] : null;
    final appearance = widget.state.activeProfile == 'kids'
        ? SrsAppearance.kids
        : SrsAppearance.adult;
    return GameShell(
      title: L.t('vocabSrs'),
      fieldBackground: card == null
          ? null
          : appearance.backdrop(
              (GameShell.auroraFrameOf(context) ?? Theme.of(context))
                  .brightness,
            ),
      startAction: _phase == VocabPhase.config && !_autostart
          ? GameStartAction(
              key: const Key('vocab-start'),
              onTap: _starting ? null : _start,
            )
          : null,
      favoriteParams: () => {
        'targetLang': _targetLang,
        'lang2': ?_second,
        bilingualKey: _bilingual ? '1' : '0',
        'direction': _direction.name,
        'newLimit': '$_newLimit',
        'auto': '1',
      },
      onBack: () {
        _stopVoice();
        Navigator.of(context).maybePop();
      },
      onLesson: () {
        _stopVoice();
        openDemoLesson(context, title: L.t('vocabSrs'), trials: _demoTrials());
      },
      hud: card == null
          ? const []
          : [
              // Пилюля языка — там же, где в веб-версии: в билингво и в шаге зарядки.
              // «EN·es»: текущий прописными, второй строчными — видно, что языков два.
              if ((_bilingual || GamePreset.isPreset) && card.lang != null)
                HudItem(
                  label: L.t('bilingualMode'),
                  value: pairPill(
                    card.lang!,
                    _bilingual ? _langsInPlay : const [],
                  ),
                  widthSample: 'WW·ww',
                  icon: Icons.translate,
                ),
              HudItem(
                label: L.t('round'),
                value: '${_idx + 1}/${_queue.length}',
                icon: Icons.numbers,
              ),
              HudItem(
                label: L.t('hud_correct'),
                value: '$_correct',
                icon: Icons.check,
              ),
              HudItem(
                label: L.t('hud_errors'),
                value: '$_wrong',
                icon: Icons.close,
              ),
            ],
      field: (context, h) => switch (_phase) {
        VocabPhase.config => Material(
          type: MaterialType.transparency,
          child: _Config(
            height: h,
            modePicker: _preset.isEmpty && !_starting ? _homeModePicker() : null,
            lead: showPersonalGameHome(_wordBank != null)
                ? GameSetupLead(
                    slug: 'vocab-srs',
                    icon: Icons.style_outlined,
                    preview: _SrsSetupPreview(
                      card: _setupCard,
                      direction: _direction,
                      baseLang: _baseLang,
                      targetLang: _targetLang,
                      appearance: appearance,
                    ),
                    // This is a history of study milestones, not a way to
                    // pull forward an old round or override due dates.
                    trail: LadderSetupTrail(
                      ladder: _runs,
                      current: _runs.level,
                    ),
                  )
                : null,
            langs: _langs,
            targetLang: _targetLang,
            newLimit: _newLimit,
            direction: _direction,
            stats: _stats,
            onChooseStart: !_pilot
                ? null
                : () async {
                    final lang = _targetLang;
                    final group = await chooseLearningStart(
                      context: context,
                      vocabulary: _vocab,
                      lang: lang,
                      anchor: _baseLang,
                      names: _names,
                      course: _learning.course,
                    );
                    if (group == null || !mounted) return;
                    await _learning.setStart(lang, group);
                    if (mounted) _refreshSetupPreview();
                  },
            anchorPicker: _pilot
                ? LangDropdown(
                    key: const Key('vocab-anchor'),
                    keyPrefix: 'vocab-anchor',
                    langs: L.locales,
                    value: _baseLang,
                    label: _names.name,
                    onChanged: (lang) async {
                      await widget.state.set(
                        learningAnchorKey(widget.state),
                        lang,
                      );
                      if (!mounted) return;
                      _changeSettings(() {
                        if (_targetLang == lang) {
                          final fallback = lang == 'en' ? 'es' : 'en';
                          _targetLang = _langs.contains(fallback)
                              ? fallback
                              : _langs.firstOrNull ?? fallback;
                        }
                        if (_second == null) _bilingual = false;
                      }, affectsBank: true);
                    },
                  )
                : null,
            learningStatus: _learningStatus,
            onMyWords: _preset.isEmpty ? _openMyWords : null,
            bilingual: _bilingual,
            autoPronounce: _autoPronounce,
            pronounceBoth: _pronounceBoth,
            second: _second,
            bilingualDesc: _bilingualCaption,
            langLabel: _names.name,
            secondChoices: [
              for (final l in _langs)
                if (l != _targetLang) l,
            ],
            onLang: (l) =>
                _changeSettings(() => _targetLang = l, affectsBank: true),
            onLimit: (n) =>
                _changeSettings(() => _newLimit = n, affectsQueue: true),
            onDirection: (d) =>
                _changeSettings(() => _direction = d, affectsBank: true),
            onBilingual: _second == null
                ? null
                : (v) => _changeSettings(() {
                      _bilingual = v;
                      if (v) _direction = VocabDirection.recognize;
                    }, affectsBank: true),
            onSecond: (l) =>
                _changeSettings(() => _wantedSecond = l, affectsBank: true),
            onAutoPronounce: (v) => _changeSettings(() => _autoPronounce = v),
            onPronounceBoth: (v) => _changeSettings(() => _pronounceBoth = v),
          ),
        ),
        VocabPhase.playing => _Card(
          height: h,
          appearance: appearance,
          card: card!,
          direction: _direction,
          targetLang: _langOf(card),
          reveal: _reviewReady,
          ipa: _ipa,
          onSpeak: _speak,
          voiceMessage: _picked == null || _reviewReady ? _voiceMessage : null,
        ),
        VocabPhase.result => _result(h),
      },
      toolbar: card == null
          ? null
          : _reviewReady
          ? FilledButton(
              key: const Key('vocab-next-card'),
              onPressed: _advanceCard,
              child: Text(L.t('nextLabel')),
            )
          : _direction == VocabDirection.typing
          ? AnswerMark(
              feedback: _feedback,
              value: 'typing',
              child: _pilot
                  ? _RecallInput(
                      key: ValueKey(_idx),
                      revealed: _picked,
                      onSubmit: _submitRecall,
                    )
                  : _Typing(
                      state: _typing!,
                      onKey: _type,
                      done: _picked != null,
                    ),
            )
          : _Options(
              options: _options,
              picked: _picked,
              right: _direction == VocabDirection.recognize
                  ? card.base
                  : card.target,
              feedback: _feedback,
              onPick: _pick,
            ),
    );
  }
}

class _Config extends StatelessWidget {
  const _Config({
    required this.height,
    required this.lead,
    required this.langs,
    required this.targetLang,
    required this.newLimit,
    required this.direction,
    required this.stats,
    required this.bilingual,
    required this.autoPronounce,
    required this.pronounceBoth,
    required this.second,
    required this.bilingualDesc,
    required this.secondChoices,
    required this.langLabel,
    required this.onLang,
    required this.onLimit,
    required this.onDirection,
    required this.onBilingual,
    required this.onSecond,
    required this.onAutoPronounce,
    required this.onPronounceBoth,
    this.modePicker,
    this.anchorPicker,
    this.onChooseStart,
    this.onMyWords,
    this.learningStatus,
  });

  final double height;
  final Widget? lead;
  final List<String> langs;
  final String targetLang;
  final Widget? modePicker;
  final Widget? anchorPicker;
  final VoidCallback? onChooseStart;
  final VoidCallback? onMyWords;
  final String? learningStatus;
  final int newLimit;
  final VocabDirection direction;
  final SrsStats? stats;
  final bool bilingual;
  final bool autoPronounce;
  final bool pronounceBoth;

  /// Настоящий второй язык — уже не совпадающий ни с первым, ни с родным.
  final String? second;

  /// Подпись режима «два языка сразу» с подставленной парой.
  final String? bilingualDesc;
  final List<String> secondChoices;
  final String Function(String) langLabel;
  final void Function(String) onLang;
  final void Function(int) onLimit;
  final void Function(VocabDirection) onDirection;
  final void Function(bool)? onBilingual;
  final void Function(String) onSecond;
  final ValueChanged<bool> onAutoPronounce;
  final ValueChanged<bool> onPronounceBoth;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    return SizedBox(
      height: height,
      child: ListView(
        key: const Key('vocab-settings-scroll'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          ?modePicker,
          ?lead,
          Text(L.t('vocabSrs'), style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            L.t('vocabSrsDesc'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          // Та же строка, что в веб-версии: выучено / к повтору / своих.
          Text(
            learningStatus ??
                (s == null
                    ? '…'
                    : '${L.t('srsLearnedLabel')}: ${s.learned}/${s.totalWords} · '
                          '${L.t('srsDueLabel')}: ${s.dueNow} · ${L.t('srsOwnLabel')}: ${s.customCount}'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),

          // 🔴 ВЫПАДАЮЩАЯ СТРОКА, А НЕ СЕТКА ИЗ ОДИННАДЦАТИ КНОПОК.
          // В веб-версии выбор языка нарисован сеткой: 11 кнопок, 277 px, из-за
          // неё экран настроек уходит на полтора экрана вниз (замер 17.09.2026,
          // задача a0ae517f). Переносить эту беду в Flutter незачем — здесь она
          // чинится одной строкой.
          Text(L.t('language')),
          const SizedBox(height: 6),
          LangDropdown(
            key: const Key('vocab-lang'),
            keyPrefix: 'vocab-lang',
            langs: langs,
            value: targetLang,
            label: langLabel,
            onChanged: onLang,
          ),
          const SizedBox(height: 8),

          if (onChooseStart != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const Key('vocab-choose-start'),
                onPressed: onChooseStart,
                child: Text(L.t('pgStudyWhereToStart')),
              ),
            ),

          if (onMyWords != null)
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                key: const Key('vocab-my-words'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.add_circle_outline),
                title: Text(L.t('srsMyWords')),
                trailing: s == null || s.customCount == 0
                    ? null
                    : Text('${s.customCount}', key: const Key('vocab-my-words-count')),
                onTap: onMyWords,
              ),
            ),

          // 🔴 ДВА ЯЗЫКА СРАЗУ — тот же режим, что в веб-версии (`BilingualToggle`).
          // Второй язык выбирает человек, а не интерфейс: первая редакция веба
          // брала его от языка интерфейса и молча отменяла выбор (отчёт 2aa5892c).
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              key: const Key('vocab-bilingual'),
              contentPadding: EdgeInsets.zero,
              title: Text(L.t('bilingualMode')),
              subtitle: bilingualDesc == null
                  ? null
                  : Text(
                      bilingualDesc!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
              value: bilingual,
              onChanged: onBilingual,
            ),
          ),
          if (bilingual) ...[
            const SizedBox(height: 6),
            LangDropdown(
              key: const Key('vocab-lang2'),
              keyPrefix: 'vocab-lang2',
              langs: secondChoices,
              value: second,
              label: langLabel,
              onChanged: onSecond,
            ),
          ],
          SwitchListTile(
            key: const Key('vocab-auto-pronounce'),
            contentPadding: EdgeInsets.zero,
            title: Text(L.t('srsAutoPronounce')),
            subtitle: Text(
              L.t('srsAutoPronounceDesc'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            value: autoPronounce,
            onChanged: onAutoPronounce,
          ),
          if (autoPronounce && bilingual)
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('vocab-pronounce-primary'),
                  label: Text(L.t('srsPronouncePrimary')),
                  selected: !pronounceBoth,
                  onSelected: (_) => onPronounceBoth(false),
                ),
                ChoiceChip(
                  key: const Key('vocab-pronounce-both'),
                  label: Text(L.t('srsPronounceBoth')),
                  selected: pronounceBoth,
                  onSelected: (_) => onPronounceBoth(true),
                ),
              ],
            ),
          const SizedBox(height: 16),

          if (anchorPicker != null) ...[
            Text(L.t('pgStudyTranslationLanguage')),
            anchorPicker!,
            const SizedBox(height: 12),
          ],
          if (anchorPicker == null) ...[
            Text(L.t('srsNewPerSession')),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final n in vocabNewLimits)
                  ChoiceChip(
                    key: Key('vocab-limit-$n'),
                    label: Text('$n'),
                    selected: newLimit == n,
                    onSelected: (_) => onLimit(n),
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          if (bilingual) ...[
            Text(L.t('srsDirection')),
            const SizedBox(height: 6),
            Text(
              L.t('srsRecognize'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ] else ...[
            Text(L.t('srsDirection')),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('vocab-dir-recognize'),
                  label: Text(L.t('srsRecognize')),
                  selected: direction == VocabDirection.recognize,
                  onSelected: (_) => onDirection(VocabDirection.recognize),
                ),
                ChoiceChip(
                  key: const Key('vocab-dir-recall'),
                  label: Text(L.t('srsRecall')),
                  selected: direction == VocabDirection.recall,
                  onSelected: (_) => onDirection(VocabDirection.recall),
                ),
                ChoiceChip(
                  key: const Key('vocab-dir-typing'),
                  label: Text(L.t('srsTyping')),
                  selected: direction == VocabDirection.typing,
                  onSelected: (_) => onDirection(VocabDirection.typing),
                ),
              ],
            ),
          ],
          if (learningStatus != null)
            Text(
              L.t('pgStudyToMasterAWordType'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

/// Окно «Мои слова»: пары строками «слово = перевод», как в вебе.
///
/// Порядок в паре — свой язык, потом изучаемый; его показывает подсказка поля
/// названиями самих языков: слова «слово» и «перевод» порядок не объясняют.
class _MyWordsDialog extends StatefulWidget {
  const _MyWordsDialog({required this.example, required this.add});

  final String example;
  final Future<int> Function(String raw) add;

  @override
  State<_MyWordsDialog> createState() => _MyWordsDialogState();
}

class _MyWordsDialogState extends State<_MyWordsDialog> {
  final _text = TextEditingController();
  bool _busy = false;
  int? _added;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_busy || _text.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final added = await widget.add(_text.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _added = added;
      // Ничего не принято — строки остаются: их поправляют, а не набирают заново.
      if (added > 0) _text.clear();
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('vocab-my-words-dialog'),
    scrollable: true,
    title: Text(L.t('srsMyWords')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(L.t('srsAddWordsHint')),
        const SizedBox(height: 12),
        TextField(
          key: const Key('vocab-my-words-input'),
          controller: _text,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          keyboardType: TextInputType.multiline,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            hintText: widget.example,
          ),
        ),
        if (_added case final n?) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text('${L.t('srsAdded')}: $n', key: const Key('vocab-my-words-added')),
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(L.t('back')),
      ),
      FilledButton(
        key: const Key('vocab-my-words-add'),
        onPressed: _busy ? null : _add,
        child: Text(L.t('srsAddBtn')),
      ),
    ],
  );
}

/// Render just the prompts from the queue, not the controls, answers or clock.
class _SrsSetupPreview extends StatelessWidget {
  const _SrsSetupPreview({
    required this.card,
    required this.direction,
    required this.baseLang,
    required this.targetLang,
    required this.appearance,
  });

  final Future<CardRef?>? card;
  final VocabDirection direction;
  final String baseLang, targetLang;
  final SrsAppearance appearance;

  @override
  Widget build(BuildContext context) => FutureBuilder<CardRef?>(
    future: card,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      }
      final next = snapshot.data;
      if (snapshot.hasError) return const Icon(Icons.style_outlined);
      if (next == null) {
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Text(L.t('srsAllDone'), textAlign: TextAlign.center),
        );
      }
      final recognize = direction == VocabDirection.recognize;
      final text = Theme.of(context).textTheme;
      Widget prompt(String word, String language, String key) =>
          appearance.prompt(
            context,
            compact: true,
            child: Column(
              children: [
                Text(
                  language.toUpperCase(),
                  style: text.labelSmall?.copyWith(color: SrsAppearance.ink),
                ),
                Text(
                  word,
                  key: ValueKey(key),
                  style: text.titleLarge?.copyWith(
                    color: SrsAppearance.ink,
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          );
      return Padding(
        padding: const EdgeInsets.all(8),
        child: LayoutBuilder(
          builder: (context, box) => FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: box.maxWidth,
              child: Column(
                key: const Key('vocab-setup-card'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  prompt(
                    recognize ? next.target : next.base,
                    recognize ? (next.lang ?? targetLang) : baseLang,
                    'vocab-setup-word',
                  ),
                  if (next.secondTarget case final second?) ...[
                    const SizedBox(height: 4),
                    prompt(second, next.secondLang!, 'vocab-setup-word-second'),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _Card extends StatelessWidget {
  const _Card({
    required this.height,
    required this.appearance,
    required this.card,
    required this.direction,
    required this.targetLang,
    required this.reveal,
    required this.ipa,
    required this.onSpeak,
    this.voiceMessage,
  });

  final double height;
  final SrsAppearance appearance;
  final CardRef card;
  final VocabDirection direction;
  final String targetLang;
  final bool reveal;
  final Map<String, Map<String, String>> ipa;
  final void Function(String word, String lang) onSpeak;
  final String? voiceMessage;

  Widget _pronunciation(
    BuildContext context,
    String word,
    String lang,
    String slot,
  ) {
    if (!wordPronunciationLanguages.contains(lang)) {
      return const SizedBox.shrink();
    }
    final text = wordIpaFor(ipa, lang, word);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (text != null)
          Text(
            text,
            key: Key('vocab-ipa-$slot'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: SrsAppearance.ink),
          ),
        IconButton(
          key: Key('vocab-speak-$slot'),
          tooltip: '${L.t('srsListen')}: $word',
          onPressed: () => onSpeak(word, lang),
          icon: const Icon(Icons.volume_up_rounded, color: SrsAppearance.ink),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Узнавание: показываем изучаемое слово, спрашиваем родное. Припоминание и
    // печать — наоборот: на экране родное, набрать надо изучаемое.
    final shown = direction == VocabDirection.recognize
        ? card.target
        : card.base;
    // Подпись задания — та же, что в веб-версии (`vocabSrsHint`), а при печати
    // своя (`srsTypingTask`): задание другое, «выбери» там было бы враньём.
    final hint = direction == VocabDirection.typing
        ? L.t('srsTypingTask')
        : L.t('vocabSrsHint');
    Widget prompt({
      required String word,
      String? code,
      required String slot,
      Widget? pronunciation,
      bool character = false,
    }) => appearance.prompt(
      context,
      character: character,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (code != null)
            Text(code.toUpperCase(), key: Key('vocab-lang-$slot')),
          Text(
            word,
            key: Key(slot == 'first' ? 'vocab-word' : 'vocab-word-second'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: SrsAppearance.ink,
              fontSize: card.secondTarget == null ? 33 : 29,
              fontWeight: FontWeight.w800,
            ),
          ),
          ?pronunciation,
        ],
      ),
    );
    Widget note(Widget text) => Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: .94),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: text,
        ),
      ),
    );
    return SizedBox(
      height: height,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (card.isNew)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Center(
                    child: Chip(
                      label: Text(L.t('srsNew')),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              prompt(
                word: shown,
                code: card.secondTarget == null ? null : targetLang,
                slot: 'first',
                character: true,
                pronunciation: direction == VocabDirection.recognize
                    ? _pronunciation(context, card.target, targetLang, 'first')
                    : null,
              ),
              if (card.secondTarget != null) ...[
                const SizedBox(height: 8),
                prompt(
                  word: card.secondTarget!,
                  code: card.secondLang,
                  slot: 'second',
                  pronunciation: _pronunciation(
                    context,
                    card.secondTarget!,
                    card.secondLang!,
                    'second',
                  ),
                ),
              ],
              if (reveal) ...[
                const SizedBox(height: 8),
                appearance.prompt(
                  context,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        card.target,
                        key: const Key('vocab-checked-word'),
                        textAlign: TextAlign.center,
                      ),
                      _pronunciation(context, card.target, targetLang, 'first'),
                    ],
                  ),
                ),
              ],
              if (voiceMessage case final message?)
                note(
                  Semantics(
                    liveRegion: true,
                    child: Text(message, textAlign: TextAlign.center),
                  ),
                ),
              const SizedBox(height: 12),
              if (!reveal)
                note(
                  Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ПОЛЕ НАБОРА: образец нарисован посимвольно, ввод принимает ДВИЖОК.
///
/// 🔴 НЕ ОБЫЧНОЕ ПОЛЕ ВВОДА. Обычное разрешает вставку из буфера, стирание
/// середины и автозамену — то есть даёт обойти саму механику. Поле здесь
/// невидимое и служит только приёмником нажатий: после каждого символа
/// содержимое сбрасывается, и движок видит РОВНО ОДНО нажатие. Вставленный
/// кусок он не примет (проба «вставка целого слова одним куском не проходит»).
class _RecallInput extends StatefulWidget {
  const _RecallInput({
    super.key,
    required this.revealed,
    required this.onSubmit,
  });

  final String? revealed;
  final void Function(String?) onSubmit;

  @override
  State<_RecallInput> createState() => _RecallInputState();
}

class _RecallInputState extends State<_RecallInput> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final revealed = widget.revealed;
    if (revealed != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          revealed,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('vocab-recall-input'),
            controller: _controller,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onSubmitted: widget.onSubmit,
            decoration: InputDecoration(
              labelText: L.t('pgStudyYourTranslation'),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => widget.onSubmit(null),
                child: Text(L.t('pgStudyIDonTRemember')),
              ),
              FilledButton(
                onPressed: () => widget.onSubmit(_controller.text),
                child: Text(L.t('pgStudyCheck')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Typing extends StatefulWidget {
  const _Typing({required this.state, required this.onKey, required this.done});
  final TypingState state;
  final void Function(String) onKey;

  /// Слово набрано — ввод заперт до следующей карточки.
  final bool done;

  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed(String v) {
    // Сбрасываем СРАЗУ: поле — приёмник, а не хранилище. Иначе второе нажатие
    // пришло бы как строка из двух символов, и движок посчитал бы её ошибкой.
    _ctrl.clear();
    if (v.isEmpty) return;
    widget.onKey(v.characters.last);
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    final scheme = Theme.of(context).colorScheme;
    final roles = GameColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < st.pattern.length; i += 1)
                Container(
                  key: Key('vocab-char-$i'),
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: i == st.pos && !widget.done
                      ? BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: scheme.primary, width: 2),
                          ),
                        )
                      : null,
                  child: Text(
                    st.pattern[i],
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w500,
                      color: switch (st.marks[i]) {
                        Mark.correct => roles.correct,
                        Mark.wrong => roles.wrong,
                        _ => scheme.onSurfaceVariant,
                      },
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(
            height: 1,
            child: TextField(
              key: const Key('vocab-typing-input'),
              controller: _ctrl,
              focusNode: _focus,
              autofocus: true,
              enabled: !widget.done,
              showCursor: false,
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(color: Colors.transparent, fontSize: 1),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
              ),
              onChanged: _changed,
            ),
          ),
        ],
      ),
    );
  }
}

class _Options extends StatelessWidget {
  const _Options({
    required this.options,
    required this.picked,
    required this.right,
    required this.feedback,
    required this.onPick,
  });

  final List<String> options;
  final String? picked;
  final String right;
  final AnswerFeedback feedback;
  final void Function(String) onPick;

  @override
  Widget build(BuildContext context) {
    Widget choice(String option) => AnswerMark(
      feedback: feedback,
      value: option,
      radius: 20,
      child: SrsAppearance.option(
        label: option,
        onPressed: picked == null ? () => onPick(option) : null,
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(7, 5, 7, 7),
      child: Column(
        key: const Key('srs-choice-grid'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < options.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 5),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: choice(options[i])),
                  const SizedBox(width: 5),
                  Expanded(
                    child: i + 1 < options.length
                        ? choice(options[i + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
