/// «ЛИЦА И ИМЕНА» НА ОБЩЕМ КАРКАСЕ.
///
/// Круг тот же, что в вебе, и порядок фаз менять нельзя — он и есть задание:
/// изучение → помеха счётом → узнать лицо → вспомнить имя → вспомнить факт.
/// Помеха между показом и вопросом стоит не для разнообразия: без неё имя
/// держится проговариванием, и меряется не память, а повтор про себя.
///
/// 🔴 ОТВЕТ ЖИВЁТ В РЯДУ ПОД ПОЛЕМ. Канон раздела: цель нажатия стоит на одном
/// месте от вопроса к вопросу, палец не ищет её заново. Лица — исключение по
/// природе: их надо ВИДЕТЬ, и они остаются в поле.
///
/// ⚠️ ВЫСОТА ПОЛЯ БЕРЁТСЯ У КАРКАСА ЧИСЛОМ. Ровно на этом веб-версия и
/// ошибалась: портрет считался от окна, нижний ряд уезжал под край, и замер
/// 23.09.2026 показал переполнение 174 px на 360×640.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/game_shell.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/preset_cap.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../mnemonics_practice/content.dart';
import 'face_painter.dart';
import 'lesson.dart';
import 'model.dart';

class FacesNamesScreen extends StatefulWidget {
  const FacesNamesScreen({super.key, required this.state, this.library});

  final SharedState state;

  /// Подставляется пробой: она не грузит ассеты и не ждёт сети.
  final FacesNamesLibrary? library;

  @override
  State<FacesNamesScreen> createState() => _FacesNamesScreenState();
}

class _FacesNamesScreenState extends State<FacesNamesScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  bool _settled = false;
  bool _counted = false;
  FacesNamesLibrary? _lib;
  FacesNamesSession? _session;
  bool _booting = true;
  late final _practiceContent = MnemonicsPracticeContent.load();
  final _writtenName = TextEditingController();
  MnemonicsPracticeContent? _writtenPractice;
  int _writtenRound = 0;

  int get _now => DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(gameId: 'faces_names', store: SharedLevelStore(widget.state), maxLevel: facesNamesLevels);
    _boot();
  }

  @override
  void dispose() {
    _writtenName.dispose();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    final lib = widget.library ??
        FacesNamesLibrary.fromJsonString(await rootBundle.loadString('assets/faces-names.json'));
    // Бета-язык ложится поверх английских подписей здесь: модель читают скрипты без Flutter.
    if (widget.library == null) lib.strings['en'] = L.module('faces-names', lib.strings['en']!);
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _lib = lib;
      _booting = false;
      _newRound();
      if (GamePreset.autostart) _session?.start(_now);
    });
  }

  /// Уровень партии. Шаг зарядки задаёт свой (profiles.ts: 6 и 12), но не выше личного + 1 —
  /// как в вебе (`capPresetByLevel`). 🔴 До 30.09.2026 шаг читался только вебом: в приложении
  /// зарядка молча играла личный уровень.
  /// Открыто для пробы: уровень, на котором идёт партия.
  int get roundLevel => _roundLevel;

  int get _roundLevel => GamePreset.isPreset
      ? capPresetByLevel(want: GamePreset.num('level', _ladder.level), atLevel: _ladder.level)
      : _ladder.level;

  void _newRound() {
    final lib = _lib;
    if (lib == null) return;
    _settled = false;
    _counted = false;
    _answerFeedback.clear();
    final level = _roundLevel;
    _session = FacesNamesSession.create(lib, 'faces-names-$level', level);
  }

  void _openWrittenPractice(MnemonicsPracticeContent content) {
    _writtenPractice = content;
    _writtenRound = 0;
    _playWrittenRound();
  }

  void _playWrittenRound() {
    _writtenName.clear();
    _answerFeedback.clear();
    setState(() {
      _session = FacesNamesSession.create(
        _lib!,
        'written-names-$_writtenRound',
        1,
      )..start(_now);
    });
  }

  void _closeWrittenPractice() {
    FocusManager.instance.primaryFocus?.unfocus();
    _writtenName.clear();
    setState(() {
      _writtenPractice = null;
      _newRound();
    });
  }

  void _restartCurrent(FacesNamesSession session) {
    if (_writtenPractice != null) {
      _playWrittenRound();
    } else {
      setState(() => session.restart(_now));
    }
  }

  void _submitWrittenName() {
    var submitted = false;
    _step((round) {
      submitted = round.submitWrittenName(_writtenName.text, L.locale, _now);
    });
    if (!submitted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _writtenName.clear();
  }

  Future<void> _finish(FacesNamesMetrics m) async {
    if (_writtenPractice != null) return;
    final s = _session;
    final seconds = (m.durationMs / 1000).round();
    var counted = false;
    if (m.passed) {
      counted = await _ladder.win(score: m.score, timeSeconds: seconds, errors: m.errors, mode: 'level');
    } else {
      await _ladder.fail(score: m.score, timeSeconds: seconds, errors: m.errors, mode: 'level');
    }
    if (mounted && identical(_session, s) && s?.phase == FacesNamesPhase.result) {
      setState(() {
        _counted = counted;
        _settled = true;
      });
    }
  }

  void _step(void Function(FacesNamesSession s) action) {
    final s = _session;
    if (s == null) return;
    final answersBefore = s.answers.length;
    final previous = s.answers.lastOrNull;
    final nameBefore = previous?.nameCorrect;
    final factBefore = previous?.factCorrect;
    final interferenceBefore = s.interferenceIndex;
    final interferenceHits = s.interferenceCorrect;
    setState(() => action(s));
    if (s.answers.length > answersBefore) {
      final answer = s.answers.last;
      final right = answer.factCorrect ?? answer.nameCorrect ?? answer.recognitionCorrect;
      unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    } else if (previous != null) {
      // Name and fact recall fill in the existing face answer in place.
      final checkedFact = factBefore == null ? previous.factCorrect : null;
      final checkedName = nameBefore == null ? previous.nameCorrect : null;
      if ((checkedFact ?? checkedName) case final bool right) {
        unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
      }
    } else if (s.interferenceIndex > interferenceBefore) {
      final right = s.interferenceCorrect > interferenceHits;
      unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    }
    final r = s.result;
    if (s.phase == FacesNamesPhase.result && r != null) _finish(r);
  }

  String _name(Person p) {
    final script = p.script(L.locale);
    return script == null ? p.name : '${p.name} · $script';
  }

  /// 🎓 РАЗБОР «ЛИЦ И ИМЁН»: ЗА ЧТО ЦЕПЛЯТЬ ИМЯ.
  ///
  /// Тексты и порядок карточек — из словаря теми же ключами, что зовёт
  /// веб-учитель (`frontend/src/games/faces-names/teach.ts`).
  ///
  /// 🔴 ЧЕРТА НАЗЫВАЕТСЯ ТОЛЬКО РАЗЛИЧАЮЩАЯ. `faceFeatureKey` ищет признак,
  /// уникальный СРЕДИ ЛИЦ ЭТОГО РАУНДА; если такого нет, черта не называется
  /// вовсе — зацепка, которая не отличает, на опросе не сработает, и человек
  /// решит, что приём не работает.
  ///
  /// ⚠️ Разбор показывает не больше трёх лиц: лестница доходит до двенадцати, а
  /// полный разбор двенадцати — полторы минуты ролика, который закроют.
  List<LessonStep> _lessonSteps(FacesNamesPuzzle puzzle, FacesNamesLibrary lib) {
    final ids = puzzle.studiedPersonIds.take(3).toList();
    if (ids.isEmpty) return const [];
    final all = [for (final id in puzzle.studiedPersonIds) puzzle.person(id)!.face];
    String say(String key, Map<String, String> args) {
      var out = L.t(key);
      for (final e in args.entries) {
        out = out.replaceAll('{${e.key}}', e.value);
      }
      return out;
    }

    final steps = <LessonStep>[
      LessonStep(
        text: say('teachFacesIntro', {'n': '${puzzle.studiedPersonIds.length}'}),
        payload: null,
      ),
    ];
    for (var i = 0; i < ids.length; i += 1) {
      final person = puzzle.person(ids[i])!;
      final key = faceFeatureKey(person.face, all);
      steps.add(LessonStep(
        text: say(i == 0 ? 'teachFacesFeatureFirst' : 'teachFacesFeature', {
          'name': _name(person),
          // Черты нет — говорим об этом прямо, а не подставляем пустую строку.
          'feature': key == null ? L.t('teachFacesNoFeature') : L.t(key),
          'fact': lib.factText(L.locale, person.factId),
        }),
        payload: person.id,
      ));
    }
    final first = puzzle.person(ids.first)!;
    final firstKey = faceFeatureKey(first.face, all);
    steps.add(LessonStep(
      text: say('teachFacesInterference', {'n': '${puzzle.interferencePrompts.length}'}),
      payload: null,
    ));
    steps.add(LessonStep(
      text: say('teachFacesRecognition', {
        'name': _name(first),
        'feature': firstKey == null ? L.t('teachFacesNoFeature') : L.t(firstKey),
      }),
      payload: first.id,
    ));
    steps.add(LessonStep(
      text: say(puzzle.factRecallEnabled ? 'teachFacesNameAndFact' : 'teachFacesName', {
        'name': _name(first),
        'fact': lib.factText(L.locale, first.factId),
      }),
      payload: first.id,
    ));
    steps.add(LessonStep(text: say('teachFacesDone', const {}), payload: null));
    return steps;
  }

  Future<void> _openLesson() async {
    final s = _session;
    final lib = _lib;
    if (s == null || lib == null) return;
    final steps = _lessonSteps(s.puzzle, lib);
    if (steps.isEmpty) return;
    LessonUsed.mark();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: lib.s(L.locale, 'title'),
        steps: steps,
        board: (context, side, i) {
          final id = steps[i.clamp(0, steps.length - 1)].payload as String?;
          final person = id == null ? null : s.puzzle.person(id);
          if (person == null) return const SizedBox.shrink();
          return Center(
            child: SyntheticFaceView(
              face: person.face,
              size: side * 0.8,
              label: lib.portrait(L.locale, person.id),
            ),
          );
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    final lib = _lib;
    if (_booting || s == null || lib == null) {
      return GameShell(
        title: _lib?.s(L.locale, 'title') ?? '',
        field: (context, h) => const Center(child: CircularProgressIndicator()),
      );
    }
    final phase = s.phase;
    final home = showPersonalGameHome(phase == FacesNamesPhase.rules);
    final written = _writtenPractice;
    return GameShell(
      title: written?.text('writtenTitle') ?? lib.s(L.locale, 'title'),
      levelMap: written == null,
      onBack: written == null ? null : _closeWrittenPractice,
      allowPause: !home,
      startAction: home ? GameStartAction(
        key: const ValueKey('fn-start'),
        label: lib.s(L.locale, 'start'),
        onTap: () => setState(() => s.start(_now)),
      ) : null,
      onRules: written?.showRules(
        context,
        titleKey: 'writtenTitle',
        ruleKey: 'writtenRules',
      ),
      onLesson: written == null ? _openLesson : null,
      hud: [
        if (written == null)
          HudItem(label: L.t('level'), value: '$_roundLevel', icon: Icons.flag_outlined)
        else
          HudItem(label: L.t('pgStudyPractice'), value: '${_writtenRound + 1}', icon: Icons.school_outlined),
        HudItem(
          label: lib.s(L.locale, _phaseKey(phase)),
          value: _hudRightValue(s),
          icon: Icons.checklist_outlined,
        ),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _field(context, s, lib, h),
      ),
      auxRow: AuxBar(children: [
        AuxAction(
          // Тот же обработчик, что «Заново» в паузе — под «Авророй» только в паузе.
          inPause: true,
          icon: Icons.refresh,
          label: lib.s(L.locale, 'restart'),
          onPressed: () => _restartCurrent(s),
        ),
      ]),
      toolbar: home
          ? null
          : written == null
              ? _toolbar(context, s, lib)
              : SizedBox(height: 84, child: _toolbar(context, s, lib)),
      pauseActions: [
        PauseAction(
          label: lib.s(L.locale, 'restart'),
          icon: Icons.refresh,
          onPressed: () => _restartCurrent(s),
        ),
      ],
    );
  }

  /// Название текущей фазы — ключом словаря игры, а не словом в коде.
  String _phaseKey(FacesNamesPhase phase) {
    switch (phase) {
      case FacesNamesPhase.study:
        return 'study';
      case FacesNamesPhase.interference:
        return 'interference';
      case FacesNamesPhase.nameRecall:
        return 'nameRecall';
      case FacesNamesPhase.factRecall:
        return 'factRecall';
      default:
        return 'recognition';
    }
  }

  String _hudRightValue(FacesNamesSession s) {
    if (s.phase == FacesNamesPhase.study) {
      return '${s.studyIndex + 1}/${s.puzzle.studiedPersonIds.length}';
    }
    if (s.phase == FacesNamesPhase.interference) {
      return '${s.interferenceIndex + 1}/${s.puzzle.interferencePrompts.length}';
    }
    return '${s.answers.length}/${s.puzzle.trials.length}';
  }

  Widget _field(BuildContext context, FacesNamesSession s, FacesNamesLibrary lib, double height) {
    final scheme = Theme.of(context).colorScheme;
    switch (s.phase) {
      case FacesNamesPhase.rules:
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            if (showPersonalGameHome(true))
              GameSetupLead.ranked(
                slug: 'faces-names', icon: Icons.face_outlined, ladder: _ladder,
                previewHeight: 224,
                preview: _portraitExample(context, s, lib),
                onPick: (level) => setState(() {
                  _ladder.selectForSetup(level);
                  _newRound();
                }),
              ),
            if (showPersonalGameHome(true))
              MnemonicsPracticeEntry(
                key: const ValueKey('fn-written-practice'),
                content: _practiceContent,
                titleKey: 'writtenTitle',
                hintKey: 'writtenHint',
                art: 'assets/championship_art/practice-written.webp',
                onStart: _openWrittenPractice,
              ),
            Text(lib.s(L.locale, 'rulesTitle'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(lib.s(L.locale, 'rulesBody'), textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(lib.s(L.locale, 'rulesRecall'),
                textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
          ]),
        );
      case FacesNamesPhase.study:
        final p = s.currentStudied;
        if (p == null) return const SizedBox.shrink();
        return _Centered(
          height: height,
          children: [
            ..._studyPortrait(context, p, lib, _faceSize(height)),
            const SizedBox(height: 4),
            Text(
              lib.fill(lib.s(L.locale, 'studyProgress'), {
                'current': s.studyIndex + 1,
                'total': s.puzzle.studiedPersonIds.length,
              }),
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
        );
      case FacesNamesPhase.interference:
        final q = s.currentPrompt;
        if (q == null) return const SizedBox.shrink();
        return _Centered(
          height: height,
          children: [
            Text(lib.s(L.locale, 'interferenceBody'),
                textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 10),
            Text('${q.left} + ${q.right}',
                style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800)),
          ],
        );
      case FacesNamesPhase.recognition:
        final trial = s.currentTrial;
        if (trial == null) return const SizedBox.shrink();
        final faces = [for (final id in trial.recognitionPersonIds) s.puzzle.person(id)!];
        return _Centered(
          height: height,
          children: [
            Text(lib.s(L.locale, 'recognitionPrompt'), textAlign: TextAlign.center),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                for (final p in faces)
                  InkWell(
                    key: ValueKey('face-${p.id}'),
                    onTap: () => _step((x) => x.selectRecognizedFace(p.id)),
                    child: SyntheticFaceView(
                      face: p.face,
                      size: _optionFaceSize(height, faces.length),
                      label: lib.portrait(L.locale, p.id),
                    ),
                  ),
              ],
            ),
          ],
        );
      case FacesNamesPhase.nameRecall:
      case FacesNamesPhase.factRecall:
        final trial = s.currentTrial;
        final target = trial == null ? null : s.puzzle.person(trial.targetPersonId);
        if (target == null) return const SizedBox.shrink();
        return _Centered(
          height: height,
          children: [
            SyntheticFaceView(
              face: target.face,
              size: _faceSize(height) * 0.8,
              label: lib.portrait(L.locale, target.id),
            ),
            const SizedBox(height: 10),
            Text(
              lib.s(L.locale, s.phase == FacesNamesPhase.nameRecall ? 'namePrompt' : 'factPrompt'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (s.phase == FacesNamesPhase.factRecall) ...[
              const SizedBox(height: 6),
              Text(_name(target), style: TextStyle(color: scheme.onSurfaceVariant)),
            ],
          ],
        );
      // Итог — общий каркаса ([LevelResult], задача e90a53d5): «дальше» — сразу новый круг (после победы
      // лестница уже на следующем уровне), «Настройки» — экран правил с «Начать». Счёт по частям — под итогом.
      case FacesNamesPhase.result:
        final m = s.result!;
        if (_writtenPractice != null) {
          return SizedBox(
            height: height.isFinite ? height : null,
            child: LevelResult.adapt(ReportOutcomeAdapter(
              title: L.t('pgStudyPractice'),
              goalMet: m.passed,
              score: '${lib.s(L.locale, 'nameRecall')}: ${m.nameRecallCorrect}/${m.nameRecallTotal}',
              action: GameResultAction(
                key: const ValueKey('fn-written-next'),
                label: L.t('nextLabel'),
                icon: Icons.arrow_forward,
                onTap: () {
                  _writtenRound += 1;
                  _playWrittenRound();
                },
              ),
              moreActions: [
                GameResultAction(
                  label: L.t('settings'),
                  icon: Icons.tune_outlined,
                  onTap: _closeWrittenPractice,
                ),
              ],
            )),
          );
        }
        return SizedBox(
          height: height.isFinite ? height : null,
          child: LevelResult.rankedRound(
            passed: m.passed,
            playedLevel: m.level,
            ladder: _ladder,
            countedWin: _counted,
            settled: _settled,
            score: '${L.t('score')}: ${m.score}',
            details: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${lib.s(L.locale, 'recognition')}: ${m.faceRecognitionCorrect}/${m.faceRecognitionTotal}'),
                Text('${lib.s(L.locale, 'nameRecall')}: ${m.nameRecallCorrect}/${m.nameRecallTotal}'),
                if (m.factRecallTotal > 0)
                  Text('${lib.s(L.locale, 'factRecall')}: ${m.factRecallCorrect}/${m.factRecallTotal}'),
              ],
            ),
            next: () => setState(() {
              _newRound();
              _session?.start(_now);
            }),
            settings: () => setState(_newRound),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  /// Портрет считается от ВЫСОТЫ ПОЛЯ, которую дал каркас, и зажат по краям:
  /// мельче 120 лицо перестаёт различаться, крупнее 200 вытесняет подписи.
  Widget _portraitExample(BuildContext context, FacesNamesSession round, FacesNamesLibrary lib) {
    // Keep the actual study targets out of the untimed settings screen.
    final people = lib.people.where((p) => !round.puzzle.studiedPersonIds.contains(p.id)).toList();
    if (people.isEmpty) return const Icon(Icons.face_outlined);
    final p = people[(round.level - 1) % people.length];
    return LayoutBuilder(
      key: Key('faces-names-setup-field-${round.level}'),
      builder: (context, box) => FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: box.maxWidth,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: _studyPortrait(context, p, lib, 112),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _studyPortrait(BuildContext context, Person person, FacesNamesLibrary lib, double size) => [
    SyntheticFaceView(face: person.face, size: size, label: lib.portrait(L.locale, person.id)),
    const SizedBox(height: 12),
    Text(_name(person), textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
    const SizedBox(height: 6),
    Text(lib.factText(L.locale, person.factId), textAlign: TextAlign.center,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
  ];

  double _faceSize(double height) => height.isFinite ? height.clamp(220, 520) * 0.42 : 180;

  double _optionFaceSize(double height, int count) {
    final base = _faceSize(height);
    return count <= 2 ? base * 0.8 : base * 0.62;
  }

  Widget? _toolbar(BuildContext context, FacesNamesSession s, FacesNamesLibrary lib) {
    switch (s.phase) {
      case FacesNamesPhase.rules:
        return _Bar(children: [
          FilledButton.icon(
            key: const ValueKey('fn-start'),
            onPressed: () => setState(() => s.start(_now)),
            icon: const Icon(Icons.play_arrow),
            label: Text(lib.s(L.locale, 'start')),
          ),
        ]);
      case FacesNamesPhase.study:
        final last = s.studyIndex + 1 >= s.puzzle.studiedPersonIds.length;
        return _Bar(children: [
          FilledButton.icon(
            key: const ValueKey('fn-next'),
            onPressed: () => setState(s.advanceStudy),
            icon: Icon(last ? Icons.check : Icons.arrow_forward),
            label: Text(lib.s(L.locale, last ? 'interference' : 'nextPerson')),
          ),
        ]);
      case FacesNamesPhase.interference:
        final q = s.currentPrompt;
        if (q == null) return null;
        return _Bar(children: [
          for (final option in q.options)
            OutlinedButton(
              key: ValueKey('sum-$option'),
              onPressed: () => _step((x) => x.answerInterference(option)),
              child: Text('$option', style: const TextStyle(fontSize: 20)),
            ),
        ]);
      case FacesNamesPhase.nameRecall:
        if (_writtenPractice case final written?) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('fn-written-name'),
                  controller: _writtenName,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submitWrittenName(),
                  decoration: InputDecoration(
                    labelText: written.text('writtenInput'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ValueListenableBuilder(
                valueListenable: _writtenName,
                builder: (context, value, _) => IconButton.filled(
                  key: const ValueKey('fn-written-submit'),
                  tooltip: written.text('writtenSubmit'),
                  onPressed: value.text.trim().isEmpty ? null : _submitWrittenName,
                  icon: const Icon(Icons.check),
                ),
              ),
            ]),
          );
        }
        final trial = s.currentTrial;
        if (trial == null) return null;
        return _Bar(children: [
          for (final id in trial.namePersonIds)
            OutlinedButton(
              key: ValueKey('name-$id'),
              onPressed: () => _step((x) => x.selectRecalledName(id, _now)),
              child: Text(_name(s.puzzle.person(id)!)),
            ),
        ]);
      case FacesNamesPhase.factRecall:
        final trial = s.currentTrial;
        if (trial == null) return null;
        return _Bar(children: [
          for (final id in trial.factIds)
            OutlinedButton(
              key: ValueKey('fact-$id'),
              onPressed: () => _step((x) => x.selectRecalledFact(id, _now)),
              child: Text(lib.factText(L.locale, id)),
            ),
        ]);
      default:
        return null;
    }
  }
}

/// Поле по центру внутри высоты, которую дал каркас. Прокрутка включается
/// только при переполнении — прибитое содержимое не должно ездить под пальцем.
class _Centered extends StatelessWidget {
  const _Centered({required this.height, required this.children});

  final double height;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
        // На всю ширину: каркас красит фон поля по его размеру, и сжатая до текста колонка
        // в «Авроре» стояла узкой полосой на фоне рамки (кадр 13.11.2026).
        width: double.infinity,
        height: height.isFinite ? height : null,
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height.isFinite ? height : 0),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: children,
              ),
            ),
          ),
        ),
      );
}

/// Ряд ответа: переносится сам, кнопки не мельче 48 по высоте.
class _Bar extends StatelessWidget {
  const _Bar({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: children,
        ),
      );
}
