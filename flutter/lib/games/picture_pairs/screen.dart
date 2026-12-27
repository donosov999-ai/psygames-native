import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/app_haptics.dart';
import '../../shell/game_preset.dart';
import '../../shell/aux_action.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_map.dart';
import '../../shell/level_result.dart';
import '../../shell/level_transition.dart';
import '../../shell/preset_cap.dart';
import '../../shell/resume_store.dart';
import '../../shell/session_report.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/progress.dart';
import '../span_hub/trail_credit.dart';
import 'duel.dart';
import 'model.dart';
import 'progression_migration.dart';

/// «Парные картинки» на общем каркасе.
///
/// Партия уровня: карты показываются лицом вверх на время показа, закрываются, и
/// человек открывает их группами — пары, с L10 тройки, с L13 четвёрки. С L22 после
/// каждой ошибки закрытые карты меняются местами, пара за парой, и пара подсвечена
/// до обмена. Секундомер идёт только в самой партии: показ и обмены навязаны игрой.
///
/// СВОБОДНАЯ ПАРТИЯ (веб: режим `single`) — пары, число пар 6/8/10/12 и фото-показ
/// 0,5/1,5/3 с выбирает человек; лестница не двигается. Ею же играется шаг зарядки — как
/// в вебе. НЕЗАКОНЧЕННАЯ ПАРТИЯ пишется снимком в форме веб-сессии ([pairsSnapshot]) и
/// поднимается при входе: свернул приложение посреди расклада — расклад на месте.
///
/// ДУЭЛЬ (задача cd9685ec, механика MindLab Punchline) — пары или тройки (a944dd36) по очереди
/// с ботом, у которого память на N последних карт ([PairsBotLevel]). Лестницу не двигает и
/// снимком не пишется: ход бота — часть партии, поднять его из снимка честно нельзя.
enum Phase { ready, preview, play, won, revealed }

/// Режим экрана: лестница уровней, свободная партия, дуэль с ботом или «Малыши» — движок
/// MindLab «Пары» ступенями 4 → 8 → 12 пар и дальше похожими парами, с оценкой против
/// идеальной памяти ([pairsKidsSteps]).
enum PairsMode { levels, free, duel, kids }

/// Отложенная запись партии — как в вебе и у «Дворца памяти»: подряд идущие касания дают
/// ОДНУ запись, и пишется последнее состояние.
const pairsResumeDebounce = Duration(milliseconds: 400);

class PicturePairsScreen extends StatefulWidget {
  const PicturePairsScreen({super.key, required this.state, this.rnd, this.theme});

  final SharedState state;

  /// Только для проб: предсказуемая колода и броски обменов.
  final Random? rnd;

  /// Только для проб: набор картинок готовым, без чтения ассетов. Чтение через
  /// rootBundle — настоящая асинхронность, и в пробе её пришлось бы крутить
  /// `runAsync`, а он вешал прогон на картинках предыдущего теста (замер 30.09).
  final PairsTheme? theme;

  @override
  State<PicturePairsScreen> createState() => _PicturePairsScreenState();
}

/// Общий набор картинок и рубашка NZT-48 — из `assets/pairs/themes.json`,
/// который собирает `tools/embed-pairs.mjs` из веб-таблицы наборов.
class PairsTheme {
  const PairsTheme({required this.sprites, required this.back, required this.icon});
  final List<String> sprites;
  final Color back;
  final IconData icon;

  /// Значки рубашек веба (Ionicons) → ближайшие значки Material.
  static const _icons = <String, IconData>{
    'paw': Icons.pets,
    'trophy': Icons.emoji_events,
    'pulse': Icons.monitor_heart_outlined,
    'briefcase': Icons.work_outline,
    'car-sport': Icons.directions_car,
    'school': Icons.school_outlined,
    'earth': Icons.public,
    'flower': Icons.local_florist_outlined,
    'bulb': Icons.lightbulb_outline,
  };

  static Future<PairsTheme> load(String profile, {AssetBundle? bundle}) async {
    final raw = await (bundle ?? rootBundle).loadString('assets/pairs/themes.json');
    return fromJson(jsonDecode(raw) as Map<String, dynamic>, profile);
  }

  /// Общий набор NZT-48 из уже прочитанного `themes.json`.
  static PairsTheme fromJson(Map<String, dynamic> d, String profile) {
    final theme = (d['profiles'] as Map<String, dynamic>)['nzt48'] as String? ?? d['fallback'] as String;
    final back = (d['backs'] as Map<String, dynamic>)[theme] as Map<String, dynamic>;
    final hex = (back['color'] as String).replaceFirst('#', '');
    return PairsTheme(
      sprites: ((d['sprites'] as Map<String, dynamic>)[theme] as List).cast<String>(),
      back: Color(int.parse('ff$hex', radix: 16)),
      icon: _icons[back['icon']] ?? Icons.help_outline,
    );
  }
}

class _PicturePairsScreenState extends State<PicturePairsScreen> with WidgetsBindingObserver {
  late LevelLadder _ladder;
  // A trail snapshot is keyed by task identity, never by its mutable position.
  // Personal progression and legacy decks still use their two separate keys.
  late final bool _trailAttempt = GamePreset.isTransit &&
      GamePreset.flag('spanTrail') && GamePreset.str('spanTrailTask').isNotEmpty;
  late final ResumeStore _resume = ResumeStore(
    widget.state,
    _trailAttempt
        ? spanPairsResumeId(GamePreset.str('spanTrailTask'))
        : pairsProgressionResumeId,
    pairsResumeVersion,
    profile: _creditProfile,
  );
  late final ResumeStore _legacyResume = ResumeStore(widget.state, pairsGameId, pairsResumeVersion, profile: _creditProfile);
  bool _savedLegacy = false;
  bool _playingLegacy = false;
  ResumeStore get _playingResume => _playingLegacy ? _legacyResume : _resume;
  GameTimer? _saveTimer;
  // Keep the save separate from the new deal. Browsing settings cannot
  // replace it, start its clock, or accidentally persist the preview.
  ({PairsGame game, bool free, int score, double elapsed})? _savedAttempt;
  bool _savedSelected = false;

  /// Свободная партия и её настройки (веб: `mode === 'single'`, `pairsCount`,
  /// `photoMemoryMode`, `previewMs`).
  bool _free = false;

  /// Дуэль с ботом: свой режим, пары или тройки и память бота выбирает человек.
  bool _duelMode = false;
  PairsBotLevel _botLevel = PairsBotLevel.kitten;

  /// Карт в группе дуэли: 2 — пары, 3 — тройки, как в самом Punchline.
  int _duelGroup = 2;
  PairsDuel? _duel;
  GameTimer? _botTimer;

  /// «Малыши»: ступень поля (индекс в [pairsKidsSteps]) и итог последней партии.
  bool _kidsMode = false;
  int _kidsStep = 0;
  int? _kidsPick;
  late final _preschoolKids = _sessionLaunch.isWarmup &&
      _sessionLaunch.params['preschoolWarmup'] == '1' &&
      _sessionLaunch.params['pairsMode'] == 'kids';
  int get _kidsPlayedStep => _preschoolKids ? 0 : _kidsPick ?? _kidsStep;
  final Map<int, int> _kidsBestStars = {};
  int? _kidsStars;
  bool _kidsUp = false;
  RecordedLevelJourney? _kidsJourney;
  bool _settled = false;
  bool _counted = false;

  /// Ступень «Малышей» хранится у профиля — как уровень лестницы.
  String get _kidsKey =>
      'psygames_picture_pairs_kids_step_${SharedState.progressProfile(widget.state.activeProfile)}';
  String get _kidsStarsKey =>
      'psygames_picture_pairs_kids_stars_${SharedState.progressProfile(widget.state.activeProfile)}';
  int _freePairs = 6;
  int _freeGroup = 2;
  PairsFaces _freeFaces = PairsFaces.pictures;
  bool _photo = true;
  int _previewMs = 500;

  /// Секунды, набежавшие до подъёма партии из снимка: секундомер идёт поверх них.
  double _elapsedBase = 0;
  late Random _rnd;
  PairsTheme? _theme;
  bool _migrationFailed = false;
  bool _starting = false;
  PairsGame? _game;
  Phase _phase = Phase.ready;

  /// Поле заперто: идёт показ промаха, снятие группы или обмены.
  bool _locked = false;

  /// Пара, которая сейчас меняется местами.
  List<int>? _swapPair;
  GameTimer? _timer;

  /// Время партии — на игровых часах (`gameNow`), как у веба: пауза, разбор и уход в фон в
  /// партию не входят (был `Stopwatch` — минуты в меню паузы шли в time_seconds и снимали
  /// очки, сверка веб → натив 02.10.2026). Идущий отрезок — с [_clockFrom], набежавшее до
  /// него — в [_clockDone]; обмены после ошибки часы останавливают.
  int? _clockFrom;
  double _clockDone = 0;
  GameTimer? _tick;

  /// Вибрация хода — через общий выключатель «Вибрация», как у веба (FlipCard, haptics.ts):
  /// открыл карту — лёгкая, собрал группу — средняя, промах — сильная.
  late final AppHaptics _haptics = AppHaptics(widget.state);
  late final _answerFeedback = AnswerFeedback(widget.state);

  late final SessionLaunch _sessionLaunch;
  late final String _creditProfile;
  late final bool _personal = showPersonalGameHome(true);
  bool get _keepsResume => _personal || _trailAttempt;
  bool get _usesAuthoredBoards =>
      _personal || (GamePreset.isTransit && GamePreset.flag('spanTrail'));

  @override
  void initState() {
    super.initState();
    _sessionLaunch = SessionLaunch.capture();
    _creditProfile = widget.state.activeProfile;
    _rnd = widget.rnd ?? Random();
    _ladder = LevelLadder(gameId: pairsGameId, store: SharedLevelStore(widget.state, profile: _creditProfile));
    WidgetsBinding.instance.addObserver(this);
    _boot();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flush(); // экран сносят — дописать партию сразу, а не через задержку
    _timer?.cancel();
    _botTimer?.cancel();
    _tick?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  /// Приложение свернули — ровно тот случай, ради которого запись и существует.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _flush();
  }

  Future<void> _boot() async {
    final initialMode = GamePreset.isWarmup && !_preschoolKids
        ? ''
        : GamePreset.str('pairsMode');
    if (_personal) {
      try {
        await ensurePairsProgressionCurrent(
          widget.state,
          profile: SharedState.progressProfile(widget.state.activeProfile),
          maxLevel: _ladder.maxLevel,
        );
      } catch (_) {
        if (mounted) setState(() => _migrationFailed = true);
        return;
      }
    }
    if (!mounted) return;
    await _ladder.load();
    final theme = widget.theme ?? await PairsTheme.load(widget.state.activeProfile);
    final kidsStep = int.tryParse(widget.state.get(_kidsKey) ?? '') ?? 0;
    _kidsStep = kidsStep.clamp(0, pairsKidsSteps.length - 1);
    // Шаг зарядки старую партию не поднимает: он сам начинает свежий раунд (как в вебе).
    final saved = _keepsResume ? _resume.peek() : null;
    if (!mounted) return;
    final current = pairsRestore(saved, rnd: _rnd, common: true);
    final old = _personal && current == null
        ? pairsRestore(_legacyResume.peek(), rnd: _rnd)
        : null;
    final live = current ?? old;
    if (_personal && live == null && !_ladder.isReplay &&
        widget.state.activeProfile == _creditProfile) {
      try {
        await recoverSpanTrailCredits(widget.state, _creditProfile);
        if (!mounted || widget.state.activeProfile != _creditProfile) return;
        final next = nextSpanCreditedPairsLevel(widget.state, _creditProfile, _ladder.level);
        if (next > _ladder.level) await _ladder.setLevel(next);
      } catch (error) {
        debugPrint('[PicturePairs] Could not recover trail credit: ${error.runtimeType}');
      }
      if (!mounted || widget.state.activeProfile != _creditProfile) return;
    }
    final stars = widget.state.get(_kidsStarsKey);
    if (stars != null) {
      try {
        final data = jsonDecode(stars) as Map<String, dynamic>;
        for (final entry in data.entries) {
          final n = int.tryParse(entry.key);
          final value = entry.value;
          if (n != null && n >= 1 && n <= pairsKidsSteps.length && value is int) {
            _kidsBestStars[n] = value.clamp(1, 3);
          }
        }
      } on FormatException {
        // A missing or unreadable stars record never creates historical stars.
      } on TypeError {
        // Some earlier builds may have stored a different representation.
      }
    }
    setState(() {
      _theme = theme;
      _reset();
      if (initialMode == 'kids' ||
          (initialMode != 'levels' && live == null &&
              widget.state.activeProfile == 'kids' && !GamePreset.autostart)) {
        _setMode(PairsMode.kids);
      }
      if (live != null) {
        _savedAttempt = live;
        _savedLegacy = old != null;
        // The new map is the default for an old save; the original board is
        // still selectable through Continue, without relabelling its cards.
        if (!_savedLegacy && initialMode != 'kids' &&
            (initialMode != 'levels' || !live.free)) {
          _selectSaved();
        }
      }
    });
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (GamePreset.autostart) _start();
  }

  void _reset() {
    _savedSelected = false;
    _playingLegacy = false;
    _settled = false;
    _counted = false;
    _timer?.cancel();
    _answerFeedback.clear();
    _botTimer?.cancel();
    _botTimer = null;
    _duel = null;
    _tick?.cancel();
    _tick = null;
    _clockFrom = null;
    _clockDone = 0;
    _elapsedBase = 0;
    // Новая раздача — партия снова зачётная: отметку разбора снимает новая раздача, как у
    // «Корси» и соседних экранов. Без этого разбор, открытый в свободной партии, молча
    // делал незачётной следующую партию уровня.
    LessonUsed.reset();
    if (GamePreset.isPreset && !_preschoolKids) {
      // Шаг зарядки — свободная партия по шагу (веб: режим single). Число пар — желание шага,
      // но не больше освоенного + 1 (`capPresetByLevel`); показ — из шага, по умолчанию 3 с.
      final level = _ladder.level;
      _free = true;
      _freeGroup = 2;
      _freeFaces = PairsFaces.pictures;
      _duelMode = false;
      _kidsMode = false;
      _photo = true;
      _freePairs = capPresetByLevel(
        want: GamePreset.num('pairsCount', 6),
        atLevel: LevelCfg.of(level).pairs,
        atTop: level >= 9,
      );
      _previewMs = GamePreset.num('previewMs', 3000);
    }
    _game = _free
        ? PairsGame(
            level: _ladder.level,
            cfg: pairsFreeCfg(pairs: _freePairs, photo: _photo, previewMs: _previewMs, groupSize: _freeGroup),
            faces: _freeFaces,
            rnd: _rnd,
          )
        : _duelMode
            // Дуэль — пары или тройки без показа: память набирается ходами обоих.
            ? PairsGame(
                level: _ladder.level,
                cfg: pairsFreeCfg(pairs: _freePairs, photo: false, previewMs: 0, groupSize: _duelGroup),
                rnd: _rnd,
              )
            : _kidsMode
                // «Малыши» — как движок MindLab: пары без показа, поле и двойники — по ступени.
                ? PairsGame(
                    level: _ladder.level,
                    cfg: pairsKidsCfg(pairsKidsSteps[_kidsPlayedStep]),
                    deck: pairsKidsDeck(pairsKidsSteps[_kidsPlayedStep], _rnd),
                    rnd: _rnd,
                  )
                : _usesAuthoredBoards
                    ? PairsGame.common(_ladder.level, _rnd)
                    : PairsGame(level: _ladder.level, rnd: _rnd);
    _kidsStars = null;
    _kidsUp = false;
    _kidsJourney = null;
    if (_duelMode) _duel = PairsDuel(game: _game!, bot: PairsBot(_botLevel, rnd: _rnd));
    _phase = Phase.ready;
    _locked = false;
    _swapPair = null;
  }

  PairsMode get _mode => _duelMode
      ? PairsMode.duel
      : _kidsMode
          ? PairsMode.kids
          : _free
              ? PairsMode.free
              : PairsMode.levels;

  void _setMode(PairsMode m) {
    _kidsPick = null;
    _free = m == PairsMode.free;
    _duelMode = m == PairsMode.duel;
    _kidsMode = m == PairsMode.kids;
    _reset();
  }

  void _selectSaved() {
    final saved = _savedAttempt;
    if (saved == null) return;
    _setMode(saved.free ? PairsMode.free : PairsMode.levels);
    if (saved.free) {
      _freePairs = saved.game.groups;
      _freeGroup = saved.game.cfg.groupSize;
      _freeFaces = saved.game.faces;
      _photo = saved.game.cfg.photo;
    }
    _savedSelected = true;
  }

  /// Секунды партии: набежавшие до подъёма из снимка плюс игровые часы.
  double get _elapsed => _elapsedBase + _clockDone + (_clockFrom == null ? 0 : (gameNow() - _clockFrom!) / 1000);

  /// «Заново»: новая партия, недоигранная запись стирается (веб: startGame → clearResume).
  void _restart() {
    _saveTimer?.cancel();
    _clearPersonalResume();
    setState(_reset);
  }

  /// Партия изменилась — отложенная запись перезаводится. На игровых часах: на паузе
  /// запись ждёт, а уход в фон и снос экрана дописывают партию сразу.
  void _changed() {
    if (!_keepsResume) return;
    _saveTimer?.cancel();
    _saveTimer = gameTimeout(pairsResumeDebounce, _flush);
  }

  /// Записать живую партию. Не пишется: фото-показ (снимок поля лицом вверх был бы
  /// сохранённой шпаргалкой), итог, раскрытое решение и партия, где ещё ничего не сделано.
  void _flush() {
    _saveTimer?.cancel();
    _saveTimer = null;
    final g = _game;
    // Дуэль и «Малыши» — нативные режимы, у веб-снимка (PairsResume) для них нет формы.
    if (!_keepsResume || g == null || _phase != Phase.play || _duelMode || _kidsMode) return;
    if (g.moves == 0 && g.matchedGroups == 0 && g.errors == 0) return;
    // Счёт цепочки уровней копит веб; нативная партия считает уровень сама — 0.
    unawaited(_playingResume.save(pairsSnapshot(g, free: _free, score: 0, elapsed: _elapsed)));
  }

  void _clearPersonalResume() {
    if (_keepsResume && !_kidsMode && !_duelMode) unawaited(_playingResume.clear());
  }

  void _startClock() {
    _clockFrom ??= gameNow();
    _tick ??= gameInterval(const Duration(milliseconds: 250), () {
      if (mounted) setState(() {});
    });
  }

  /// Остановить часы, не гася перерисовку: отрезок уходит в набежавшее.
  void _holdClock() {
    final from = _clockFrom;
    if (from == null) return;
    _clockDone += (gameNow() - from) / 1000;
    _clockFrom = null;
  }

  void _stopClock() {
    _holdClock();
    _tick?.cancel();
    _tick = null;
  }

  /// Показ: все карты лицом вверх `previewMs`, потом партия. Без фото-показа (свободная
  /// партия с выключенным флажком) — сразу партия.
  Future<void> _start() async {
    if (_starting) return;
    if (_personal && _mode == PairsMode.levels) {
      _starting = true;
      final profile = widget.state.activeProfile;
      try {
        await ensurePairsProgressionCurrent(
          widget.state,
          profile: SharedState.progressProfile(profile),
          maxLevel: _ladder.maxLevel,
          markCurrent: true,
        );
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L.t('retry'))));
        }
        return;
      } finally {
        _starting = false;
      }
      if (!mounted || widget.state.activeProfile != profile || _mode != PairsMode.levels) return;
    }
    final saved = _savedSelected ? _savedAttempt : null;
    if (saved != null) {
      setState(() {
        _playingLegacy = _savedLegacy;
        _savedAttempt = null;
        _savedLegacy = false;
        _savedSelected = false;
        if (!saved.free) _ladder.restoreAttemptLevel(saved.game.level);
        _game = saved.game;
        _elapsedBase = saved.elapsed;
        _phase = Phase.play;
      });
      _startClock();
      return;
    }
    final g = _game!;
    // Новая партия заменяет незаконченную: прежний расклад продолжать уже нечем.
    _saveTimer?.cancel();
    _clearPersonalResume();
    _savedAttempt = null;
    _savedLegacy = false;
    if (!g.cfg.photo || g.cfg.previewMs <= 0) {
      setState(() => _phase = Phase.play);
      _startClock();
      return;
    }
    setState(() => _phase = Phase.preview);
    _timer = gameTimeout(Duration(milliseconds: g.cfg.previewMs), () {
      if (!mounted) return;
      setState(() => _phase = Phase.play);
      _startClock();
    });
  }

  void _tap(int i) {
    final g = _game!;
    if (_phase != Phase.play || _locked) return;
    final duel = _duel;
    if (duel != null) {
      _duelTap(duel, i);
      return;
    }
    final r = g.tap(i);
    if (r == TapResult.ignored) return;
    switch (r) {
      case TapResult.opened:
        _haptics.selection();
      case TapResult.groupMatched:
        unawaited(_answerFeedback.show('board', 'board'));
      case TapResult.groupMissed:
        unawaited(_answerFeedback.show('board', null, right: false));
      case TapResult.ignored:
        break;
    }
    setState(() {});
    _changed();
    if (r == TapResult.groupMatched) {
      _locked = true;
      _timer = gameTimeout(const Duration(milliseconds: 400), () {
        if (!mounted) return;
        setState(() {
          g.settleMatch();
          _locked = false;
        });
        if (g.isWon) {
          _win();
        } else {
          _changed();
        }
      });
    } else if (r == TapResult.groupMissed) {
      _locked = true;
      _timer = gameTimeout(const Duration(milliseconds: 800), () {
        if (!mounted) return;
        setState(g.settleMiss);
        final swaps = swapsAfterMiss(g.cfg.swapsPerMiss, _rnd.nextDouble);
        if (swaps > 0) {
          _runSwaps(swaps);
        } else {
          setState(() => _locked = false);
        }
      });
    }
  }

  /// Обмены после ошибки: пара закрытых карт подсвечена `swapLitMs`, потом меняется
  /// местами, пауза `swapGapMs` — следующая. Поле заперто, секундомер стоит: это
  /// время навязано игрой и в счёт не идёт.
  void _runSwaps(int count) {
    final g = _game!;
    _holdClock();
    void step(int left) {
      if (!mounted) return;
      final closed = g.closed;
      if (left <= 0 || closed.length < 2) {
        setState(() {
          _swapPair = null;
          _locked = false;
        });
        _clockFrom ??= gameNow();
        return;
      }
      final a = closed[_rnd.nextInt(closed.length)];
      final rest = closed.where((c) => c != a).toList();
      final b = rest[_rnd.nextInt(rest.length)];
      setState(() => _swapPair = [a, b]);
      _timer = gameTimeout(const Duration(milliseconds: swapLitMs), () {
        if (!mounted) return;
        setState(() {
          g.swap(a, b);
          _swapPair = null;
        });
        _changed();
        _timer = gameTimeout(const Duration(milliseconds: swapGapMs), () => step(left - 1));
      });
    }

    _timer = gameTimeout(const Duration(milliseconds: swapGapMs), () => step(count));
  }

  /// Ход игрока в дуэли. Пока ходит бот, поле заперто.
  void _duelTap(PairsDuel duel, int i) {
    if (duel.botTurn) return;
    final r = duel.tap(i);
    if (r == TapResult.ignored) return;
    setState(() {});
    if (r != TapResult.opened) {
      final right = r == TapResult.groupMatched;
      unawaited(_answerFeedback.show('board', right ? 'board' : null, right: right));
      _afterDuelMove(duel, r);
    }
  }

  /// Группа набрана — показать её и решить, кто ходит дальше. На игровых часах: на паузе
  /// бот не ходит.
  void _afterDuelMove(PairsDuel duel, TapResult r) {
    _locked = true;
    _botTimer = gameTimeout(Duration(milliseconds: r == TapResult.groupMatched ? 400 : 800), () {
      if (!mounted) return;
      setState(() => duel.settle(r));
      if (duel.over) {
        _winDuel(duel);
      } else if (duel.botTurn) {
        _botMove(duel);
      } else {
        setState(() => _locked = false);
      }
    });
  }

  /// Ход бота: карты по одной, с паузой — человек успевает увидеть каждую.
  void _botMove(PairsDuel duel) {
    void pick() {
      if (!mounted) return;
      final g = duel.game;
      late TapResult r;
      setState(() => r = duel.tap(g.open.isEmpty ? duel.bot.firstPick(g) : duel.bot.nextPick(g)));
      if (r == TapResult.opened) {
        _botTimer = gameTimeout(const Duration(milliseconds: pairsBotStepMs), pick);
      } else {
        _afterDuelMove(duel, r);
      }
    }

    _botTimer = gameTimeout(const Duration(milliseconds: pairsBotStepMs), pick);
  }

  /// Дуэль кончилась: итог по числу пар, лестница не двигается.
  void _winDuel(PairsDuel duel) {
    final g = duel.game;
    _stopClock();
    setState(() {
      _phase = Phase.won;
      _locked = false;
    });
    unawaited(
      SessionReport.send(
        launch: _sessionLaunch,
        gameType: 'picture_pairs',
        score: duel.playerGroups,
        timeSeconds: _elapsed.round(),
        difficulty: g.cfg.groupSize == 3 ? '${g.groups} triples' : '${g.groups} pairs',
        mode: 'duel-${duel.bot.level.name}',
        errors: duel.playerMisses,
        details: {
          'pairs': g.groups,
          'group_size': g.cfg.groupSize,
          'player_pairs': duel.playerGroups,
          'bot_pairs': duel.botGroups,
          'bot': duel.bot.level.name,
          'bot_memory': duel.bot.level.memory ?? g.cards.length,
          'outcome': duel.outcome,
          'perseverations': duel.playerPerseverations,
        },
      ),
    );
  }

  Future<void> _win() async {
    if (widget.state.activeProfile != _creditProfile) return;
    final g = _game!;
    _stopClock();
    final elapsed = _elapsed;
    final seconds = elapsed.round();
    // Партия доиграна — незаконченной больше нет, иначе «Продолжить» звало бы на разобранный расклад.
    _saveTimer?.cancel();
    _clearPersonalResume();
    setState(() => _phase = Phase.won);
    if (_kidsMode) {
      await _winKids(g, seconds);
      return;
    }
    if (_free) {
      // Свободная партия лестницу не двигает — отчёт идёт сам, метками веба (`saveSession`, single).
      unawaited(
        SessionReport.send(
          launch: _sessionLaunch,
          gameType: 'picture_pairs',
          score: g.freeScore(elapsed),
          timeSeconds: seconds,
          difficulty: g.cfg.groupSize == 2 ? '${g.groups} pairs' : '${g.groups}×${g.cfg.groupSize}',
          mode: [
            if (g.faces != PairsFaces.pictures || g.cfg.groupSize != 2)
              '${g.faces.name}-${g.cfg.groupSize}',
            g.cfg.photo ? 'photo-${g.cfg.previewMs}ms' : 'classic',
          ].join('-'),
          errors: g.errors,
          details: {
            'moves': g.moves,
            'optimal': g.groups,
            if (g.faces != PairsFaces.pictures || g.cfg.groupSize != 2) ...{
              'faces': g.faces.name,
              'group_size': g.cfg.groupSize,
            },
            'photo_memory_mode': g.cfg.photo,
            'preview_ms': g.cfg.photo ? g.cfg.previewMs : 0,
            'extra_moves': g.extraMoves,
            ..._memoryDetails(g),
            // Партия с открытым разбором — с той же меткой, что пишет лестница уровней.
            if (LessonUsed.inRound) 'lesson': true,
          },
        ),
      );
      return;
    }
    final trailReport = _trailAttempt ? LevelTransition.guestWinOf(context) : null;
    final boardKey = g.boardKey;
    final identity = g.authoredCreditIdentity;
    final TrailSourceKey? proof = boardKey == null || identity == null
        ? null
        : (
            gameId: pairsGameId,
            modeId: identity.$1,
            sourceLevelId: boardKey,
            difficultyVersion: identity.$2,
            variantKey: identity.$3,
          );
    // Ступень без доказанной раздачи не связывается с личным прогрессом.
    // Метки уровня — как веб `advanceLevel`: lvl<N>, game и details уровня.
    final counted = await _ladder.win(
      score: g.score(seconds),
      timeSeconds: seconds,
      errors: g.errors,
      onConfirmedVictory: proof == null
          ? null
          : (outcome) async {
              if (outcome.level != g.level || widget.state.activeProfile != _creditProfile) return;
              if (trailReport != null) {
                trailReport(proof, outcome);
              } else if (_personal && !_trailAttempt && !_sessionLaunch.isWarmup) {
                await recordSpanPersonalVictory(widget.state, _creditProfile, proof, outcome.stars);
              }
            },
      mode: _personal ? 'progression-${g.faces.name}-${g.cfg.groupSize}' : 'game',
      difficulty: 'lvl${g.level}',
      details: {
        'level': g.level,
        'moves': g.moves,
        'pairs': g.groups,
        'photo_memory_mode': g.cfg.photo,
        if (_personal) ...{'faces': g.faces.name, 'group_size': g.cfg.groupSize},
        'board_key': ?g.boardKey,
        if (g.authoredCreditIdentity case (final mode, final version, final fingerprint)) ...{
          'source_mode': mode,
          'source_difficulty_version': version,
          'source_board_fingerprint': fingerprint,
        },
        ..._memoryDetails(g),
      },
    );
    if (mounted && identical(_game, g)) {
      setState(() {
        _counted = counted;
        _settled = true;
      });
    }
  }

  /// «Малыши»: звёзды по эффективности, ступень — вперёд с двух звёзд. Лестницу не двигает.
  Future<void> _winKids(PairsGame g, int seconds) async {
    final played = _kidsPlayedStep;
    final stars = pairsKidsStars(g.efficiency);
    final lesson = LessonUsed.inRound;
    final counted = _personal && !lesson;
    final next = counted && played == _kidsStep ? pairsKidsNextStep(played, stars) : _kidsStep;
    final advanced = next > _kidsStep;
    final updatedStars = {..._kidsBestStars};
    var recorded = false;
    if (counted) {
      updatedStars[played + 1] = max(stars, updatedStars[played + 1] ?? 0);
      try {
        await widget.state.set(_kidsStarsKey, jsonEncode({
          for (final e in updatedStars.entries) '${e.key}': e.value,
        }));
        if (advanced) await widget.state.set(_kidsKey, '$next');
        recorded = true;
      } catch (_) {
        // An unsuccessful write cannot open a stage or display earned stars.
      }
    }
    if (mounted && identical(_game, g)) {
      setState(() {
        _settled = true;
        _kidsStars = recorded ? stars : null;
        _kidsUp = recorded && advanced;
        _kidsPick = null;
        if (recorded) {
          _kidsStep = next;
          _kidsBestStars.addAll(updatedStars);
        }
        if (_kidsUp) {
          _kidsJourney = RecordedLevelJourney(
            from: played + 1,
            to: next + 1,
            last: pairsKidsSteps.length,
            earnedStars: stars,
            stars: Map.unmodifiable(updatedStars),
            starsKey: const Key('pp-kids-stars'),
            onPick: _pickKidsLevel,
          );
        }
      });
    }
    unawaited(
      SessionReport.send(
        launch: _sessionLaunch,
        gameType: 'picture_pairs',
        score: stars,
        timeSeconds: seconds,
        difficulty: '${g.groups} pairs',
        mode: 'kids',
        errors: g.errors,
        details: {
          'step': played + 1,
          'pairs': g.groups,
          'twins': pairsKidsSteps[played].twins,
          'moves': g.moves,
          if (recorded) 'stars': stars,
          if (lesson) 'lesson': true,
          ..._memoryDetails(g),
        },
      ),
    );
  }

  void _pickKidsLevel(int level) {
    if (level < 1 || level > _kidsStep + 1) return;
    setState(() {
      _kidsPick = level - 1;
      _reset();
    });
  }

  /// Метрики памяти MindLab (задача cd9685ec) — только нативные: веб их не считает.
  /// `ideal_moves` — ходы идеальной памяти на этом раскладе, `efficiency` — они же на ходы
  /// игрока, `perseverations` — ходы, повторившие промах, известный заранее.
  Map<String, Object> _memoryDetails(PairsGame g) => {
        'ideal_moves': g.idealMoves,
        'efficiency': double.parse(g.efficiency.toStringAsFixed(2)),
        'perseverations': g.perseverations,
      };

  /// Показать решение: все карты лицом вверх, партия кончается без зачёта —
  /// подсмотренный расклад не поднимает уровень и не опускает его.
  void _reveal() {
    _timer?.cancel();
    _botTimer?.cancel();
    _stopClock();
    // Раскрытая партия кончилась без зачёта — продолжать в ней нечего.
    _saveTimer?.cancel();
    _clearPersonalResume();
    setState(() {
      _phase = Phase.revealed;
      _swapPair = null;
      _locked = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final saved = _phase == Phase.ready && _savedSelected ? _savedAttempt : null;
    final g = saved?.game ?? _game;
    final theme = _theme;
    if (g == null || theme == null) {
      if (_migrationFailed) {
        return Scaffold(
          body: Center(
            child: OutlinedButton(
              onPressed: () {
                setState(() => _migrationFailed = false);
                unawaited(_boot());
              },
              child: Text(L.t('retry')),
            ),
          ),
        );
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final duel = _duel;
    final home = showPersonalGameHome(_phase == Phase.ready);
    final shownLevel = saved?.game.level ?? (_playingLegacy ? g.level : _ladder.level);
    return GameShell(
      allowPause: !home,
      levelMap: _mode == PairsMode.levels,
      startAction: home ? GameStartAction(
        key: const Key('pp-start'),
        label: saved == null ? null : L.t('exitConfirmStay'),
        onTap: _start,
      ) : null,
      title: L.t('picturePairs'),
      onLesson: () => openDemoLesson(context, title: L.t('picturePairs'), trials: pairsLessonTrials(theme)),
      hud: [
        // В свободной партии и дуэли уровня нет — тропинку и рекорд уровня не показываем (как веб).
        if (_mode == PairsMode.levels) HudItem(label: L.t('level'), value: '$shownLevel', icon: Icons.flag_outlined),
        if (_mode == PairsMode.levels)
          HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        if (duel != null) ...[
          // Счёт дуэли — пары каждой стороны; ходы общие и в шапке ничего бы не значили.
          HudItem(label: L.t('pairsDuelYou'), value: '${duel.playerGroups}', icon: Icons.person_outline),
          HudItem(label: L.t('rbBot'), value: '${duel.botGroups}', icon: Icons.smart_toy_outlined),
        ] else ...[
          HudItem(label: L.t('hud_correct'), value: '${g.matchedGroups}/${g.groups}', icon: Icons.done_all),
          HudItem(label: L.t('hud_moves'), value: '${g.moves}', icon: Icons.swap_horiz),
        ],
        // У «Малышей» часов нет — как в движке MindLab: оценка по ходам, а не по времени.
        if (!_kidsMode) HudItem(label: L.t('time'), value: '${(saved?.elapsed ?? _elapsed).floor()}', icon: Icons.timer_outlined),
      ],
      field: (context, h) => _phase == Phase.ready
          ? _Ready(
              lead: home ? GameSetupLead(
                slug: 'picture-pairs', icon: Icons.collections_outlined,
                previewHeight: 214,
                preview: _pairsExample(
                  g,
                  theme,
                  kids: _kidsMode ? pairsKidsSteps[_kidsPlayedStep] : null,
                  saved: saved != null,
                  common: _personal && _mode == PairsMode.levels,
                ),
                trail: switch (_mode) {
                  PairsMode.levels => LadderSetupTrail(
                    ladder: _ladder, current: shownLevel,
                    onPick: (level) => setState(() {
                      _ladder.selectForSetup(level);
                      _reset();
                    }),
                  ),
                  PairsMode.kids => LevelSetupTrail(
                    current: _kidsPlayedStep + 1, best: _kidsStep + 1,
                    last: pairsKidsSteps.length, stars: _kidsBestStars,
                    onPick: _pickKidsLevel,
                  ),
                  _ => null,
                },
              ) : null,
              resumeChoice: _savedAttempt == null ? null : TextButton(
                key: const Key('pp-resume-choice'),
                onPressed: () => setState(saved == null ? _selectSaved : _reset),
                child: Text(saved == null ? L.t('exitConfirmStay') : L.t('sdkNewGame')),
              ),
              level: shownLevel,
              rankedGame: g,
              mode: _mode,
              theme: theme,
              bot: _botLevel,
              group: _free ? _freeGroup : _duelGroup,
              faces: _freeFaces,
              kidsStep: _kidsPlayedStep,
              pairs: _freePairs,
              photo: _photo,
              previewMs: _previewMs,
              onMode: (m) => setState(() => _setMode(m)),
              onBot: (b) => setState(() {
                _botLevel = b;
                _reset();
              }),
              onGroup: (n) => setState(() {
                if (_free) {
                  _freeGroup = n;
                } else {
                  _duelGroup = n;
                }
                _reset();
              }),
              onFaces: (faces) => setState(() {
                _freeFaces = faces;
                _freePairs = min(_freePairs, faces.symbolCount);
                _reset();
              }),
              onPairs: (n) => setState(() {
                _freePairs = n;
                _reset();
              }),
              onPhoto: (v) => setState(() {
                _photo = v;
                _reset();
              }),
              onPreview: (ms) => setState(() {
                _previewMs = ms;
                _reset();
              }),
              onStart: _start,
            )
          : _phase == Phase.won
              ? SizedBox(height: h, child: _result(context, g, duel))
              : AnswerMark(
                  feedback: _answerFeedback,
                  value: 'board',
                  child: _Field(
                    game: g,
                    theme: theme,
                    phase: _phase,
                    swapPair: _swapPair,
                    height: h,
                    onTap: _tap,
                    // Чей ход — главное, что нужно знать в дуэли.
                    caption: duel == null || _phase != Phase.play
                        ? null
                        : duel.botTurn
                            ? L.t('pairsDuelBotTurn')
                            : L.t('pairsDuelYourTurn'),
                  ),
                ),
      auxRow: AuxBar(children: [
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _restart),
        if (!home) AuxAction(
          icon: Icons.visibility_outlined,
          label: L.t('puzzleShowSolution'),
          tint: const Color(0xFFB45309),
          onPressed: _phase == Phase.play && !_locked ? _reveal : null,
        ),
      ]),
      // Раскрытое решение — не итог уровня: расклад лицом вверх остаётся на поле, под ним «Ещё раз».
      toolbar: _phase == Phase.revealed
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton.icon(
                onPressed: _restart,
                icon: const Icon(Icons.arrow_forward),
                label: Text(L.t('retry')),
              ),
            )
          : null,
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _restart),
      ],
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5). Свои строки партии — счёт дуэли, звёзды
  /// «Малышей», сравнение с идеальной памятью — в подробностях. «Дальше» ведёт, как и раньше, на экран
  /// старта новой раздачи: правило следующего уровня и ступень «Малышей» объявляются там, ДО показа карт.
  Widget _result(BuildContext context, PairsGame g, PairsDuel? duel) {
    final details = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Дуэль — счёт сторон; одиночная партия — сравнение с идеальной памятью на том
            // же раскладе (MindLab, cd9685ec).
            if (duel != null)
              Text(
                // Каждый ключ — отдельным L.t('…'): embed-l10n и гейт словаря видят только такие.
                switch (duel.outcome) {
                  > 0 => L.t('pairsDuelWin'),
                  < 0 => L.t('pairsDuelLose'),
                  _ => L.t('pairsDuelDraw'),
                }
                    .replaceAll('{you}', '${duel.playerGroups}')
                    .replaceAll('{bot}', '${duel.botGroups}'),
                key: const Key('pp-duel-result'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              )
            else ...[
              Text(
                L.t('pairsIdealMoves').replaceAll('{n}', '${g.idealMoves}'),
                key: const Key('pp-ideal'),
                textAlign: TextAlign.center,
              ),
              if (_kidsUp)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    L.t('pairsKidsUp').replaceAll('{p}', '${pairsKidsSteps[_kidsStep].pairs}'),
                    key: const Key('pp-kids-up'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
            ],
          ],
        );
    if (_mode != PairsMode.levels) {
      final journey = _kidsJourney;
      if (journey != null) {
        return LevelResult.adapt(LevelOutcomeAdapter(
          passed: true,
          playedLevel: journey.from,
          recordedJourney: journey,
          details: details,
          playNext: () {
            _restart();
            _start();
          },
          settings: _restart,
        ));
      }
      if (_kidsStars case final stars?) {
        return LevelResult.adapt(LevelOutcomeAdapter(
          passed: true,
          playedLevel: _kidsPlayedStep + 1,
          earnedStars: stars,
          starsKey: const Key('pp-kids-stars'),
          details: details,
          nextLabel: L.t('sdkNewGame'),
          playNext: _restart,
        ));
      }
      return LevelResult.adapt(ReportOutcomeAdapter(
        title: L.t('done'),
        details: details,
        action: _kidsMode && !_settled ? null : GameResultAction(
          key: const Key('level-result-next'),
          label: L.t('sdkNewGame'),
          icon: Icons.replay,
          onTap: _restart,
        ),
      ));
    }
    return LevelResult.rankedRound(
      passed: true,
      countedWin: _counted,
      playedLevel: g.level,
      ladder: _ladder,
      settled: _settled,
      details: details,
      next: _restart,
    );
  }
}

/// Экран перед партией: выбор «уровни / свободно», затем уровень с его правилом или
/// настройки свободной партии, и старт.
///
/// ⚠️ Пока у каркаса нет общей карточки правил (задача e371fd3a), правило уровня
/// объявляется здесь, до показа карт — иначе тройки, четвёрки и обмены включались бы
/// молча. Ключи написаны целиком, а не собраны из имени: `embed-l10n` вырезает из
/// словаря только ключи, которые видит в исходнике.
Widget _pairsExample(
  PairsGame live,
  PairsTheme theme, {
  ({int pairs, int twins})? kids,
  required bool saved,
  required bool common,
}) {
  final rng = Random(2791 + live.level * 19 + live.cfg.groupSize + (kids?.twins ?? 0));
  // Generate a demo without reading the deck that the player will see after Start.
  final sample = saved
      ? live
      : common
          ? PairsGame.common(live.level, rng, sample: true)
          : PairsGame(
              level: live.level,
              cfg: live.cfg,
              faces: live.faces,
              deck: kids == null ? null : pairsKidsDeck(kids, rng),
              rnd: rng,
            );
  return _Field(
    game: sample,
    theme: theme,
    phase: !saved && live.cfg.photo && live.cfg.previewMs > 0 ? Phase.preview : Phase.play,
    swapPair: null,
    height: 214,
    onTap: (_) {},
    setup: true,
    // The sample may show example cards. A saved board never reveals a card
    // that would still be face down after pressing Continue.
    sample: !saved,
  );
}

class _Ready extends StatelessWidget {
  const _Ready({
    required this.level,
    required this.rankedGame,
    required this.mode,
    required this.theme,
    required this.bot,
    required this.group,
    required this.kidsStep,
    required this.faces,
    required this.pairs,
    required this.photo,
    required this.previewMs,
    required this.onMode,
    required this.onBot,
    required this.onGroup,
    required this.onPairs,
    required this.onFaces,
    required this.onPhoto,
    required this.onPreview,
    required this.onStart,
    this.lead,
    this.resumeChoice,
  });
  final int level;
  final PairsGame rankedGame;
  final PairsMode mode;
  final PairsTheme theme;
  final PairsBotLevel bot;

  /// Карт в группе дуэли: 2 или 3.
  final int group;
  final int kidsStep;
  final PairsFaces faces;
  final int pairs;
  final bool photo;
  final int previewMs;
  final ValueChanged<PairsMode> onMode;
  final ValueChanged<PairsBotLevel> onBot;
  final ValueChanged<int> onGroup;
  final ValueChanged<int> onPairs;
  final ValueChanged<PairsFaces> onFaces;
  final ValueChanged<bool> onPhoto;
  final ValueChanged<int> onPreview;
  final VoidCallback onStart;
  final Widget? lead;
  final Widget? resumeChoice;

  /// Секунды показа, как в вебе: «0.5», «1.5», «3» — без хвоста «.0».
  static String _secs(int ms) => ms % 1000 == 0 ? '${ms ~/ 1000}' : '${ms / 1000}';

  /// Имя бота. Ключи написаны целиком: `embed-l10n` берёт в словарь только ключи из исходника.
  static String _botName(PairsBotLevel b) => switch (b) {
        PairsBotLevel.kitten => L.t('pairsBotKitten'),
        PairsBotLevel.fox => L.t('pairsBotFox'),
        // Ключи-близнецы не заводим (гейт dictionary-duplicates): «Сова» и «Бот» в словаре уже есть.
        PairsBotLevel.owl => L.t('cosName_avatar_owl'),
      };

  Widget _pairsChips() {
    final counts = mode == PairsMode.free ? [2, 3, 4, ...pairsFreeCounts] : pairsFreeCounts;
    final limit = mode == PairsMode.free ? faces.symbolCount : pairsSpriteCount;
    return Wrap(
      spacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final n in counts.where((n) => n <= limit))
          ChoiceChip(
            key: Key('pp-pairs-$n'),
            label: Text('$n'),
            selected: n == pairs,
            onSelected: (_) => onPairs(n),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cfg = rankedGame.cfg;
    final rule = cfg.swapsPerMiss > 0
        ? (L.t('lr_picture_pairs_swap_title'), L.t('lr_picture_pairs_swap_rule'))
        : cfg.groupSize == 3
            ? (L.t('lr_picture_pairs_triple_title'), L.t('lr_picture_pairs_triple_rule'))
            : cfg.groupSize == 4
                ? (L.t('lr_picture_pairs_quad_title'), L.t('lr_picture_pairs_quad_rule'))
                : null;
    // «Начать» прибита под настройками и видна без прокрутки — как полоса старта в вебе
    // (отчёт 02.09.2026: «не мотать экран вниз, чтобы запустить»); прокручиваются только
    // настройки. На 360×640 с правилом уровня кнопка иначе уезжала за край.
    return Column(
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ?lead,
                  ?resumeChoice,
                  // Выбор режима — те же подписи, что у общего веб-переключателя (GameModeSwitch).
                  // Четыре режима — фишками с переносом: в один сегментный ряд на 360 они не влезают.
                  Wrap(
                    key: const Key('pp-mode'),
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final (m, label) in [
                        (PairsMode.levels, L.t('sudokuModeLevels')),
                        (PairsMode.free, L.t('sudokuModeFree')),
                        (PairsMode.duel, L.t('pairsModeDuel')),
                        (PairsMode.kids, L.t('pairsModeKids')),
                      ])
                        ChoiceChip(
                          key: Key('pp-mode-${m.name}'),
                          label: Text(label),
                          selected: m == mode,
                          showCheckmark: false,
                          onSelected: (_) => onMode(m),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    // Ключ — литералом в L.t('…'): ключ внутри тернарника или switch сборщик
                    // словаря не видит, и экран показал бы сам ключ (так было до 01.10).
                    switch (mode) {
                      PairsMode.levels => L.t('pairsModeLevelsHint'),
                      PairsMode.free => L.t('pairsModeFreeHint'),
                      PairsMode.duel => group == 3 ? L.t('pairsDuelHintTriples') : L.t('pairsDuelHint'),
                      PairsMode.kids => L.t('pairsKidsHint'),
                    },
                    textAlign: TextAlign.center,
                    style: text.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  if (mode == PairsMode.kids) ...[
                    Text(
                      L.t('pairsKidsStep')
                          .replaceAll('{n}', '${kidsStep + 1}')
                          .replaceAll('{m}', '${pairsKidsSteps.length}')
                          .replaceAll('{p}', '${pairsKidsSteps[kidsStep].pairs}'),
                      key: const Key('pp-kids-step'),
                      textAlign: TextAlign.center,
                      style: text.titleMedium,
                    ),
                    // Похожие пары объявляются ДО партии — правилом и живыми картами той же игры:
                    // одна картинка на обычной и на жёлтой карточке.
                    if (pairsKidsSteps[kidsStep].twins > 0) ...[
                      const SizedBox(height: 10),
                      Text(L.t('pairsKidsTwins'), key: const Key('pp-kids-twins'), textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final symbol in const [0, pairsSpriteCount])
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: _compactCardGap / 2),
                              child: PairCardView(
                                index: symbol,
                                card: PairCard(symbol),
                                size: 56,
                                theme: theme,
                                faceUp: true,
                                lit: false,
                                onTap: null,
                                keyPrefix: 'twin-',
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                  ] else if (mode == PairsMode.duel) ...[
                    SegmentedButton<int>(
                      key: const Key('pp-group'),
                      segments: [
                        ButtonSegment(value: 2, label: Text(L.t('pairsDuelPairs'), key: const Key('pp-group-2'))),
                        ButtonSegment(
                          value: 3,
                          label: Text(L.t('lr_picture_pairs_triple_title'), key: const Key('pp-group-3')),
                        ),
                      ],
                      selected: {group},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) => onGroup(v.first),
                    ),
                    const SizedBox(height: 8),
                    Text(group == 3 ? L.t('pairsTriplesCount') : L.t('pairsCount'), style: text.titleSmall),
                    const SizedBox(height: 4),
                    _pairsChips(),
                    const SizedBox(height: 8),
                    Text(L.t('pairsBotMemory'), style: text.titleSmall),
                    const SizedBox(height: 4),
                    SegmentedButton<PairsBotLevel>(
                      key: const Key('pp-bot'),
                      segments: [
                        for (final b in PairsBotLevel.values)
                          ButtonSegment(value: b, label: Text(_botName(b), key: Key('pp-bot-${b.name}'))),
                      ],
                      selected: {bot},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) => onBot(v.first),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      bot.memory == null
                          ? L.t('pairsBotRemembersAll')
                          : L.t('pairsBotRemembersN').replaceAll('{n}', '${bot.memory}'),
                      key: const Key('pp-bot-memory'),
                      textAlign: TextAlign.center,
                      style: text.bodySmall,
                    ),
                    // Отступы «Дуэли» плотнее остальных режимов: с выбором «пары/тройки» у неё три
                    // группы выбора, и на 360×640 настройки уходили за 1,1 экрана (замер 07.10: 68 пт).
                    const SizedBox(height: 8),
                  ] else if (mode == PairsMode.levels) ...[
                    Text(
                      '${_faceLabel(rankedGame.faces)} · '
                      '${cfg.pairs} × ${cfg.groupSize} · '
                      '${L.t('pairsLvlFlash').replaceAll('{s}', (cfg.previewMs / 1000).toStringAsFixed(1))}',
                      key: const Key('pp-level-params'),
                      textAlign: TextAlign.center,
                      style: text.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    if (rule != null) ...[
                      Text(rule.$1, key: const Key('правило'), textAlign: TextAlign.center, style: text.titleMedium),
                      const SizedBox(height: 6),
                      Text(rule.$2, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                    ],
                  ] else ...[
                    DropdownButton<PairsFaces>(
                      key: const Key('pp-faces'),
                      value: faces,
                      items: [
                        for (final value in PairsFaces.values)
                          DropdownMenuItem(value: value, child: Text(_faceLabel(value))),
                      ],
                      onChanged: (value) {
                        if (value != null) onFaces(value);
                      },
                    ),
                    SegmentedButton<int>(
                      key: const Key('pp-free-group'),
                      segments: [
                        ButtonSegment(value: 2, label: Text(L.t('pairsDuelPairs'))),
                        ButtonSegment(value: 3, label: Text(L.t('lr_picture_pairs_triple_title'))),
                        ButtonSegment(value: 4, label: Text(L.t('lr_picture_pairs_quad_title'))),
                      ],
                      selected: {group},
                      showSelectedIcon: false,
                      onSelectionChanged: (value) => onGroup(value.single),
                    ),
                    const SizedBox(height: 8),
                    Text(group == 2 ? L.t('pairsCount') : L.t('pairsGroupCount'), style: text.titleSmall),
                    const SizedBox(height: 6),
                    _pairsChips(),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      key: const Key('pp-photo'),
                      contentPadding: EdgeInsets.zero,
                      value: photo,
                      onChanged: (v) => onPhoto(v ?? true),
                      title: Text(L.t('label_photo_memory')),
                      subtitle: Text(L.t('desc_photo_memory'), style: text.bodySmall),
                    ),
                    // Три длительности показа — один сегментный ряд (как выбор бота в «Дуэли»):
                    // фишками «0.5s (Hard)» они вставали в три ряда по 48 пт, и с режимами «Малыши» и
                    // «Дуэль» настройки ушли за 1,1 экрана (замер 07.10 на 360×640: прокрутка 84 пт).
                    // Секунды и готовая тройка «Легко/Средне/Сложно» из словаря — как в вебе.
                    if (photo)
                      SegmentedButton<int>(
                        key: const Key('pp-preview'),
                        segments: [
                          for (final ms in pairsFreePreviewMs)
                            ButtonSegment(
                              value: ms,
                              label: Column(
                                key: Key('pp-preview-$ms'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('${_secs(ms)}${L.t('secShort')}', maxLines: 1, overflow: TextOverflow.ellipsis),
                                  Text(
                                    ms == 500
                                        ? L.t('hard')
                                        : ms == 1500
                                        ? L.t('medium')
                                        : L.t('easy'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                        ],
                        selected: {previewMs},
                        showSelectedIcon: false,
                        onSelectionChanged: (v) => onPreview(v.first),
                      ),
                    const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (lead == null) Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
          child: FilledButton(key: const Key('pp-start'), onPressed: onStart, child: Text(L.t('start'))),
        ),
      ],
    );
  }
}

const _compactCardGap = 4.0;

/// Поле: сетка карт, размер — от поля каркаса (см. [pairsGrid]).
class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.theme,
    required this.phase,
    required this.swapPair,
    required this.height,
    required this.onTap,
    this.caption,
    this.setup = false,
    this.sample = false,
  });

  /// Подпись под полем вместо обычной — в дуэли это чей ход.
  final String? caption;

  final PairsGame game;
  final PairsTheme theme;
  final Phase phase;
  final List<int>? swapPair;
  final double height;
  final void Function(int) onTap;
  final bool setup;
  final bool sample;

  static const _hint = 40.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final grid = pairsGrid(
        groups: game.groups,
        cards: game.cards.length,
        containerWidth: min(c.maxWidth - 16, 480),
        fieldHeight: height,
        bottomReserve: 8,
        hint: _hint,
        gap: _compactCardGap,
        columns: switch (game.cards.length) {
          4 => 2,
          6 || 9 => 3,
          _ => null,
        },
      );
      final board = SizedBox(
        key: setup ? const Key('picture-pairs-setup-field') : null,
        width: grid.width,
        child: Wrap(
          spacing: _compactCardGap,
          runSpacing: _compactCardGap,
          children: [
            for (var i = 0; i < game.cards.length; i++)
              PairCardView(
                index: i,
                card: game.cards[i],
                size: grid.card,
                faces: game.faces,
                theme: theme,
                faceUp: phase == Phase.preview || phase == Phase.revealed || game.cards[i].flipped || game.cards[i].matched ||
                    (sample && (i == 0 || i == 2)),
                lit: swapPair?.contains(i) ?? false,
                onTap: !setup && phase == Phase.play ? () => onTap(i) : null,
                keyPrefix: setup ? 'setup-' : '',
              ),
          ],
        ),
      );
      if (setup) {
        return Padding(
          padding: const EdgeInsets.all(8),
          child: FittedBox(fit: BoxFit.scaleDown, child: board),
        );
      }
      final caption = this.caption ?? (phase == Phase.preview
          ? L.t('label_memorize')
          : switch (game.cfg.groupSize) {
              3 => L.t('lr_picture_pairs_triple_title'),
              4 => L.t('lr_picture_pairs_quad_title'),
              _ => L.t('picturePairsHint'),
            });
      final column = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          board,
          SizedBox(
            height: _hint,
            child: Center(
              child: Text(caption, key: const Key('pp-caption'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
            ),
          ),
        ],
      );
      // На малых окнах при пальце 48 карты выше поля не помещаются — поле прокручивается,
      // а не сжимает карты мельче пальца.
      return Center(
        child: grid.fits ? column : SingleChildScrollView(key: const Key('поле-прокрутка'), child: column),
      );
    });
  }
}

String _faceLabel(PairsFaces faces) => switch (faces) {
      PairsFaces.pictures => L.t('pairsFacePictures'),
      PairsFaces.numbers => L.t('label_digits_numbers'),
      PairsFaces.letters => L.t('label_letters'),
      PairsFaces.icons => L.t('pairsFaceIcons'),
      PairsFaces.dots => L.t('pairsFaceDotPatterns'),
    };

String _faceText(int symbol, PairsFaces faces) => faces == PairsFaces.numbers
    ? '$symbol'
    : 'ABCDFGHJKMNR'[symbol];

const _pairsIcons = [
  Icons.key, Icons.umbrella, Icons.eco, Icons.star, Icons.directions_boat,
  Icons.flight, Icons.favorite, Icons.pets, Icons.music_note, Icons.lightbulb,
  Icons.bolt, Icons.home,
];

// Positions in a 3×3 square. Several designs share the same number of dots.
const _dotPatterns = <List<int>>[
  [4], [0, 8], [2, 6], [0, 2, 7], [3, 4, 5], [1, 4, 7],
  [0, 2, 6, 8], [1, 3, 5, 7], [0, 2, 4, 6, 8], [0, 1, 2, 4, 7],
  [0, 2, 3, 5, 6, 8], [0, 1, 2, 6, 7, 8],
];

class _DotFace extends CustomPainter {
  const _DotFace(this.points, this.color);
  final List<int> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = color;
    final radius = size.shortestSide * .095;
    for (final point in points) {
      canvas.drawCircle(
        Offset((point % 3 + .5) * size.width / 3, (point ~/ 3 + .5) * size.height / 3),
        radius,
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_DotFace old) => old.points != points || old.color != color;
}

/// Карточка двойника ([pairsIsTwin]) — жёлтая. Почему цвет и почему этот: замер у [pairsSpriteOf].
const pairsTwinColor = Color(0xFFFCD34D);

/// Карта поля — ОДНА для партии и для разбора. Разбор, нарисованный «похоже», учил
/// бы не той игре: здесь и картинка, и рубашка, и подсветка обмена — те же.
class PairCardView extends StatelessWidget {
  const PairCardView({
    super.key,
    required this.index,
    required this.card,
    required this.size,
    required this.theme,
    required this.faceUp,
    required this.lit,
    required this.onTap,
    this.faces = PairsFaces.pictures,
    this.marked = false,
    this.keyPrefix = '',
  });

  final int index;
  final PairCard card;
  final double size;
  final PairsTheme theme;
  final bool faceUp;
  final PairsFaces faces;
  final bool lit;
  final VoidCallback? onTap;

  /// Разбор выделяет карты ответа рамкой.
  final bool marked;

  /// У карт разбора свои ключи: разбор открывается поверх партии, и пробе нужно
  /// различать, чью карту она читает. Префикс латиницей: русский литерал вне Key('…')
  /// гейт ui_text_debt считает зашитым текстом интерфейса.
  final String keyPrefix;

  Widget _faceContent(ColorScheme scheme) {
    final symbol = pairsSpriteOf(card.symbol);
    final ink = card.matched ? const Color(0xFF102414) : scheme.onSurface;
    return switch (faces) {
      PairsFaces.pictures => Image.asset(theme.sprites[symbol], fit: BoxFit.contain),
      PairsFaces.numbers || PairsFaces.letters => Center(
          child: FittedBox(child: Text(
            _faceText(symbol, faces),
            style: TextStyle(color: ink, fontSize: size * .62, fontWeight: FontWeight.w700),
          )),
        ),
      PairsFaces.icons => Icon(_pairsIcons[symbol], color: ink, size: size * .66),
      PairsFaces.dots => Padding(
          padding: EdgeInsets.all(size * .12),
          child: CustomPaint(painter: _DotFace(_dotPatterns[symbol], ink), child: const SizedBox.expand()),
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Widget face = faceUp
        ? Container(
            key: Key('$keyPrefixлицо$index'),
            decoration: BoxDecoration(
              color: card.matched
                  ? const Color(0xFF22C55E)
                  : pairsIsTwin(card.symbol)
                      ? pairsTwinColor
                      : scheme.surface,
              border: marked ? Border.all(color: scheme.primary, width: 4) : null,
              borderRadius: BorderRadius.circular(10),
            ),
            padding: EdgeInsets.all(size * 0.06),
            child: _faceContent(scheme),
          )
        : Container(
            key: lit ? Key('$keyPrefixобмен$index') : null,
            decoration: BoxDecoration(
              color: theme.back,
              borderRadius: BorderRadius.circular(10),
              // Подсвеченная пара: толстая рамка и значок обмена — одной рамки на
              // девяти цветах рубашек мало.
              border: Border.all(color: lit ? const Color(0xFFFDE047) : Colors.white24, width: lit ? 4 : 1),
            ),
            child: Icon(lit ? Icons.swap_horiz : theme.icon, color: Colors.white70, size: size * (lit ? 0.42 : 0.32)),
          );
    // Карта для скринридера — как у веба (picture-pairs.tsx, a11yLabel): закрытую называем
    // только номером, иначе игра теряет смысл; открытую — номером и картинкой, собранную — ещё
    // и «найдена». Ключи — каждый своим L.t: сборщик словаря видит только литералы.
    final open = card.flipped || card.matched;
    final faceName = faces == PairsFaces.numbers || faces == PairsFaces.letters
        ? _faceText(pairsSpriteOf(card.symbol), faces)
        : '${card.symbol + 1}';
    final label = open
        ? '${L.t('a11yCard')} ${index + 1}, $faceName${card.matched ? ', ${L.t('a11yFound')}' : ''}'
        : '${L.t('a11yCard')} ${index + 1}';
    return Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      // Подпись своя, поэтому дочерние узлы не читаются, — и тогда нажатие отдаём сами.
      onTap: onTap,
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(key: Key('$keyPrefixкарта$index'), onTap: onTap, child: face),
        ),
      ),
    );
  }
}

/// Доска разбора: карты той же игры, в той же раскладке.
class PairsLessonArt extends StatelessWidget {
  const PairsLessonArt({
    super.key,
    required this.game,
    required this.theme,
    this.marked = const [],
    this.swapPair,
  });

  /// Партия, из которой взят пример: её колода и уровень.
  final PairsGame game;
  final PairsTheme theme;

  /// Карты ответа — места одной группы.
  final List<int> marked;

  /// Пара, которая меняется местами: тогда карты лежат рубашкой вверх.
  final List<int>? swapPair;

  @override
  Widget build(BuildContext context) {
    const cols = 4;
    const side = 52.0;
    return SizedBox(
      width: cols * side + (cols - 1) * _compactCardGap,
      child: Wrap(
        spacing: _compactCardGap,
        runSpacing: _compactCardGap,
        children: [
          for (var i = 0; i < game.cards.length; i++)
            PairCardView(
              index: i,
              card: game.cards[i],
              size: side,
              theme: theme,
              faceUp: swapPair == null,
              lit: swapPair?.contains(i) ?? false,
              marked: marked.contains(i),
              onTap: null,
              keyPrefix: 'lesson-',
              faces: game.faces,
            ),
        ],
      ),
    );
  }
}

/// Примеры разбора — ИЗ ГЕНЕРАТОРА САМОЙ ИГРЫ: колоды тянет `PairsGame`, уровень задаёт
/// размер группы, обмены — ось с L22 (`pairsVolumeTop`).
///
/// Четыре приёма, и каждый про то, на чём здесь ошибаются:
/// · места, а не картинки — на показе картинка привязывается к месту (L1, пары);
/// · группа целиком — у троек и четвёрок держать ВСЕ места одной картинки (L10);
/// · обмен — подсвеченная пара переехала, перенести картинку в памяти (с L22);
/// · похожие пары — картинку держать вместе с цветом карточки («Малыши» с четвёртой ступени).
List<DemoTrial> pairsLessonTrials(PairsTheme theme, {Random? rnd}) {
  final r = rnd ?? Random(930);
  final pairs = PairsGame(level: 1, rnd: r);
  final triples = PairsGame(level: 10, rnd: r);
  // Колода двойников — генератором «Малышей», на малом поле: две картинки, у каждой обычная
  // и жёлтая пара.
  const twinStep = (pairs: 4, twins: 2);
  final twins = PairsGame(level: 1, cfg: pairsKidsCfg(twinStep), deck: pairsKidsDeck(twinStep, r), rnd: r);
  final twinSymbol = twins.cards.map((c) => c.symbol).firstWhere(pairsIsTwin);
  List<int> placesOf(PairsGame g, int symbol) =>
      [for (var i = 0; i < g.cards.length; i++) if (g.cards[i].symbol == symbol) i];
  final closed = [for (var i = 0; i < pairs.cards.length; i++) i];
  final a = closed[r.nextInt(closed.length)];
  final rest = closed.where((c) => c != a).toList();
  final b = rest[r.nextInt(rest.length)];
  return [
    DemoTrial(
      text: '',
      rule: L.t('teachPicturePairsPlaces'),
      art: PairsLessonArt(game: pairs, theme: theme, marked: placesOf(pairs, pairs.cards.first.symbol)),
    ),
    DemoTrial(
      text: '',
      rule: L.t('teachPicturePairsGroup'),
      art: PairsLessonArt(game: triples, theme: theme, marked: placesOf(triples, triples.cards.first.symbol)),
    ),
    DemoTrial(
      text: '',
      rule: L.t('teachPicturePairsSwap'),
      art: PairsLessonArt(game: pairs, theme: theme, swapPair: [a, b]),
    ),
    DemoTrial(
      text: '',
      rule: L.t('teachPicturePairsTwins'),
      art: PairsLessonArt(game: twins, theme: theme, marked: placesOf(twins, twinSymbol)),
    ),
  ];
}
