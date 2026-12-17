import 'package:flutter/material.dart';

import '../aurora_glass.dart';
import '../l10n.dart';
import '../ui_kit/aurora_button.dart';

/// Причина пропуска, которую игрок может указать после перехода.
enum AdaptiveSkipReason {
  tooHard,
  didNotUnderstand,
  notNow,
}

/// Показать диалог с причиной пропуска. Возвращает выбранную причину или null,
/// если игрок закрыл диалог без выбора.
Future<AdaptiveSkipReason?> showAdaptiveSkipReasonDialog(BuildContext context) async {
  return showDialog<AdaptiveSkipReason>(
    context: context,
    builder: (context) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      Widget action(AdaptiveSkipReason reason, IconData icon, String label) =>
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: AuroraButton(
              key: ValueKey('skip-reason-${reason.name}'),
              label: label,
              icon: icon,
              onTap: () => Navigator.of(context).pop(reason),
            ),
          );
      return Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          key: const Key('adaptive-skip-panel'),
          padding: const EdgeInsets.all(20),
          decoration: AuroraGlass.panel(dark),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                L.t('skipReasonTitle'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                L.t('skipReasonMessage'),
                textAlign: TextAlign.center,
              ),
              action(
                AdaptiveSkipReason.tooHard,
                Icons.trending_down_rounded,
                L.t('skipReasonTooHard'),
              ),
              action(
                AdaptiveSkipReason.didNotUnderstand,
                Icons.help_outline_rounded,
                L.t('skipReasonDidNotUnderstand'),
              ),
              action(
                AdaptiveSkipReason.notNow,
                Icons.schedule_rounded,
                L.t('notNow'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Событие взаимодействия с заданием тропы: показ, начало, пропуск, исход.
///
/// Используется для локальной агрегированной сводки и для выбора следующего
/// задания. Не содержит содержимого ответов, скриншотов и личных данных.
class AdaptiveTrailEvent {
  const AdaptiveTrailEvent({
    required this.taskId,
    required this.kind,
    this.reason,
    this.hasAttempt = false,
    this.outcome,
    this.seconds,
    this.at,
  });

  final String taskId;
  final AdaptiveTrailEventKind kind;
  final AdaptiveSkipReason? reason;
  final bool hasAttempt;
  final String? outcome;
  final int? seconds;
  final DateTime? at;

  Map<String, Object?> toJson() => {
    'task_id': taskId,
    'kind': kind.name,
    if (reason != null) 'reason': reason!.name,
    'has_attempt': hasAttempt,
    if (outcome != null) 'outcome': outcome,
    if (seconds != null) 'seconds': seconds,
    if (at != null) 'at': at!.toUtc().toIso8601String(),
  };

  factory AdaptiveTrailEvent.fromJson(Map<String, Object?> j) =>
      AdaptiveTrailEvent(
        taskId: j['task_id'] as String,
        kind: AdaptiveTrailEventKind.values.byName(j['kind'] as String),
        reason: (j['reason'] as String?) == null
            ? null
            : AdaptiveSkipReason.values.byName(j['reason'] as String),
        hasAttempt: j['has_attempt'] as bool? ?? false,
        outcome: j['outcome'] as String?,
        seconds: (j['seconds'] as num?)?.toInt(),
        at: j['at'] == null ? null : DateTime.tryParse(j['at'] as String),
      );
}

enum AdaptiveTrailEventKind {
  shown,
  started,
  skipped,
  passed,
  failed,
}

/// Агрегированный сигнал по одной тропе/игре/диапазону сложности.
class AdaptiveTrailSignal {
  const AdaptiveTrailSignal({
    required this.profile,
    required this.hub,
    required this.taskId,
    required this.gameId,
    required this.shows,
    required this.skipsBeforeStart,
    required this.skipsAfterAttempt,
    required this.reasons,
    required this.selfWins,
  });

  final String profile;
  final String hub;
  final String taskId;
  final String gameId;
  final int shows;
  final int skipsBeforeStart;
  final int skipsAfterAttempt;
  final Map<String, int> reasons;
  final int selfWins;

  Map<String, Object?> toJson() => {
    'profile': profile,
    'hub': hub,
    'task_id': taskId,
    'game_id': gameId,
    'shows': shows,
    'skips_before_start': skipsBeforeStart,
    'skips_after_attempt': skipsAfterAttempt,
    'reasons': reasons,
    'self_wins': selfWins,
  };
}
