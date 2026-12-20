import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'game_colors.dart';
import 'l10n.dart';
import 'stats_activity.dart';
import 'stats_model.dart' show formatTime;
import 'streak_calendar_model.dart';
import 'web_theme.dart';

/// Screen-local copy for presentation-only labels; existing statistics and
/// weekly goal terminology continue using the shared dictionaries.
class ProgressCopy {
  static const _values = <String, List<String>>{
    'en': [
      'Overview',
      'Activity',
      'New milestones',
      'No confirmed milestones yet',
      'Profile level',
      'All profiles',
      'Training day',
      'Time not fully recorded',
      'Training balance details',
    ],
    'ru': [
      'Обзор',
      'Активность',
      'Новые ступени',
      'Пока нет подтверждённых ступеней',
      'Уровень профиля',
      'Все профили',
      'Зачётный день',
      'Время записано не полностью',
      'Подробнее о балансе',
    ],
    'es': [
      'Resumen',
      'Actividad',
      'Nuevos hitos',
      'Aún sin hitos confirmados',
      'Nivel del perfil',
      'Todos los perfiles',
      'Día de práctica',
      'Tiempo incompleto',
      'Detalles del equilibrio',
    ],
    'de': [
      'Übersicht',
      'Aktivität',
      'Neue Meilensteine',
      'Noch keine bestätigten Meilensteine',
      'Profilstufe',
      'Alle Profile',
      'Trainingstag',
      'Zeit nicht vollständig erfasst',
      'Details zur Trainingsverteilung',
    ],
    'zh': [
      '概览',
      '活动',
      '新里程碑',
      '暂无已确认的里程碑',
      '个人等级',
      '所有档案',
      '训练日',
      '时间记录不完整',
      '训练分布详情',
    ],
    'hi': [
      'सारांश',
      'गतिविधि',
      'नई उपलब्धियाँ',
      'अभी कोई पुष्टि की गई उपलब्धि नहीं',
      'प्रोफ़ाइल स्तर',
      'सभी प्रोफ़ाइल',
      'अभ्यास का दिन',
      'समय का रिकॉर्ड अधूरा है',
      'प्रशिक्षण संतुलन का विवरण',
    ],
    'pt': [
      'Visão geral',
      'Atividade',
      'Novos marcos',
      'Ainda sem marcos confirmados',
      'Nível do perfil',
      'Todos os perfis',
      'Dia de prática',
      'Tempo registado parcialmente',
      'Detalhes do equilíbrio',
    ],
    'fr': [
      'Aperçu',
      'Activité',
      'Nouveaux paliers',
      'Aucun palier confirmé pour le moment',
      'Niveau du profil',
      'Tous les profils',
      'Jour de pratique',
      'Durée partiellement enregistrée',
      'Détails de la répartition',
    ],
    'it': [
      'Panoramica',
      'Attività',
      'Nuovi traguardi',
      'Nessun traguardo confermato',
      'Livello del profilo',
      'Tutti i profili',
      'Giorno di pratica',
      'Durata registrata in parte',
      'Dettagli del bilanciamento',
    ],
    'ja': [
      '概要',
      'アクティビティ',
      '新しい段階',
      '確認できた新しい段階はまだありません',
      'プロフィールレベル',
      'すべてのプロフィール',
      '練習日',
      '時間の記録が不完全です',
      'トレーニング配分の詳細',
    ],
    'ko': [
      '개요',
      '활동',
      '새 이정표',
      '아직 확인된 이정표가 없습니다',
      '프로필 레벨',
      '모든 프로필',
      '연습한 날',
      '시간 기록이 불완전합니다',
      '훈련 분포 상세',
    ],
    'ar': [
      'نظرة عامة',
      'النشاط',
      'محطات جديدة',
      'لا توجد محطات مؤكدة بعد',
      'مستوى الملف',
      'جميع الملفات',
      'يوم تدريب',
      'لم يُسجّل الوقت بالكامل',
      'تفاصيل توزيع التدريب',
    ],
  };

  static List<String> get _v => _values[L.locale] ?? _values['en']!;
  static String get overview => _v[0];
  static String get activity => _v[1];
  static String get milestones => _v[2];
  static String get noMilestones => _v[3];
  static String get profileLevel => _v[4];
  static String get allProfiles => _v[5];
  static String get qualified => _v[6];
  static String get incomplete => _v[7];
  static String get balanceDetails => _v[8];
}

BoxDecoration progressSurface(BuildContext context) {
  final web = WebTheme.of(context);
  return BoxDecoration(
    color: web.surface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: web.border),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: progressSurface(context),
    child: child,
  );
}

Text _heading(String text) => Text(
  text,
  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
);

/// There is deliberately no zero, graph, or expansion action before a
/// confirmed, dated advancement source is attached by the data owner.
class StatsMilestonesPending extends StatelessWidget {
  const StatsMilestonesPending({super.key});

  @override
  Widget build(BuildContext context) => _Panel(
    key: const ValueKey('stats-milestones-pending'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(ProgressCopy.milestones),
        Text(
          ProgressCopy.noMilestones,
          style: TextStyle(color: WebTheme.of(context).textSecondary),
        ),
      ],
    ),
  );
}

class StatsActivityPanel extends StatelessWidget {
  const StatsActivityPanel({
    super.key,
    required this.days,
    required this.loc,
    this.weeklyGoal,
  });

  final List<StatsActivityDay> days;
  final CalendarLocales loc;
  final Widget? weeklyGoal;

  @override
  Widget build(BuildContext context) {
    final web = WebTheme.of(context);
    final maxSeconds = days.fold(0.0, (max, day) => math.max(max, day.seconds));
    final total = days.fold(0.0, (sum, day) => sum + day.seconds);
    final incomplete = days.any((day) => day.incomplete);
    final weekday = loc.weekdays(L.locale);
    final totalText = total > 0 && total < 60
        ? formatTime(total)
        : '${(total / 60).round()} ${L.t('unitMinShort')}';

    return _Panel(
      key: const ValueKey('stats-activity'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(ProgressCopy.activity),
          Text(
            total == 0 && incomplete ? '—' : totalText,
            style: TextStyle(color: web.textSecondary),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final day in days)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final date = loc.dayMonth(
                        L.locale,
                        day.date.month,
                        day.date.day,
                      );
                      final time = day.seconds > 0
                          ? (day.seconds < 60
                                ? formatTime(day.seconds)
                                : '${(day.seconds / 60).round()} ${L.t('unitMinShort')}')
                          : day.incomplete
                          ? '—'
                          : '0 ${L.t('unitMinShort')}';
                      final labels = [
                        date,
                        time,
                        if (day.qualified) ProgressCopy.qualified,
                        if (day.incomplete) ProgressCopy.incomplete,
                      ].join(' · ');
                      return Semantics(
                        label: labels,
                        excludeSemantics: true,
                        child: Tooltip(
                          message: labels,
                          child: Column(
                            children: [
                              SizedBox(
                                height: 56,
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Container(
                                    width: 18,
                                    height: day.seconds == 0
                                        ? 1
                                        : (day.seconds / maxSeconds * 56)
                                              .clamp(2, 56)
                                              .toDouble(),
                                    decoration: BoxDecoration(
                                      color: day.seconds == 0
                                          ? web.border
                                          : CandyPalette.blue,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(3),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                weekday[day.date.weekday - 1],
                                style: const TextStyle(fontSize: 11),
                              ),
                              Icon(
                                day.qualified
                                    ? Icons.check_circle
                                    : Icons.circle_outlined,
                                key: ValueKey(
                                  'stats-activity-day-${day.key}-${day.qualified}',
                                ),
                                color: day.qualified
                                    ? CandyPalette.success
                                    : web.textSecondary,
                                size: 17,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
          if (incomplete)
            Text(
              ProgressCopy.incomplete,
              style: TextStyle(fontSize: 11, color: web.textSecondary),
            ),
          if (weeklyGoal != null)
            Material(
              type: MaterialType.transparency,
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(L.t('rhythmTitle')),
                children: [weeklyGoal!],
              ),
            ),
        ],
      ),
    );
  }
}

class StatsBalancePanel extends StatelessWidget {
  const StatsBalancePanel({
    super.key,
    required this.title,
    required this.hint,
    required this.rows,
  });
  final String title;
  final String hint;
  final List<Map<String, Object?>> rows;

  static const _byArea = {
    'attention': CandyPalette.blue,
    'memory': CandyPalette.teal,
    'logic': CandyPalette.violet,
    'intuition': CandyPalette.amber,
    'action': CandyPalette.red,
    'recovery': CandyPalette.sky,
  };

  @override
  Widget build(BuildContext context) {
    final web = WebTheme.of(context);
    final counts = [for (final row in rows) (row['sessions'] as int?) ?? 0];
    final total = counts.fold(0, (sum, count) => sum + count);
    final colors = [
      for (final row in rows) _byArea[row['area']] ?? CandyPalette.muted,
    ];
    final played =
        [
          for (var i = 0; i < rows.length; i++)
            if (counts[i] > 0) i,
        ]..sort((a, b) {
          final byCount = counts[b].compareTo(counts[a]);
          return byCount != 0 ? byCount : a.compareTo(b);
        });
    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final i in played.take(3))
          Semantics(
            label: rows[i]['a11y'] as String?,
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Icon(Icons.circle, size: 10, color: colors[i]),
                  const SizedBox(width: 6),
                  Expanded(child: Text('${rows[i]['label']}')),
                  const SizedBox(width: 4),
                  Text(
                    '${counts[i]}',
                    style: TextStyle(color: web.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        if (played.isEmpty)
          Text(
            L.t('statsEmptyHint'),
            textAlign: TextAlign.center,
            style: TextStyle(color: web.textSecondary),
          ),
      ],
    );
    final graph = ExcludeSemantics(
      child: SizedBox.square(
        dimension: 76,
        child: CustomPaint(
          painter: _RingPainter(counts, total, colors, web.border),
          child: Center(
            child: Text(
              '$total',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );
    return _Panel(
      key: const ValueKey('stats-areas'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _heading(title)),
              if (hint.isNotEmpty)
                Tooltip(
                  message: hint,
                  triggerMode: TooltipTriggerMode.tap,
                  child: SizedBox.square(
                    dimension: 48,
                    child: Icon(Icons.info_outline, color: web.textSecondary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, box) {
              final wide =
                  box.maxWidth >= 260 &&
                  MediaQuery.textScalerOf(context).scale(14) < 21;
              return wide
                  ? Row(
                      children: [
                        graph,
                        const SizedBox(width: 12),
                        Expanded(child: legend),
                      ],
                    )
                  : Column(children: [graph, legend]);
            },
          ),
          Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              key: const ValueKey('stats-balance-details'),
              tilePadding: EdgeInsets.zero,
              title: Text(ProgressCopy.balanceDetails),
              children: [
                for (var i = 0; i < rows.length; i++)
                  Padding(
                    key: ValueKey('stats-direction-${rows[i]['area']}'),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.circle, size: 10, color: colors[i]),
                            const SizedBox(width: 8),
                            Expanded(child: Text('${rows[i]['label']}')),
                            const SizedBox(width: 6),
                            Text(
                              '${counts[i]}',
                              key: ValueKey(
                                'stats-direction-count-${rows[i]['area']}',
                              ),
                              style: TextStyle(color: web.textSecondary),
                            ),
                          ],
                        ),
                        if (rows[i]['trend'] case {
                          'text': final String text,
                          'up': final bool up,
                        })
                          Text(
                            text,
                            style: TextStyle(
                              color: up
                                  ? CandyPalette.success
                                  : web.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.counts, this.total, this.colors, this.emptyColor);
  final List<int> counts;
  final int total;
  final List<Color> colors;
  final Color emptyColor;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide - 13) / 2,
    );
    if (total <= 0) {
      canvas.drawOval(
        circle,
        Paint()
          ..color = emptyColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12,
      );
      return;
    }
    var angle = -math.pi / 2;
    for (var i = 0; i < counts.length; i++) {
      final sweep = counts[i] / total * math.pi * 2;
      canvas.drawArc(
        circle,
        angle,
        sweep,
        false,
        Paint()
          ..color = colors[i]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12,
      );
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.counts != counts ||
      oldDelegate.colors != colors ||
      oldDelegate.emptyColor != emptyColor;
}
