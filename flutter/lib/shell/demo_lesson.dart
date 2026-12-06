library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'aurora_scope.dart';

import 'l10n.dart';
import 'lesson.dart';
import 'lesson_player.dart';

/// 🔴 ВТОРОЙ ГЕНЕРАТОР РАЗБОРА — ДЛЯ ИГР НА РЕАКЦИЮ.
///
/// Первый генератор (`board_solver.dart`) ищет путь к решению и годится там, где
/// решение вообще есть: башни, колбы, головоломки. У игр на реакцию решать нечего
/// — там проба длится секунду, и «правильно» задано ПРАВИЛОМ, а не ходом.
///
/// Замер переписи 24.09.2026 (`test/lesson_census_test.dart`): из 51 нашего
/// нативного адреса разбор был у 9, а среди оставшихся 42 большинство — именно
/// семейство реакций. Писать им учителя по одному значило бы писать тридцать
/// учителей. Поэтому здесь общий показ: КАРТОЧКА СТИМУЛА + ИМЯ ПРАВИЛА + ЧТО
/// ЗДЕСЬ ВЕРНО.
///
/// 🔴 ЧТО ОСТАЁТСЯ ИГРЕ — ТОЛЬКО СПИСОК ПРИМЕРОВ (десяток строк). Ни плеер, ни
/// карточка, ни правило засчитывания партии в игру не переезжают.
///
/// ⚠️ ПРИМЕРЫ БЕРУТСЯ ИЗ ДАННЫХ ИГРЫ, А НЕ ПРИДУМЫВАЮТСЯ. Слово и цвет у Струпа —
/// из его же палитры (включая палитру для дальтонизма), стрелки у фланкера — его
/// же стрелки. Разбор, нарисованный «похоже», научил бы не той игре.
class DemoTrial {
  const DemoTrial({
    required this.text,
    this.answer,
    this.color,
    this.sub,
    this.ruleKey,
    this.rule,
    this.art,
    this.playAudio,
    this.stopAudio,
  });

  /// Сам стимул — то, что человек видит в партии.
  final String text;

  /// Цвет стимула, если цвет — часть задачи (Струп). Иначе цвет темы.
  final Color? color;

  /// Подпись под стимулом: что именно тут показано (например «слева ← справа»).
  final String? sub;

  /// Верный ответ словами — ровно так, как подписана кнопка в игре.
  ///
  /// 🔴 ПУСТО — ЗАКОННЫЙ СЛУЧАЙ, А НЕ ПРОПУСК. У игр на решение под
  /// неопределённостью (шарик, колоды, смена правила) верного ответа на ОТДЕЛЬНОЙ
  /// пробе не существует: там выигрывает стратегия, а не ход. Подписать такой
  /// карточке «Верно: качать» значило бы соврать — человек сделает так и
  /// проиграет на следующем шаре. Поэтому там карточка несёт только правило.
  final String? answer;

  /// 🔴 СТИМУЛ ВИДЖЕТОМ — КОГДА ЕГО НЕЛЬЗЯ НАПИСАТЬ СЛОВОМ. У Струпа стимул это
  /// слово и цвет, и текста хватает. У фланкера — ряд стрелок с выверенным
  /// зазором между ними, и «нарисовать похоже» значило бы учить не той игре:
  /// зазор у фланкера и есть ось трудности. Поэтому игра отдаёт СВОЙ виджет
  /// стимула, тот же, что рисует в партии.
  final Widget? art;

  /// Готовое правило строкой — когда оно собирается из словаря с подстановкой
  /// (у CPT правило зависит от уровня: «жми на {letter} только после A»).
  final String? rule;

  /// Ключ словаря с ИМЕНЕМ ПРАВИЛА этой пробы. У Струпа правило меняется внутри
  /// партии, поэтому ключ живёт на пробе, а не на игре.
  final String? ruleKey;
  final Future<String?> Function(bool Function() current)? playAudio;
  final Future<void> Function()? stopAudio;

  bool get hasStimulus =>
      text.trim().isNotEmpty ||
      art != null ||
      (sub?.trim().isNotEmpty ?? false) ||
      (answer?.trim().isNotEmpty ?? false) ||
      playAudio != null;
}

/// Карточка одного примера — общая на все игры семейства.
class DemoCard extends StatelessWidget {
  const DemoCard({super.key, required this.trial, required this.side});

  final DemoTrial trial;
  final double side;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trial.art != null)
              // ⚠️ Карточка разбора УЖЕ ПОЛЯ ПАРТИИ (плеер отдаёт квадрат под
              // текст и кнопки), и ряд фланкера вылезал за край на 57 px —
              // померено пробой. Уменьшение целиком сохраняет пропорции: зазор
              // между стрелками и есть задача, и менять его нельзя.
              // Flexible — чтобы уменьшение шло и по ВЫСОТЕ: без него столбец
              // даёт рисунку бесконечную высоту, и FittedBox ужимал только по
              // ширине. Доска Корси 280×294 вылезала снизу на 57 px (замер
              // раздела «Объём памяти» 30.09.2026).
              Flexible(
                child: KeyedSubtree(
                  key: const Key('demo-stimulus'),
                  child: FittedBox(fit: BoxFit.scaleDown, child: trial.art!),
                ),
              )
            else if (trial.text.trim().isNotEmpty)
              Text(
                trial.text,
                key: const Key('demo-stimulus'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: (side / 7).clamp(22.0, 44.0),
                  fontWeight: FontWeight.w800,
                  color: trial.color ?? scheme.onSurface,
                ),
              ),
            if (trial.sub != null) ...[
              const SizedBox(height: 8),
              Text(trial.sub!, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
            ],
            if (trial.playAudio != null)
              _DemoAudioButton(key: ObjectKey(trial), trial: trial),
            if (trial.answer != null) ...[
              const SizedBox(height: 16),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Text(
                    L.t('teachDemoAnswer').replaceFirst('{a}', trial.answer!),
                    key: const Key('demo-answer'),
                    style: TextStyle(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DemoAudioButton extends StatefulWidget {
  const _DemoAudioButton({super.key, required this.trial});

  final DemoTrial trial;

  @override
  State<_DemoAudioButton> createState() => _DemoAudioButtonState();
}

class _DemoAudioButtonState extends State<_DemoAudioButton> {
  bool _busy = false;

  Future<void> _play() async {
    final route = ModalRoute.of(context);
    setState(() => _busy = true);
    String? message;
    try {
      message = await widget.trial.playAudio!(
        () => mounted && (route?.isCurrent ?? true),
      );
    } catch (_) {
      message = L.t('srsPronunciationUnavailable');
    }
    if (mounted) {
      setState(() => _busy = false);
      if (message != null && (route?.isCurrent ?? true)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    }
  }

  @override
  void dispose() {
    if (_busy) unawaited(widget.trial.stopAudio?.call());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('demo-listen'),
    onPressed: _busy ? null : _play,
    tooltip: L.t('srsListen'),
    icon: _busy
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.volume_up_rounded),
  );
}

/// Открыть разбор-показ. Игра отдаёт примеры — всё остальное общее.
///
/// ⚠️ Отметку «партия с разбором не засчитывается» ставит эта же точка входа, а
/// не экран: забыть её в одном экране из тринадцати — значит поставить лестницу
/// по показанному ответу.
Future<void> openDemoLesson(
  BuildContext context, {
  required String title,
  required List<DemoTrial> trials,
  bool markRound = true,
}) {
  if (trials.isEmpty) return Future<void>.value();
  if (markRound) LessonUsed.mark();
  return Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => LessonPlayerScreen(
      title: title,
      staticNote: trials.length == 1 && !trials.single.hasStimulus,
      steps: [
        for (final t in trials)
          LessonStep(techniqueKey: t.ruleKey, text: t.rule, payload: t),
      ],
      board: (context, side, shown) {
        final trial = trials[shown.clamp(0, trials.length - 1)];
        if (!trial.hasStimulus) return null;
        return Padding(
          padding: const EdgeInsets.all(8),
          child: DemoCard(trial: trial, side: side),
        );
      },
    ),
  ));
}

/// Мягкий старт (как у «Струпа» и «Переключения»): «Урок» на первом уровне спрашивает,
/// что открыть — разбор по шагам или пробный заход. Пробный заход рисует сама игра
/// диалогом, вне лестницы и сохранений. Ключи кнопок: `<game>-demo-option` /
/// `<game>-practice-option`. Ответ: 'demo', 'practice' или null (закрыли).
Future<String?> askDemoOrPractice(BuildContext context, String game) =>
    showPracticeDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(L.t('teachButton')),
        content: Text(L.t('abilityPracticeNote')),
        actions: [
          TextButton(
            key: Key('$game-demo-option'),
            onPressed: () => Navigator.pop(context, 'demo'),
            child: Text(L.t('teachTitle')),
          ),
          FilledButton(
            key: Key('$game-practice-option'),
            onPressed: () => Navigator.pop(context, 'practice'),
            child: Text(L.t('abName_practice_run')),
          ),
        ],
      ),
    );

/// Окно мягкого старта — в теме РАМКИ игры (как шапка и пауза), а не поля. Поле у части
/// игр ещё классическое, и без этого окно над одинаковой рамкой выходило то белым, то
/// сиреневым (кадры 06.12.2026: Шульте/SET против OSpan/N-back). Вне «Авроры» — тема поля.
Future<T?> showPracticeDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  final frame = AuroraFrame.of(context);
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (c) => frame == null ? builder(c) : Theme(data: frame, child: Builder(builder: builder)),
  );
}

/// Последний шаг пробного захода: «Закрыть» (false) · «Ещё раз» · «Начать» (true).
List<Widget> practiceFinishActions(
  BuildContext context,
  String game, {
  required VoidCallback onRepeat,
}) => [
  TextButton(
    onPressed: () => Navigator.of(context).pop(false),
    child: Text(L.t('close')),
  ),
  TextButton(
    key: Key('$game-intro-repeat'),
    onPressed: onRepeat,
    child: Text(L.t('retry')),
  ),
  FilledButton(
    key: Key('$game-intro-begin'),
    onPressed: () => Navigator.of(context).pop(true),
    child: Text(L.t('start')),
  ),
];
