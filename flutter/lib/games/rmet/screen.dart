/// «ПРОЧТИ ЭМОЦИЮ» НА ОБЩЕМ КАРКАСЕ.
///
/// Снимок глаз в поле, четыре слова — в ряду под полем: цель нажатия стоит на
/// одном месте от пункта к пункту, как у всего раздела.
///
/// ⚠️ РАЗБОР ПОКАЗЫВАЕТСЯ И ПРИ ВЕРНОМ ОТВЕТЕ. Узнать «мимо» мало: человек
/// должен увидеть, КАКОЕ слово было верным, иначе следующий такой же взгляд он
/// прочтёт так же неверно.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../shell/answer_feedback.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_shell.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/l10n.dart';
import '../../shell/level_result.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/trail_checkpoint.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'lesson.dart';
import 'model.dart';

class RmetScreen extends StatefulWidget {
  const RmetScreen({super.key, required this.state, this.content, this.trials = 18});

  final SharedState state;

  /// Подставляется пробой: она не ходит в ассеты.
  final RmetContent? content;
  final int trials;

  @override
  State<RmetScreen> createState() => _RmetScreenState();
}

class _RmetScreenState extends State<RmetScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _runs;
  RmetContent? _content;
  RmetSession? _session;
  bool _booting = true;
  int _shownAt = 0;
  final _guestAnswers = <Map<String, Object?>>[];
  final _trialClock = GameAttemptTime();
  TrailCheckpoint? _guestResume;
  int? _guestSeed;
  bool _settled = false;
  bool _counted = false;

  /// 🔴 ПЕРЕХОД САМ ЧЕРЕЗ 800 мс ПОСЛЕ ОТВЕТА — как в вебе (`rmet.tsx`, `fbTimerRef`).
  /// При переносе на Flutter его потеряли: экран держал разбор, пока не нажмут
  /// «Следующий», — отзыв eb9607bb 10.10.2026 «пауза держит переход дальше».
  /// Таймер на игровых часах: под меню паузы и разбором он стоит, а не догорает.
  /// «Следующий» остаётся — нажатие раньше переходит сразу и снимает таймер.
  static const advanceAfter = Duration(milliseconds: 800);
  GameTimer? _advance;

  int get _now => DateTime.now().millisecondsSinceEpoch;

  /// Язык материала: у упражнения свои слова только на двух языках, и
  /// подставлять третий нельзя — ответ перестал бы совпадать с вариантами.
  String get _locale => L.locale == 'ru' ? 'ru' : 'en';

  @override
  void initState() {
    super.initState();
    // Уровня у игры нет намеренно: материал один и тот же, и только поэтому
    // результаты сопоставимы между собой. Считаем ПРОХОЖДЕНИЯ.
    _runs = LevelLadder(gameId: 'rmet', store: SharedLevelStore(widget.state));
    _guestResume = TrailCheckpoint.current(widget.state, host: 'mnemonics_trail');
    if (_guestResume != null) {
      _guestSeed = int.tryParse(GamePreset.str('mnemonicsSeed'));
      if (_guestSeed == null) _guestResume = null;
    }
    _boot();
  }

  Future<void> _boot() async {
    final content =
        widget.content ?? RmetContent.fromJsonString(await rootBundle.loadString('assets/rmet.json'));
    await _runs.load();
    if (!mounted) return;
    setState(() {
      _content = content;
      _booting = false;
    });
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (GamePreset.autostart) _start(restore: true);
  }

  void _start({bool restore = false}) {
    final c = _content;
    if (c == null) return;
    _advance?.cancel();
    _advance = null;
    _answerFeedback.clear();
    final saved = restore ? _guestResume?.read() : null;
    final locale = saved?['locale'] as String? ?? _locale;
    final trials = _guestSeed == null
        ? widget.trials : GamePreset.num('mnemonicsTrials', 9);
    final session = RmetSession.start(c, locale, trials, seed: _guestSeed);
    _guestAnswers.clear();
    for (final item in saved?['answers'] as List? ?? const []) {
      if (item is! Map || session.finished) break;
      final choice = item['choice'];
      final elapsed = item['elapsed'];
      if (choice is! String || elapsed is! int || !session.options.contains(choice)) break;
      session.answer(choice, elapsed);
      _guestAnswers.add({'choice': choice, 'elapsed': elapsed});
      if (item['advanced'] != false) {
        session.next();
      } else {
        break;
      }
    }
    _trialClock.restart(elapsedMs: saved?['elapsed'] as int? ?? 0);
    setState(() {
      _session = session;
      _shownAt = _now;
      _settled = false;
      _counted = false;
    });
    if (session.feedback != null) _queueNext();
    _saveGuest();
  }

  void _saveGuest() {
    final s = _session;
    final resume = _guestResume;
    if (resume == null || s == null || s.finished) return;
    unawaited(resume.save({
      'locale': s.locale,
      'answers': _guestAnswers,
      'elapsed': _trialClock.elapsedMs,
    }));
  }

  void _answer(String choice) {
    final s = _session;
    if (s == null || s.feedback != null) return;
    final elapsed = _guestSeed == null ? _now - _shownAt : _trialClock.elapsedMs;
    setState(() => s.answer(choice, elapsed));
    if (_guestResume != null) {
      _trialClock.stop();
      _guestAnswers.add({'choice': choice, 'elapsed': elapsed, 'advanced': false});
      _saveGuest();
    }
    final right = s.feedback!.correct;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    _queueNext();
  }

  void _queueNext() {
    _advance?.cancel();
    _advance = gameTimeout(advanceAfter, () {
      _advance = null;
      if (mounted) _next();
    });
  }

  @override
  void dispose() {
    _advance?.cancel();
    _saveGuest();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _next() async {
    _advance?.cancel();
    _advance = null;
    final s = _session;
    if (s == null || s.feedback == null) return;
    setState(() {
      s.next();
      _shownAt = _now;
    });
    if (_guestAnswers.isNotEmpty) _guestAnswers.last['advanced'] = true;
    _trialClock.restart();
    if (s.finished) {
      if (_guestResume case final resume?) await resume.clear();
      final m = s.metrics;
      final seconds = (m.meanRtMs * m.total / 1000).round();
      var counted = false;
      if (m.passed) {
        counted = await _runs.win(score: (m.accuracy * 100).round(), timeSeconds: seconds, errors: m.errors);
      } else {
        await _runs.fail(score: (m.accuracy * 100).round(), timeSeconds: seconds, errors: m.errors);
      }
      if (mounted && identical(s, _session)) {
        setState(() {
          _settled = true;
          _counted = counted;
        });
      }
    } else {
      _saveGuest();
    }
  }

  /// Тексты разбора — из словаря, теми же ключами, что зовёт веб-учитель.
  String _teach(String key, Map<String, String> args) {
    var out = switch (key) {
      'teachRmetEyes' => L.t('teachRmetEyes'),
      'teachRmetCues' => L.t('teachRmetCues'),
      'teachRmetCompare' => L.t('teachRmetCompare'),
      'teachRmetPick' => L.t('teachRmetPick'),
      _ => L.t('teachRmetDone'),
    };
    for (final e in args.entries) {
      out = out.replaceAll('{${e.key}}', e.value);
    }
    return out;
  }

  /// 🎓 Разбор по шагам на настоящем материале игры (`lesson.dart`). Идёт партия —
  /// её текущий пункт в примеры не берётся: разбор показал бы ответ.
  Future<void> _openLesson() async {
    final c = _content;
    if (c == null) return;
    final s = _session;
    final current = s == null || s.finished ? -1 : c.items.indexOf(s.current);
    final steps = rmetLessonSteps(
      say: _teach,
      items: c.items,
      locale: _locale,
      exclude: current >= 0 ? current : null,
    );
    if (steps.isEmpty) return;
    LessonUsed.mark();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: L.t('rmet'),
        steps: steps,
        board: (context, side, i) =>
            _lessonBoard(context, c, side, steps[i.clamp(0, steps.length - 1)].payload as RmetCard),
      ),
    ));
  }

  /// Поле разбора: снимок глаз примера, на сравнении — снимок соседа с его словом,
  /// ниже четыре варианта пункта; сравниваемое слово обведено, выбранное — зелёным.
  Widget _lessonBoard(BuildContext context, RmetContent c, double side, RmetCard card) {
    final scheme = Theme.of(context).colorScheme;
    final index = card.item;
    if (index == null) {
      return Icon(Icons.visibility_outlined, size: side * 0.4, color: scheme.primary);
    }
    final item = c.items[index];
    final neighbor = card.neighbor == null ? null : c.items[card.neighbor!];
    final neighborWord = neighbor?.correctFor(_locale);
    final options = [...item.optionsFor(_locale)]..sort();
    Widget emoji(EyeItem it, double w, double h) =>
        SizedBox(width: w, height: h, child: Center(child: Text(it.emoji, style: const TextStyle(fontSize: 48))));
    Widget photo(EyeItem it, double w, double h) => ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: it.files.isEmpty
              ? emoji(it, w, h)
              : Image.asset('assets/rmet/${it.files.first}', width: w, height: h, fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => emoji(it, w, h)),
        );
    /*
     * ⚠️ ПОЛЕ — КВАДРАТ side×side, А НА УЗКОМ ЭКРАНЕ ОН МАЛ. Плеер отдаёт доске
     * 40–55 % высоты: на 360×640 это ~234 точки, а снимок, снимок соседа и два
     * ряда слов требуют ~270 — переполнение 22 px ловила проба. Размеры снимков
     * ужаты, а FittedBox страхует длинные слова (немецкие, русские): поле
     * уменьшается целиком, но не вылезает за квадрат.
     */
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: side,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          KeyedSubtree(key: const ValueKey('rmet-lesson-photo'), child: photo(item, side, side * 0.36)),
          if (neighbor != null) ...[
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              KeyedSubtree(
                  key: const ValueKey('rmet-lesson-neighbor'), child: photo(neighbor, side * 0.45, side * 0.18)),
              const SizedBox(width: 10),
              Flexible(child: Text(neighborWord!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            ]),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
            for (final word in options)
              Container(
                key: ValueKey('rmet-lesson-option-$word'),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: card.picked == word ? GameColors.of(context).correct.withValues(alpha: 0.2) : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: card.picked == word
                        ? GameColors.of(context).correct
                        : neighborWord == word
                            ? scheme.primary
                            : scheme.outlineVariant,
                    width: card.picked == word || neighborWord == word ? 2 : 1,
                  ),
                ),
                child: Text(word),
              ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _content;
    if (_booting || c == null) {
      return GameShell(
        title: L.t('rmet'),
        field: (context, h) => const Center(child: CircularProgressIndicator()),
      );
    }
    final s = _session;
    final home = showPersonalGameHome(s == null);
    return GameShell(
      title: L.t('rmet'),
      allowPause: !home,
      levelMap: false,
      startAction: home ? GameStartAction(key: const ValueKey('rmet-start'), onTap: _start) : null,
      onLesson: _openLesson,
      hud: [
        HudItem(label: L.t('score'), value: '${s?.hits ?? 0}', icon: Icons.check_circle_outline),
        HudItem(
          label: L.t('level'),
          value: s == null ? '0/${widget.trials}' : '${s.round + 1}/${s.items.length}',
          icon: Icons.visibility_outlined,
        ),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _field(context, c, s, h),
      ),
      auxRow: AuxBar(children: [
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _start),
      ]),
      toolbar: home ? null : _toolbar(context, s),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _start),
      ],
    );
  }

  Widget _field(BuildContext context, RmetContent c, RmetSession? s, double h) {
    final scheme = Theme.of(context).colorScheme;
    if (s == null) {
      return _Pad(
        height: h,
        child: SingleChildScrollView(child: Column(children: [
          if (showPersonalGameHome(true))
            GameSetupLead(
              slug: 'rmet',
              icon: Icons.visibility_outlined,
              previewHeight: 244,
              preview: _eyeExample(context, c),
            ),
          Text(L.t('rmetDesc'), textAlign: TextAlign.center),
        ])),
      );
    }
    if (s.finished) {
      final m = s.metrics;
      if (_guestSeed != null) {
        return SizedBox(
          height: h,
          child: LevelResult.rankedRound(
            passed: m.passed,
            playedLevel: _runs.level,
            ladder: _runs,
            countedWin: _counted,
            settled: _settled,
            score: '${m.hits}/${m.total}',
            next: _start,
          ),
        );
      }
      // The material is constant; a run counter is not a new difficulty.
      return SizedBox(
        height: h,
        child: LevelResult.adapt(ReportOutcomeAdapter(
          title: L.t('done'),
          score: '${m.hits}/${m.total}',
          action: GameResultAction(
            key: const ValueKey('rmet-again'),
            label: L.t('retry'),
            icon: Icons.replay,
            onTap: _start,
          ),
          details: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${(m.accuracy * 100).round()}%', style: Theme.of(context).textTheme.titleLarge),
            if (m.meanRtMs > 0) Text('${(m.meanRtMs / 1000).toStringAsFixed(1)} s'),
          ]),
        )),
      );
    }
    final file = s.currentFile;
    final side = (h.isFinite ? h : 400).clamp(220, 560) * 0.46;
    return _Pad(
      height: h,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        _eyeStimulus(s.current, file, side),
        const SizedBox(height: 10),
        Text(s.current.hintFor(s.locale),
            textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
        if (s.feedback != null) ...[
          const SizedBox(height: 10),
          /*
           * 🔴 РАЗБОР НАЗЫВАЕТ ОБА СЛОВА, А НЕ ТОЛЬКО ВЕРНОЕ. Варианты на время
           * разбора уходят (иначе ряд занял бы три строки и выдавил снимок), и
           * человек уже не видит, что именно выбрал. «Верно: доверчивый» без
           * «вы выбрали: задумчивый» не учит ничему: непонятно, чем они
           * различаются во взгляде.
           */
          if (!s.feedback!.correct)
            Text(
              s.feedback!.chosen,
              key: const ValueKey('rmet-chosen'),
              style: TextStyle(fontSize: 16, color: GameColors.of(context).wrong, decoration: TextDecoration.lineThrough),
            ),
          Text(
            s.current.correctFor(s.locale),
            key: const ValueKey('rmet-correct'),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: s.feedback!.correct ? GameColors.of(context).correct : GameColors.of(context).wrong,
            ),
          ),
        ],
      ]),
    );
  }

  Widget _eyeExample(BuildContext context, RmetContent content) {
    final item = content.items.firstOrNull;
    if (item == null) return const Icon(Icons.visibility_outlined);
    final file = item.files.firstOrNull;
    return CompactGameExample(
      key: const Key('rmet-setup-field'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _eyeStimulus(item, file, 92),
          const SizedBox(height: 8),
          LayoutBuilder(builder: (context, box) => _eyeChoices(
            item.optionsFor(_locale),
            width: (box.maxWidth - 8) / 2,
          )),
        ],
      ),
    );
  }

  Widget _eyeStimulus(EyeItem item, String? file, double side) {
    final fallback = Text(item.emoji, style: const TextStyle(fontSize: 64));
    if (file == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.asset(
        'assets/rmet/$file',
        width: side * 1.6,
        height: side,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }

  Widget _eyeChoices(List<String> options, {double width = 160, ValueChanged<String>? onPick}) =>
      Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
        for (final option in options)
          SizedBox(
            width: width,
            child: OutlinedButton(
              key: ValueKey('${onPick == null ? 'rmet-setup-option' : 'rmet-option'}-$option'),
              onPressed: onPick == null ? null : () => onPick(option),
              child: Text(option, textAlign: TextAlign.center),
            ),
          ),
      ]);

  Widget? _toolbar(BuildContext context, RmetSession? s) {
    Widget bar(List<Widget> children) => Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: children),
        );
    if (s == null) {
      return bar([
        FilledButton.icon(
          key: const ValueKey('rmet-start'),
          onPressed: _start,
          icon: const Icon(Icons.play_arrow),
          label: Text(L.t('start')),
        ),
      ]);
    }
    if (s.finished) return null;
    if (s.feedback != null) {
      return bar([
        FilledButton.icon(
          key: const ValueKey('rmet-next'),
          onPressed: _next,
          icon: const Icon(Icons.arrow_forward),
          label: Text(L.t('nextLabel')),
        ),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: _eyeChoices(s.options, onPick: _answer),
    );
  }
}

class _Pad extends StatelessWidget {
  const _Pad({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height.isFinite ? height : null,
        child: Padding(padding: const EdgeInsets.all(12), child: child),
      );
}
