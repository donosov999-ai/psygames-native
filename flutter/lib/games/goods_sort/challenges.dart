import 'dart:convert';

import 'package:flutter/services.dart';

import '../../shell/l10n.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_state.dart';
import 'model.dart';

const goodsClassicRoute = '/games/goods-sort';
const goodsDailyRoute = '/games/goods-sort-daily';
const goodsWorkshopRoute = '/games/goods-sort-workshop';
const goodsWorkshopId = 'goods_sort_workshop';
const goodsWorkshopLength = 12;

class GoodsChallenge {
  const GoodsChallenge(this.id, this.level, {this.day, this.skill, this.stage});

  final String id;
  final GoodsLevel level;
  final DateTime? day;
  final int? skill;
  final int? stage;

  bool get daily => day != null;

  String get title => daily
      ? goodsOrderDate(day!)
      : '${goodsSkillName(skill!)} · ${stage! + 1}';

  String get modeName => daily ? L.t('goodsDailyOrder') : L.t('goodsWorkshop');
}

String goodsOrderDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final year = date.year;
  return switch (L.ui) {
    'en' => '$month/$day/$year',
    'ja' || 'ko' || 'zh' || 'zh-Hant' => '$year-$month-$day',
    'de' || 'ru' || 'tr' || 'pl' => '$day.$month.$year',
    _ => '$day/$month/$year',
  };
}

const goodsSkillNameKeys = <String>[
  'goodsSkill0',
  'goodsSkill1',
  'goodsSkill2',
  'goodsSkill3',
];
const goodsSkillTipKeys = <String>[
  'goodsSkillTip0',
  'goodsSkillTip1',
  'goodsSkillTip2',
  'goodsSkillTip3',
];

String goodsSkillName(int skill) => L.t(goodsSkillNameKeys[skill]);
String goodsSkillTip(int skill) => L.t(goodsSkillTipKeys[skill]);

List<GoodsChallenge> goodsWorkshop() {
  final layouts = <List<List<List<int>>>>[
    [
      [
        [1, 0],
        [0, 0],
        [1, 1],
        [],
        [],
        [],
      ],
      [
        [0, 1, 2],
        [0, 0],
        [1, 1],
        [2, 2],
        [],
        [],
      ],
      [
        [2, 1, 0],
        [2, 0],
        [0, 1],
        [1, 2],
        [],
        [],
      ],
    ],
    [
      [
        [0, 0, 1],
        [0],
        [1, 1],
        [],
        [],
        [],
      ],
      [
        [0, 0, 1],
        [0, 2],
        [1, 1],
        [2, 2],
        [],
        [],
      ],
      [
        [0, 0, 2],
        [1, 2],
        [1, 1, 0],
        [2],
        [],
        [],
      ],
    ],
    [
      [
        [0, 0],
        [0, 1],
        [],
        [],
        [],
        [],
      ],
      [
        [0, 1],
        [0, 0],
        [2, 1],
        [2, 2],
        [],
        [],
      ],
      [
        [1, 0, 2],
        [0, 0],
        [2, 1],
        [2, 1],
        [3],
        [],
      ],
    ],
    [
      [
        [0, 0],
        [0],
        [],
        [],
        [],
        [],
      ],
      [
        [0, 0, 2],
        [0],
        [2, 2],
        [],
        [],
        [],
      ],
      [
        [2, 0, 0],
        [0, 2],
        [2],
        [],
        [],
        [],
      ],
    ],
  ];
  return [
    for (var skill = 0; skill < layouts.length; skill++)
      for (var stage = 0; stage < layouts[skill].length; stage++)
        GoodsChallenge(
          'workshop-${skill + 1}-${stage + 1}',
          GoodsLevel(
            level: (skill * 3) + stage + 1,
            cols: 3,
            rows: 2,
            mask: List.filled(6, true),
            slots: 6,
            types: 3,
            moveLimit: 0,
            strict: false,
            hidden: false,
            cells: layouts[skill][stage],
            caps: List.filled(6, 3),
            jokers: null,
            col: null,
            ids: null,
            queue: const [],
            back: skill >= 2
                ? [
                    if (skill == 3)
                      [1, 1, 1]
                    else if (stage == 0)
                      [1, 1]
                    else if (stage == 1)
                      [1]
                    else
                      [3, 3],
                    [],
                    [],
                    [],
                    [],
                    [],
                  ]
                : const [],
            obstacles: List.filled(6, null),
            covered: const {},
            frozenRow: null,
            frozenType: null,
            goal: Goal.fromJson(
              skill == 0
                  ? {
                      'kind': 'free',
                      'niches': [0],
                    }
                  : {'kind': 'all'},
            ),
            reference: 12,
            floorItem: 0,
          ),
          skill: skill,
          stage: stage,
        ),
  ];
}

class GoodsDailyBank {
  GoodsDailyBank.fromJson(String raw)
    : this._(jsonDecode(raw) as Map<String, dynamic>);

  GoodsDailyBank._(Map<String, dynamic> data)
    : firstDay = DateTime.parse(data['firstDay'] as String),
      original = _read(data['boards'] as List),
      additional = _read(data['rotations'] as List);

  static Future<GoodsDailyBank> load() async {
    final bytes = await rootBundle.load('assets/levels/goods_daily_v1.json');
    return GoodsDailyBank.fromJson(
      utf8.decode(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      ),
    );
  }

  static List<GoodsLevel> _read(List raw) => [
    for (final row in raw) GoodsLevel.fromJson(row as Map<String, dynamic>),
  ];

  final DateTime firstDay;
  final List<GoodsLevel> original;
  final List<GoodsLevel> additional;

  DateTime _calendarDay(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);
  int indexOf(DateTime date) =>
      _calendarDay(date).difference(_calendarDay(firstDay)).inDays;

  GoodsChallenge? on(DateTime date) {
    final index = indexOf(date);
    if (index < 0) return null;
    final day = DateTime(date.year, date.month, date.day);
    final cycle = [...original, ...additional];
    final id = index < original.length
        ? 'daily-v1-${index + 1}'
        : 'daily-${_calendarDay(day).toIso8601String().split('T').first}';
    return GoodsChallenge(id, cycle[index % cycle.length], day: day);
  }

  GoodsChallenge? onPreviousDay(DateTime today) =>
      on(DateTime(today.year, today.month, today.day - 1));
}

class GoodsChallengeProgress {
  GoodsChallengeProgress(this.state);
  final SharedState state;

  String _key(GoodsChallenge challenge) =>
      '${SharedState.prefix}goods_challenge_v1_${challenge.id}_${SharedState.sharedProgressProfile}';

  ResumeStore draft(GoodsChallenge challenge) =>
      ResumeStore(state, 'goods_${challenge.id}', 1);

  ({int? best, int? solo}) read(GoodsChallenge challenge) {
    final raw = (state.get(_key(challenge)) ?? '').split(',');
    return (
      best: int.tryParse(raw.first),
      solo: raw.length > 1 ? int.tryParse(raw[1]) : null,
    );
  }

  Future<void> win(
    GoodsChallenge challenge,
    int moves, {
    required bool assisted,
  }) {
    final prior = read(challenge);
    final best = prior.best == null || moves < prior.best!
        ? moves
        : prior.best!;
    final solo = !assisted && (prior.solo == null || moves < prior.solo!)
        ? moves
        : prior.solo;
    return state.set(_key(challenge), '$best,${solo ?? ''}');
  }
}
