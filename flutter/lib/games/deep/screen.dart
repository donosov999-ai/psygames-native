import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/game_clock.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_rules.dart';
import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/session_report.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/l10n.dart';
import '../../shell/game_preset.dart';
import '../../shell/level_ladder.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_map.dart';
import '../../shell/setup_scroll.dart';
import '../sudoku/family_flow.dart';
import '../sudoku/lesson.dart';
import '../fractal/rules.dart' show conflictsInChild;
import '../sudoku/leave_guard.dart' show restartGuarded;
import '../sudoku/marks.dart';
import 'levels.dart';
import 'portals.dart';
import 'tree.dart';

/// «БЕЗДНА» — фрактальная судоку с деревом до трёх слоёв, на общем каркасе.
///
/// 🔴 ЭТО МАРАФОН, А НЕ ПАРТИЯ НА ДЕСЯТЬ МИНУТ. Поэтому главное здесь не доска, а две
/// вещи: ПРОДОЛЖЕНИЕ (партия живёт неделями и обязана пережить выход) и ПОДЪЁМ НАВЕРХ
/// (провалился вниз — вернись). Обе сделаны явно.
///
/// Снимок партии пишется в ТОТ ЖЕ ключ и в том же виде, что у веб-версии
/// (`psygames_resume_sudoku_fractal_deep_<профиль>`, конверт `{v, savedAt, state}`),
/// поэтому начатое в вебе продолжается здесь и наоборот.
///
/// ⚠️ ЧЕГО НЕТ: приправы листьев (термометры и суммы) — в вебе это переключатель,
/// выключенный по умолчанию. Снимок с приправой не поднимается (`_restore`): дерево такой
/// партии здесь собралось бы другим. Карандаш есть — в формате веба (`marks`).
class DeepScreen extends StatefulWidget {
  const DeepScreen({super.key, required this.state, this.showLevelSetup = false});

  final SharedState state;
  final bool showLevelSetup;

  @override
  State<DeepScreen> createState() => _DeepScreenState();
}

/// Пресеты веб-версии: глубина, сколько клеток кормится снизу, доля для порога.
/// `title` — ключ словаря: имена пресетов те же, что у веба (`deepPreset_*`).
const _presets = <String, ({int depth, int? feedCount, double unlockShare, String title})>{
  'scout': (depth: 2, feedCount: 9, unlockShare: 0.24, title: 'deepPreset_scout'),
  'trek': (depth: 3, feedCount: 12, unlockShare: 0.24, title: 'deepPreset_trek'),
  'abyss': (depth: 3, feedCount: null, unlockShare: 0.24, title: 'deepPreset_abyss'),
};

/// Имена объёма и ступени — ключи веб-словаря (`LanguageContext.tsx`: deepPreset_*, имена
/// ступеней DEEP_BANDS из `fractal-deep.ts`). Списком — чтобы `tools/embed-l10n.mjs` их собрал.
const deepPresetKeys = <String>[
  'deepPreset_scout', 'deepPreset_trek', 'deepPreset_abyss',
  'deepPresetDesc_scout', 'deepPresetDesc_trek', 'deepPresetDesc_abyss',
];
/// Справка «?» — ключ веба (`frontend/src/constants/helpMap.ts`, `/games/sudoku-fractal-deep`
/// → introKey). Списком — чтобы `tools/embed-l10n.mjs` его собрал.
const deepRuleKeys = <String>['sudokuFractalDeepIntroDesc'];
const deepBandKeys = <String>[
  'sudokuTierBeginner', 'sudokuTierEasy', 'sudokuTierMedium',
  'sudokuTierHard', 'sudokuTierExpert', 'sudokuTierExtreme',
];

class _DeepScreenState extends State<DeepScreen> {
  static const resumeVersion = 1;
  static const gameId = 'sudoku_fractal_deep';

  DeepBank? _bank;
  final Map<String, DeepNode> _cache = {};
  /// План порталов по пути родителя предпоследнего слоя — считается один раз на партию.
  final Map<String, List<DeepPortal>> _portals = {};

  /// Ошибки партии — только доказуемые, как у веба: цифра уже стоит в строке/столбце/блоке
  /// или расходится с рукой в клетке-партнёре портала. Пишутся в снимок и в отчёт.
  int _errors = 0;

  /// Карандаш — как у веба (сверка, строка 17): пометки-битмаски по тронутым узлам
  /// (бит n−1 = цифра n), в снимке полем `marks` той же формы, что `grids`. В ленту отмены
  /// пометки не идут — лента веба хранит только цифры.
  final Map<String, List<List<int>>> _marks = {};
  bool _pencil = false;
  late final _answerFeedback = AnswerFeedback(widget.state);

  String _preset = 'scout';
  int _band = 0;

  /*
   * 🔴 ЛЕСТНИЦА «БЕЗДНЫ» (решение Дениса 12.11: «сложность + бесконечные ступени», задача c345a8f1).
   * Партия по уровню берёт объём, ступень досок, порталы и долю закрытия из `deepLevel` (levels.dart);
   * свободная — как прежде, руками. Уровень партии пишется в снимок полем `level` (веб его не знает
   * и переносит как есть): без него дерево ступеней 9+ после возврата собралось бы другим.
   */
  late final LevelLadder _ladder = LevelLadder(gameId: gameId, store: SharedLevelStore(widget.state));

  /// Ступень лестницы, на которой идёт партия; `null` — свободная партия.
  int? _level;
  String _seed = '';
  String _path = '';
  final DeepPlayed _grids = {};
  final List<({String path, int r, int c, int prev})> _past = [];
  final List<({String path, int r, int c, int prev})> _future = [];
  Map<String, Object?> _otherFields = {};   // поля снимка, которых мы не трогаем

  ({int r, int c})? _selected;
  bool _won = false;
  bool _settled = true;
  bool _counted = false;
  int? _wonScore;
  late final bool _owned;
  int? _replayLevel;
  String? _saveSlot;
  bool _homeRanked = true;
  String _homePreset = 'scout';
  int _homeBand = 0;
  bool get _home => widget.showLevelSetup &&
      showSudokuFamilyHome(_bank != null && _seed.isEmpty);

  /// Когда началась партия в ЭТОМ заходе. ⚠️ Продолжение партии из снимка считает
  /// время с открытия экрана: снимок веба длительности не хранит, и выдумывать её
  /// нельзя — отчёт честно покажет время последнего захода.
  /// Начало партии по ИГРОВЫМ часам (мс) — гейт game_clock_discipline_test (#74).
  int _startedAt = gameNow();

  /// Отчёт уходит ОДИН раз на победу: сборка корня — событие, а не состояние.
  bool _reported = false;
  String? _failure;

  DeepCfg get _cfg => _configFor(_preset, _band, _level);

  static DeepCfg _configFor(String preset, int band, int? level) {
    final p = _presets[preset]!;
    final lvl = level == null ? null : deepLevel(level);
    return DeepCfg(
      depth: p.depth,
      rating: deepBands[band.clamp(0, deepBands.length - 1)],
      feedCount: p.feedCount,
      unlockShare: lvl?.unlockShare ?? p.unlockShare,
      portalPairs: lvl?.portalPairs ?? 2,
    );
  }

  /// Объём и ступень досок — из ступени лестницы.
  void _applyLevel(int level) {
    final d = deepLevel(level);
    _level = level;
    _preset = d.preset;
    _band = d.band;
  }

  String get _resumeKey =>
      '${SharedState.prefix}resume_${gameId}_${SharedState.progressProfile(widget.state.activeProfile)}';

  late final SessionLaunch _sessionLaunch;

  @override
  void initState() {
    super.initState();
    _owned = isSudokuFamilyOwned;
    _sessionLaunch = SessionLaunch.capture();
    _boot();
  }

  @override
  void dispose() {
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    final bank = await DeepBank.load();
    await _ladder.load();
    if (!mounted) return;
    if (_ladder.isReplay) _replayLevel = _ladder.level;
    final saved = _readSnapshot(_resumeKey);
    setState(() {
      _bank = bank;
      if (saved != null && saved['level'] == null) {
        _homeRanked = false;
        _homePreset = saved['preset'] as String;
        _homeBand = ((saved['band'] as num?)?.toInt() ?? 0).clamp(0, deepBands.length - 1);
      }
    });
    if (_home) return;
    if (!_owned && _replayLevel == null && _restore()) return;
    if (_owned || widget.showLevelSetup || GamePreset.autostart) {
      _applyLevel(_ladder.level);
      _restoreChoiceOrDeal();
    } else {
      _firstEntry();
    }
  }

  Map<String, Object?>? _readSnapshot(String slot) {
    try {
      final raw = widget.state.get(slot);
      if (raw == null) return null;
      final envelope = (jsonDecode(raw) as Map).cast<String, Object?>();
      if (envelope['v'] != resumeVersion) return null;
      final saved = (envelope['state'] as Map).cast<String, Object?>();
      if (!_presets.containsKey(saved['preset']) ||
          saved['spice'] == true ||
          saved['seed'] is! String || (saved['seed'] as String).isEmpty) {
        return null;
      }
      return saved;
    } catch (_) {
      return null;
    }
  }

  String _selectedSaveSlot(int? level, String preset, int band) => level == null
      ? '${SharedState.prefix}resume_${gameId}_free_${preset}_${band}_${SharedState.progressProfile(widget.state.activeProfile)}'
      : '${SharedState.prefix}resume_${gameId}_ranked_${SharedState.progressProfile(widget.state.activeProfile)}';

  static bool _matchesChoice(Map<String, Object?> saved, int? level, String preset, int band) =>
      level == null
          ? saved['level'] == null && saved['preset'] == preset && (saved['band'] ?? 0) == band
          : saved['level'] == level;

  void _startHome() {
    if (_seed.isNotEmpty) return;
    if (_homeRanked) {
      _applyLevel(_ladder.level);
      _replayLevel = _ladder.isReplay ? _ladder.level : null;
    } else {
      _level = null;
      _preset = _homePreset;
      _band = _homeBand;
      _replayLevel = null;
    }
    _restoreChoiceOrDeal();
  }

  void _restoreChoiceOrDeal() {
    if (!_owned && _replayLevel == null) {
      final primary = _readSnapshot(_resumeKey);
      if (primary != null && _matchesChoice(primary, _level, _preset, _band) && _restore()) return;
      final selectedSlot = _selectedSaveSlot(_level, _preset, _band);
      final selected = _readSnapshot(selectedSlot);
      if (selected != null && _matchesChoice(selected, _level, _preset, _band) && _restore(slot: selectedSlot)) return;
      _saveSlot = widget.state.get(_resumeKey) != null || selected != null
          ? selectedSlot : _resumeKey;
    }
    _newGame();
  }

  /// 🔴 ПЕРВЫЙ ВХОД — СНАЧАЛА «КАК ИГРАТЬ», ПОТОМ ДОСКА (сверка 138f7818, строка 393).
  ///
  /// Веб без снимка открывает экран настройки: описание, карточка `deepHowTo`, объём и
  /// ступень, «Начать». Натив раздавал «Разведку» первой ступени молча — правило
  /// «проваливайся в пунктирные клетки» с доски не угадывается, а «Поход» и «Бездна»
  /// оставались за кнопкой «Новая партия». Теперь то же окно, что у «Новой партии»:
  /// «Начать» — партия по выбору; «Отмена» — уйти, как «назад» с экрана настройки веба.
  Future<void> _firstEntry() async {
    final ok = await _chooseAndStart();
    if (ok || !mounted) return;
    final left = await Navigator.of(context).maybePop();
    // Уйти некуда (экран открыт корнем) — пустое поле хуже партии по умолчанию.
    if (!left && mounted && _seed.isEmpty) _newGame();
  }

  /// Поднять незаконченную партию — ту же, что писала веб-версия.
  bool _restore({String? slot}) {
    try {
      final key = slot ?? _resumeKey;
      final s = _readSnapshot(key);
      if (s == null) return false;
      final preset = s['preset'] as String?;
      if (preset == null || !_presets.containsKey(preset)) return false;
      // 🔴 Приправа листьев (термометры и суммы) у натива не перенесена: дерево такой
      // партии здесь собралось бы другим, и рука встала бы не на те клетки (сверка,
      // строка 33). Честнее начать заново, чем продолжить чужую доску.
      if (s['spice'] == true) return false;

      setState(() {
        _saveSlot = key;
        _settled = true;
        _counted = false;
        _wonScore = null;
        _preset = preset;
        _band = (s['band'] as num?)?.toInt() ?? 0;
        _level = (s['level'] as num?)?.toInt();
        _seed = s['seed'] as String? ?? '';
        _path = s['path'] as String? ?? '';
        _grids.clear();
        final grids = (s['grids'] as Map?)?.cast<String, Object?>() ?? {};
        for (final e in grids.entries) {
          _grids[e.key] = [
            for (final row in (e.value as List)) [for (final v in row as List) (v as num).toInt()],
          ];
        }
        _past.clear();
        _future.clear();
        final hist = (s['history'] as Map?)?.cast<String, Object?>();
        for (final m in (hist?['past'] as List? ?? [])) {
          final mm = (m as Map).cast<String, Object?>();
          _past.add((
            path: mm['path'] as String,
            r: (mm['r'] as num).toInt(),
            c: (mm['c'] as num).toInt(),
            prev: (mm['prev'] as num).toInt(),
          ));
        }
        _errors = (s['errors'] as num?)?.toInt() ?? 0;
        _marks.clear();
        final marks = (s['marks'] as Map?)?.cast<String, Object?>() ?? {};
        for (final e in marks.entries) {
          final rows = e.value;
          if (rows is! List || rows.length != deepN) continue;   // битое — без пометок, партия цела
          _marks[e.key] = [
            for (final row in rows)
              [for (var c = 0; c < deepN; c++) row is List && c < row.length && row[c] is num ? (row[c] as num).toInt() : 0],
          ];
        }
        // Поля, которых мы не умеем (время, приправа), переносим как есть.
        _otherFields = {
          for (final e in s.entries)
            if (!const {'preset', 'band', 'level', 'seed', 'path', 'grids', 'history', 'errors', 'marks'}.contains(e.key))
              e.key: e.value,
        };
        _cache.clear();
        _portals.clear();
        _won = false;
        _reported = false;
        _startedAt = gameNow();
      });
      if (_level != null) {
        _ladder.restoreAttemptLevel(_level!);
        _replayLevel = _ladder.isReplay ? _level : null;
      }
      if (s['lessonUsed'] == true) LessonUsed.mark();
      return _seed.isNotEmpty;
    } catch (_) {
      return false;   // снимок битый — начинаем заново, а не падаем
    }
  }

  void _save() {
    if (_owned || _replayLevel != null) return;
    final slot = _saveSlot ?? _resumeKey;
    if (_won) {
      unawaited(widget.state.remove(slot));
      return;
    }
    final state = <String, Object?>{
      ..._otherFields,
      'preset': _preset,
      'band': _band,
      'level': ?_level,
      'rating': _cfg.rating,
      'seed': _seed,
      'path': _path,
      'grids': _grids,
      'errors': _errors,
      'marks': _marks,
      if (LessonUsed.inRound) 'lessonUsed': true,
      // ⚠️ Лента ходов пишется в том же виде, что у веб-версии (`MoveStackData`),
      // иначе после возврата в веб отмена потеряла бы историю.
      'history': {
        'past': [for (final m in _past) {'path': m.path, 'r': m.r, 'c': m.c, 'prev': m.prev}],
        'future': [for (final m in _future) {'path': m.path, 'r': m.r, 'c': m.c, 'prev': m.prev}],
      },
    };
    widget.state.set(slot, jsonEncode({
      'v': resumeVersion,
      'savedAt': DateTime.now().millisecondsSinceEpoch, // wall-clock: отметка сохранения
      'state': state,
    }));
  }

  /// 🔴 ВЫБОР ОБЪЁМА И СТУПЕНИ — как экран настройки веба (сверка 138f7818: в нативе `_preset`
  /// всегда был 'scout', `_band` — 0, «Экспедиция» и «Бездна» были недостижимы). Окно же —
  /// и подтверждение: партия здесь идёт неделями, а «Новая партия» одним касанием затирала
  /// снимок. «Отмена» оставляет текущую партию как есть.
  ///
  /// Возвращает, началась ли новая партия: на первом входе «Отмена» решает вызывающий.
  Future<bool> _chooseAndStart() async {
    var preset = _preset;
    var band = _band;
    // По уровню — по умолчанию у новой игры и у партии лестницы; свободная остаётся свободной.
    var byLevel = _level != null || _seed.isEmpty;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          key: const Key('deep-new'),
          title: Text(L.t('deepTitle')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // Карточка «как играть» — та же, что на экране настройки веба.
              Text(L.t('deepHowTo'), key: const Key('deep-howto'), style: const TextStyle(fontSize: 15, height: 1.35)),
              const Divider(),
              Wrap(spacing: 6, runSpacing: 6, children: [
                ChoiceChip(
                  key: const Key('deep-mode-levels'),
                  label: Text(L.t('sudokuModeLevels')),
                  selected: byLevel,
                  onSelected: (_) => setLocal(() => byLevel = true),
                ),
                ChoiceChip(
                  key: const Key('deep-mode-free'),
                  label: Text(L.t('sudokuModeFree')),
                  selected: !byLevel,
                  onSelected: (_) => setLocal(() => byLevel = false),
                ),
              ]),
              if (byLevel) ...[
                const SizedBox(height: 8),
                Text(
                  '${L.t('level')} ${_ladder.level} · ${L.t('deepPreset_${deepLevel(_ladder.level).preset}')} · '
                  '${L.t(deepBandKeys[deepLevel(_ladder.level).band])}',
                  key: const Key('deep-level-info'),
                ),
              ],
              if (!byLevel) ...[
              RadioGroup<String>(
                groupValue: preset,
                onChanged: (v) => setLocal(() => preset = v ?? preset),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  for (final k in _presets.keys)
                    RadioListTile<String>(
                      key: Key('deep-preset-$k'),
                      value: k,
                      title: Text(L.t('deepPreset_$k')),
                      subtitle: Text(L.t('deepPresetDesc_$k')),
                    ),
                ]),
              ),
              const Divider(),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (var i = 0; i < deepBands.length; i++)
                  ChoiceChip(
                    key: Key('deep-band-$i'),
                    label: Text(L.t(deepBandKeys[i])),
                    selected: band == i,
                    onSelected: (_) => setLocal(() => band = i),
                  ),
              ]),
              ],
            ]),
          ),
          actions: [
            TextButton(key: const Key('deep-cancel'), onPressed: () => Navigator.pop(ctx, false), child: Text(L.t('btn_cancel'))),
            FilledButton(key: const Key('deep-start'), onPressed: () => Navigator.pop(ctx, true), child: Text(L.t('start'))),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return false;
    setState(() {
      if (byLevel) {
        _applyLevel(_ladder.level);
        _replayLevel = _ladder.isReplay ? _ladder.level : null;
      } else {
        _level = null;
        _replayLevel = null;
        _preset = preset;
        _band = band;
      }
    });
    if (widget.showLevelSetup && _replayLevel == null) {
      final primary = _readSnapshot(_resumeKey);
      final preservePrimary = widget.state.get(_resumeKey) != null &&
          (primary == null || !_matchesChoice(primary, _level, _preset, _band));
      _saveSlot = preservePrimary
          ? _selectedSaveSlot(_level, _preset, _band) : _resumeKey;
    }
    _newGame();
    return true;
  }

  /// Ступень с карты уровней или пункта «проще / сложнее» каркаса: «Заново?» при начатой партии,
  /// затем раздача на выбранной ступени (переигровка ниже достигнутой уровень не опускает).
  Future<void> _playLevel(int level) => restartGuarded(
        context,
        live: _past.isNotEmpty && !_won,
        deal: () => unawaited(() async {
          _ladder.selectForSetup(level);
          _replayLevel = _ladder.isReplay ? _ladder.level : null;
          if (!mounted) return;
          _applyLevel(_ladder.level);
          _restoreChoiceOrDeal();
        }()),
      );

  void _newGame() {
    final rnd = Random();
    LessonUsed.reset();
    setState(() {
      _settled = true;
      _counted = false;
      _wonScore = null;
      _seed = 'бездна-${DateTime.now().millisecondsSinceEpoch}-${rnd.nextInt(9999)}'; // wall-clock: зерно раздачи
      _path = '';
      _grids.clear();
      _past.clear();
      _future.clear();
      _cache.clear();
      _portals.clear();
      _errors = 0;
      _marks.clear();
      _pencil = false;
      // Новая партия не наследует пометки и время старой (сверка, строка 7).
      _otherFields = {};
      _selected = null;
      _won = false;
      _reported = false;
      _startedAt = gameNow();
      _failure = null;
    });
    _save();
  }

  /// Узел — через кэш и цепочку кормящих цифр. Листу применяется его сторона портала, как
  /// `nodeAt` веба: подсказка снята, дырок на одну больше, порог пересчитан — вся остальная
  /// арифметика дерева видит уже снятую доску.
  DeepNode _nodeAt(String path) =>
      _loadNode(path, _bank!, _seed, _cfg, _cache, _portals);

  static DeepNode _loadNode(
    String path,
    DeepBank bank,
    String seed,
    DeepCfg cfg,
    Map<String, DeepNode> cache,
    Map<String, List<DeepPortal>> portals,
  ) {
    final hit = cache[path];
    if (hit != null) return hit;
    final par = parentOf(path);
    final parentNode = par == null ? null : _loadNode(par.parent, bank, seed, cfg, cache, portals);
    final digit = par == null ? 0 : parentNode!.solution[par.cell[0]][par.cell[1]];
    var node = materializeNode(bank, seed, path, cfg, digit);
    if (par != null && depthOf(path) == cfg.depth - 1) {
      final plan = portals.putIfAbsent(
        par.parent,
        () => deepPortalsFor(bank, seed, par.parent, cfg, parentNode!.solution),
      );
      final side = portalOfLeaf(plan, path);
      if (side != null) node = withPortalSide(node, side, cfg);
    }
    return cache[path] = node;
  }

  List<List<int>> _gridFor(String path) =>
      _grids.putIfAbsent(path, () => [for (var r = 0; r < deepN; r++) List<int>.filled(deepN, 0)]);

  bool _isFeed(DeepNode node, int r, int c) => node.feedCells.any((f) => f[0] == r && f[1] == c);

  void _tap(int r, int c) {
    if (_won) return;
    final node = _nodeAt(_path);
    // Тычок в кормимую клетку — это ВХОД ВНИЗ, а не выбор: там живёт целая судоку.
    if (_isFeed(node, r, c)) {
      setState(() {
        _path = childPath(_path, r, c);
        _selected = null;
      });
      _save();
      return;
    }
    if (node.puzzle[r][c] != 0) return;   // подсказку задания не трогают
    setState(() => _selected = (r: r, c: c));
  }

  /// Подъём на слой выше — та самая дверь, без которой марафон превращается в ловушку.
  void _up() {
    final p = parentOf(_path);
    if (p == null) return;
    setState(() {
      _path = p.parent;
      _selected = null;
    });
    _save();
  }

  void _place(int v) {
    final sel = _selected;
    if (sel == null || _won) return;
    final node = _nodeAt(_path);
    if (node.puzzle[sel.r][sel.c] != 0 || _isFeed(node, sel.r, sel.c)) return;
    final grid = _gridFor(_path);
    if (_pencil) {
      // Карандаш по клетке, где уже стоит рука, не работает — как у веба.
      if (grid[sel.r][sel.c] != 0) return;
      setState(() {
        final m = _marks.putIfAbsent(_path, () => emptyPencilMarks(deepN));
        m[sel.r][sel.c] = pencilInput(m[sel.r][sel.c], v);
      });
      _save();
      return;
    }
    final prev = grid[sel.r][sel.c];
    if (prev == v) return;
    final wrong = v != 0 && _provablyWrong(node, sel.r, sel.c, v);
    final right = v != 0 && node.solution[sel.r][sel.c] == v;
    if (wrong || right) {
      unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    }
    if (wrong) {
      _errors++;
    }
    setState(() {
      grid[sel.r][sel.c] = v;
      // Рука закрыла клетку — карандашные следы под ней больше не о чём (как у веба).
      if (v != 0) _marks[_path]?[sel.r][sel.c] = 0;
      _past.add((path: _path, r: sel.r, c: sel.c, prev: prev));
      _future.clear();
      _won = deepRootComplete(_nodeAt, _grids);
    });
    _save();
    if (_won) _reportWin();
  }

  void _erase() => _place(0);

  /// Ошибка — только доказуемая (`placeDigit` веба): цифра уже видна в строке, столбце или
  /// блоке, либо клетка — портал, а в клетке-партнёре соседнего листа рука стоит другая.
  /// Строка под доской — как у веба: на клетке-портале — где её партнёр; иначе — что делать
  /// на этом слое (кормимые клетки — проваливайся; дно — решай до порога).
  String _hintFor(DeepNode node) {
    final sel = _selected, pt = node.portal;
    if (sel != null && pt != null && pt.cell[0] == sel.r && pt.cell[1] == sel.c) {
      return L.f('deepPortalHint', {'cell': '(${pt.partnerCell[0] + 1}·${pt.partnerCell[1] + 1})'});
    }
    return node.feedCells.isNotEmpty ? L.t('deepDiveHint') : L.t('deepLeafHint');
  }

  bool _provablyWrong(DeepNode node, int r, int c, int v) {
    final visible = [
      for (var rr = 0; rr < deepN; rr++)
        [for (var cc = 0; cc < deepN; cc++) deepValueAt(_nodeAt, _grids, _path, rr, cc)],
    ];
    final pt = node.portal;
    final partner = pt == null ? 0 : (_grids[pt.partnerPath]?[pt.partnerCell[0]][pt.partnerCell[1]] ?? 0);
    final portalClash = pt != null && pt.cell[0] == r && pt.cell[1] == c && partner != 0 && partner != v;
    return conflictsInChild(visible, r, c, v) || portalClash;
  }

  /// 🔴 ОТЧЁТ ПАРТИИ «БЕЗДНЫ» — задача 24cecc5c. Первая редакция экрана при сборке
  /// корня только ставила `_won`: партия не уходила в psygames_sessions, в статистике
  /// её не было, шаг зарядки на ней не засчитывался.
  ///
  /// Форма — ТА ЖЕ, что пишет веб (app/games/sudoku-fractal-deep.tsx, `finish(true)`):
  /// game_type `sudoku_fractal_deep`, режим `deep`, трудность — пресет, очки
  /// `решённые узлы × 120 − ошибки × 20 + 2000`. Ошибок нативный экран не считает
  /// (ход сверяется не с разгадкой, а с правилами сетки) — отдаём 0, а не выдуманное.
  void _reportWin() {
    if (_reported) return;
    _reported = true;
    final solved = _grids.keys.where((p) => p != '' && deepNodeDone(_nodeAt, _grids, p)).length;
    final lesson = LessonUsed.inRound;
    final score = lesson ? 0 : max(0, solved * 120 - _errors * 20) + 2000;
    _wonScore = score;
    unawaited(SessionReport.send(
      launch: _sessionLaunch,
      gameType: gameId,
      score: score,
      timeSeconds: (gameNow() - _startedAt) ~/ 1000,
      difficulty: _preset,
      mode: 'deep',
      errors: _errors,
      details: {
        'preset': _preset,
        'level': ?_level,
        'depth': _cfg.depth,
        'solved_nodes': solved,
        'touched': _grids.length,
        if (lesson) 'lesson': true,
      },
    ));
    // Партия по уровню — победа на лестнице «Бездны» (звёзды по ошибкам, исход ступени-переходу шлёт
    // сама лестница). Свободная — только исход: босс «Судоку» на «Бездне» стоит (уровни 128, 176),
    // итог ступени-переходу — отсюда (level_transition.dart).
    if (_level != null) {
      final seed = _seed;
      _settled = false;
      unawaited(_ladder.win(report: false, errors: _errors).then((counted) {
        if (mounted && seed == _seed && _won) {
          setState(() {
            _counted = counted;
            _settled = true;
          });
        }
      }));
    } else {
      LevelLadder.reportOutcome(
        true, lesson: lesson, stars: LevelLadder.starsForErrors(_errors), gameId: 'deep',
      );
    }
  }

  void _nextRound() {
    final level = _level;
    if (level != null && _counted) {
      _replayLevel = null;
      _applyLevel(_ladder.level);
      _restoreChoiceOrDeal();
      return;
    }
    if (_replayLevel case final replay?) _ladder.selectForSetup(replay);
    _newGame();
  }

  void _undo() {
    if (_past.isEmpty || _won) return;
    setState(() {
      final m = _past.removeLast();
      _gridFor(m.path)[m.r][m.c] = m.prev;
      _future.add(m);
      _won = deepRootComplete(_nodeAt, _grids);
    });
    _save();
  }

  /// 🔴 РАЗБОР «БЕЗДНЫ» — ПО ТОЙ СЕТКЕ, ГДЕ ЧЕЛОВЕК СЕЙЧАС (`_path`).
  ///
  /// У бездны сеток не девять, а дерево: разбирать не ту, в которую человек
  /// спустился, значит объяснять доску, которой он не видит.
  String _teach(String key, Map<String, String> args) {
    var out = switch (key) {
      'teachSudokuNaked' => L.t('teachSudokuNaked'),
      'teachSudokuHiddenRow' => L.t('teachSudokuHiddenRow'),
      'teachSudokuHiddenCol' => L.t('teachSudokuHiddenCol'),
      'teachSudokuHiddenBox' => L.t('teachSudokuHiddenBox'),
      _ => L.t('teachSudokuPlain'),
    };
    for (final e in args.entries) {
      out = out.replaceAll('{${e.key}}', e.value);
    }
    return out;
  }

  /// Заголовок один на экран и на разбор: вторая строка — второй долг подписей.
  String get _title => L.t('deepPreset_abyss');

  List<LessonStep> _lessonSteps() {
    if (_bank == null || _seed.isEmpty) return const [];
    final node = _nodeAt(_path);
    // Доска шага складывается из введённого И ПОДАННОГО СВЕРХУ: у бездны часть
    // цифр приходит из родительской сетки, и разбор обязан считать их занятыми.
    final grid = [
      for (var r = 0; r < deepN; r += 1)
        [for (var c = 0; c < deepN; c += 1) deepValueAt(_nodeAt, _grids, _path, r, c)],
    ];
    return sudokuLessonSteps(
      say: _teach, grid: grid, solution: node.solution, n: deepN, br: 3, bc: 3,
    );
  }

  Future<void> _openLesson() async {
    final steps = _lessonSteps();
    if (steps.isEmpty) return;
    final node = _nodeAt(_path);
    LessonUsed.mark();
    _save();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: _title,
        steps: steps,
        board: (context, side, shown) {
          final m = steps[shown.clamp(0, steps.length - 1)].payload as SudokuMove;
          final cell = side / deepN;
          return Column(
            children: [
              for (var r = 0; r < deepN; r += 1)
                SizedBox(
                  height: cell,
                  child: Row(
                    children: [
                      for (var c = 0; c < deepN; c += 1)
                        _Cell(
                          size: cell,
                          row: r,
                          col: c,
                          value: m.grid[r][c],
                          given: node.puzzle[r][c] != 0,
                          feed: _isFeed(node, r, c),
                          portal: false,   // разбор приёма — доска шага, без порталов
                          marks: 0,
                          selected: m.r == r && m.c == c,
                          onTap: (_, _) {},
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ));
  }

  static final _coordPath = RegExp(r'^[0-8],[0-8](/[0-8],[0-8])*$');

  static DeepPlayed _displayGrids(Object? raw, int depth) => {
    if (raw is Map)
      for (final entry in raw.entries)
        if (entry.key case final String path
            when (path.isEmpty || _coordPath.hasMatch(path)) && depthOf(path) < depth)
          if (entry.value case final List rows
              when rows.length == deepN &&
                  rows.every((r) => r is List && r.length == deepN))
            path: [
              for (final row in rows)
                [for (final value in row as List) value is num ? value.toInt() : 0],
            ],
  };

  Widget _setupField() {
    final level = _homeRanked ? _ladder.level : null;
    final step = level == null ? null : deepLevel(level);
    final preset = step?.preset ?? _homePreset;
    final band = step?.band ?? _homeBand;
    if (!_homeRanked || !_ladder.isReplay) {
      for (final slot in [_resumeKey, _selectedSaveSlot(level, preset, band)]) {
        final saved = _readSnapshot(slot);
        if (saved == null || !_matchesChoice(saved, level, preset, band)) continue;
        final storedBand = saved['band'];
        final cfg = _configFor(
          saved['preset'] as String,
          storedBand is num ? storedBand.toInt() : 0,
          level,
        );
        final path = saved['path'] ?? '';
        if (path is! String || (path.isNotEmpty && !_coordPath.hasMatch(path)) ||
            depthOf(path) >= cfg.depth) {
          continue;
        }
        return _setupPosition(
          seed: saved['seed'] as String,
          cfg: cfg,
          path: path,
          grids: _displayGrids(saved['grids'], cfg.depth),
          marks: _displayGrids(saved['marks'], cfg.depth)[path],
          saved: true,
        );
      }
    }
    return _setupPosition(
      seed: 'deep-setup-$preset-$band-$level',
      cfg: _configFor(preset, band, level),
      path: '',
      grids: const {},
    );
  }

  Widget _setupPosition({
    required String seed,
    required DeepCfg cfg,
    required String path,
    required DeepPlayed grids,
    List<List<int>>? marks,
    bool saved = false,
  }) {
    final cache = <String, DeepNode>{};
    final portals = <String, List<DeepPortal>>{};
    DeepNode nodeAt(String p) => _loadNode(p, _bank!, seed, cfg, cache, portals);
    final node = nodeAt(path);
    return LayoutBuilder(
      key: Key(saved ? 'deep-setup-resume' : 'deep-setup-sample'),
      builder: (_, box) {
        final side = (box.biggest.shortestSide - 16).clamp(0.0, 224.0);
        return _fieldBoard(
          node: node,
          side: side,
          value: (r, c) => deepValueAt(nodeAt, grids, path, r, c),
          marks: marks,
        );
      },
    );
  }

  Widget _fieldBoard({
    required DeepNode node,
    required double side,
    required int Function(int, int) value,
    List<List<int>>? marks,
    ({int r, int c})? selected,
    void Function(int, int)? onTap,
  }) {
    final cell = side / deepN;
    final portal = node.portal;
    return Center(
      child: SizedBox.square(
        dimension: side,
        child: Column(
          children: [
            for (var r = 0; r < deepN; r++)
              SizedBox(
                height: cell,
                child: Row(
                  children: [
                    for (var c = 0; c < deepN; c++)
                      _Cell(
                        size: cell,
                        row: r,
                        col: c,
                        value: value(r, c),
                        given: node.puzzle[r][c] != 0,
                        feed: _isFeed(node, r, c),
                        portal: portal != null && portal.cell[0] == r && portal.cell[1] == c,
                        marks: marks?[r][c] ?? 0,
                        selected: selected?.r == r && selected?.c == c,
                        onTap: onTap,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_home) {
      final chosen = deepLevel(_ladder.level);
      return SudokuFamilyHome(
        title: _title,
        startKey: const Key('deep-start'),
        lead: GameSetupLead(
          slug: 'fractal-sudoku',
          icon: Icons.layers_outlined,
          preview: _setupField(),
          previewHeight: 224,
          trail: _homeRanked
              ? LadderSetupTrail(
                  ladder: _ladder,
                  current: _ladder.level,
                  onPick: (level) => setState(() => _ladder.selectForSetup(level)),
                )
              : null,
        ),
        controls: [
          SetupChoice<bool>(
            label: L.t('mode'),
            options: [
              (true, L.t('sudokuModeLevels'), 'deep-mode-levels'),
              (false, L.t('sudokuModeFree'), 'deep-mode-free'),
            ],
            value: _homeRanked,
            onPick: (ranked) => setState(() => _homeRanked = ranked),
          ),
          const SizedBox(height: 12),
          if (_homeRanked)
            Text(
              '${L.t('level')} ${_ladder.level} · ${L.t('deepPreset_${chosen.preset}')} · '
              '${L.t(deepBandKeys[chosen.band])}',
              key: const Key('deep-level-info'),
              textAlign: TextAlign.center,
            )
          else ...[
            RadioGroup<String>(
              groupValue: _homePreset,
              onChanged: (preset) {
                if (preset != null) setState(() => _homePreset = preset);
              },
              child: Column(children: [
                for (final preset in _presets.keys)
                  RadioListTile<String>(
                    key: Key('deep-preset-$preset'),
                    value: preset,
                    title: Text(L.t('deepPreset_$preset')),
                    subtitle: Text(L.t('deepPresetDesc_$preset')),
                  ),
              ]),
            ),
            SetupChoice<int>(
              label: L.t('difficultyLabel'),
              options: [
                for (var i = 0; i < deepBands.length; i++)
                  (i, L.t(deepBandKeys[i]), 'deep-band-$i'),
              ],
              value: _homeBand,
              onPick: (band) => setState(() => _homeBand = band),
            ),
          ],
          const SizedBox(height: 12),
          Text(L.t('deepHowTo'), key: const Key('deep-howto'), textAlign: TextAlign.center),
        ],
        onStart: _startHome,
      );
    }
    final bank = _bank;
    final ready = bank != null && _seed.isNotEmpty;
    final node = ready ? _nodeAt(_path) : null;
    final progress = ready ? deepNodeProgress(_nodeAt, _grids, _path) : 0;

    return GameShell(
      title: _title,
      // Карта уровней и «проще / сложнее» каркаса — у партии по уровню; свободная — без лестницы.
      levelMap: _level != null,
      playLevel: _level == null ? null : _playLevel,
      onLesson: _lessonSteps().isEmpty ? null : _openLesson,
      // По адресу каркас правила не найдёт: карточки «Бездны» нет ни в одной развилке
      // (вход — дверь из фрактала), а `sudokuFractalDeepDesc` в словаре нет. Даём сами —
      // тот же текст, что «?» веба (`helpMap.ts`: introKey маршрута).
      onRules: () => showGameRules(context, title: L.t('deepTitle'), ruleKey: deepRuleKeys.first),
      hud: [
        HudItem(
          label: L.t('sdkDepth'),
          value: '${depthOf(_path) + 1}/${_cfg.depth}',
          icon: Icons.layers,
        ),
        if (node != null)
          HudItem(label: L.t('sdkNode'), value: '$progress/${node.unlockCells}', icon: Icons.grid_on),
        if (_level != null) HudItem(label: L.t('level'), value: '$_level', icon: Icons.flag_outlined),
        HudItem(label: L.t('sdkHudStage'), value: '${_band + 1}/${deepBands.length}', icon: Icons.trending_up),
        HudItem(label: L.t('errors'), value: '$_errors', icon: Icons.close),
      ],
      field: (context, height) {
        if (_failure != null) return Center(child: Text(_failure!));
        if (bank == null) return const Center(child: CircularProgressIndicator());
        // Банк загружен, партии нет — открыто окно настройки, ждём человека, а не загрузку.
        if (!ready || node == null) return const SizedBox.shrink();
        return LayoutBuilder(
          builder: (context, c) {
            // Под доской — строка-подсказка веба (две строки мелким шрифтом).
            const hintH = 40.0;
            final avail = height - hintH;
            final side = (avail < c.maxWidth ? avail : c.maxWidth) - 8;
            return Column(
              children: [
                _fieldBoard(
                  node: node,
                  side: side < 0 ? 0 : side,
                  value: (r, c) => deepValueAt(_nodeAt, _grids, _path, r, c),
                  marks: _marks[_path],
                  selected: _selected,
                  onTap: _tap,
                ),
                SizedBox(
                  height: hintH,
                  child: Center(
                    child: Text(
                      _hintFor(node),
                      key: const Key('deep-hint'),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
      auxRow: AuxBar(children: [
        // 🔴 Показан только там, где есть куда подниматься: на корне подъём бессмыслен.
        if (_path.isNotEmpty)
          AuxAction(icon: Icons.arrow_upward, label: L.t('sdkUp'), onPressed: _up),
        AuxAction(
          icon: Icons.undo,
          label: L.t('btn_undo'),
          onPressed: _past.isEmpty || _won ? null : _undo,
        ),
        AuxAction(
          key: const Key('pencil'),
          icon: _pencil ? Icons.edit : Icons.edit_outlined,
          label: L.t('sudokuPencilMode'),
          active: _pencil,
          onPressed: _won ? null : () => setState(() => _pencil = !_pencil),
        ),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('sdkNewGame'), onPressed: _chooseAndStart),
      ]),
      toolbar: AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Toolbar(
          won: _won, playedLevel: _level, onDigit: _place, onErase: _erase,
          onNext: _nextRound, ladder: _ladder, owned: _owned, counted: _counted,
          settled: _settled, wonScore: _wonScore,
        ),
      ),
      pauseActions: [
        PauseAction(label: L.t('sdkNewGame'), icon: Icons.refresh, onPressed: _chooseAndStart),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.size,
    required this.row,
    required this.col,
    required this.value,
    required this.given,
    required this.feed,
    required this.portal,
    required this.marks,
    required this.selected,
    required this.onTap,
  });

  final double size;
  final int row;
  final int col;
  final int value;
  final bool given;
  final bool feed;

  /// Клетка-портал листа: держит ту же цифру, что клетка соседнего листа.
  final bool portal;

  /// Пометки карандаша клетки (битмаска); видны, пока в клетке нет цифры.
  final int marks;
  final bool selected;
  final void Function(int r, int c)? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final gc = GameColors.of(context);
    final tap = onTap;
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: selected
            ? scheme.primaryContainer
            : feed
                ? scheme.tertiaryContainer.withValues(alpha: 0.45)
                : gc.cell,
        child: InkWell(
          key: Key('${tap == null ? 'setup-' : ''}cell_${row}_$col'),
          onTap: tap == null ? null : () => tap(row, col),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: row % 3 == 0 ? gc.boardLineStrong : gc.boardLine,
                  width: row % 3 == 0 ? 1.6 : 0.4,
                ),
                left: BorderSide(
                  color: col % 3 == 0 ? gc.boardLineStrong : gc.boardLine,
                  width: col % 3 == 0 ? 1.6 : 0.4,
                ),
                bottom: BorderSide(
                  color: row == deepN - 1 ? gc.boardLineStrong : gc.boardLine,
                  width: row == deepN - 1 ? 1.6 : 0.4,
                ),
                right: BorderSide(
                  color: col == deepN - 1 ? gc.boardLineStrong : gc.boardLine,
                  width: col == deepN - 1 ? 1.6 : 0.4,
                ),
              ),
            ),
            child: Stack(
              children: [
                // Кольцо кормимой клетки — как у веба (`fedRing`): пунктир, пока снизу
                // ничего не пришло, бледная сплошная — когда цифра всплыла. На него
                // ссылается карточка «как играть» («под пунктирными клетками…»).
                if (feed)
                  Positioned.fill(
                    child: CustomPaint(
                      key: Key('feed_ring_${row}_$col'),
                      painter: FedRingPainter(color: scheme.tertiary, dashed: value == 0),
                    ),
                  ),
                // Портал — циановое кольцо веба: пунктир, пока клетка пуста; рука встала — гаснет.
                if (portal)
                  Positioned.fill(
                    child: CustomPaint(
                      key: Key('portal_ring_${row}_$col'),
                      painter: FedRingPainter(color: portalColor, dashed: value == 0, width: 1.5),
                    ),
                  ),
                // Кормимая клетка помечена стрелкой: под ней целая судоку, и цифру туда
                // приносят снизу, а не ставят рукой.
                if (feed && value == 0)
                  Center(
                    child: Icon(Icons.arrow_downward, size: size * 0.4, color: scheme.tertiary),
                  ),
                if (value == 0 && marks != 0 && !feed)
                  Center(
                    child: PencilMarksLayer(
                      key: Key('marks_${row}_$col'),
                      mask: marks,
                      value: value,
                      cell: size,
                      color: gc.notesInk,
                    ),
                  ),
                Center(
                  child: Text(
                    value == 0 ? '' : '$value',
                    style: TextStyle(
                      fontSize: size * 0.52,
                      fontWeight: given ? FontWeight.w800 : FontWeight.w500,
                      color: given
                          ? gc.onCell
                          : feed
                              ? scheme.tertiary
                              : gc.inkPlaced,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Цвет кольца портала — циан веба (`#22d3ee`).
const portalColor = Color(0xFF22D3EE);

/// Кольцо кормимой клетки: отступ 1,5, скругление 3, толщина 1 — размеры веба (`styles.fedRing`).
/// `dashed` — пустая клетка (пунктир); заполненная — сплошное кольцо вполсилы.
class FedRingPainter extends CustomPainter {
  const FedRingPainter({required this.color, required this.dashed, this.width = 1});

  final Color color;
  final bool dashed;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = dashed ? color : color.withValues(alpha: 0.45);
    final ring = RRect.fromRectAndRadius(
      Rect.fromLTRB(1.5, 1.5, size.width - 1.5, size.height - 1.5),
      const Radius.circular(3),
    );
    if (!dashed) {
      canvas.drawRRect(ring, paint);
      return;
    }
    const dash = 3.0, gap = 2.5;
    for (final metric in (Path()..addRRect(ring)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(FedRingPainter old) => old.color != color || old.dashed != dashed || old.width != width;
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.won,
    required this.onDigit,
    required this.onErase,
    required this.onNext,
    this.playedLevel,
    required this.ladder,
    required this.owned,
    required this.counted,
    required this.settled,
    this.wonScore,
  });

  final bool won;
  final void Function(int) onDigit;
  final VoidCallback onErase;
  final VoidCallback onNext;
  final int? playedLevel;
  final LevelLadder ladder;
  final bool owned, counted, settled;
  final int? wonScore;

  @override
  Widget build(BuildContext context) {
    if (won) {
      return sudokuFamilyResult(
        ladder: ladder, won: true, counted: counted, settled: settled, owned: owned,
        level: playedLevel, next: onNext,
        score: wonScore == null ? null : '${L.t('score')}: $wonScore',
        nextLabel: counted ? L.t('sdkNextLevel') : L.t('sdkNewGame'),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        const keyWidth = 48.0, gap = 6.0, keys = 10;
        final fit = ((c.maxWidth - 8 + gap) / (keyWidth + gap)).floor().clamp(1, keys);
        final rows = (keys / fit).ceil();
        final perRow = (keys / rows).ceil();
        final width = perRow * keyWidth + (perRow - 1) * gap;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: SizedBox(
              width: width,
              child: Wrap(
                spacing: gap,
                runSpacing: gap,
                alignment: WrapAlignment.center,
                children: [
                  for (var v = 1; v <= 9; v++)
                    SizedBox(
                      width: keyWidth,
                      height: keyWidth,
                      child: FilledButton(
                        key: Key('digit$v'),
                        onPressed: () => onDigit(v),
                        style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text('$v', style: const TextStyle(fontSize: 20)),
                      ),
                    ),
                  SizedBox(
                    width: keyWidth,
                    height: keyWidth,
                    child: OutlinedButton(
                      key: const Key('erase'),
                      onPressed: onErase,
                      style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                      child: const Icon(Icons.backspace_outlined, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
