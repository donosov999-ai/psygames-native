library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'arcade_announcer.dart';
import 'game_clock.dart';
import 'game_rules.dart';
import 'l10n.dart';
import 'lesson.dart';

/// ПЛЕЕР РАЗБОРА — ОДИН НА ВСЕ ИГРЫ.
///
/// 🔴 ПОЧЕМУ ДОСКУ РИСУЕТ НЕ ОН. Игр сто тринадцать, и досок у них столько же.
/// Плеер знает только про ШАГИ: сколько их, какой сейчас, что написано и куда
/// смотреть. Саму доску рисует та игра, что шаги породила, — она отдаёт сюда
/// [board], и это единственное, что раздел пишет у себя (десяток строк на
/// семейство игр, а не на игру).
///
/// Поведение снято с уже работающего веб-плеера
/// (`frontend/src/components/LessonPlayer.tsx`), включая длительность шага: она
/// считается по длине текста, а не задаётся числом, — короткую подпись человек
/// читает быстрее длинной, и ждать поровну заставлять незачем.
class LessonPlayerScreen extends StatefulWidget {
  const LessonPlayerScreen({
    super.key,
    required this.title,
    required this.steps,
    required this.board,
    this.staticNote = false,
    this.rule,
    this.onNewBoard,
    this.newBoardLabel,
  });

  /// Название игры — человек должен видеть, что разбирают.
  final String title;
  final List<LessonStep> steps;

  /// Доска с раскрытыми шагами: `shown` — сколько шагов уже показано.
  /// Null means the step contains an explanation without a visual stimulus.
  final Widget? Function(BuildContext context, double side, int shown) board;
  final bool staticNote;

  /// Правило игры для первого шага. Не задано — плеер берёт его сам по адресу открытой игры
  /// ([GameRules.introFor]); игра уточняет только там, где правило зависит от доски (судоку).
  final String? rule;

  /// «Новая доска» — если игра умеет раздать заново прямо отсюда.
  final VoidCallback? onNewBoard;
  final String? newBoardLabel;

  @override
  State<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends State<LessonPlayerScreen> {
  int _index = 0;
  bool _playing = true;
  Timer? _timer;

  /// Длительность шага — та же формула, что в вебе (`длительностьШага`).
  /// Правило — исключение из потолка в 9 с: это абзац, и уехать раньше, чем его прочли, оно не должно.
  static Duration _hold(String text, {bool rule = false}) {
    final ms = (1200 + (text.length / 15) * 1000).clamp(2600, rule ? 40000 : 9000).round();
    return Duration(milliseconds: ms);
  }

  /// Разбор открыт ПОВЕРХ партии: пока он на экране, часы партии стоят (задача 430d1299).
  /// Свой таймер плеера — обычный `Timer`: он листает шаги разбора, а не партию.
  VoidCallback? _releaseGame;
  ArcadeAnnouncer? _voice;

  /// 🔴 УРОК НАЧИНАЕТСЯ С ПРАВИЛА — У ВСЕХ ИГР, ЗДЕСЬ, А НЕ В КАЖДОМ ЭКРАНЕ. Доска на этом шаге та же,
  /// что у первого шага игры: номер, который видит [LessonPlayerScreen.board], правило не сдвигает.
  late final String? _rule = _ruleStep();

  String? _ruleStep() {
    final rule = widget.rule ?? GameRules.introFor(GameRules.currentRoute);
    if (rule == null || widget.steps.isEmpty) return null;
    // Урок уже открывается этим правилом (головоломки, языковые игры) — второй раз не повторяем.
    final first = _stepText(widget.steps.first);
    return first.contains(rule) || rule.contains(first) && first.length > 80 ? null : rule;
  }

  int get _lead => _rule == null || widget.staticNote ? 0 : 1;
  int get _total => widget.steps.length + _lead;

  @override
  void initState() {
    super.initState();
    _releaseGame = holdGame();
    if (!widget.staticNote) {
      _voice = ArcadeAnnouncerHost.of(context);
      _voice?.lessonStart();
    }
    _arm();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _releaseGame?.call();
    // Закрыл разбор — его слова не догоняют человека в партии.
    _voice?.stop();
    super.dispose();
  }

  void _arm() {
    _timer?.cancel();
    if (widget.staticNote || !_playing || _index >= _total) return;
    _timer = Timer(_hold(_text(_index), rule: _index < _lead), () {
      if (mounted) _go(_index + 1);
    });
  }

  void _go(int to) {
    final ended = _index < _total && to >= _total;
    setState(() {
      _index = to.clamp(0, _total);
      if (_index >= _total) _playing = false;
    });
    if (ended) _voice?.lessonEnd();
    _arm();
  }

  String _text(int i) {
    if (i >= _total) return L.t('teachNewBoard');
    if (i < _lead) return _rule!;
    final text = _stepText(widget.steps[i - _lead]);
    // Карточка без шагов: правило и подсказка на одном экране.
    return widget.staticNote && _rule != null ? '$_rule\n\n$text' : text;
  }

  String _stepText(LessonStep step) {
    final ready = step.text;
    if (ready != null) return ready;
    final key = step.techniqueKey;
    // Приёма назвать нечем — говорим только про ход. Это честнее, чем придумать
    // объяснение: разбор показывает, ЧТО поставить, а «почему» приходит отдельным
    // слоем (словарь приёмов), и до него у части игр очередь ещё не дошла.
    return key == null ? L.t('puzzleNextStep') : L.t(key);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = _total;
    final done = _index >= total;
    return Scaffold(
      appBar: AppBar(
        title: Text('${L.t('teachTitle')} · ${widget.title}'),
        leading: IconButton(
          key: const Key('lesson-close'),
          icon: const Icon(Icons.close),
          tooltip: L.t('close'),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            /*
             * 🔴 ДОСКА УСТУПАЕТ МЕСТО ТЕКСТУ ПРИЁМА, А ТЕКСТ ПРОКРУЧИВАЕТСЯ.
             * Замер раздела «Объём памяти» 30.09.2026 на 375×667 (iPhone SE), ru:
             * столбец переполнялся у 4 игр из 6 проверенных — Корси на 96 px (на
             * 360×640 на 108), «Цифры» на 72, «Матрица» и «Объём пространства» на 24.
             * Тексты при этом обычные — медиана по 55 ключам teach* 129 знаков ru,
             * 151 de, — а на узком экране это 6–7 строк. Плеер был рассчитан только
             * на высокий экран: доска 55 % высоты, под ней текст без прокрутки и
             * кнопки, которые он выталкивал за край.
             * Теперь доска не больше 55 % высоты и оставляет тексту ~6 строк, но не
             * меньше 40 % высоты — доска и есть разбор. Текст в своей прокрутке,
             * кнопки прибиты к низу.
             */
            const chrome = 150.0;    // счётчик шага, ряд кнопок, «Новая доска», отступы
            const textRoom = 150.0;  // ~6 строк шрифтом 17
            final h = c.maxHeight;
            final byHeight = math.max(h * 0.4, math.min(h * 0.55, h - chrome - textRoom));
            final side = (c.maxWidth - 24).clamp(0.0, byHeight);
            final board = widget.board(context, side, math.max(0, _index - _lead));
            final noteOnly = widget.staticNote;
            return Column(
              children: [
                if (board != null) const SizedBox(height: 8),
                if (board != null) SizedBox(
                  key: const Key('lesson-board'),
                  width: side,
                  height: side,
                  child: board,
                ),
                const SizedBox(height: 12),
                if (!noteOnly) Text(
                  L.t('teachStepOf')
                      .replaceFirst('{i}', '${(_index + 1).clamp(1, total)}')
                      .replaceFirst('{n}', '$total'),
                  key: const Key('lesson-counter'),
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Expanded(
                  // Ключ по номеру шага: новый шаг начинается с начала текста, а не
                  // с того места, куда человек прокрутил предыдущий.
                  child: SingleChildScrollView(
                    key: ValueKey<int>(_index),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      _text(_index),
                      key: const Key('lesson-text'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                if (!noteOnly) Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      key: const Key('lesson-prev'),
                      iconSize: 32,
                      tooltip: L.t('back'),
                      onPressed: _index == 0 ? null : () => _go(_index - 1),
                      icon: const Icon(Icons.skip_previous),
                    ),
                    const SizedBox(width: 8),
                    // Подпись ужимается, а не выталкивает «следующий шаг» за край:
                    // «Mettre en pause» на 320 px и при крупном системном шрифте
                    // ряду не помещалась — переполнение вправо до 70 px (проба
                    // lesson_player_small_screens_test.dart).
                    Flexible(
                      child: FilledButton.icon(
                        key: const Key('lesson-play'),
                        onPressed: done
                            ? null
                            : () {
                                setState(() => _playing = !_playing);
                                _arm();
                              },
                        icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(_playing ? L.t('teachPause') : L.t('teachPlay')),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      key: const Key('lesson-next'),
                      iconSize: 32,
                      tooltip: L.t('puzzleNextStep'),
                      onPressed: done ? null : () => _go(_index + 1),
                      icon: const Icon(Icons.skip_next),
                    ),
                  ],
                ),
                if (widget.onNewBoard != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 10),
                    child: TextButton.icon(
                      key: const Key('lesson-new-board'),
                      onPressed: () {
                        Navigator.of(context).maybePop();
                        widget.onNewBoard!();
                      },
                      icon: const Icon(Icons.refresh),
                      label: Text(widget.newBoardLabel ?? L.t('teachNewBoard')),
                    ),
                  )
                else
                  const SizedBox(height: 14),
              ],
            );
          },
        ),
      ),
    );
  }
}
