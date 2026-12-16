import 'package:flutter/material.dart';

import '../l10n.dart';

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
    builder: (context) => AlertDialog(
      title: Text(L.t('skipReasonTitle')),
      content: Text(L.t('skipReasonMessage')),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(AdaptiveSkipReason.tooHard),
          child: Text(L.t('skipReasonTooHard')),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(AdaptiveSkipReason.didNotUnderstand),
          child: Text(L.t('skipReasonDidNotUnderstand')),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(AdaptiveSkipReason.notNow),
          child: Text(L.t('skipReasonNotNow')),
        ),
      ],
    ),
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
