/// «ДВОРЕЦ ПАМЯТИ» НА ОБЩЕМ КАРКАСЕ.
///
/// 🔴 РАСКЛАДКА ПЕРЕНЕСЕНА ВМЕСТЕ С ПРАВИЛАМИ, А НЕ ПРИДУМАНА ЗАНОВО. В числах
/// веб-версии (`placeLayout.ts`) лежат починки по отчётам, и потерять их при
/// переезде значит вернуть жалобы:
/// · отзыв afa77c5a (02.09.2026) «бегаешь между двумя страницами целую игру» —
///   лента предметов и сцена мест обязаны быть видны ОДНОВРЕМЕННО, поэтому
///   лента горизонтальная (76 точек), плитка места компактная (86), а на
///   больших уровнях колонок четыре, а не три;
/// · два отчёта NZT-48 «нихуя не понятно по смыслу игры» — предмет на первых
///   трёх уровнях подписан ИМЕНЕМ внутри плитки: человек связывает с местом
///   слово, а не «оранжевый ромб», иначе на опросе вход и выход стоят на разных
///   носителях;
/// · в фазе изучения имя предмета обязательно ВСЕГДА: на опросе кандидатов
///   показывают подписанными, и выученный «зелёный кружок» пришлось бы называть
///   словом, которого человек не читал.
///
/// ⚠️ Номер места виден в фазе маршрута всегда, а вне её — только пока маршрут
/// постоянен (до пятого уровня). С шестого номер на плитке сделал бы
/// перемешивание маршрута бессмысленным: порядок читался бы прямо с экрана.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../shell/answer_feedback.dart';
import '../../shell/app_haptics.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/trail_checkpoint.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_shell.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_map.dart';
import '../../shell/level_result.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../mnemonics_practice/content.dart';
import '../mnemonics_practice/household_item_art.dart';
import 'lesson.dart';
import 'model.dart';
import 'resume.dart';

/// Числа раскладки — те же, что в вебе (`PLACE_LAYOUT`).
class PalaceLayout {
  static const double sceneGap = 6;
  static const double routeTile = 62;
  static const double placeTile = 86;
  static const double studyTile = 110;
  static const double itemTile = 76;
  static const double itemGap = 10;
  static const double locusMinWidth = 56;
  static const double locusMaxWidth = 132;

  /// Колонок в сцене мест: в размещении четвёртая колонка снимает целую строку,
  /// без которой фаза не влезает в экран; маршруту и изучению платить нечем.
  static int columns(int lociCount, String phase) =>
      phase != 'place' ? 3 : (lociCount > 6 ? 4 : 3);

  static double tileHeight(String phase) => phase == 'route'
      ? routeTile
      : phase == 'study'
          ? studyTile
          : placeTile;
}

/// До какого уровня предмет в ленте подписан именем. Решение Дениса 06.09.2026.
const int palaceLabelledLevels = 3;

bool palaceShowsItemNames(int level) => level <= palaceLabelledLevels;

class MemoryPalaceScreen extends StatefulWidget {
  const MemoryPalaceScreen({super.key, required this.state, this.content});

  final SharedState state;

  /// Подставляется пробой: она не ходит в ассеты.
  final MemoryPalaceContent? content;

  @override
  State<MemoryPalaceScreen> createState() => _MemoryPalaceScreenState();
}

class _MemoryPalaceScreenState extends State<MemoryPalaceScreen> with WidgetsBindingObserver {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  bool _settled = false;
  bool _counted = false;
  late final bool _personal = showPersonalGameHome(true);
  MemoryPalaceContent? _content;
  MemoryPalaceSession? _session;
  bool _booting = true;

  int get _now => DateTime.now().millisecondsSinceEpoch;

  /// 🔴 НЕДОИГРАННАЯ ПАРТИЯ (задача 1077f0ae). Запись в ОБЩЕМ ключе с веб-половиной — форма снимка
  /// веб-сессии (`resume.dart`, эталон memory-palace-resume-reference.json). До 30.09.2026 не было:
  /// свернул приложение посреди раскладки — партия начиналась заново.
  late final ResumeStore _resume = ResumeStore(widget.state, memoryPalaceGameId, memoryPalaceResumeVersion);
  GameTimer? _saveTimer;
  Map<String, Object?>? _savedRaw;
  ({MemoryPalaceSession session, String seed, int level})? _savedPreview;
  bool _savedSelected = false;
  late final _practiceContent = MnemonicsPracticeContent.load();
  MnemonicsPracticeContent? _homePractice;
  int _homeRound = 0;
  final Random _random = Random();
  late final _trail = TrailCheckpoint.current(widget.state, host: 'mnemonics_trail');

  /// Уровень текущей партии: поднятой — из снимка, новой — из адреса (шаг зарядки, вызов дня)
  /// или личный. Веб: `num('level', lvl.level)` — «уровень из адреса важнее сохранённого».
  int _partyLevel = 1;

  /// Открыто для пробы: живая партия (зерно теперь свежее на каждый заход — вычислить её снаружи нельзя).
  MemoryPalaceSession? get session => _session;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ladder = LevelLadder(
      gameId: 'memory_palace',
      store: SharedLevelStore(widget.state),
      maxLevel: memoryPalaceLevels,
    );
    _boot();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flush();   // экран сносят — дописать партию сразу, а не через задержку
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  /// Приложение свернули — ровно тот случай, ради которого запись и существует.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _flush();
  }

  Future<void> _boot() async {
    final content = widget.content ??
        MemoryPalaceContent.fromJsonString(await rootBundle.loadString('assets/memory-palace.json'));
    // Бета-язык ложится поверх английских подписей здесь: модель читают скрипты без Flutter.
    if (widget.content == null) content.strings['en'] = L.module('memory-palace', content.strings['en']!);
    await _ladder.load();
    // Шаг зарядки старую партию не поднимает: она подменила бы уровень шага (как в вебе).
    final saved = _personal ? _resume.peek() : null;
    if (!mounted) return;
    final live = memoryPalaceRestore(saved, _now);
    final trailAttempt = memoryPalaceRestore(_trail?.read(), _now);
    setState(() {
      _content = content;
      _booting = false;
      _newRound();
      if (live != null) {
        // The reconstructed board is preview data, not a running session.
        live.session.startedAt = null;
        _savedRaw = saved;
        _savedPreview = live;
        _savedSelected = true;
      }
      if (trailAttempt != null &&
          trailAttempt.level == _partyLevel &&
          trailAttempt.seed == _session?.round.seed) {
        _session = trailAttempt.session;
      } else if (GamePreset.autostart) {
        _session?.start(_now);
      }
    });
  }

  void _startFromHome() {
    // Rebase the clock at the button press so browsing the game home is free.
    final live = _savedSelected ? memoryPalaceRestore(_savedRaw, _now) : null;
    if (live == null && _savedPreview != null) unawaited(_resume.clear());
    setState(() {
      _savedRaw = null;
      _savedPreview = null;
      _savedSelected = false;
      if (live == null) {
        _session?.start(_now);
      } else {
        _ladder.restoreAttemptLevel(live.level);
        _session = live.session;
        _partyLevel = live.level;
      }
    });
  }

  void _openHouseholdPractice(MnemonicsPracticeContent content) {
    _homePractice = content;
    _homeRound = 0;
    _playHouseholdRound(content);
  }

  void _playHouseholdRound(MnemonicsPracticeContent content) {
    final stock = _content!;
    final itemsById = {for (final item in stock.items) item.id: item};
    final practice = MemoryPalaceContent(
      route: content.householdRoute,
      items: [
        for (final id in content.householdRounds[_homeRound]) itemsById[id]!,
      ],
    );
    _answerFeedback.clear();
    setState(() {
      _partyLevel = 1;
      _session = MemoryPalaceSession.create(
        practice,
        'household-practice-$_homeRound',
        _partyLevel,
      )..start(_now);
    });
  }

  void _closeHouseholdPractice() {
    setState(() {
      _homePractice = null;
      _newRound();
    });
  }

  void _newRound() {
    final c = _content;
    if (c == null) return;
    _settled = false;
    _counted = false;
    _answerFeedback.clear();
    _partyLevel = GamePreset.num('level', _ladder.level).clamp(1, memoryPalaceLevels);
    // Зерно свежее на каждый заход (веб: makeSeed/makeNonce) — повтор раскладки мерил бы узнавание.
    final trail = _trail;
    final seed = trail == null
        ? memoryPalaceSeed(_partyLevel, _now, _random.nextDouble())
        : 'mnemonics-trail-${trail.seed}';
    _session = MemoryPalaceSession.create(c, seed, _partyLevel);
  }

  /// Партия изменилась — отложенная запись перезаводится (веб: createPartySaver): подряд идущие
  /// касания дают ОДНУ запись, и пишется ПОСЛЕДНЕЕ состояние, а не первое.
  void _changed() {
    if (_homePractice != null || (!_personal && _trail == null)) return;
    _saveTimer?.cancel();
    // Игровые часы (храповик game_clock_discipline): на паузе запись ждёт, а уход в фон и снос
    // экрана дописывают партию сразу (`didChangeAppLifecycleState`, `dispose`).
    _saveTimer = gameTimeout(memoryPalaceResumeDebounce, _flush);
  }

  void _flush() {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (_homePractice != null || (!_personal && _trail == null)) return;
    final snap = memoryPalaceSnapshot(_session, _partyLevel, _now);
    if (snap == null) return;
    final trail = _trail;
    if (trail != null) {
      if (!LessonUsed.inRound) unawaited(trail.save(snap));
    } else {
      unawaited(_resume.save(snap));
    }
  }

  void _act(VoidCallback action) {
    setState(action);
    _changed();
  }

  /// «Заново» — новая партия со свежим зерном (веб: start()), недоигранная запись стирается.
  void _restart() {
    if (_homePractice case final content?) {
      _playHouseholdRound(content);
      return;
    }
    _saveTimer?.cancel();
    if (_personal) unawaited(_resume.clear());
    unawaited(_trail?.clear());
    setState(() {
      _newRound();
      _session?.start(_now);
    });
  }

  Future<void> _finish(MemoryPalaceMetrics m) async {
    if (_homePractice != null) return;
    // Партия доиграна — незаконченной больше нет, иначе «Продолжить» звало бы в закрытый маршрут.
    _saveTimer?.cancel();
    final s = _session;
    if (_personal) await _resume.clear();
    await _trail?.clear();
    final seconds = (m.durationMs / 1000).round();
    var counted = false;
    if (m.passed) {
      counted = await _ladder.win(score: m.score, timeSeconds: seconds, errors: m.errors, mode: 'level');
    } else {
      await _ladder.fail(score: m.score, timeSeconds: seconds, errors: m.errors, mode: 'level');
    }
    if (mounted && identical(_session, s)) {
      setState(() {
        _counted = counted;
        _settled = true;
      });
    }
  }

  void _step(void Function(MemoryPalaceSession s) action) {
    final s = _session;
    if (s == null) return;
    final direction = s.currentDirection;
    final index = s.recallIndex;
    final responses = direction == 'reverse' ? s.reverseResponses : s.forwardResponses;
    final before = responses.length;
    final expected = direction == null
        ? null
        : s.finalizedPlacements?[direction == 'forward' ? index : s.round.lociCount - 1 - index];
    setState(() => action(s));
    if (direction != null && responses.length > before) {
      final right = responses.last == expected;
      unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    }
    _changed();
    final r = s.result;
    if (s.phase == MemoryPalacePhase.result && r != null) _finish(r);
  }

  /// Тексты разбора — из словаря, теми же ключами, что зовёт веб-учитель.
  String _teach(String key, Map<String, String> args) {
    var out = switch (key) {
      'teachPalaceIntro' => L.t('teachPalaceIntro'),
      'teachPalaceLinkFirst' => L.t('teachPalaceLinkFirst'),
      'teachPalaceLink' => L.t('teachPalaceLink'),
      'teachPalaceWalk' => L.t('teachPalaceWalk'),
      'teachPalaceRecall' => L.t('teachPalaceRecall'),
      'teachPalaceBack' => L.t('teachPalaceBack'),
      _ => L.t('teachPalaceDone'),
    };
    for (final e in args.entries) {
      out = out.replaceAll('{${e.key}}', e.value);
    }
    return out;
  }

  Future<void> _openLesson() async {
    final s = _session;
    final c = _content;
    if (s == null || c == null) return;
    final round = s.round;
    final steps = palaceLessonSteps(say: _teach, round: round, locale: L.locale);
    if (steps.isEmpty) return;
    LessonUsed.mark();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: c.s(L.locale, 'title'),
        steps: steps,
        board: (context, side, i) {
          final card = steps[i.clamp(0, steps.length - 1)].payload as PalaceCard;
          final n = card.layout.length;
          // Места идут в ряд по маршруту: порядок мест и есть порядок предметов,
          // и показывать их сеткой значило бы стереть дорогу.
          final w = (side / (n < 1 ? 1 : n)) - 6;
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var k = 0; k < n; k += 1)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: PalaceLocusTile(
                    locus: round.loci[k],
                    width: w < 24 ? 24 : w,
                    height: side * 0.7,
                    phase: 'study',
                    locale: L.locale,
                    item: card.layout[k] == null ? null : round.item(card.layout[k]!),
                    selected: card.place == k,
                    showOrder: true,
                  ),
                ),
            ],
          );
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    final c = _content;
    if (_booting || s == null || c == null) {
      return GameShell(
        title: _content?.s(L.locale, 'title') ?? '',
        field: (context, h) => const Center(child: CircularProgressIndicator()),
      );
    }
    final home = _personal && s.phase == MemoryPalacePhase.rules;
    final saved = home && _savedSelected ? _savedPreview : null;
    final shown = saved?.session ?? s;
    final practice = _homePractice;
    final phaseInFooter = practice != null &&
        GameShell.auroraFrameOf(context) != null;
    return GameShell(
      title: practice?.text('householdTitle') ?? c.s(L.locale, 'title'),
      levelMap: practice == null,
      onBack: practice == null ? null : _closeHouseholdPractice,
      allowPause: !home,
      startAction: home ? GameStartAction(
        key: const ValueKey('mp-start'),
        label: saved == null ? c.s(L.locale, 'start') : L.t('exitConfirmStay'),
        onTap: _startFromHome,
      ) : null,
      onRules: practice?.showRules(
        context,
        titleKey: 'householdTitle',
        ruleKey: 'householdRules',
      ),
      onLesson: practice == null ? _openLesson : null,
      hud: [
        if (practice == null)
          HudItem(label: L.t('level'), value: '${saved?.level ?? _partyLevel}', icon: Icons.flag_outlined)
        else
          HudItem(
            label: L.t('pgStudyPractice'),
            value: '${_homeRound + 1}/${practice.householdRounds.length}',
            icon: Icons.school_outlined,
          ),
        HudItem(label: c.s(L.locale, 'route'), value: '${shown.round.lociCount}', icon: Icons.route_outlined),
        HudItem(label: c.s(L.locale, _phaseKey(shown.phase)), value: _progress(shown), icon: Icons.checklist_outlined),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _field(context, s, c, h),
      ),
      auxRow: AuxBar(children: [
        AuxAction(
          // Тот же обработчик, что «Заново» в паузе — под «Авророй» только в паузе.
          inPause: true,
          icon: Icons.refresh,
          label: c.s(L.locale, 'restart'),
          onPressed: _restart,
        ),
        if (phaseInFooter) _householdPhaseAction(s, c),
      ]),
      toolbar: home || phaseInFooter
          ? null
          : practice == null
              ? _toolbar(context, s, c)
              : SizedBox(height: 68, child: _toolbar(context, s, c)),
      pauseActions: [
        PauseAction(
          label: c.s(L.locale, 'restart'),
          icon: Icons.refresh,
          onPressed: _restart,
        ),
      ],
    );
  }

  String _phaseKey(MemoryPalacePhase phase) {
    if (_homePractice != null) {
      return switch (phase) {
        MemoryPalacePhase.rules => 'rulesTitle',
        MemoryPalacePhase.route => 'routeTitle',
        MemoryPalacePhase.place => 'placeTitle',
        MemoryPalacePhase.study => 'studyTitle',
        MemoryPalacePhase.recallForward => 'forward',
        MemoryPalacePhase.transition || MemoryPalacePhase.recallReverse => 'reverse',
        MemoryPalacePhase.paused => 'pause',
        MemoryPalacePhase.result => 'resultTitle',
      };
    }
    switch (phase) {
      case MemoryPalacePhase.route:
        return 'route';
      case MemoryPalacePhase.place:
        return 'place';
      case MemoryPalacePhase.study:
        return 'study';
      case MemoryPalacePhase.recallReverse:
        return 'recallReverse';
      case MemoryPalacePhase.result:
        return 'result';
      default:
        return 'recallForward';
    }
  }

  String _progress(MemoryPalaceSession s) {
    if (s.phase == MemoryPalacePhase.place) {
      final placed = s.placements.where((x) => x != null).length;
      return '$placed/${s.round.lociCount}';
    }
    if (s.phase == MemoryPalacePhase.recallForward || s.phase == MemoryPalacePhase.recallReverse) {
      return '${s.currentResponses.length}/${s.round.lociCount}';
    }
    return '${s.round.lociCount}';
  }

  /* ─────────────────────────── поле ─────────────────────────── */

  Widget _field(BuildContext context, MemoryPalaceSession s, MemoryPalaceContent c, double h) {
    final scheme = Theme.of(context).colorScheme;
    switch (s.phase) {
      case MemoryPalacePhase.rules:
        final saved = _savedSelected ? _savedPreview : null;
        return _Pad(
          height: h,
          child: SingleChildScrollView(
            child: Column(children: [
              if (_personal)
                GameSetupLead(
                  slug: 'memory-palace', icon: Icons.route_outlined,
                  previewHeight: 220,
                  preview: Padding(
                    key: Key('memory-palace-setup-field-${saved?.level ?? _partyLevel}'),
                    padding: const EdgeInsets.all(8),
                    child: saved != null ? _savedField(context, saved.session, c) : _lociScene(
                      context,
                      MemoryPalaceSession.create(c, 'palace-preview-$_partyLevel', _partyLevel),
                      c, 'route', preview: true,
                    ),
                  ),
                  trail: LadderSetupTrail(
                    ladder: _ladder,
                    current: saved?.level ?? _partyLevel,
                    onPick: (level) => setState(() {
                      _savedSelected = false;
                      _ladder.selectForSetup(level);
                      _newRound();
                    }),
                  ),
                ),
              if (_personal)
                MnemonicsPracticeEntry(
                  key: const ValueKey('mp-household-practice'),
                  content: _practiceContent,
                  titleKey: 'householdTitle',
                  hintKey: 'householdHint',
                  art: 'assets/championship_art/practice-household.webp',
                  onStart: _openHouseholdPractice,
                ),
              if (_savedPreview != null)
                TextButton(
                  key: const Key('mp-resume-choice'),
                  onPressed: () => setState(() => _savedSelected = !_savedSelected),
                  child: Text(_savedSelected ? L.t('sdkNewGame') : L.t('exitConfirmStay')),
                ),
              Text(c.s(L.locale, 'rulesTitle'), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(c.s(L.locale, 'rulesBody'), textAlign: TextAlign.center),
            ]),
          ),
        );
      case MemoryPalacePhase.route:
        return _Pad(
          height: h,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(c.s(L.locale, 'routeBody'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Flexible(child: _lociScene(context, s, c, 'route')),
          ]),
        );
      case MemoryPalacePhase.place:
        return _Pad(
          height: h,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            // 🔴 ЛЕНТА И СЦЕНА — ОДНОВРЕМЕННО. Именно их разлучение и вызвало
            // жалобу «бегаешь между двумя страницами целую игру».
            SizedBox(height: PalaceLayout.itemTile, child: _itemStrip(context, s, c)),
            const SizedBox(height: 8),
            Flexible(child: _lociScene(context, s, c, 'place')),
          ]),
        );
      case MemoryPalacePhase.study:
        return _Pad(
          height: h,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(c.s(L.locale, 'studyBody'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Flexible(child: _lociScene(context, s, c, 'study')),
          ]),
        );
      case MemoryPalacePhase.recallForward:
      case MemoryPalacePhase.recallReverse:
        final locus = s.currentRecallLocus;
        return _Pad(
          height: h,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(
              c.s(L.locale, s.phase == MemoryPalacePhase.recallForward
                  ? (_homePractice == null ? 'recallForward' : 'forward')
                  : (_homePractice == null ? 'recallReverse' : 'reverse')),
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            if (_homePractice != null && locus != null)
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(_householdIcon(locus.motif)),
                const SizedBox(width: 6),
                Flexible(child: Text(locus.title(L.locale),
                    style: Theme.of(context).textTheme.titleLarge)),
              ])
            else
              Text(locus?.title(L.locale) ?? '',
                  style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            Flexible(child: _candidates(context, s, c)),
          ]),
        );
      case MemoryPalacePhase.transition:
        return _Pad(
          height: h,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.swap_vert, size: 40, color: scheme.primary),
            const SizedBox(height: 10),
            Text(c.s(L.locale, _homePractice == null ? 'recallReverse' : 'transitionTitle'),
                style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          ]),
        );
      case MemoryPalacePhase.result:
        // Итог — общий каркаса ([LevelResult], задача e90a53d5): «дальше» сразу начинает новый круг
        // (раньше кнопка уводила на экран правил), точность опроса в обе стороны — в подробностях.
        final m = s.result!;
        if (_homePractice case final practice?) {
          final last = _homeRound + 1 == practice.householdRounds.length;
          return _Pad(
            height: h,
            child: LevelResult.adapt(ReportOutcomeAdapter(
              title: L.t('pgStudyPractice'),
              goalMet: m.passed,
              score: '${L.t('score')}: ${m.score}',
              action: GameResultAction(
                key: const ValueKey('mp-household-next'),
                label: L.t(last ? 'restart' : 'nextLabel'),
                icon: last ? Icons.replay : Icons.arrow_forward,
                onTap: () {
                  _homeRound = (_homeRound + 1) % practice.householdRounds.length;
                  _playHouseholdRound(practice);
                },
              ),
              moreActions: [
                GameResultAction(
                  label: L.t('settings'),
                  icon: Icons.tune_outlined,
                  onTap: _closeHouseholdPractice,
                ),
              ],
            )),
          );
        }
        return _Pad(
          height: h,
          child: LevelResult.rankedRound(
            passed: m.passed,
            playedLevel: m.level,
            ladder: _ladder,
            countedWin: _counted,
            settled: _settled,
            score: '${L.t('score')}: ${m.score}',
            details: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${c.s(L.locale, 'recallForward')}: ${(m.forwardLocationAccuracy * m.lociCount).round()}/${m.lociCount}',
                  textAlign: TextAlign.center),
              Text('${c.s(L.locale, 'recallReverse')}: ${(m.reverseLocationAccuracy * m.lociCount).round()}/${m.lociCount}',
                  textAlign: TextAlign.center),
            ]),
            next: _restart,
            settings: () => setState(_newRound),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  /// 🔴 ПОЛЕ ФАЗЫ — ПО ЦЕНТРУ, А НЕ ПРИЖАТО К ВЕРХУ (отзыв 9d1113ed, 10.10.2026:
  /// «зачем всё вверху, а не по центру? плохо видно»). Колонка фазы центрируется,
  /// сцена мест и кандидаты опроса стоят во `Flexible`, а не в `Expanded`: помещаются —
  /// группа «подпись + лента + места» встаёт по центру поля ВМЕСТЕ (лента не отрывается
  /// от мест — жалоба afa77c5a), не помещаются — занимают остаток и прокручиваются.
  /// Сцена мест. Ширина плитки — доля строки, как в вебе: пиксели на узком
  /// экране дают две колонки вместо трёх, и сетка снова растёт вверх.
  Widget _lociScene(BuildContext context, MemoryPalaceSession s, MemoryPalaceContent c, String phase, {bool preview = false}) {
    final columns = PalaceLayout.columns(s.round.lociCount, phase);
    return LayoutBuilder(builder: (context, box) {
      final width = ((box.maxWidth - (columns - 1) * PalaceLayout.sceneGap) / columns)
          .clamp(PalaceLayout.locusMinWidth, PalaceLayout.locusMaxWidth);
      final tiles = Wrap(
          spacing: PalaceLayout.sceneGap,
          runSpacing: PalaceLayout.sceneGap,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < s.round.loci.length; i += 1)
              PalaceLocusTile(
                key: ValueKey('${preview ? 'setup-' : ''}locus-$i'),
                locus: s.round.loci[i],
                width: width,
                height: PalaceLayout.tileHeight(phase),
                phase: phase,
                placeIcon: _homePractice == null ? null : _householdIcon(s.round.loci[i].motif),
                householdArt: _homePractice != null && !preview,
                locale: L.locale,
                item: phase == 'route' ? null : s.round.item(s.placements[i] ?? ''),
                selected: s.selectedLocusIndex == i,
                // Номер вне фазы маршрута — только пока маршрут постоянен.
                showOrder: phase == 'route' || !memoryPalaceRouteIsShuffled(s.round.level),
                onTap: !preview && phase == 'place' ? () => _act(() => s.selectLocus(i)) : null,
              ),
          ],
        );
      return preview
          ? FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: box.maxWidth, child: tiles))
          : SingleChildScrollView(child: tiles);
    });
  }

  /// Лента предметов: ГОРИЗОНТАЛЬНАЯ и одной строкой при любом их числе.
  Widget _itemStrip(BuildContext context, MemoryPalaceSession s, MemoryPalaceContent c) {
    final placed = s.placements.whereType<String>().toSet();
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: s.round.targetItems.length,
      separatorBuilder: (_, _) => const SizedBox(width: PalaceLayout.itemGap),
      itemBuilder: (context, i) {
        final item = s.round.targetItems[i];
        return _ItemTile(
          key: ValueKey('item-${item.id}'),
          item: item,
          locale: L.locale,
          size: PalaceLayout.itemTile,
          dimmed: placed.contains(item.id),
          selected: s.selectedItemId == item.id,
          showName: palaceShowsItemNames(s.round.level),
          householdArt: _homePractice != null,
          onTap: () => _act(() => s.selectItem(item.id)),
        );
      },
    );
  }

  /// A recall preview uses only the prompt and candidates, never the studied placements.
  Widget _savedField(BuildContext context, MemoryPalaceSession s, MemoryPalaceContent c) {
    return switch (s.phase) {
      MemoryPalacePhase.place => _lociScene(context, s, c, 'place', preview: true),
      MemoryPalacePhase.study => _lociScene(context, s, c, 'study', preview: true),
      MemoryPalacePhase.recallForward || MemoryPalacePhase.recallReverse =>
        FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(s.currentRecallLocus?.title(L.locale) ?? '', textAlign: TextAlign.center),
                const SizedBox(height: 8),
                _candidates(context, s, c, preview: true),
              ],
            ),
          ),
        ),
      _ => Text(c.s(L.locale, _phaseKey(s.phase)), textAlign: TextAlign.center),
    };
  }

  /// Кандидаты опроса — ПОЛНОЙ плиткой, с подписью: спрашивают словом.
  Widget _candidates(BuildContext context, MemoryPalaceSession s, MemoryPalaceContent c, {bool preview = false}) {
    final used = s.currentResponses.toSet();
    final household = _homePractice != null && !preview;
    Widget choices(double size, double gap) => Wrap(
        spacing: gap,
        runSpacing: gap,
        alignment: WrapAlignment.center,
        children: [
          for (final item in s.round.recallCandidates)
            _ItemTile(
              key: ValueKey('${preview ? 'setup-' : ''}candidate-${item.id}'),
              item: item,
              locale: L.locale,
              size: size,
              dimmed: used.contains(item.id),
              selected: false,
              showName: true,
              householdArt: household,
              onTap: preview || used.contains(item.id) ? null : () => _step((x) => x.selectRecallItem(item.id, _now)),
            ),
        ],
    );
    if (!household) {
      final original = choices(PalaceLayout.itemTile, PalaceLayout.itemGap);
      return preview ? original : SingleChildScrollView(child: original);
    }
    return LayoutBuilder(
      builder: (context, bounds) {
        // Four columns fit seven objects in two rows on a compact phone.
        // Large text keeps the full-size, vertically scrollable tiles.
        const gap = 6.0;
        final compact = bounds.maxWidth >= 254 &&
            bounds.maxWidth < 360 &&
            MediaQuery.textScalerOf(context).scale(12) <= 15;
        final size = compact
            ? ((bounds.maxWidth - gap * 3) / 4).floorToDouble()
            : PalaceLayout.itemTile;
        return SingleChildScrollView(
          key: const Key('household-candidate-scroll'),
          child: choices(size, gap),
        );
      },
    );
  }

  /* ─────────────────────────── ряд под полем ─────────────────────────── */

  Widget _householdPhaseAction(MemoryPalaceSession s, MemoryPalaceContent c) {
    final phase = switch (s.phase) {
      MemoryPalacePhase.route =>
        ('mp-to-place', 'placeTitle', Icons.arrow_forward, s.continueToPlacement),
      MemoryPalacePhase.place => (
        'mp-confirm', 'studyPlacements', Icons.check,
        s.placementComplete ? s.confirmPlacements : null,
      ),
      MemoryPalacePhase.study =>
        ('mp-to-recall', 'startRecall', Icons.play_arrow, s.startRecall),
      MemoryPalacePhase.transition =>
        ('mp-to-reverse', 'continueReverse', Icons.arrow_forward, s.continueToReverse),
      _ => null,
    };
    final (key, label, icon, action) = phase ?? ('', '', Icons.arrow_forward, null);
    // Keep the same measured footer while the player is recalling items.
    return Visibility(
      visible: phase != null,
      maintainState: true,
      maintainAnimation: true,
      maintainSize: true,
      child: AuxAction(
        key: phase == null ? null : ValueKey(key),
        icon: icon,
        label: phase == null ? '' : c.s(L.locale, label),
        auroraCaptionHeight: 16,
        onPressed: action == null ? null : () {
          unawaited(AppHaptics(widget.state).selection());
          _act(action);
        },
      ),
    );
  }

  Widget? _toolbar(BuildContext context, MemoryPalaceSession s, MemoryPalaceContent c) {
    Widget bar(Widget child) => Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 12), child: child);
    switch (s.phase) {
      case MemoryPalacePhase.rules:
        return bar(FilledButton.icon(
          key: const ValueKey('mp-start'),
          onPressed: () => _act(() => s.start(_now)),
          icon: const Icon(Icons.play_arrow),
          label: Text(c.s(L.locale, 'start')),
        ));
      case MemoryPalacePhase.route:
        return bar(FilledButton.icon(
          key: const ValueKey('mp-to-place'),
          onPressed: () => _act(s.continueToPlacement),
          icon: const Icon(Icons.arrow_forward),
          label: Text(c.s(L.locale, 'placeTitle')),
        ));
      case MemoryPalacePhase.place:
        return bar(FilledButton.icon(
          key: const ValueKey('mp-confirm'),
          onPressed: s.placementComplete ? () => _act(s.confirmPlacements) : null,
          icon: const Icon(Icons.check),
          label: Text(c.s(L.locale, 'studyTitle')),
        ));
      case MemoryPalacePhase.study:
        return bar(FilledButton.icon(
          key: const ValueKey('mp-to-recall'),
          onPressed: () => _act(s.startRecall),
          icon: const Icon(Icons.help_outline),
          label: Text(c.s(L.locale, _homePractice == null ? 'recallTitle' : 'startRecall')),
        ));
      case MemoryPalacePhase.transition:
        return bar(FilledButton.icon(
          key: const ValueKey('mp-to-reverse'),
          onPressed: () => _act(s.continueToReverse),
          icon: const Icon(Icons.arrow_forward),
          label: Text(c.s(L.locale, _homePractice == null ? 'recallReverse' : 'continueReverse')),
        ));
      default:
        return null;
    }
  }
}

class _Pad extends StatelessWidget {
  const _Pad({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
        key: const ValueKey('mp-field'),
        height: height.isFinite ? height : null,
        child: Padding(padding: const EdgeInsets.all(12), child: child),
      );
}

/// Плитка места: номер-ромб, название и слот под предмет.
class PalaceLocusTile extends StatelessWidget {
  const PalaceLocusTile({
    super.key,
    this.placeIcon,
    this.householdArt = false,
    required this.locus,
    required this.width,
    required this.height,
    required this.phase,
    required this.locale,
    required this.item,
    required this.selected,
    required this.showOrder,
    this.onTap,
  });

  final PalaceLocus locus;
  final IconData? placeIcon;
  final bool householdArt;
  final double width;
  final double height;
  final String phase;
  final String locale;
  final PalaceItem? item;
  final bool selected;
  final bool showOrder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = _hex(locus.color);
    return InkWell(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? scheme.primary : color, width: selected ? 2 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (showOrder)
              Row(mainAxisSize: MainAxisSize.min, children: [
                if (placeIcon != null) ...[
                  Icon(placeIcon, size: 18, color: scheme.primary),
                  const SizedBox(width: 4),
                ],
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
                  child: Text('${locus.order}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: GameColors.of(context).onStrong)),
                ),
              ]),
            const SizedBox(height: 2),
            Flexible(
              child: Text(
                locus.title(locale),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 10, height: 1.2, fontWeight: FontWeight.w600),
              ),
            ),
            if (phase != 'route') ...[
              const SizedBox(height: 2),
              PalaceItemShape(
                item: item,
                size: 20,
                householdArt: householdArt,
              ),
              if (phase == 'study') ...[
                const SizedBox(height: 2),
                Flexible(
                  child: Text(
                    item?.title(locale) ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, height: 1.2),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Плитка предмета в ленте и среди кандидатов.
class _ItemTile extends StatelessWidget {
  const _ItemTile({
    super.key,
    required this.item,
    required this.locale,
    required this.size,
    required this.dimmed,
    required this.selected,
    required this.showName,
    this.householdArt = false,
    this.onTap,
  });

  final PalaceItem item;
  final String locale;
  final double size;
  final bool dimmed;
  final bool selected;
  final bool showName;
  final bool householdArt;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Opacity(
      opacity: dimmed ? 0.35 : 1,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: _hex(item.color).withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? scheme.primary : _hex(item.accent), width: selected ? 2 : 1),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Подпись ВНУТРИ плитки, а не под ней: под ней она вернула бы
              // беготню между лентой и сценой (жалоба afa77c5a).
              PalaceItemShape(
                item: item,
                size: householdArt ? min(36.0, size * .48) : showName ? 26 : 34,
                householdArt: householdArt,
              ),
              if (showName) ...[
                const SizedBox(height: 2),
                Flexible(
                  child: Text(
                    item.title(locale),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: householdArt ? 10 : 9,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Фигура предмета: круг, квадрат, ромб, треугольник, капсула, арка.
class PalaceItemShape extends StatelessWidget {
  const PalaceItemShape({
    super.key,
    required this.item,
    required this.size,
    this.householdArt = false,
  });

  final PalaceItem? item;
  final double size;
  final bool householdArt;

  @override
  Widget build(BuildContext context) {
    final i = item;
    if (i == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(4),
        ),
      );
    }
    Widget shape() =>
        CustomPaint(size: Size(size, size), painter: _ShapePainter(i));
    final asset = householdArt ? householdPracticeItemAsset(i.id) : null;
    if (asset == null) return shape();
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: Image.asset(
        asset,
        key: ValueKey('household-art-${i.id}'),
        width: size,
        height: size,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => shape(),
      ),
    );
  }
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.item);

  final PalaceItem item;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = _hex(item.color);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = _hex(item.accent);
    final r = Rect.fromLTWH(0, 0, size.width, size.height);
    switch (item.shape) {
      case 'round':
        canvas.drawOval(r, fill);
        canvas.drawOval(r.deflate(0.75), edge);
        break;
      case 'square':
        final rr = RRect.fromRectAndRadius(r, const Radius.circular(3));
        canvas.drawRRect(rr, fill);
        canvas.drawRRect(rr.deflate(0.75), edge);
        break;
      case 'diamond':
        final p = Path()
          ..moveTo(size.width / 2, 0)
          ..lineTo(size.width, size.height / 2)
          ..lineTo(size.width / 2, size.height)
          ..lineTo(0, size.height / 2)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, edge);
        break;
      case 'triangle':
        final p = Path()
          ..moveTo(size.width / 2, 0)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, edge);
        break;
      case 'capsule':
        final rr = RRect.fromRectAndRadius(
            Rect.fromLTWH(0, size.height * 0.2, size.width, size.height * 0.6),
            Radius.circular(size.height * 0.3));
        canvas.drawRRect(rr, fill);
        canvas.drawRRect(rr.deflate(0.75), edge);
        break;
      default: // arch
        final p = Path()
          ..moveTo(0, size.height)
          ..lineTo(0, size.height * 0.45)
          ..arcToPoint(Offset(size.width, size.height * 0.45),
              radius: Radius.circular(size.width / 2))
          ..lineTo(size.width, size.height)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, edge);
    }
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.item.id != item.id;
}

Color _hex(String hex) {
  final clean = hex.replaceFirst('#', '');
  return Color(int.parse(clean.length == 6 ? 'FF$clean' : clean, radix: 16));
}

IconData _householdIcon(String motif) => switch (motif) {
  'door' => Icons.meeting_room_outlined,
  'shelf' => Icons.shelves,
  'sofa' => Icons.weekend_outlined,
  'table' => Icons.table_restaurant_outlined,
  _ => Icons.window_outlined,
};
