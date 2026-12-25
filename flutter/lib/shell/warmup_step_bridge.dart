import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'arcade_announcer.dart';
import 'game_clock.dart';
import 'game_preset.dart';
import 'l10n.dart';
import 'warmup_owner.dart';
import 'warmup_progress.dart';

/// 🔴 МОСТ МЕЖДУ ДВУМЯ НАТИВНЫМИ ШАГАМИ ЗАРЯДКИ — НАТИВНЫЙ.
///
/// Решение Дениса 01.10.2026: «зачем вебом скреплять переходы между двумя
/// упражнениями? это лишний глюк». До этого после нативной партии страница ждала
/// 2 с, уходила на свой мост `/warmup-bridge`, отсчитывала ещё 5 с и только потом
/// просила оболочку открыть следующую нативную игру — три перехода и пара «закрыть
/// старый / открыть новый» экран, на которой уже теряли настройки шага (PR #58).
///
/// Учёт зарядки (состав, номер шага, итоги, история) остаётся у веба
/// (`frontend/src/services/hostWarmup.ts`): он присылает `warmupStepDone`, а этот
/// экран показывает «дальше: …» и отвечает выбором человека. Слова — те же ключи,
/// что у веб-моста, на всех языках словаря.
enum WarmupBridgeChoice { go, skip, stop }

/// One accepted result on one mounted route. A tap releases the same wait
/// as the timer; neither has its own transition or session write.
class WarmupResultGate extends ValueNotifier<VoidCallback?> {
  WarmupResultGate() : super(null);

  bool _disposed = false;
  Completer<void>? _pending;
  Timer? _timer;
  int? walletCredit;
  bool finalStep = false;

  bool get accepted => _pending != null;

  Future<void> wait(Duration duration, {int? credit, bool last = false}) {
    if (_disposed) return Future.value();
    if (_pending case final existing?) return existing.future;
    final event = _pending = Completer<void>();
    walletCredit = credit;
    finalStep = last;
    void release() {
      if (_disposed || event.isCompleted) return;
      _timer?.cancel();
      value = null;
      event.complete();
    }
    _timer = Timer(duration, release);
    value = release;
    return event.future;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    if (_pending case final event? when !event.isCompleted) event.complete();
    super.dispose();
  }
}

/// Сообщение веба `warmupStepDone`.
class WarmupStepDone {
  const WarmupStepDone({
    required this.fromIdx,
    required this.total,
    required this.evening,
    required this.nextUrl,
    required this.nextTitle,
    this.afterNextTitle,
    this.score = 0,
    this.seconds = 0,
    this.walletCredit,
    this.owner,
    this.progress,
  });

  /// Номер сыгранного шага, с нуля.
  final int fromIdx;
  final int total;
  final bool evening;
  final String nextUrl;
  final String nextTitle;

  /// Что откроется после «Пропустить»; нет — пропуск ведёт на итог зарядки.
  final String? afterNextTitle;

  /// Что сыграно — как на карточке веб-моста.
  final num score;
  final num seconds;
  final int? walletCredit;
  final WarmupOwner? owner;
  final WarmupProgress? progress;

  static WarmupStepDone? fromJson(Map<String, Object?> m) {
    final next = m['next'];
    final from = m['fromIdx'];
    final total = m['total'];
    if (next is! Map || from is! num || total is! num) return null;
    final url = next['url'];
    if (url is! String || url.isEmpty) return null;
    final after = m['afterNext'];
    final played = m['played'];
    return WarmupStepDone(
      fromIdx: from.toInt(),
      owner: WarmupOwner.fromJson(m['owner']),
      total: total.toInt(),
      progress: WarmupProgress.fromHost(
        from.toInt() + 1,
        total.toInt(),
        m['playedSteps'],
      ),
      evening: m['evening'] == true,
      nextUrl: url,
      nextTitle: '${next['title'] ?? ''}',
      afterNextTitle: after is Map ? '${after['title'] ?? ''}' : null,
      score: played is Map && played['score'] is num ? played['score'] as num : 0,
      seconds: played is Map && played['time_seconds'] is num ? played['time_seconds'] as num : 0,
      walletCredit: played is Map && played['walletCredit'] is int ? played['walletCredit'] as int : null,
    );
  }
}

class WarmupStepBridge extends StatefulWidget {
  const WarmupStepBridge({super.key, required this.done, this.seconds});

  final WarmupStepDone done;

  /// Отсчёт до старта. Пусто — как у веб-моста: 5 с, вечером 8.
  final int? seconds;

  @override
  State<WarmupStepBridge> createState() => _WarmupStepBridgeState();
}

class _WarmupStepBridgeState extends State<WarmupStepBridge> {
  late int _left = widget.seconds ?? (widget.done.evening ? 8 : 5);
  Timer? _tick;
  bool _asking = false;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      // Пока висит вопрос «остановить?», отсчёт стоит — как у веб-моста: иначе он
      // уйдёт на следующую игру ПОД вопросом.
      if (_asking || !mounted) return;
      setState(() => _left -= 1);
      if (_left <= 0) _close(WarmupBridgeChoice.go);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _close(WarmupBridgeChoice c) {
    if (_closed || !mounted) return;
    _closed = true;
    _tick?.cancel();
    Navigator.of(context).pop(c);
  }

  Future<void> _askStop() async {
    setState(() => _asking = true);
    final d = widget.done;
    final stop = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(
          L.t('warmupStopAsk').replaceAll('{n}', '${d.fromIdx + 1}').replaceAll('{m}', '${d.total}'),
        ),
        actions: [
          FilledButton(
            key: const Key('warmup-bridge-keep'),
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(L.t('warmupStopKeep')),
          ),
          TextButton(
            key: const Key('warmup-bridge-stop-yes'),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(L.t('stopComplex')),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (stop == true) {
      _close(WarmupBridgeChoice.stop);
    } else {
      setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.done;
    final scheme = Theme.of(context).colorScheme;
    final accent = d.evening ? const Color(0xFF7C3AED) : const Color(0xFFF59E0B);
    return PopScope(
      // Системное «назад» не уводит молча: тот же вопрос, что у кнопки «Остановить».
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_asking) _askStop();
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  d.evening ? L.t('complexEvening') : L.t('complexWarmup'),
                  key: const Key('warmup-bridge-hud'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: accent, fontWeight: FontWeight.w800, letterSpacing: 1),
                ),
                if (d.progress case final progress?)
                  WarmupProgressStrip(
                    key: const Key('warmup-bridge-progress'),
                    progress: progress,
                  ),
                const Spacer(),
                Text(
                  L.t('bridgeJustPlayed'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w700),
                ),
                if (d.seconds > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${d.score >= 0 ? '+' : ''}${d.score} · ${d.seconds.toStringAsFixed(1)}${L.t('secShort')}',
                    key: const Key('warmup-bridge-played'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: d.score < 0 ? scheme.error : const Color(0xFF22C55E), fontWeight: FontWeight.w700),
                  ),
                ],
                const SizedBox(height: 24),
                Card(
                  color: accent,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                    child: Column(children: [
                      Text('${L.t('onbNext')}:', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      Text(
                        d.nextTitle,
                        key: const Key('warmup-bridge-next'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  L.t('startingInN').replaceAll('{n}', '${_left < 0 ? 0 : _left}'),
                  key: const Key('warmup-bridge-countdown'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: accent, fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    key: const Key('warmup-bridge-go'),
                    style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white),
                    onPressed: () => _close(WarmupBridgeChoice.go),
                    child: Text(L.t('ctaStartNow'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('warmup-bridge-skip'),
                      onPressed: () => _close(WarmupBridgeChoice.skip),
                      icon: const Icon(Icons.skip_next),
                      label: Text('${L.t('skipGameNamed')} ${d.nextTitle}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('warmup-bridge-stop'),
                      style: OutlinedButton.styleFrom(foregroundColor: scheme.error),
                      onPressed: _asking ? null : _askStop,
                      icon: const Icon(Icons.stop),
                      label: Text(L.t('stopComplex'), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Где человек в серии — ответ веба `__psyWarmupHost.info()`.
class WarmupStepInfo {
  const WarmupStepInfo({required this.idx, required this.total, required this.title, this.evening = false, this.owner, this.url, this.progress});

  /// Номер ТЕКУЩЕГО шага, с нуля.
  final int idx;
  final int total;
  final String title;
  final bool evening;
  final WarmupOwner? owner;
  final String? url;
  final WarmupProgress? progress;

  static WarmupStepInfo? fromJson(Object? m) {
    if (m is! Map || m['active'] != true) return null;
    final idx = m['idx'];
    final total = m['total'];
    if (idx is! num || total is! num) return null;
    return WarmupStepInfo(idx: idx.toInt(), total: total.toInt(), title: '${m['title'] ?? ''}', evening: m['evening'] == true,
        progress: WarmupProgress.fromHost(idx.toInt(), total.toInt(), m['playedSteps']),
        owner: WarmupOwner.fromJson(m['owner']), url: m['url'] is String ? m['url'] as String : null);
  }
}

/// 🔴 ПОЛОСКА СЕРИИ В НАТИВНОМ ШАГЕ — «ГДЕ Я» И ⏭ (задача 63bccf96).
///
/// Веб рисует её в своём каркасе (`GameShell`: `warmup-position` «N/M» и
/// `warmup-skip-step` ⏭ с вопросом «Пропустить: <игра>?»), а нативный экран лежит
/// ПОВЕРХ страницы — и в нативном шаге не было ни номера, ни пропуска. Отчёт
/// игрока 08.09: «Я 7 таблиц решил, сколько ещё?». Оболочка оборачивает экран шага
/// этой рамкой сама; `GameShell` ставит действие рядом с паузой. Пропуск ведёт
/// туда же, куда веб-⏭ (`skipCurrent`).
class WarmupSkipScope extends InheritedWidget {
  const WarmupSkipScope({
    super.key, required this.onSkip, this.stepInfo, this.continuation, required super.child,
  });

  final VoidCallback onSkip;
  final ValueListenable<WarmupStepInfo?>? stepInfo;
  final WarmupResultGate? continuation;

  static VoidCallback? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WarmupSkipScope>()?.onSkip;

  static ValueListenable<WarmupStepInfo?>? stepInfoOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WarmupSkipScope>()?.stepInfo;

  static WarmupResultGate? continuationOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WarmupSkipScope>()?.continuation;

  @override
  bool updateShouldNotify(WarmupSkipScope oldWidget) =>
      oldWidget.onSkip != onSkip || oldWidget.stepInfo != stepInfo ||
      oldWidget.continuation != continuation;
}

/// Keep an exercise's own decorative progress until a real workout route is
/// available. Preserve its layout when that route arrives so the field stays put.
class LocalExerciseProgress extends StatelessWidget {
  const LocalExerciseProgress({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final metadata = WarmupSkipScope.stepInfoOf(context);
    if (metadata == null) return child;
    return ValueListenableBuilder<WarmupStepInfo?>(
      valueListenable: metadata,
      child: child,
      builder: (_, info, child) => Visibility(
        visible: info?.progress == null,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: child!,
      ),
    );
  }
}

class WarmupStepFrame extends StatefulWidget {
  const WarmupStepFrame({
    super.key, required this.info, required this.onSkip, required this.child,
    this.validateSkip, this.onReplace, this.chromeTheme, this.continuation,
  });

  /// Optional theme for this step's shared header and actions. The game and
  /// the rest of the app retain their own themes.
  final ThemeData? chromeTheme;
  final WarmupResultGate? continuation;

  /// Metadata is delivered asynchronously; the shell reserves its own slot.
  final ValueListenable<WarmupStepInfo?> info;
  /// True only when the owner of the workout accepted the transition.
  final FutureOr<bool> Function() onSkip;
  final bool Function(WarmupStepInfo?)? validateSkip;
  final Future<bool> Function(WarmupOwner)? onReplace;
  final Widget child;

  @override
  State<WarmupStepFrame> createState() => _WarmupStepFrameState();
}

enum _StepAction { skip, replace }
enum _StepIssue { replacement, skip }

class _WarmupStepFrameState extends State<WarmupStepFrame> {
  bool _asking = false;
  bool _announcedStart = false;

  void _announceStart(WarmupStepInfo? info) {
    if (_announcedStart || info == null || info.total < 2 ||
        info.owner == null || info.evening ||
        (info.idx != 0 && info.idx != info.total - 1)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _announcedStart ||
          !identical(widget.info.value, info) || GamePreset.isCalm ||
          GamePreset.isQuiet || ModalRoute.of(context)?.isCurrent != true ||
          widget.continuation?.accepted == true) {
        return;
      }
      _announcedStart = true;
      final announcer = ArcadeAnnouncerHost.of(context);
      if (info.idx == 0) {
        announcer?.workoutStart();
      } else {
        announcer?.play(ArcadeCue.finalRound);
      }
    });
  }

  Future<void> _askSkip() async {
    if (_asking || widget.continuation?.accepted == true) return;
    _asking = true;
    final i = widget.info.value;
    final pause = holdGame();
    _StepIssue? issue;
    try {
      while (mounted) {
        var answered = false;
        final choice = await showDialog<_StepAction>(
          context: context,
          builder: (c) {
            final dialogRoute = ModalRoute.of(c);
            void answer(_StepAction? action) {
              // A second callback can still be queued while the dialog
              // animates out. A second Navigator.pop would close the game.
              if (answered || !c.mounted || dialogRoute?.isCurrent != true) {
                return;
              }
              answered = true;
              Navigator.of(c).pop(action);
            }

            final dialog = AlertDialog(
              title: Text(L.t('skipStep'), key: const Key('skip-step-title')),
              content: switch (issue) {
                _StepIssue.replacement => Text(L.t('warmupNoReplacement'), key: const Key('skip-step-no-replacement')),
                _StepIssue.skip => Text(L.t('warmupSkipFailed'), key: const Key('skip-step-failed')),
                null => i != null && i.title.isNotEmpty
                    ? Text(i.title, key: const Key('skip-step-body'))
                    : null,
              },
              actions: [
                TextButton(
                  key: const Key('skip-step-stay'),
                  onPressed: () => answer(null),
                  child: Text(L.t('btn_cancel')),
                ),
                if (issue != _StepIssue.replacement && i?.owner != null && widget.onReplace != null)
                  TextButton(
                    key: const Key('skip-step-replace'),
                    onPressed: () => answer(_StepAction.replace),
                    child: Text(L.t('warmupReplaceGame')),
                  ),
                FilledButton(
                  key: const Key('skip-step-confirm'),
                  onPressed: () => answer(_StepAction.skip),
                  child: Text(i == null || i.total <= 0
                      ? L.t('skip')
                      : i.idx + 1 >= i.total
                          ? L.t('warmupFinish')
                          : L.t('warmupNextGame')),
                ),
              ],
            );
            final theme = widget.chromeTheme;
            return theme == null ? dialog : Theme(data: theme, child: dialog);
          },
        );
        if (!mounted || choice == null || widget.continuation?.accepted == true ||
            !(widget.validateSkip?.call(i) ?? true)) {
          return;
        }
        if (choice == _StepAction.skip) {
          if (await widget.onSkip()) return;
          issue = _StepIssue.skip;
        } else {
          if (await widget.onReplace!(i!.owner!)) return;
          issue = _StepIssue.replacement;
        }
        if (!mounted || !(widget.validateSkip?.call(i) ?? true)) return;
      }
    } finally {
      pause();
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final chrome = widget.chromeTheme;
    final scheme = (chrome ?? Theme.of(context)).colorScheme;
    final body = Material(
      key: const Key('warmup-step-surface'),
      color: scheme.surface,
      child: SafeArea(
        bottom: false,
        child: WarmupSkipScope(
          onSkip: _askSkip,
          stepInfo: widget.info,
          continuation: widget.continuation,
          child: widget.child,
        ),
      ),
    );
    return ValueListenableBuilder<WarmupStepInfo?>(
      valueListenable: widget.info,
      child: chrome == null ? body : AppStatusBarStyle(
        brightness: chrome.brightness,
        child: body,
      ),
      builder: (_, info, child) {
        _announceStart(info);
        return child!;
      },
    );
  }
}
