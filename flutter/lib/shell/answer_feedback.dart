// ОТКЛИК НА ОТВЕТ — ОДИН НА ВСЕ ИГРЫ: ВИДНО, ОЩУТИМО, СЛЫШНО (задача 5d4d04bb, правило Дениса 13.11.2026).
//
// Денис 13.11, «Быстрый счёт»: «при ответе непонятно, правильно назвали или нет, нет визуального
// подтверждения… я молчу про виброотклик или звук; надо в стандартах прописать». Правило записано в
// стандарт дизайна каркаса (раздел «отклик на КАЖДЫЙ ответ»); здесь его единственное исполнение:
//
//   · видно — выбранный вариант загорается зелёным или красным, при ошибке верный — зелёным;
//     большой ✓/✗ по центру экрана рисует GameShell; держится [hold] (600 мс), потом следующая проба;
//     при «Уменьшить движение» анимации нет, цвет, значок и пауза остаются;
//   · ощутимо — только [AppHaptics]: hit() верно, miss() ошибка; глушится тумблером «Вибрация»;
//   · слышно — короткий звук через общий [GameEffectAudio], только по тумблеру «Звук» ([appSoundOn]).
//
// Игра сообщает только «что выбрано и что верно» и ЖДЁТ: `await feedback.show(picked, correct)`, потом
// следующая проба. Отклик приходит после ответа и в время реакции не входит — время игра снимает до
// вызова. Подсветка — обёртка [AnswerMark] вокруг любой кнопки или клетки варианта.
//
// Звуковой движок — Flame (`audioplayers`), выбран 13.11 по итогам пилота «Сортировки товаров» (там был
// стенд off / flame / soloud без записанного итога): у него тихая звуковая сессия iOS (ambient) и он не
// забирает звук у голоса и шума языковых игр; SoLoud отзывается быстрее, но для подсветки в 600 мс это
// не главное, а перехват звука у голосовых заданий — реальный риск.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'app_haptics.dart';
import 'audio_host.dart';
import 'game_clock.dart';
import 'game_colors.dart';
import 'game_effect_audio.dart';
import 'shared_state.dart';

/// Что сейчас подсвечено: выбранный вариант, верный, верно ли.
typedef AnswerMarkState = ({Object? picked, Object? correct, bool right});

enum AnswerCuePosition { center, hud }

/// The game emits one answer signal. Only its adapter decides which channels
/// to forward, substitute or silence; the caller need not change its rules.
abstract interface class AnswerFeedbackAdapter {
  AnswerFeedbackDelivery adapt(AnswerMarkState signal);
}

class AnswerFeedbackDelivery {
  const AnswerFeedbackDelivery({
    this.choice,
    this.center,
    this.position = AnswerCuePosition.center,
    this.haptic = false,
    this.sound = false,
    this.hold = Duration.zero,
    this.blockInput = false,
  });

  final AnswerMarkState? choice, center;
  final AnswerCuePosition position;
  final bool haptic, sound;
  final Duration hold;
  final bool blockInput;
}

class StandardAnswerFeedbackAdapter implements AnswerFeedbackAdapter {
  const StandardAnswerFeedbackAdapter({
    this.sound = true,
    this.position = AnswerCuePosition.center,
  });

  final bool sound;
  final AnswerCuePosition position;

  @override
  AnswerFeedbackDelivery adapt(AnswerMarkState signal) => AnswerFeedbackDelivery(
    choice: signal,
    center: signal,
    position: position,
    haptic: true,
    sound: sound,
    hold: AnswerFeedback.hold,
    blockInput: true,
  );
}

/// Speech needs exclusive control of its audio session; the answer still
/// uses the same visual and haptic channels.
const spokenAnswerFeedback = StandardAnswerFeedbackAdapter(sound: false);

/// Timed reaction games already own a persistent feedback slot that survives
/// restoring the stimulus. Deliver sound and haptics, but don't draw a second
/// central or HUD badge on top of that slot.
class InlineAnswerFeedbackAdapter implements AnswerFeedbackAdapter {
  const InlineAnswerFeedbackAdapter({this.keepInputHold = false});

  /// Keep the existing hold when replacing standard feedback with an inline
  /// amount or outcome in a game that used the standard answer hold before.
  final bool keepInputHold;

  @override
  AnswerFeedbackDelivery adapt(AnswerMarkState signal) => AnswerFeedbackDelivery(
    haptic: true,
    sound: true,
    hold: keepInputHold ? AnswerFeedback.hold : Duration.zero,
    blockInput: keepInputHold,
  );
}

/// The single cue in a reaction game's timed feedback slot.
class InlineAnswerCue extends StatelessWidget {
  const InlineAnswerCue({
    super.key, required this.right, this.missed = false,
  });

  final bool right;
  final bool missed;

  @override
  Widget build(BuildContext context) {
    final roles = GameColors.of(context);
    return Icon(
      right ? Icons.check_circle : missed ? Icons.timer_off : Icons.cancel,
      color: right ? roles.correct : roles.wrong,
    );
  }
}

/// For tables that accept a continuous stream of answers. Keep the board
/// unobstructed and do not serialize input behind a decoration timer.
class ContinuousAnswerFeedbackAdapter implements AnswerFeedbackAdapter {
  const ContinuousAnswerFeedbackAdapter();

  @override
  AnswerFeedbackDelivery adapt(AnswerMarkState signal) => AnswerFeedbackDelivery(
    center: signal,
    position: AnswerCuePosition.hud,
    haptic: true,
    sound: true,
    hold: const Duration(milliseconds: 280),
  );
}

class AnswerFeedback {
  AnswerFeedback(
    this.state, {
    GameSoundBackend? backend,
    this.adapter = const StandardAnswerFeedbackAdapter(),
  })
    : _audio = GameEffectAudio(
        backend: backend ?? backendFactory(),
        enabled: () => appSoundOn(state),
      ),
      _haptics = AppHaptics(state);

  final SharedState state;
  final AnswerFeedbackAdapter adapter;
  final GameEffectAudio _audio;
  final AppHaptics _haptics;

  /// Сколько держится подсветка (правило: 600 мс, допустимо 500–900).
  static const hold = Duration(milliseconds: 600);

  static final current = ValueNotifier<AnswerFeedback?>(null);

  /// Звуковой движок отклика. Пробы подставляют свой (`test/flutter_test_config.dart` — без звука).
  static GameSoundBackend? Function() backendFactory = FlameSoundBackend.new;

  /// Подсветка для [AnswerMark]; `null` — ничего не подсвечено.
  final mark = ValueNotifier<AnswerMarkState?>(null);
  final centerMark = ValueNotifier<AnswerMarkState?>(null);
  AnswerCuePosition _position = AnswerCuePosition.center;

  int _seq = 0;
  int _victorySeq = 0;
  bool _disposed = false;
  GameTimer? _timer;
  Completer<void>? _waiting;

  /// Идёт ли отклик: игра на это время не принимает новые ответы.
  bool get busy => !_disposed && _waiting != null;

  void _cancelWait() {
    _timer?.cancel();
    _timer = null;
    final waiting = _waiting;
    _waiting = null;
    if (waiting != null && !waiting.isCompleted) waiting.complete();
  }

  /// Отклик на ответ: подсветка, вибрация, звук; вернётся через [hold], когда подсветка снята.
  /// `right` — для игр, где «верно» не сводится к равенству (несколько верных вариантов).
  /// `move` — звук принятого хода вместо «верно»: положил карту, собрал ряд. Ошибка звучит ошибкой всегда.
  Future<void> show(Object? picked, Object? correct, {bool? right, bool haptic = true, GameSound? move}) =>
      _present(picked, correct, right: right, haptic: haptic, move: move);

  /// A delayed outcome can acknowledge the accepted input without revealing
  /// whether it was right. On reveal, suppress the second light click.
  void acceptedInput() {
    if (!_disposed) unawaited(_haptics.hit());
  }

  /// Finish cue for an earned result, separate from the sound of the last move.
  void victory({bool sound = true, bool haptics = true}) {
    if (_disposed) return;
    if (haptics) unawaited(_haptics.win());
    if (sound) _audio.emit(GameSound.victory, 'victory${++_victorySeq}');
  }

  /// Resume a previously emitted answer's visual hold without repeating its
  /// sound or haptic. The game still owns and validates the saved answer.
  Future<void> resumeVisual(Object? picked, Object? correct, Duration remaining,
      {bool? right}) =>
      _present(picked, correct, right: right, remaining: remaining);

  Future<void> _present(Object? picked, Object? correct,
      {bool? right, Duration? remaining, bool haptic = true, GameSound? move}) async {
    if (_disposed) return;
    _cancelWait();
    final ok = right ?? picked == correct;
    final seq = ++_seq;
    final delivery = adapter.adapt((picked: picked, correct: correct, right: ok));
    final visibleFor = remaining != null && remaining < delivery.hold
        ? remaining
        : delivery.hold;
    final timed = visibleFor > Duration.zero;
    if (!timed && remaining != null) {
      _clearVisuals();
      return;
    }
    final done = timed && delivery.blockInput ? Completer<void>() : null;
    _waiting = done;
    mark.value = delivery.choice;
    _position = delivery.position;
    centerMark.value = delivery.center;
    if (delivery.center != null && delivery.position == AnswerCuePosition.center) {
      current.value = this;
    } else if (identical(current.value, this)) {
      current.value = null;
    }
    if (remaining == null && delivery.haptic && haptic) {
      unawaited(_haptics.feel(ok ? move ?? GameSound.correct : GameSound.wrong));
    }
    if (remaining == null && delivery.sound) {
      _audio.emit(ok ? move ?? GameSound.correct : GameSound.wrong, 'answer$seq');
    }
    if (!timed) return;
    _timer = gameTimeout(visibleFor, () {
      if (!_disposed && seq == _seq) _clearVisuals();
      _timer = null;
      if (identical(_waiting, done)) _waiting = null;
      if (done != null && !done.isCompleted) done.complete();
    });
    if (done != null) await done.future;
  }

  void _clearVisuals() {
    mark.value = null;
    centerMark.value = null;
    if (identical(current.value, this)) current.value = null;
  }

  /// Снять подсветку сразу (уход с экрана, новая партия).
  void clear() {
    if (_disposed) return;
    _seq++;
    _clearVisuals();
    _cancelWait();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _seq++;
    _cancelWait();
    // The game can be unmounted while its shell overlay is still mounted.
    // Stop input and timers now, but notify the overlay only after the
    // synchronous frame teardown unlocks the widget tree. _clearVisuals
    // won't replace a newer game's cue installed in the meantime.
    await Future<void>.microtask(() {
      _clearVisuals();
      mark.dispose();
      centerMark.dispose();
    });
    await _audio.dispose();
  }
}

/// Подсветка варианта: зелёный — выбран и верен или верный при ошибке, красный — выбран и неверен.
/// Оборачивает кнопку или клетку; метка рисуется независимо от её дерева.
class AnswerMark extends StatelessWidget {
  const AnswerMark({super.key, required this.feedback, required this.value, required this.child, this.radius = 12});

  final AnswerFeedback feedback;
  final Object? value;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    // Legacy games used these values for a whole field, not a choice.
    // The shared badge already reports their outcome; never tint the board.
    if (value == 'answer' || value == 'board' || value == 'typing' || value == 'scale') return child;
    return Stack(
    fit: StackFit.passthrough,
    children: [
      child,
      Positioned.fill(
        child: ExcludeSemantics(child: IgnorePointer(
          child: ValueListenableBuilder<AnswerMarkState?>(
            valueListenable: feedback.mark,
            builder: (context, m, _) {
              final good = m != null && m.correct == value && (m.right || m.picked != value);
              final bad = m != null && !m.right && m.picked == value;
              if (!good && !bad) return const SizedBox.shrink();
              final roles = GameColors.of(context);
              final color = good ? roles.correct : roles.wrong;
              return DecoratedBox(
                key: Key(good ? 'answer-mark-good' : 'answer-mark-bad'),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.28),
                  border: Border.all(color: color, width: 3),
                  borderRadius: BorderRadius.circular(radius),
                ),
              );
            },
          ),
        )),
      ),
    ],
    );
  }
}

/// Paints the central mark above the game body without affecting input or layout.
class AnswerFeedbackOverlay extends StatelessWidget {
  const AnswerFeedbackOverlay({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      child,
      Positioned.fill(child: _buildOverlay()),
    ],
  );

  // Keep this layer separate from the game's semantics. OverlayPortal groups
  // its child and overlay into traversal nodes even when the mark is hidden.
  Widget _buildOverlay() => ExcludeSemantics(
    child: IgnorePointer(
      child: ValueListenableBuilder<AnswerFeedback?>(
        valueListenable: AnswerFeedback.current,
        builder: (context, feedback, _) {
          if (feedback == null ||
              feedback._disposed ||
              feedback._position != AnswerCuePosition.center) {
            return const SizedBox.shrink();
          }
          return ValueListenableBuilder<AnswerMarkState?>(
            valueListenable: feedback.centerMark,
            builder: (context, mark, _) {
              if (mark == null) return const SizedBox.shrink();
              return Center(child: _AnswerBadge(mark: mark));
            },
          );
        },
      ),
    ),
  );
}

/// A permanent HUD slot: the badge never borrows space from the table.
class AnswerFeedbackHudCue extends StatelessWidget {
  const AnswerFeedbackHudCue({super.key, required this.feedback});

  final AnswerFeedback feedback;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 34,
    height: 34,
    child: ExcludeSemantics(child: IgnorePointer(
      child: ValueListenableBuilder<AnswerMarkState?>(
        valueListenable: feedback.centerMark,
        builder: (context, mark, _) =>
            mark == null || feedback._position != AnswerCuePosition.hud
                ? const SizedBox.shrink()
                : _AnswerBadge(mark: mark, compact: true),
      ),
    )),
  );
}

class _AnswerBadge extends StatelessWidget {
  const _AnswerBadge({required this.mark, this.compact = false});
  final AnswerMarkState mark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final roles = GameColors.of(context);
    final color = mark.right ? roles.correct : roles.wrong;
    final double size = compact ? 34 : (mark.right ? 68 : 136);
    final position = compact ? 'hud' : 'center';
    final outcome = mark.right ? 'good' : 'bad';
    return Container(
      key: Key('answer-feedback-$position-$outcome'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: compact ? 6 : 24)],
      ),
      child: Icon(
        mark.right ? Icons.check_rounded : Icons.close_rounded,
        size: compact ? 24 : (mark.right ? 48 : 96),
        color: roles.onStrong,
      ),
    );
  }
}
