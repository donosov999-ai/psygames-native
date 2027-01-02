import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../chess_mate_bank/screen.dart';
import '../chess_common/trail_tape.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/session_report.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../chess_common/board.dart';
import 'check.dart';
import 'deck.dart';
import 'game.dart';
import 'ladder.dart';
import 'lesson.dart';
import 'motifs.dart';
import 'run.dart';

/// Поток — десять минут подряд, без границ подхода (просьба Дениса 05.09.2026).
const int scholarsFlowMs = 10 * 60 * 1000;

/// Сколько последних медиан ступени хранится для «обычно».
const int scholarsRecentRuns = 5;

/// Трудность в отчёте — словом, как пишет веб (`scholars-mate.tsx`): число здесь
/// разошлось бы с веб-записями той же игры в статистике.
String scholarsDifficulty(int level) => level <= 10
    ? 'easy'
    : level <= 25
    ? 'medium'
    : 'hard';

/// Секунды как в вебе: до десятой, половина вверх («1050 мс» → «1.1»).
String scholarsSeconds(int ms) => ((ms / 100).round() / 10).toStringAsFixed(1);

/// Клетка экрана (0 — левая верхняя) для поля «e4» при данной ориентации.
int scholarsSquareIndex(String square, {required bool whiteBottom}) {
  final file = square.codeUnitAt(0) - 97;
  final rank = int.parse(square.substring(1));
  return whiteBottom ? (8 - rank) * 8 + file : (rank - 1) * 8 + (7 - file);
}

/// Обратно: имя поля для клетки экрана.
String scholarsSquareName(int index, {required bool whiteBottom}) {
  final row = index ~/ 8;
  final col = index % 8;
  return whiteBottom
      ? '${String.fromCharCode(97 + col)}${8 - row}'
      : '${String.fromCharCode(97 + 7 - col)}${row + 1}';
}

/// Фигуры из FEN по клеткам экрана.
Map<int, BoardPiece> scholarsPieces(String fen, {required bool whiteBottom}) {
  final out = <int, BoardPiece>{};
  final rows = fen.split(' ').first.split('/');
  for (var r = 0; r < 8 && r < rows.length; r++) {
    var c = 0;
    for (final ch in rows[r].split('')) {
      final gap = int.tryParse(ch);
      if (gap != null) {
        c += gap;
        continue;
      }
      final name = '${String.fromCharCode(97 + c)}${8 - r}';
      out[scholarsSquareIndex(name, whiteBottom: whiteBottom)] = BoardPiece(
        ch.toLowerCase(),
        white: ch.toUpperCase() == ch,
      );
      c++;
    }
  }
  return out;
}

/// ЭКРАН «ДЕТСКОГО МАТА» на общем каркасе.
///
/// Тонкий по устройству, как «Доска в уме»: подход целиком — в `game.dart` и
/// закрыт пробами без пикселей; здесь настройка, показ, касания и итог.
///
/// 🔴 ИГРОВЫЕ ЧАСЫ СТОЯТ, ПОКА ИГРА НЕ НА ЭКРАНЕ. Каркас открывает паузу,
/// правила и разбор отдельными экранами поверх партии и игре об этом не говорит,
/// а в вебе замер скорости идёт по игровым часам, которые пауза останавливает.
/// Поэтому часы — секундомер, который тик останавливает, как только маршрут
/// партии перестал быть верхним. Иначе ответ «за две секунды» после минуты в
/// паузе засчитался бы промахом по времени.
class ScholarsMateScreen extends StatefulWidget {
  const ScholarsMateScreen({
    super.key,
    required this.state,
    this.corpus,
    this.clock,
    this.seed,
  });

  final SharedState state;

  /// Пробы подают корпус сами: ассет весит 7 МБ, и loadString такого размера
  /// под поддельными часами проб не завершается никогда.
  final ScholarsCorpus? corpus;

  /// Пробы: поддельные игровые часы, мс.
  final int Function()? clock;

  /// Пробы: повторимая колода.
  final int? seed;

  @override
  State<ScholarsMateScreen> createState() => _ScholarsMateScreenState();
}

enum _Phase { config, playing, done }

class _ScholarsMateScreenState extends State<ScholarsMateScreen>
    with WidgetsBindingObserver, AuthoredAttempt<ScholarsMateScreen> {
  ChessTrailTape? _tape;
  late final _answerFeedback = AnswerFeedback(widget.state);
  late final LevelLadder _ladder = LevelLadder(
    gameId: 'scholars_mate',
    store: SharedLevelStore(widget.state),
    maxLevel: scholarsLevels,
  );
  final Stopwatch _watch = Stopwatch();
  Timer? _ticker;
  ScholarsCorpus? _corpus;
  String? _error;
  _Phase _phase = _Phase.config;

  /// Режим: `levels`, `mix`, `sacrifice` или `motif:<узор>`.
  String _mode = 'levels';
  bool _flow = false;
  ScholarsRun? _run;
  int _runLevel = 1;
  ScholarsResult? _last;
  bool _passed = false;
  bool _settled = false;
  bool _counted = false;
  bool _rankedOutcome = false;
  int _starts = 0;

  /// Сырые часы: поддельные в пробах, секундомер в приложении.
  int _raw() => widget.clock?.call() ?? _watch.elapsedMilliseconds;

  /// Сколько партия простояла под паузой, правилами или разбором.
  int _pausedTotal = 0;
  int? _pausedSince;

  /// Игровые часы: сырое время минус всё, что партия была не на экране. Пауза
  /// учитывается одинаково для обоих источников — так её держит и проба.
  int _now() {
    final since = _pausedSince;
    return _raw() - _pausedTotal - (since == null ? 0 : _raw() - since);
  }

  late final SessionLaunch _sessionLaunch;

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _sessionLaunch = SessionLaunch.capture();
    _boot();
  }

  Future<void> _boot() async {
    try {
      await _ladder.load();
      final corpus = widget.corpus ?? await ScholarsCorpus.load();
      if (!mounted) return;
      setState(() => _corpus = corpus);
      if (GamePreset.autostart) _start(restore: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = "${L.t('scholarsMate')}: $e");
    }
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    _ticker?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  ScholarsKind? get _only =>
      _mode == 'sacrifice' ? ScholarsKind.sacrifice : null;
  String? get _motif => _mode.startsWith('motif:') ? _mode.substring(6) : null;
  bool get _mix => _mode == 'mix';

  /// Колода режима и ступени. Одна на «Начать» и на разбор: разбор обязан
  /// показывать те же задания, что раздаст подход, а не соседние.
  List<ScholarsPuzzle> _deckFor(ScholarsCorpus corpus, int level, int seed) {
    if (_mix) {
      return buildMixedMotifDeck(
        corpus,
        level,
        seed: seed,
        count: _flow ? 200 : null,
      );
    }
    if (_motif != null) {
      return buildNamedDeck(
        corpus,
        _motif!,
        level,
        seed: seed,
        count: _flow ? 200 : null,
      );
    }
    if (_flow) {
      return buildFlowDeck(corpus, level, seed, scholarsFlowMs, only: _only);
    }
    return buildDeck(corpus, level, seed: seed, only: _only);
  }

  bool _starter(int level) =>
      level == 1 &&
      _mode == 'levels' &&
      !_flow &&
      (GamePreset.isTransit && GamePreset.flag('chessAuthoredStarter') ||
          !GamePreset.autostart && !GamePreset.isTransit && GamePreset.flag('chessStartPilot'));

  void _start({bool restore = false}) {
    final corpus = _corpus;
    if (corpus == null) return;
    final level = _ladder.level;
    final seed =
        widget.seed ?? DateTime.now().millisecondsSinceEpoch % 100000 + _starts;
    _starts++;
    final original = _deckFor(corpus, level, seed);
    final deck = _starter(level) ? scholarsStarterDeck(original) : original;
    if (deck.isEmpty) return;
    _watch
      ..reset()
      ..start();
    _pausedTotal = 0;
    _pausedSince = null;
    _tape = hasAuthoredAttempt ? ChessTrailTape(_now) : null;
    setState(() {
      _run = ScholarsRun(
        level: level,
        deck: deck,
        now: _tape?.now ?? _now,
        flowMs: _flow ? scholarsFlowMs : null,
      );
      if (restore) _restoreTape(_run!);
      _runLevel = level;
      _phase = _Phase.playing;
    });
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  @override
  Map<String, Object?>? authoredSnapshot() =>
      _phase == _Phase.playing && _run?.finished == false ? _tape?.snapshot() : null;

  void _restoreTape(ScholarsRun run) {
    final square = RegExp(r'^[a-h][1-8]$');
    _tape?.restore(savedAuthoredAttempt, (name, value) {
      if (name == 'tick') run.tick();
      if (name == 'hint') run.takeHint();
      if (name == 'tap' && value is String && square.hasMatch(value)) run.tap(value);
      if (name == 'threat' && value is bool) run.answerThreat(value);
    });
  }

  void _move(ScholarsRun run, VoidCallback action, [String? name, Object? value]) {
    final before = run.verdict;
    setState(action);
    if (name != null) {
      _tape?.record(name, value);
      saveAuthoredAttempt();
    }
    final verdict = run.verdict;
    if (before == null && verdict != null) {
      unawaited(_answerFeedback.show('answer', verdict.ok ? 'answer' : null, right: verdict.ok));
    }
  }

  void _tick() {
    if (!mounted) return;
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    if (!onTop) {
      _pausedSince ??= _raw();
      return;
    }
    final since = _pausedSince;
    if (since != null) {
      _pausedTotal += _raw() - since;
      _pausedSince = null;
    }
    final run = _run;
    if (run == null) return;
    final before = (run.step, run.verdict, run.finished);
    run.tick();
    if (before != (run.step, run.verdict, run.finished)) {
      _tape?.record('tick');
      saveAuthoredAttempt();
    }
    if (run.finished) {
      clearAuthoredAttempt();
      _ticker?.cancel();
      _complete(run.result!);
      return;
    }
    setState(() {});
  }

  Future<void> _complete(ScholarsResult r) async {
    final level = _runLevel;
    final run = _run;
    if (!r.touched && !hasAuthoredAttempt) {
      // Подход без единого касания не считается вовсе: назад в настройку.
      setState(() => _phase = _Phase.config);
      return;
    }
    final passed = r.accuracy >= levelThreshold(level, r.total);
    final rankedMode = _mode == 'levels';
    final flowStep = _flow && !GamePreset.isPreset
        ? stepByMedian(r.medianMs, level)
        : null;
    final won = _flow ? flowStep == StepMove.up : passed;
    final lost = _flow ? flowStep == StepMove.down : !passed;
    final stars = r.solved > 0 ? runStars(r.medianMs, level, r.hints) : 1;
    final mode = _motif != null
        ? 'motif:$_motif'
        : _only == ScholarsKind.sacrifice
        ? 'sacrifice'
        : _flow
        ? 'flow10'
        : '${levelParams(level).seconds}s';
    final seconds = (r.attempts.fold<int>(0, (s, a) => s + a.ms) / 1000)
        .round();
    final details = <String, Object?>{
      'level': level,
      'accuracy': r.accuracy,
      'median_ms': r.medianMs,
      'median_full_ms': r.medianFullMs,
      'best_ms': r.bestMs,
      'streak': r.streak,
      'kinds': levelParams(level).kinds.map((k) => k.name).join('+'),
    };
    // 🔴 «ОБЫЧНО» — ПО ПОСЛЕДНИМ ПЯТИ ПОДХОДАМ СТУПЕНИ, в том же ключе, что пишет
    // веб: одна медиана гуляет ±25 % (замер веба), и без сравнения человек не
    // видит, быстрее ли он стал.
    if (rankedMode && showPersonalGameHome(true) && r.solved > 0 && r.medianMs > 0) {
      final recent = [..._recent(level), r.medianMs];
      final kept = recent.sublist(max(0, recent.length - scholarsRecentRuns));
      await widget.state.set(_recentKey(level), jsonEncode(kept));
    }
    if (!mounted || !identical(_run, run)) return;
    setState(() {
      _last = r;
      _passed = won;
      _settled = false;
      _counted = false;
      _rankedOutcome = rankedMode && (won || lost);
      _phase = _Phase.done;
    });
    var counted = false;
    // У потока результат по медиане; тематическая отработка не меняет ступени.
    if (rankedMode && won) {
      counted = await _ladder.win(
        score: r.solved,
        timeSeconds: seconds,
        errors: r.total - r.solved,
        mode: mode,
        difficulty: scholarsDifficulty(level),
        details: details,
        stars: stars,
      );
    } else if (rankedMode && lost) {
      await _ladder.fail(
        score: r.solved,
        timeSeconds: seconds,
        errors: r.total - r.solved,
        mode: mode,
        difficulty: scholarsDifficulty(level),
        details: details,
      );
    } else {
      await SessionReport.send(
        launch: _sessionLaunch,
        gameType: 'scholars_mate',
        score: r.solved,
        timeSeconds: seconds,
        errors: r.total - r.solved,
        mode: mode,
        difficulty: scholarsDifficulty(level),
        details: {...details, if (!rankedMode) 'practice': true},
      );
    }
    if (mounted && identical(_run, run) && _phase == _Phase.done) {
      setState(() {
        _counted = counted;
        _settled = true;
      });
    }
  }

  /// 🔴 РАЗБОР ОТКРЫВАЕТСЯ ДО ПАРТИИ И ДАЖЕ ДО КОРПУСА. Корпус весит 7 МБ и
  /// читается не мгновенно; кнопка стоит сразу, а разбор сам дожидается данных.
  /// Спрятанная до загрузки кнопка для человека — «разбора нет».
  Future<void> _openLesson() async {
    final corpus = _corpus ?? await ScholarsCorpus.load();
    if (!mounted) return;
    final level = _phase == _Phase.playing ? _runLevel : _ladder.level;
    // В пилоте разбор показывает отдельную позицию, которой нет в партии.
    // Обычный разбор своего подхода по-прежнему делает его учебным.
    final starterExample = _phase == _Phase.config && _starter(level);
    final steps = starterExample
        ? scholarsLessonSteps(scholarsStarterExample)
        : scholarsLessonFromDeck(
            _deckFor(corpus, level, widget.seed ?? level * 131 + _starts),
          );
    if (steps.isEmpty) return;
    if (!starterExample) LessonUsed.mark();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('scholarsMate'),
          steps: steps,
          board: (context, side, shown) {
            final frame =
                steps[shown.clamp(0, steps.length - 1)].payload
                    as ScholarsLessonFrame;
            return Center(
              child: ScholarsLessonBoard(frame: frame, side: side),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final corpus = _corpus;
    if (corpus == null) {
      return GameShell(
        profilePlaySurface: true,
        title: L.t('scholarsMate'),
        onLesson: _openLesson,
        field: (context, h) => Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Text(_error!),
        ),
      );
    }
    final run = _run;
    final playing = _phase == _Phase.playing && run != null;
    final home = showPersonalGameHome(_phase == _Phase.config);
    return GameShell(
      profilePlaySurface: true,
      allowPause: !home,
      startAction: home ? GameStartAction(key: const Key('sm-start'), onTap: _start) : null,
      title: L.t('scholarsMate'),
      onLesson: _openLesson,
      hud: [
        if (!GamePreset.isPreset)
          HudItem(
            label: L.t('label_level_short'),
            value: '${playing ? _runLevel : _ladder.level}',
            icon: Icons.flag_outlined,
          ),
        if (playing)
          HudItem(
            label: L.t('hud_correct'),
            value:
                '${run.attempts.where((a) => a.correct).length}/${run.attempts.length}',
            icon: Icons.check_circle_outline,
          ),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: switch (_phase) {
          _Phase.config => _config(corpus, home),
          _Phase.playing => run == null ? const SizedBox.shrink() : _play(run, h),
          _Phase.done => _result(),
        },
      ),
      auxRow: playing ? _aux(run) : null,
      pauseActions: [
        if (playing)
          PauseAction(
            label: L.t('restart'),
            icon: Icons.refresh,
            onPressed: _start,
          ),
      ],
    );
  }

  String _recentKey(int level) => 'psygames_scholars_medians_$level';

  List<int> _recent(int level) {
    final raw = widget.state.get(_recentKey(level));
    if (raw == null) return const [];
    try {
      return [for (final v in jsonDecode(raw) as List) (v as num).round()];
    } catch (_) {
      return const [];
    }
  }

  /// «Медиана 1.2 с · за 4 подходов 1.4 с»; меньше трёх подходов — без «обычно».
  String _speedLine(ScholarsResult r) {
    final mine =
        '${L.t('scholarsMedian')} ${scholarsSeconds(r.medianMs)} ${L.t('secShort')}';
    final recent = _recent(_runLevel);
    if (recent.length < 3) return mine;
    final usual = medianMs(recent);
    return '$mine · ${L.f('scholarsUsually', {'n': '${recent.length}'})} '
        '${scholarsSeconds(usual)} ${L.t('secShort')}';
  }

  /// Позиций в наборе режима. У лестницы — все пять видов, как в вебе.
  int _bank(ScholarsCorpus c) {
    if (_mix) return c.mixedCount;
    if (_motif != null) return c.namedCount(_motif!);
    if (_only != null) return c.of(_only!).length;
    return ScholarsKind.values.fold(0, (s, k) => s + c.of(k).length);
  }

  ((String, int, bool), String)? _setupPosition;

  Widget? _setupField(ScholarsCorpus corpus) {
    final level = _ladder.level;
    final choice = (_mode, level, _flow);
    var position = _setupPosition;
    if (position == null || position.$1 != choice) {
      final puzzle = _deckFor(
        corpus, level, ChessSetupField.exampleSeed(level),
      ).firstOrNull;
      if (puzzle == null) return null;
      position = _setupPosition = (choice, shownFen(puzzle));
    }
    final fen = position.$2;
    final white = fen.split(' ')[1] != 'b';
    return ChessSetupField(
      key: const Key('sm-setup-field'),
      child: ChessBoardView(
        pieces: scholarsPieces(fen, whiteBottom: white),
        side: ChessSetupField.side,
        keyPrefix: 'sm-setup',
        whiteBottom: white,
      ),
    );
  }

  Widget _config(ScholarsCorpus c, bool home) {
    final kinds = kindsOfMode(
      _ladder.level,
      only: _only,
      motif: _motif,
      mix: _mix,
    );
    final labels = <String>[];
    for (final k in kinds) {
      final text = L.t(kindLabelKey[k]!);
      if (!labels.contains(text)) labels.add(text);
    }
    final preview = home ? _setupField(c) : null;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (home)
            _mode == 'levels' ? GameSetupLead.ranked(
              slug: 'scholars-mate', icon: Icons.emoji_events_outlined, ladder: _ladder,
              preview: preview, previewHeight: ChessSetupField.height,
              onPick: (level) => setState(() => _ladder.selectForSetup(level)),
            ) : GameSetupLead(
              slug: 'scholars-mate', icon: Icons.emoji_events_outlined,
              preview: preview, previewHeight: ChessSetupField.height,
            ),
          Text(
            L.t('scholarsMateDesc'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            key: const Key('sm-mode'),
            initialValue: _mode,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: L.t('mode'),
              border: const OutlineInputBorder(),
            ),
            items: [
              DropdownMenuItem(value: 'levels', child: Text(L.t('modeLevels'))),
              DropdownMenuItem(
                value: 'mix',
                child: Text(
                  '${L.t('mixedMode')} · ${c.mixedCount}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              DropdownMenuItem(
                value: 'sacrifice',
                child: Text(
                  '${L.t('scholarsSacrificeMode')} · ${c.of(ScholarsKind.sacrifice).length}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              for (final m in c.namedMotifs)
                DropdownMenuItem(
                  value: 'motif:$m',
                  child: Text(
                    '${L.t(motifKey[m] ?? m)} · ${c.namedCount(m)}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _mode = v ?? 'levels'),
          ),
          SwitchListTile(
            key: const Key('sm-flow'),
            contentPadding: EdgeInsets.zero,
            value: _flow,
            title: Text(L.t('scholarsFlow')),
            subtitle: Text(L.t('scholarsFlowHint')),
            onChanged: (v) => setState(() => _flow = v),
          ),
          Text(labels.join(' · '), key: const Key('sm-kinds')),
          // Узор, который открывается на этой ступени, — только на лестнице:
          // в режимах отработки узор выбран руками.
          if (_mode == 'levels' && newMotifAt(_ladder.level) != null)
            Text(
              '${L.t('scholarsNewMotif')}: ${L.t(motifKey[newMotifAt(_ladder.level)!] ?? '')}',
              key: const Key('sm-new-motif'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          const SizedBox(height: 4),
          Text(
            L.f('scholarsBank', {'n': '${_bank(c)}'}),
            key: const Key('sm-bank'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          if (!home) FilledButton(
            key: const Key('sm-start'),
            onPressed: _start,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(L.t('start')),
          ),
          if (!GamePreset.isPreset && !GamePreset.isWarmup && !GamePreset.isTransit)
            OutlinedButton(
              key: const Key('sm-mate-bank'),
              onPressed: () => openMateBank(context, widget.state, MateBank.beginner),
              child: Text(mateBankTitle(MateBank.beginner)),
            ),
        ],
      ),
    );
  }

  /*
   * «Подсказка» — в нижнем тулбаре каркаса, а не кнопкой под доской (стандарт игрового экрана,
   * Денис 31.10; CHATS_RULES.md §1в). Условие прежнее; до него — неактивная кнопка, ряд не прыгает.
   */
  AuxBar _aux(ScholarsRun run) => AuxBar(children: [
        AuxAction(
          key: const Key('sm-hint'),
          icon: Icons.lightbulb_outline,
          label: '${L.t('btn_hint')} −1⭐',
          onPressed: run.verdict == null && run.puzzle.kind != ScholarsKind.threat && run.secondsLeft <= run.seconds / 2 && !(run.hintSquare != null) ? () => _move(run, run.takeHint, 'hint') : null,
        ),
      ]);

  Widget _play(ScholarsRun run, double fieldHeight) {
    final scheme = Theme.of(context).colorScheme;
    final p = run.puzzle;
    final real = L.t(kindLabelKey[p.kind]!);
    final question = run.kindHidden ? '?' : real;
    final white = run.whiteBottom;
    final left = run.secondsLeft;
    final threat = p.kind == ScholarsKind.threat;
    final verdict = run.verdict;
    String verdictText() {
      if (verdict == null) return ' ';
      final prefix = run.kindHidden ? '$real · ' : '';
      if (verdict.ok) return '$prefix✓';
      final best = verdict.best == null
          ? ''
          : threat
          ? '${L.t('scholarsBest')} ${L.t(verdict.best == 'yes' ? 'yes' : 'no')}'
          : '${L.t('scholarsBest')} ${verdict.best}';
      final punished = verdict.refutation == null
          ? ''
          : ' · ${verdict.refutation}#';
      return '$prefix✕ $best$punished';
    }

    return LayoutBuilder(
      builder: (context, box) {
        // Сторона доски — от высоты поля каркаса числом, за вычетом строк
        // вопроса, времени, подсказки и вердикта; и не шире поля.
        final side = min(
          box.maxWidth - 16,
          fieldHeight - 150,
        ).clamp(120.0, 520.0);
        return CenteredGameField.list(
          children: [
            Text(
              question,
              key: const Key('sm-question'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            // В миксе имя узора до ответа скрыто, но место занято всегда —
            // иначе доска прыгала бы на каждой позиции.
            if (p.motif != null)
              Text(
                _mix && verdict == null
                    ? ' '
                    : L.t(motifKey[p.motif] ?? p.motif!),
                key: const Key('sm-motif'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const SizedBox(height: 6),
            SizedBox(
              width: side,
              child: LinearProgressIndicator(
                key: const Key('sm-time'),
                value: (left / run.seconds).clamp(0.0, 1.0),
                minHeight: 8,
                color: left < run.seconds * 0.25
                    ? scheme.error
                    : scheme.primary,
              ),
            ),
            Text(
              '${left.toStringAsFixed(1)} ${L.t('secShort')} · '
              '${run.flowMs != null ? run.flowLeft : '${run.step + 1}/${run.deck.length}'}',
              key: const Key('sm-count'),
            ),
            const SizedBox(height: 6),
            ChessBoardView(
              pieces: scholarsPieces(run.fen, whiteBottom: white),
              side: side,
              keyPrefix: 'sm',
              whiteBottom: white,
              onTapSquare: threat
                  ? null
                  : (i) => _move(
                      run,
                      () => run.tap(scholarsSquareName(i, whiteBottom: white)),
                      'tap',
                      scholarsSquareName(i, whiteBottom: white),
                    ),
              selected: run.selected == null
                  ? null
                  : scholarsSquareIndex(run.selected!, whiteBottom: white),
              targets: {
                for (final t in run.targets)
                  scholarsSquareIndex(t, whiteBottom: white),
              },
              hinted: run.hintSquare == null
                  ? null
                  : scholarsSquareIndex(run.hintSquare!, whiteBottom: white),
            ),
            const SizedBox(height: 8),
            if (verdict == null && !threat && left <= run.seconds / 2 && run.hintSquare != null)
              Text(L.t('hintUsed'), key: const Key('sm-hint-used')),
            if (threat)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    key: const Key('sm-yes'),
                    onPressed: () => _move(run, () => run.answerThreat(true), 'threat', true),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(110, 48),
                    ),
                    child: Text(L.t('yes')),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    key: const Key('sm-no'),
                    onPressed: () => _move(run, () => run.answerThreat(false), 'threat', false),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(110, 48),
                    ),
                    child: Text(L.t('no')),
                  ),
                ],
              ),
            Text(
              verdictText(),
              key: const Key('sm-verdict'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: verdict == null
                    ? null
                    : verdict.ok
                    ? Colors.green.shade700
                    : scheme.error,
              ),
            ),
          ],
        );
      },
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход к следующему подходу. Свои звёзды
  /// подхода (по медиане), медиана и «решено» — в подробностях; «Режим» — кнопкой «Настройки».
  /// В потоке и в шаге зарядки ступень ведёт не «пройдено», поэтому номера уровня в итоге нет.
  Widget _result() {
    final r = _last;
    if (r == null) return const SizedBox.shrink();
    return LevelResult.rankedRound(
      passed: _passed,
      playedLevel: _runLevel,
      ladder: _ladder,
      countedWin: _counted,
      settled: _settled,
      personal: _rankedOutcome,
      reportTitle: L.t('done'),
      details: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 🔴 ГЛАВНАЯ ЦИФРА — МЕДИАНА ВРЕМЕНИ ВЕРНОГО ОТВЕТА, а не доля решённых.
          Text(
            _speedLine(r),
            key: const Key('sm-median'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          Text(
            '${L.t('hud_correct')}: ${r.solved}/${r.total}',
            key: const Key('sm-solved'),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      next: _start,
      settings: () => setState(() => _phase = _Phase.config),
    );
  }
}

/// Доска шага разбора — та же доска партии, с ходом шага и полем, куда смотреть.
class ScholarsLessonBoard extends StatelessWidget {
  const ScholarsLessonBoard({
    super.key,
    required this.frame,
    required this.side,
  });

  final ScholarsLessonFrame frame;
  final double side;

  @override
  Widget build(BuildContext context) {
    final white = frame.whiteBottom;
    int? at(String? square) =>
        square == null ? null : scholarsSquareIndex(square, whiteBottom: white);
    return ChessBoardView(
      pieces: scholarsPieces(frame.fen, whiteBottom: white),
      side: side,
      keyPrefix: 'sml',
      whiteBottom: white,
      selected: at(frame.from),
      targets: {?at(frame.to)},
      hinted: at(frame.focus),
    );
  }
}
