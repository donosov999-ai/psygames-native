import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'chrome_art.dart';
import 'game_colors.dart';
import 'pilot_press_response.dart';
import 'tab_chrome.dart';

/// Artwork contains symbols only; every label/state remains native and localized.
class WorkoutTimeGem extends StatelessWidget {
  const WorkoutTimeGem({
    super.key,
    required this.id,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });
  final String id, label;
  final bool selected, enabled;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    enabled: enabled,
    onTap: enabled ? onTap : null,
    label: label,
    excludeSemantics: true,
    child: InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(16),
      child: Opacity(
        opacity: enabled ? 1 : .45,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRect(
              key: selected ? const ValueKey('workout-time-selected') : null,
              clipper: selected ? const _OpenTabBottom() : null,
              child: Image.asset(
                'assets/workout_gems/$id.png',
                fit: BoxFit.fill,
                excludeFromSemantics: true,
              ),
            ),
            PositionedDirectional(
              start: 2,
              end: 2,
              bottom: 5,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ChromePilot.workoutCaptionBackplate,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 3,
                    horizontal: 3,
                  ),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            if (selected)
              PositionedDirectional(
                end: 4,
                top: 3,
                child: Icon(
                  Icons.check_circle,
                  color: ChromeArt.selection(context, onDark: true),
                  size: 19,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Only the selected row joins the card, even when large text makes two rows.
class WorkoutTimeStrip extends StatelessWidget {
  const WorkoutTimeStrip({
    super.key,
    required this.tabs,
    required this.labels,
    required this.activeIndex,
    required this.program,
  });

  final List<Widget> tabs;
  final List<String> labels;
  final int activeIndex;
  final Widget? program;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context);
      final cols = scale.scale(1) > 1.25 ? 2 : 4;
      final width = (box.maxWidth - 8 * (cols - 1)) / cols;
      var labelHeight = 0.0;
      for (final label in labels) {
        final painter = TextPainter(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              fontSize: 12,
              height: 1.1,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: Directionality.of(context),
          textScaler: scale,
        )..layout(maxWidth: math.max(30, width - 10));
        labelHeight = math.max(labelHeight, painter.height);
        painter.dispose();
      }
      final height = math.max(72.0, labelHeight + 52);
      final rtl = Directionality.of(context) == TextDirection.rtl;
      final rows = <Widget>[];
      for (var first = 0; first < tabs.length; first += cols) {
        if (first > 0) rows.add(const SizedBox(height: 8));
        final end = math.min(first + cols, tabs.length);
        final row = Row(
          children: [
            for (var i = first; i < end; i++) ...[
              if (i != first) const SizedBox(width: 8),
              SizedBox(width: width, height: height, child: tabs[i]),
            ],
          ],
        );
        final details = program;
        if (activeIndex < first || activeIndex >= end || details == null) {
          rows.add(row);
          continue;
        }
        final fromStart = (activeIndex - first) * (width + 8);
        final x = rtl ? box.maxWidth - width - fromStart : fromStart;
        rows.add(
          CustomPaint(
            key: const ValueKey('workout-connected-program'),
            foregroundPainter: _JoinedWorkoutOutline(
              tab: Rect.fromLTWH(x, 0, width, height),
              color: ChromeArt.selection(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                row,
                Padding(
                  padding: const EdgeInsets.fromLTRB(9, 9, 9, 11),
                  child: details,
                ),
              ],
            ),
          ),
        );
      }
      return Column(children: rows);
    },
  );
}

class _OpenTabBottom extends CustomClipper<Rect> {
  const _OpenTabBottom();

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width, size.height - 7);

  @override
  bool shouldReclip(_OpenTabBottom oldClipper) => false;
}

/// Union the tab, bridge and program before painting so there is no horizontal
/// line separating the tab from its card. The frame does not tint the artwork.
class _JoinedWorkoutOutline extends CustomPainter {
  const _JoinedWorkoutOutline({required this.tab, required this.color});

  final Rect tab;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 1.5;
    const radius = Radius.circular(16);
    final top = RRect.fromRectAndRadius(tab.deflate(inset), radius);
    final body = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        inset,
        tab.bottom + 3,
        size.width - inset,
        size.height - inset,
      ),
      radius,
    );
    final head = Path.combine(
      PathOperation.union,
      Path()..addRRect(top),
      Path()..addRect(
        Rect.fromLTRB(top.left, tab.bottom - 17, top.right, body.top + 16),
      ),
    );
    final outer = Path.combine(
      PathOperation.union,
      head,
      Path()..addRRect(body),
    );
    canvas.drawPath(
      outer,
      Paint()
        ..color = color.withValues(alpha: .22)
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      outer,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_JoinedWorkoutOutline oldDelegate) =>
      oldDelegate.tab != tab || oldDelegate.color != color;
}

class ConfirmedProgramReveal extends StatelessWidget {
  const ConfirmedProgramReveal({
    super.key,
    required this.id,
    required this.child,
  });
  final String id;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final enabled =
        uiMotionPilot &&
        !media.disableAnimations &&
        !media.accessibleNavigation;
    return ValueListenableBuilder<String?>(
      valueListenable: TabChromeHost.route,
      builder: (context, route, _) {
        // Dispose outgoing transitions on exit; never resume an obsolete model.
        if (!enabled || (route != null && route != '/warmup-picker')) {
          return child;
        }
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          switchInCurve: Curves.easeOut,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [
              ...previous.map(
                // Only the confirmed program sets height. The old card
                // keeps its natural height and fades behind the Stack clip;
                // a shorter choice must not squeeze its outgoing Column.
                (w) => Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: ExcludeFocus(child: ExcludeSemantics(child: w)),
                  ),
                ),
              ),
              ?current,
            ],
          ),
          child: KeyedSubtree(key: ValueKey(id), child: child),
        );
      },
    );
  }
}
