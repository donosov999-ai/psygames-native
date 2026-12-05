import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'game_colors.dart';
import 'game_time_strip.dart';
import 'l10n.dart';

enum WarmupSegmentState { played, active, skipped, pending }

/// Never derive completed steps from the index alone. An earlier slot without
/// a recorded result is skipped, including when a game occurs twice.
class WarmupProgress {
  const WarmupProgress({
    required this.active,
    required this.total,
    required this.playedSteps,
  });

  final int active, total;
  final List<int> playedSteps;

  static WarmupProgress? fromHost(int active, int total, Object? played) {
    if (total <= 0 || active < 0 || active >= total || played is! List) {
      return null;
    }
    if (played.any((v) => v is! int || v < 0 || v >= total)) return null;
    return WarmupProgress(
      active: active,
      total: total,
      playedSteps: List<int>.unmodifiable(played.cast<int>()),
    );
  }

  List<WarmupSegmentState> get segments {
    final played = playedSteps.toSet();
    return List.generate(total, (i) {
      if (i == active) return WarmupSegmentState.active;
      if (i > active) return WarmupSegmentState.pending;
      return played.contains(i)
          ? WarmupSegmentState.played
          : WarmupSegmentState.skipped;
    });
  }
}

class WarmupProgressStrip extends StatelessWidget {
  const WarmupProgressStrip({super.key, required this.progress});

  final WarmupProgress progress;

  @override
  Widget build(BuildContext context) {
    final states = progress.segments;
    final played = states.where((s) => s == WarmupSegmentState.played).length;
    final skipped = states.where((s) => s == WarmupSegmentState.skipped).length;
    return Semantics(
      label: L.t('complexWarmup'),
      value:
          '${progress.active + 1}/${progress.total}'
          ' · ${L.t('bridgeJustPlayed')}: $played'
          ' · ${L.t('mtMissed')}: $skipped',
      excludeSemantics: true,
      child: GameProgressRail(
        track: SizedBox(
          height: 7,
          child: CustomPaint(
            size: Size.infinite,
            painter: _SegmentsPainter(
              states,
              GameColors.of(context).highlight,
              Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentsPainter extends CustomPainter {
  const _SegmentsPainter(this.states, this.accent, this.ink);

  final List<WarmupSegmentState> states;
  final Color accent, ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (states.isEmpty || size.width <= 0) return;
    final gap = math.min(3.0, size.width / (states.length * 3));
    final width = (size.width - gap * (states.length - 1)) / states.length;
    final paint = Paint()..isAntiAlias = true;
    for (final (i, state) in states.indexed) {
      final x = i * (width + gap);
      final y = size.height / 2;
      RRect segment(double h) => RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y - h / 2, width, h),
        const Radius.circular(2),
      );
      switch (state) {
        case WarmupSegmentState.played:
          canvas.drawRRect(segment(5), paint..color = accent);
        case WarmupSegmentState.active:
          canvas.drawRRect(segment(7), paint..color = ink);
          if (width > 3) {
            canvas.drawRRect(segment(7).deflate(1), paint..color = accent);
            canvas.drawCircle(
              Offset(x + width / 2, y),
              1.3,
              paint..color = ink,
            );
          }
        case WarmupSegmentState.skipped:
          for (var start = 0.0; start < width; start += 4) {
            canvas.drawRect(
              Rect.fromLTWH(
                x + start,
                y - 1.5,
                math.min(2.0, width - start),
                3,
              ),
              paint..color = ink.withValues(alpha: .50),
            );
          }
        case WarmupSegmentState.pending:
          canvas.drawRRect(
            segment(2),
            paint..color = ink.withValues(alpha: .24),
          );
      }
    }
  }

  @override
  bool shouldRepaint(_SegmentsPainter oldDelegate) =>
      !listEquals(states, oldDelegate.states) ||
      accent != oldDelegate.accent ||
      ink != oldDelegate.ink;
}
