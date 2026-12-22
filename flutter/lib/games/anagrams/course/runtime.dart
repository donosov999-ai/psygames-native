import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../shell/arcade_announcer.dart';
import '../../../shell/game_preset.dart';
import '../../../shell/shared_state.dart';
import '../../languages/bilingual.dart';
import '../all_words_screen.dart';
import '../crossword_screen.dart';
import '../model.dart';
import '../ring_screen.dart';
import '../screen.dart';
import '../word_lang.dart';
import 'catalog.dart';
import 'model.dart';
import 'repository.dart';

void announceAnagramCourseStart(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route != null && route.isCurrent && !GamePreset.isWarmup &&
      !GamePreset.isTransit) {
    ArcadeAnnouncerHost.of(context)?.start(route);
  }
}

class AnagramCourseContent {
  AnagramCourseContent._(this.config, this._repositories, this._catalogs)
    : repository = _repositories[config.targetLanguage]!,
      catalog = _catalogs[config.targetLanguage]!;

  final AnagramCourseConfig config;
  final Map<String, AnagramWordRepository> _repositories;
  final Map<String, AnagramCatalog> _catalogs;
  final AnagramWordRepository repository;
  final AnagramCatalog catalog;

  static final _cache = <String, AnagramCourseContent>{};

  static Future<AnagramCourseContent> load(AnagramCourseConfig config) async {
    final cached = _cache[config.progressId];
    if (cached != null) return cached;
    final repositories = <String, AnagramWordRepository>{};
    for (final language in [
      config.targetLanguage,
      ...?config.secondLanguage == null ? null : [config.secondLanguage!],
    ]) {
      repositories[language] = await AnagramWordRepository.load(
        AnagramCourseConfig(
          kind: config.kind,
          baseLanguage: config.baseLanguage,
          targetLanguage: language,
          contentVersion: config.contentVersion,
        ),
      );
    }
    final content = AnagramCourseContent._(config, repositories, {
      for (final entry in repositories.entries)
        entry.key: AnagramCatalog(entry.value),
    });
    _cache[config.progressId] = content;
    return content;
  }

  AnagramWordRepository repositoryFor(String language) =>
      _repositories[language]!;

  String _languageAt(int level) {
    final second = config.secondLanguage;
    return second == null
        ? config.targetLanguage
        : rowForPair(level, config.targetLanguage, second).last;
  }

  int? _terminal;
  bool _terminalComputed = false;

  /// Первая структурно пустая ступень основной части курса (1..25): банк
  /// языка не даёт раздачу, и более поздние ступени не должны появляться,
  /// как будто курс продолжается. `null` — вся основная часть доступна.
  /// Симуляция идёт тем же выбором, что живая раздача, и не трогает
  /// сохранённый уровень или историю игрока.
  Future<int?> terminalLevel() async {
    if (_terminalComputed) return _terminal;
    _terminalComputed = true;
    final recent = <String>[];
    for (var level = 1; level <= 25; level++) {
      final language = _languageAt(level);
      final catalog = _catalogs[language]!;
      final deal = catalog.deal(level, recentIds: recent);
      if (deal == null || !catalog.isConstructible(deal)) {
        _terminal = level;
        break;
      }
      recent.add(deal.id);
      if (recent.length > 5) recent.removeAt(0);
    }
    return _terminal;
  }

  /// true, когда [level] уже за структурным концом доступной части.
  Future<bool> isTerminal(int level) async {
    final terminal = await terminalLevel();
    return terminal != null && level >= terminal;
  }

  Future<AnagramDeal?> deal(int level) async {
    final history = CourseHistoryStore(config);
    final assigned = await history.assignedDealId(level);
    // За первой структурно пустой ступенью новых раздач нет: более поздние
    // номера не должны выглядеть продолжением курса. Уже назначенные
    // раздачи переигрываются — они относятся к доступной части.
    if (assigned == null && await isTerminal(level)) return null;
    final second = config.secondLanguage;
    final language = second == null
        ? config.targetLanguage
        : rowForPair(level, config.targetLanguage, second).last;
    final selected = assigned == null
        ? _catalogs[language]!.deal(level, recentIds: await history.recent())
        : _catalogs.values
              .map((catalog) => catalog.dealById(assigned, level))
              .whereType<AnagramDeal>()
              .firstOrNull;
    if (selected != null &&
        !_catalogs[selected.language]!.isConstructible(selected)) {
      return null;
    }
    return selected;
  }

  Future<void> record(AnagramDeal deal, int level) =>
      CourseHistoryStore(config).recordDeal(deal, level);

  Future<AnagramDeal?> replacement(int level, AnagramDeal current) async {
    final history = CourseHistoryStore(config);
    final catalog = _catalogs[current.language]!;
    final candidate = catalog.deal(
      level,
      recentIds: await history.recent(),
      excludedIds: {current.id},
    );
    if (candidate == null || !catalog.isConstructible(candidate)) return null;
    await history.assign(level, candidate.id);
    return candidate;
  }
}

class CourseHistoryStore {
  const CourseHistoryStore(this.config);

  final AnagramCourseConfig config;

  String get _key => '${SharedState.prefix}${config.progressId}_recent_deals';

  String _assignmentKey(int level) =>
      '${SharedState.prefix}${config.progressId}_deal_$level';

  Future<String?> assignedDealId(int level) async =>
      (await SharedState.open()).get(_assignmentKey(level));

  Future<List<String>> recent() async {
    final state = await SharedState.open();
    final raw = state.get(_key);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List).cast<String>();
    } on FormatException {
      return const [];
    }
  }

  Future<void> recordDeal(AnagramDeal deal, int level) async {
    await record(deal.id);
    await assign(level, deal.id);
  }

  Future<void> assign(int level, String dealId) async =>
      (await SharedState.open()).set(_assignmentKey(level), dealId);

  Future<void> record(String id) async {
    final state = await SharedState.open();
    final next = [...await recent(), id];
    await state.set(
      _key,
      jsonEncode(next.length <= 5 ? next : next.sublist(next.length - 5)),
    );
  }
}

AnagramRound anagramCourseRound(AnagramDeal deal, int trial) {
  final target = deal.targets[trial % deal.targets.length].toUpperCase();
  return AnagramRound(
    target: target,
    letters: ClassicGame.shuffleLetters(
      target,
      Random(_seed('${deal.id}:$target')),
    ),
  );
}

AnagramLevel anagramClassicLevel(AnagramDeal deal, int level) => AnagramLevel(
  length: deal.targets.first.characters.length,
  trials: deal.targets.length,
  wordSec: level <= 6 ? 0 : max(30, 90 - (level - 7) * 10),
);

int _seed(String value) =>
    value.codeUnits.fold(0, (seed, unit) => (seed * 31 + unit) & 0x7fffffff);

Widget anagramCourseGame(
  SharedState state,
  AnagramCourseConfig config,
  AnagramDeal deal, {
  required bool autoStart,
}) => switch (deal.mode) {
  AnagramMode.classic => AnagramsScreen(
    state: state, courseConfig: config, courseAutoStart: autoStart,
  ),
  AnagramMode.all => AllWordsScreen(
    state: state, courseConfig: config, courseAutoStart: autoStart,
  ),
  AnagramMode.cross => CrosswordScreen(
    state: state, courseConfig: config, courseAutoStart: autoStart,
  ),
  AnagramMode.square => RingScreen(
    state: state, courseConfig: config, courseAutoStart: autoStart,
  ),
  AnagramMode.guess => throw StateError('Guess Word is outside course deals'),
};

/// Переход курса к следующему уровню: раздача решает, какой режим дальше,
/// поэтому текущий экран заменяется тем, что владеет режимом раздачи.
/// Без раздачи — false: вызывающий экран остаётся и показывает свой empty-state.
Future<bool> continueAnagramCourse(
  BuildContext context,
  SharedState state,
  AnagramCourseConfig config,
  AnagramCourseContent content,
  int level, {
  required bool autoStart,
}) async {
  final deal = await content.deal(level);
  if (deal == null || !context.mounted) return false;
  await Navigator.of(context).pushReplacement(
    MaterialPageRoute(
      builder: (_) => anagramCourseGame(state, config, deal, autoStart: autoStart),
    ),
  );
  return true;
}
