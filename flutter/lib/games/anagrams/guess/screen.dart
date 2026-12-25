/// Экран «Угадай слово» — пятый режим анаграмм: слово дня из 5 букв за 6 попыток.
///
/// Слово дня одно на всех ([guessWordOfDay]); незаконченная партия дня сохраняется и
/// продолжается после выхода — переиграть слово дня заново нельзя. После партии дня
/// открывается «Ещё слово»: тренировка на случайном слове, серию она не трогает.
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shell/answer_feedback.dart';
import '../../../shell/aux_action.dart';
import '../../../shell/game_preset.dart';
import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../../shell/lesson.dart';
import '../../../shell/lesson_player.dart';
import '../../../shell/level_result.dart';
import '../../../shell/setup_scroll.dart';
import '../../../shell/shared_state.dart';
import '../../languages/lang_names.dart';
import '../../../shell/hub_screen.dart' show HubCardTap;
import '../mode_switch.dart';
import '../word_lang.dart';
import 'board.dart';
import 'model.dart';

/// Ключ хранения партии дня и серии — по языку и профилю.
String guessSaveKey(String profile, String lang) =>
    'psygames_anagram_guess_${lang}_$profile';

/// Загрузка набора языка из ассетов.
Future<GuessPack> loadGuessPack(String lang, {AssetBundle? bundle}) async {
  // Без кэша ассетов: набор живёт в состоянии экрана, держать вторую копию строки незачем.
  final raw = await (bundle ?? rootBundle).loadString(
    'assets/guess/$lang.json',
    cache: false,
  );
  return GuessPack.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

class GuessWordScreen extends StatefulWidget {
  const GuessWordScreen({
    super.key,
    required this.state,
    this.locale,
    this.now,
  });

  final SharedState state;

  /// Язык слов. Не задан — [anagramWordLang].
  final String? locale;

  /// Часы — пробы подставляют свою дату.
  final DateTime Function()? now;

  @override
  State<GuessWordScreen> createState() => _GuessWordScreenState();
}

class _GuessWordScreenState extends State<GuessWordScreen> {
  late String _lang =
      widget.locale ?? anagramWordLang(widget.state, AnagramMode.guess);
  late final _feedback = AnswerFeedback(widget.state);
  GuessPack? _pack;
  GuessRound? _round;
  bool _daily = true;
  bool _started = GamePreset.autostart;
  final TextEditingController _input = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  String _typing = '';
  GuessReject? _rejected;
  int _streak = 0;
  int? _lastWinDay;
  LangNames _names = LangNames.empty;

  int get _today => guessDayIndex((widget.now ?? DateTime.now)());

  @override
  void initState() {
    super.initState();
    LangNames.load().then((n) {
      if (mounted) setState(() => _names = n);
    });
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _inputFocus.dispose();
    _feedback.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final pack = await loadGuessPack(_lang);
    if (!mounted) return;
    final saved = _read();
    final today = _today;
    final round = GuessRound(
      answer: guessWordOfDay(pack.answers, today),
      accept: pack.accept,
    );
    if (saved['day'] == today) {
      for (final g in (saved['guesses'] as List? ?? const [])) {
        round.guesses.add(g as String);
      }
    }
    setState(() {
      _pack = pack;
      _round = round;
      _daily = true;
      _streak = (saved['streak'] as int?) ?? 0;
      _lastWinDay = saved['winDay'] as int?;
      if (_lastWinDay != null && _lastWinDay! < today - 1) _streak = 0;
    });
  }

  /* ═══════════ УЧЕБКА ═══════════
   * Решатель отгадывает учебное слово (не слово дня) — `guessLesson` в model.dart.
   * Каждый шаг: попытка, её раскраска и сколько слов ещё подходит.
   */
  Future<void> _openLesson() async {
    final pack = _pack;
    if (pack == null) return;
    final target = guessLessonTarget(pack.answers, _today);
    final steps = guessLesson(pack.answers, target);
    if (steps.length < 2) return;
    LessonUsed.mark();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('anagramGuess'),
          steps: [
            for (final (i, s) in steps.indexed)
              LessonStep(
                text: s.guess == target
                    ? L.f('anagramGuessTeachWin', {
                        'w': target,
                        'n': '${i + 1}',
                      })
                    : i == 0
                    ? L.f('anagramGuessTeachOpen', {
                        'w': s.guess,
                        'n': '${s.left}',
                      })
                    : L.f('anagramGuessTeachNarrow', {
                        'w': s.guess,
                        'n': '${s.left}',
                      }),
                payload: s,
              ),
          ],
          board: (context, side, shown) => IgnorePointer(
            child: GuessGrid(
              guesses: [for (final s in steps.take(shown + 1)) s.guess],
              marks: [for (final s in steps.take(shown + 1)) s.marks],
              typing: '',
              rows: 6,
              length: target.length,
              fieldHeight: side,
            ),
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> _read() {
    final raw = widget.state.get(
      guessSaveKey(widget.state.activeProfile, _lang),
    );
    if (raw == null) return {};
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } on FormatException {
      return {};
    }
  }

  Future<void> _save() async {
    final round = _round;
    if (round == null || !_daily) return;
    await widget.state.set(
      guessSaveKey(widget.state.activeProfile, _lang),
      jsonEncode({
        'day': _today,
        'guesses': round.guesses,
        'streak': _streak,
        'winDay': _lastWinDay,
      }),
    );
  }

  void _syncInput() {
    if (_input.text == _typing) return;
    _input.value = TextEditingValue(
      text: _typing,
      selection: TextSelection.collapsed(offset: _typing.length),
    );
  }

  void _focusInput() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inputFocus.requestFocus();
    });
  }

  void _typingChanged(String value) {
    final round = _round;
    if (round == null || round.over || _feedback.busy) {
      _syncInput();
      return;
    }
    final upper = value.toUpperCase();
    setState(() {
      _typing = upper.length > round.length
          ? upper.substring(0, round.length)
          : upper;
      _rejected = null;
    });
    _syncInput();
  }

  Future<void> _enter() async {
    final round = _round;
    if (round == null || round.over || _feedback.busy) return;
    final why = round.submit(_typing);
    if (why != null) {
      setState(() => _rejected = why);
      return;
    }
    setState(() {
      _typing = '';
      _rejected = null;
    });
    _syncInput();
    if (round.won && _daily) {
      final s = nextStreak(
        lastDay: _lastWinDay,
        streak: _streak,
        today: _today,
      );
      _streak = s.streak;
      _lastWinDay = s.day;
    }
    await _save();
    if (round.over) {
      await _feedback.show(round.won, true);
      if (mounted) setState(() {});
    }
  }

  void _practice() {
    final pack = _pack;
    if (pack == null) return;
    final answer = pack.answers[Random().nextInt(pack.answers.length)];
    setState(() {
      _daily = false;
      _round = GuessRound(answer: answer, accept: pack.accept);
      _typing = '';
      _rejected = null;
    });
    _syncInput();
    _focusInput();
  }

  String? get _message {
    final round = _round;
    if (round == null) return null;
    if (round.won) {
      return L.f('anagramGuessWin', {'n': '${round.guesses.length}'});
    }
    if (round.lost) return L.f('anagramGuessLose', {'w': round.answer});
    return switch (_rejected) {
      GuessReject.unknown => L.t('anagramGuessUnknown'),
      GuessReject.short => L.t('anagramGuessShort'),
      _ => null,
    };
  }

  void _pickLang(String lang) {
    if (lang == _lang) return;
    widget.state.set(anagramWordLangKey(widget.state.activeProfile), lang);
    setState(() {
      _lang = lang;
      _pack = null;
      _typing = '';
    });
    _syncInput();
    _load();
  }

  void _pickMode(AnagramMode mode) {
    if (mode == AnagramMode.guess) return;
    Navigator.of(context)
        .pop(HubCardTap(anagramModeRoute(mode), replace: true));
  }

  @override
  Widget build(BuildContext context) {
    final round = _round;
    if (round == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final title = L.t('anagramGuess');
    final hud = [
      HudItem(
        label: L.t('anagramGuessTries'),
        value: '${round.guesses.length}/${round.maxTries}',
        icon: Icons.grid_view_rounded,
      ),
      HudItem(
        label: L.t('hud_streak'),
        value: '$_streak',
        icon: Icons.local_fire_department_outlined,
      ),
    ];
    if (!_started) {
      return GameShell(
        title: title,
        allowPause: false,
        levelMap: false,
        // Учебка разбирает ДРУГОЕ слово, поэтому партия дня после неё — не учебная.
        startAction: GameStartAction(
          onTap: () {
            LessonUsed.reset();
            setState(() => _started = true);
            _focusInput();
          },
        ),
        onLesson: _openLesson,
        hud: hud,
        field: (context, h) => _setup(context, h, round),
      );
    }
    final message = _message;
    return GameShell(
      title: title,
      levelMap: false,
      onLesson: _openLesson,
      hud: hud,
      field: (context, h) => round.over
          ? SizedBox(
              height: h,
              child: LevelResult.adapt(
                LevelOutcomeAdapter(
                  passed: round.won,
                  score: message,
                  playNext: _practice,
                  nextKey: const Key('guess-practice'),
                  nextLabel: L.t('anagramGuessMore'),
                  auto: false,
                ),
              ),
            )
          : Column(
              children: [
                SizedBox(
                  height: 28,
                  child: Center(
                    child: Text(
                      message ??
                          (_daily
                              ? L.t('anagramGuessDaily')
                              : L.t('anagramGuessPracticeLabel')),
                      key: const Key('guess-message'),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: _rejected != null
                            ? Theme.of(context).colorScheme.error
                            : null,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GuessGrid(
                    guesses: round.guesses,
                    marks: round.marks,
                    typing: _typing,
                    rows: round.maxTries,
                    length: round.length,
                    fieldHeight: h - 28,
                    shake: _rejected != null,
                  ),
                ),
              ],
            ),
      auxRow: round.over
          ? null
          : AuxBar(
              children: [
                if (anagramModeSwitchShown)
                  anagramModeAction(context, widget.state, AnagramMode.guess),
              ],
            ),
      toolbar: round.over
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('guess-system-input'),
                      controller: _input,
                      focusNode: _inputFocus,
                      autofocus: true,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.go,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      enableSuggestions: false,
                      spellCheckConfiguration:
                          const SpellCheckConfiguration.disabled(),
                      maxLength: round.length,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(round.length),
                      ],
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 3,
                      ),
                      decoration: InputDecoration(
                        labelText: L.t('pgStudyTypeTheWord'),
                        counterText: '',
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: _typingChanged,
                      onSubmitted: (_) => _enter(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const Key('guess-enter'),
                    onPressed: _enter,
                    icon: const Icon(Icons.keyboard_return),
                  ),
                ],
              ),
            ),
      pauseActions: [
        if (!anagramWordLangFromStep())
          anagramWordLangAction(
            context,
            widget.state,
            AnagramMode.guess,
            _lang,
          ),
      ],
    );
  }

  Widget _setup(BuildContext context, double h, GuessRound round) {
    final text = Theme.of(context).textTheme;
    final doneToday = _daily && round.over;
    return SetupScroll(
      height: h,
      onStart: null,
      shellOwnsStart: true,
      children: [
        SizedBox(
          height: 150,
          child: IgnorePointer(
            child: GuessGrid(
              guesses: _sample.$1,
              marks: _sample.$2,
              typing: '',
              rows: 2,
              length: 5,
              fieldHeight: 150,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          L.t('anagramGuessIntroDesc'),
          textAlign: TextAlign.center,
          style: text.bodyMedium,
        ),
        const SizedBox(height: 12),
        Text(
          doneToday ? L.t('anagramGuessTomorrow') : L.t('anagramGuessDaily'),
          key: const Key('guess-today'),
          style: text.titleMedium,
        ),
        const SizedBox(height: 16),
        if (anagramModeSwitchShown) ...[
          SetupChoice<AnagramMode>(
            label: L.t('mode'),
            options: [
              for (final mode in anagramSwitchModes)
                (
                  mode,
                  anagramModeName(mode),
                  'anagram-setup-mode-${mode.name}',
                ),
            ],
            value: AnagramMode.guess,
            onPick: _pickMode,
          ),
          const SizedBox(height: 16),
        ],
        if (!anagramWordLangFromStep())
          SetupChoice<String>(
            label: L.t('wordLangLabel'),
            options: [
              for (final lang in anagramLangsOf(AnagramMode.guess))
                (lang, _names.label(lang), 'anagram-setup-lang-$lang'),
            ],
            value: _lang,
            onPick: _pickLang,
          ),
      ],
    );
  }

  /// Пример на экране настройки: две строки, показывающие все три знака.
  (List<String>, List<List<LetterMark>>) get _sample {
    const answer = 'ABCDE';
    const rows = ['ABXYC', 'ABCEZ'];
    final abc = _pack?.sampleLetters ?? 'PLANTSOR';
    String local(String w) =>
        w.split('').map((c) => abc['ABCDEXYZ'.indexOf(c)]).join();
    return (
      [for (final r in rows) local(r)],
      [for (final r in rows) markGuess(answer, r)],
    );
  }
}
