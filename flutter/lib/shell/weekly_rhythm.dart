import 'dart:convert';

import 'package:flutter/material.dart';

import 'chrome_art.dart';
import 'l10n.dart';
import 'playing_affinity.dart';
import 'sessions.dart';
import 'shared_state.dart';
import 'web_theme.dart';

const _rhythmPrefix = 'psygames_weekly_rhythm_v1_';
const _milestones = [7, 14, 30];

class RhythmProgress {
  const RhythmProgress({required this.week, required this.days});
  final int week;
  final int days;

  factory RhythmProgress.fromSessions(
    Iterable<Session> sessions,
    String profile,
    DateTime now,
  ) {
    final today = DateTime.utc(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final distinct = <DateTime>{};
    for (final s in sessions) {
      if (!playedPractice(s, profile)) continue;
      final time = DateTime.tryParse('${s['timestamp']}')?.toLocal();
      if (time == null || time.isAfter(now)) continue;
      distinct.add(DateTime.utc(time.year, time.month, time.day));
    }
    return RhythmProgress(
      week: distinct.where((day) => !day.isBefore(monday)).length,
      days: distinct.length,
    );
  }
}

/// Optional, local and profile-owned. It shows progress, but never changes
/// the economy, sends a reminder, or takes over Home on an update.
class WeeklyRhythmCard extends StatelessWidget {
  const WeeklyRhythmCard({
    super.key,
    required this.state,
    this.inProgress = false,
  });
  final SharedState state;
  final bool inProgress;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: state.writes,
    builder: (context, _, _) {
      final profile = state.activeProfile;
      final key = '$_rhythmPrefix$profile';
      final progress = RhythmProgress.fromSessions(
        readSessions(state, const {}),
        profile,
        DateTime.now(),
      );
      final enabled = state.get(key) == '1';
      final legacy = inProgress
          ? _legacyGoal(state.get('psygames_streak_goal_$profile'))
          : null;
      if (!inProgress && progress.days == 0 && !enabled) {
        return const SizedBox.shrink();
      }
      final web = WebTheme.of(context);
      final accent = ChromeArt.selection(context);
      return Container(
        key: const ValueKey('weekly-rhythm'),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        decoration: BoxDecoration(
          color: web.card,
          border: Border.all(color: web.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              L.t('rhythmTitle'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              enabled
                  ? L.f('rhythmProgress', {'n': '${progress.week.clamp(0, 3)}'})
                  : L.t('rhythmOffer'),
            ),
            if (enabled)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: ExcludeSemantics(
                  child: Wrap(
                    spacing: 10,
                    children: [
                      for (var i = 0; i < 3; i++)
                        Icon(
                          i < progress.week
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                          color: i < progress.week ? accent : web.textSecondary,
                          size: 26,
                        ),
                    ],
                  ),
                ),
              ),
            if (inProgress || !enabled)
              TextButton(
                key: const ValueKey('weekly-rhythm-toggle'),
                onPressed: () async {
                  try {
                    await state.set(key, enabled ? '0' : '1');
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                        SnackBar(content: Text(L.t('profilePickerSaveFailed'))),
                      );
                    }
                  }
                },
                child: Text(enabled ? L.t('rhythmTurnOff') : L.t('rhythmAdd')),
              ),
            if (inProgress) ...[
              const Divider(),
              Text(
                L.t('rhythmMilestones'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final day in _milestones)
                    Chip(
                      label: Text('$day'),
                      avatar: Icon(
                        day <= progress.days
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        color: day <= progress.days
                            ? accent
                            : web.textSecondary,
                        size: 18,
                      ),
                    ),
                ],
              ),
              if (legacy != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 6),
                  child: Text(L.f('rhythmLegacyGoal', {'n': '$legacy'})),
                ),
            ],
          ],
        ),
      );
    },
  );
}

int? _legacyGoal(String? raw) {
  try {
    final m = jsonDecode(raw ?? 'null');
    return m is Map && _milestones.contains(m['days'])
        ? m['days'] as int
        : null;
  } catch (_) {
    return null;
  }
}
