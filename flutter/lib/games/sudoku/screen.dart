import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../hub_families.dart';
import '../../shell/answer_feedback.dart';
import '../../shell/game_effect_audio.dart';
import '../../shell/game_sound_family.dart';
import '../../shell/game_colors.dart';
import '../../shell/design_template.dart';
import '../../shell/ability_wallet.dart';
import '../../shell/game_clock.dart';
import '../../shell/aux_action.dart';
import '../../shell/boss_round.dart';
import '../../shell/l10n.dart';
import '../../shell/game_preset.dart';
import '../../shell/level_result.dart';
import 'keypad.dart';
import 'leave_guard.dart';
import 'marks.dart';
import '../../shell/game_shell.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/session_report.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/adaptive_trail_controller.dart';
import '../../shell/trail/credit_service.dart';
import '../../shell/trail/profile_schedule_store.dart';
import '../../shell/trail/settings_sheet.dart';
import 'generator/contract.dart';
import 'generator/engine.dart';
import 'generator/pool.dart';
import 'generator/shadow.dart';
import 'generator/store.dart';
import 'junior.dart';
import 'levels.dart';
import '../../shell/lesson_player.dart';
import '../../shell/resume_store.dart';
import '../../shell/trail_checkpoint.dart';
import 'lesson.dart';
import 'attempt.dart';
import 'help_view.dart';
import 'helpers.dart';
import 'highlight.dart';
import 'mode_board.dart';
import 'reject_why.dart';
import 'level_map.dart';
import 'rule_help.dart';
import 'modes.dart';
import 'classic_map.dart';
import 'one_map.dart';
import '../puzzles/ladder.dart' show PuzzleModes;
import 'recorded_progress.dart';
import 'resume.dart';
import 'roads.dart';
import 'rules.dart';
import 'symbols.dart';
import 'trail_profile.dart';
import 'variant_boards.dart';
import 'variant_modes.dart' show sudokuVariantNameKey;
import 'trail_credit.dart';
import 'trail_plan.dart';
import 'variant_decor.dart';

/// СУДОКУ на общем каркасе — первый экран раздела в переезде на Flutter.
///
/// 🔴 ПОЧЕМУ ЭТОТ ЭКРАН ПЕРВЫЙ. Замер по отзывам за 45 дней: у судоку ПЯТЬ жалоб на
/// вёрстку — больше, чем у любого другого экрана приложения. Все пять про одно: доска
/// и ряд цифр считались от окна, а не от места, которое реально осталось под них.
/// Здесь поле получает высоту ЧИСЛОМ от каркаса, а ряд цифр делится на равные ряды.
///
/// Правила хода — перенос `sudoku-core.ts` (`rules.dart`), сверенный с живым TS на 640
/// случаях. Доски — данными: банк классики и выгруженные вариантные доски (`levels.dart`).
/// Уровень лежит в общей памяти под тем же ключом, что у веб-версии
/// (`psygames_sudoku_level_<профиль>`), поэтому прогресс один на обе половины.
/// 🔴 БОЙ С БОССОМ — КАК В ВЕБЕ (задача 217f50de). В `app/games/sudoku.tsx` после каждого
/// третьего засчитанного уровня открывался бой, тип — из мешка `SUDOKU_BOSS_BAG`: три
/// задания перетасованы, по одному на веху, опустел — мешок заново. При переносе на
/// Flutter слой пропал молча (замер 30.09: босса не было ни в одном из 24 нативных экранов,
/// где он был в вебе). Мешок живёт на уровне модуля — как массив модуля в вебе.
/// Сверка состава с вебом — `test/sudoku_boss_test.dart` (читает список из исходника веба).
const sudokuBossTypes = [BossType.finderror, BossType.lightning, BossType.completeline];
final List<BossType> _sudokuBossBag = [];

/// Следующий тип босса из мешка.
BossType nextSudokuBoss(math.Random rnd) {
  if (_sudokuBossBag.isEmpty) _sudokuBossBag.addAll(List.of(sudokuBossTypes)..shuffle(rnd));
  return _sudokuBossBag.removeLast();
}

/// Только для проб: заправить мешок (тянется С КОНЦА) — бой нужного типа без зерна экрана.
@visibleForTesting
void fillSudokuBossBag(List<BossType> bag) => _sudokuBossBag
  ..clear()
  ..addAll(bag);

/// 🔴 БОСС — ОДНО ПРАВИЛО, ИЗ ФАЙЛА ЛЕСТНИЦЫ (решение Дениса 07.10.2026, задача 4e3d3443):
/// «босса чаще или реже — лучше привязать к смене модели генерации, но минимум каждые 10
/// уровней». Места — строки с `boss: true` в `assets/levels/sudoku-ladder-transit.json`:
/// последняя ступень каждой модели (правило, банк, размер, игра-переход) и промежуточная,
/// где модель длиннее 10 ступеней. Со `bossGame` — большой босс в другой игре (приглашение),
/// без него — бой из мешка. Мегабосс веба «каждый 15-й» и мешок «каждый 3-й» сняты: три
/// системы наложились бы друг на друга (схема — с разделом «Судоку», 92c42801).

/// Имя и описание босса из файла лестницы — словами самих игр, без новых ключей словаря.
const _ladderBossText = <String, (String, String)>{
  '/games/sudoku-samurai': ('samuraiTitle', 'samuraiDesc'),
  '/games/sudoku-fractal': ('fractalTitle', 'fractalDesc'),
  '/games/sudoku-fractal-deep': ('deepTitle', 'deepDesc'),
};

class SudokuScreen extends StatefulWidget {
  /// Адрес прежней карточки «Полегче» детского судоку ([SideMode.animals]) открывает ту же
  /// детскую карту: лёгкие поля — её уровни (`one_map.dart`).
  const SudokuScreen({super.key, required this.state, SideMode? mode, bool junior = false, this.showLevelSetup = false, this.onRegularLevels,
    this.useAuthoredTrail = const bool.fromEnvironment('PSYGAMES_SUDOKU_AUTO_TRAIL'),
  }) : mode = mode == SideMode.animals ? null : mode,
       junior = junior || mode == SideMode.animals;

  final SharedState state;

  /// Режим доски: `null` — обычная лестница, иначе «Небоскрёбы» или
  /// «Неравенства» со своей мини-лестницей на 8 ступеней и своим счётчиком.
  /// В вебе это тот же экран с адресом `/games/sudoku?mode=towers`.
  final SideMode? mode;

  /// «Судоку для малышей»: доски 4×4 (`junior.dart`), своя мини-лестница и свой счётчик;
  /// обычная лестница на 92 ступени, пилот генератора и бой с боссом не трогаются.
  /// Значки по умолчанию — звери (пока игрок сам не выбрал другие).
  final bool junior;

  /// Manual catalogue and hub entries show the home; quick starts bypass it.
  final bool showLevelSetup;
  final VoidCallback? onRegularLevels;
  final bool useAuthoredTrail;

  @override
  State<SudokuScreen> createState() => _SudokuScreenState();
}

/// Одна подпись на обе ветки раздачи: и лестницу, и режим. Второй такой же литерал
/// в коде — это лишняя строка в долге подписей и лишний ключ при переводе.
String get _noBoards => L.t('sdkNoBoards');

class _SudokuScreenState extends State<SudokuScreen> {
  /// Сколько ошибок до провала. На лестнице — поле ступени (`lives` выгрузки лестницы =
  /// `levelConfig.lives` веба: цена ошибки убывает к верху, задача 1fa57de3); пилот
  /// генератора и режимы — три, как было.
  int get errorLimit {
    if (widget.mode != null || _pilot) return 3;
    final lives = _levels?.config(_ladder.level).lives ?? 3;
    return _onRoad ? sudokuRoadLives(lives, _road, level: _ladder.level) : lives;
  }

  /// Дорога лестницы («полегче / обычная / пожёстче», roads.dart). Выбирается в паузе
  /// между партиями, помнится в общей памяти под ключом веба.
  SudokuRoad _road = defaultSudokuRoad;

  /// Дорога действует только на лестнице: у режимов, малышей и пилота своих дорог нет.
  bool get _onRoad => widget.mode == null && !widget.junior && !_pilot;

  late LevelLadder _ladder;
  late final _feedback = AnswerFeedback(widget.state);
  SudokuLevels? _levels;
  SudokuLevels? _legacyLevels;
  SudokuTrailProfile? _trailProfile;
  AdaptiveTrailController? _adaptive;
  TrailCreditService? _trailCredit;
  bool _editingTrailSettings = false;
  bool _openingGameStep = false;
  bool _trailQueueActive = false;
  SudokuBoard? _board;
  bool _startedFromSetup = false;
  bool _startingFromSetup = false;
  bool _setupReplay = false;
  int? _setupPick;
  int? _sideAttemptStep;
  static const _growthChoice = 0;
  int? _sideSizeChoice;
  bool get _growingSide => _sideSizeChoice == _growthChoice;
  int? get _fixedSideSize => _growingSide ? null : _sideSizeChoice;
  int? _sideFieldSize(int step) => _growingSide ? sudokuSizeAt(step) : _fixedSideSize;

  ResumeStore _sizedResume(int size) => ResumeStore(
    widget.state,
    _growingSide ? sudokuGrowthId(widget.mode!) : 'sudoku_${widget.mode!.name}_size_$size',
    sudokuResumeVersion,
  );
  SudokuRoad? _setupRoad;
  SkinChoice? _setupSkin;
  Future<Map<int, int>>? _setupStars;
  int? _modeStars;
  RecordedLevelJourney? _modeJourney;
  bool _settlingWin = false;
  bool _roadWinCounted = false;

  bool get _showSetup => widget.showLevelSetup &&
      showPersonalGameHome(!_startedFromSetup) && !GamePreset.flag('resume');

  late final bool _ownedLaunch;
  late final bool _preschoolWorkout;
  late final TrailCheckpoint? _guestResume;
  String get _finiteId =>
      widget.junior ? juniorLadderId : _side!.gameId;
  int? get _finiteCurrent => _map != null ? _map!.current : _fixedSideSize != null ? null : widget.junior
      ? _junior?.step
      : widget.mode != SideMode.free || _growingSide ? _side?.step : null;
  int? get _finiteLast => _map != null ? _map!.last : _fixedSideSize != null ? null : widget.junior
      ? _junior?.steps
      : widget.mode != SideMode.free || _growingSide ? _side?.last : null;

  /// Единая карта классики и детского (`one_map.dart`); `null` — у экрана одна дорожка
  /// либо это тропа или зарядка со своими номерами.
  SudokuMapProgress? _map;
  ClassicBoards? _classic;

  /// Доска ступени режима; у единой карты классики — её места.
  SideBoard? _modeBoard(int step, {required int seed, bool authored = false}) => _classic != null
      ? _classic!.board(step, seed: seed, authored: authored)
      : _sideModes?.boardFor(widget.mode!, step, seed: seed);

  /// Партия, начатая в отдельном «Судоку Тэтхэма» до объединения.
  Map<String, Object?>? _tathamSave(int step) => _classic != null && _map!.resumesTatham(step)
      ? soloResume(ResumeStore(widget.state, 'puzzles_native_puzzles_solo', 1).peek(), step)
      : null;

  /// Ступень на экране: у карты — место на ней, у режима — его счётчик.
  int get _modeStep => _sideAttemptStep ?? _map?.current ?? _side?.step ?? 1;

  /// Лёгкое поле детской карты: его незаконченная партия живёт в прежней записи.
  bool _juniorSize(int level) => widget.junior && (_map?.at(level).size ?? false);

  /// Имя партии в статистике — под номером своей записи: история прежних уровней цела.
  ({String mode, int level}) _juniorReport(int level) {
    final entry = _map?.at(level);
    if (entry == null) return (mode: 'junior-$level', level: level);
    return entry.size
        ? (mode: '${SideMode.animals.name}-growth-${entry.level}', level: entry.level)
        : (mode: 'junior-${entry.level}', level: entry.level);
  }
  ResumeStore get _juniorSizeResume =>
      ResumeStore(widget.state, sudokuGrowthId(SideMode.animals), sudokuResumeVersion);

  SudokuBoard? _juniorBoard(int step, int pick) {
    final kids = _kids, modes = _sideModes, map = _map;
    if (kids == null) return null;
    return map == null || modes == null
        ? kids.board(step, pick)
        : juniorMapBoard(map.map, kids, modes, step, pick);
  }

  /// Половина режима: доски, счётчик ступени и текущая доска.
  SideModes? _sideModes;
  SideProgress? _sideProgress;
  SideProgress? _growthProgress;
  SideProgress? get _side => _growingSide ? _growthProgress : _sideProgress;
  SideBoard? _sideBoard;

  /// Решение текущей доски — что бы её ни выдало, лестница или режим.
  List<List<int>>? get _solution => _sideBoard?.solution ?? _board?.solution;

  /// Сторона доски: у небоскрёбов 6, у остальных 9 (у первых ступеней лестницы тоже 6).
  int get _n => _sideBoard?.n ?? _board?.n ?? 9;

  /// ТЕНЕВОЙ ШАГ ГЕНЕРАТОРА (§10.2): он записывает, что выбрал бы, и учит рейтинг на
  /// исходах настоящих партий. Человеку при этом выдаётся ПРЕЖНЯЯ доска прописанной
  /// лестницы — путь генератора включается отдельным флагом и здесь ничего не решает.
  GeneratorShadow? _shadow;
  List<Template> _pool = const [];
  Template? _givenTemplate;
  late String _dealId;

  /// 🔴 ПИЛОТ ГЕНЕРАТОРА (§10 шаг 3) — ОТДЕЛЬНЫЙ ПУТЬ ЗА ФЛАГОМ, включается в меню паузы.
  /// Включён: доску выбирает рейтинг, номер уровня — счётчик побед пилота. Выключен:
  /// основная лестница ровно как была — ни один её ключ пилот не пишет.
  GeneratorStore? _genStore;
  bool _pilot = false;
  Map<String, List<int>> _levelsOfTemplate = const {};
  Template? _pilotTemplate;

  /// Ступень лестницы, чья доска выдана под выбранный шаблон: от неё — подсказки и очки.
  int _pilotLevel = 1;
  int _pilotSeed = 0;
  int _pilotWins = 0;

  /// Сколько раз подряд нажато «ещё раз эту же»: номер попытки входит в зерно, поэтому
  /// доска другая, а трудность — та же (решение Дениса 23.09.2026).
  int _attempt = 0;
  Template? _repeatable;
  String _pilotEventId = '';

  List<List<int>> _grid = const [];
  List<List<bool>> _given = const [];
  /// 🔴 ШАГ ИСТОРИИ — ТРЁХ ВИДОВ, А НЕ ОДНОГО. Пока история знала только цифры,
  /// «Отменить» молча не возвращала ни пометку, ни цвет: человек ставит девять
  /// кандидатов, жмёт отмену — и ничего не происходит. Кнопка, которая работает
  /// через раз, хуже отсутствующей, потому что в неё верят.
  final List<_Step> _history = [];

  /// Карандашные пометки и раскраска — бухгалтерия игрока, по клетке на каждую.
  List<List<int>> _marks = const [];
  List<List<int>> _colors = const [];

  /// Карандаш и цвет — ВЗАИМОИСКЛЮЧАЮЩИЕ режимы, как в вебе: в цвете цифры не
  /// вводятся (касание клетки красит), в карандаше касание по-прежнему выбирает.
  bool _pencil = false;
  int? _paint;

  ({int r, int c})? _selected;
  int _errors = 0;

  /// Почему последняя цифра не подошла — ключ словаря (`reject_why.dart`); живёт до следующей
  /// верной цифры или новой раздачи, как строка веба (`rejectWhy`).
  String? _whyKey;

  /// Помощники (`helpers.dart`): настройка «Обычной» дороги, строка над клавишами, мешающая
  /// цифра и открытое объяснение подсказки.
  late bool _helpersSetting = sudokuHelpersSetting(widget.state, widget.state.activeProfile);
  ({String text, bool error})? _helpNote;
  SudokuCellRef? _helpConflict;
  SudokuHintReason? _hintShown;

  bool get _helpers =>
      _onRoad && _board != null && _sideBoard == null &&
      sudokuHelpersFit(_board!.variant) && sudokuHelpersOn(_road, setting: _helpersSetting);

  SudokuHelperBoard _helperBoard() => SudokuHelperBoard(
      grid: _grid, solution: _solution!, br: _board!.br, bc: _board!.bc,
      variant: _board!.variant, regions: _board!.geometry.regions);

  void _clearHelp() {
    _helpNote = null;
    _helpConflict = null;
    _hintShown = null;
  }

  void _setHelpers(bool on) {
    unawaited(widget.state.set(sudokuHelpersKey(), on ? '1' : '0'));
    setState(() {
      _helpersSetting = on;
      _clearHelp();
    });
  }

  /// Что доске показать от помощников; `null` — вид обычный.
  SudokuBoardHelp? get _boardHelp {
    if (!_helpers) return null;
    final sel = _selected, why = _hintShown;
    return SudokuBoardHelp(
      highlight: why?.digit ?? (sel == null ? 0 : _grid[sel.r][sel.c]),
      conflict: _helpConflict,
      hint: why,
    );
  }

  int _hintsUsed = 0;

  /// Клетки, за чьё объяснение подсказка уже потрачена: показать его снова и поставить
  /// цифру — бесплатно. Живёт вместе с партией.
  final Set<int> _paidHints = {};
  bool _answersRevealed = false;
  late final _revealed = SudokuRevealedBoards(widget.state);
  String get _answerId => sudokuAnswerId(
      _sideBoard?.puzzle ?? _board!.puzzle, _solution!);
  /// Учебная попытка — только когда ответы этой доски ПОКАЗАНЫ (разбор учителя на ней, урок):
  /// уровня и рейтинга она не даёт. Подсказка открывает одну цифру — это помощь, а не показанное
  /// решение: ступень засчитывается, рейтинг — нет ([_checkWin], `Outcome.assisted`).
  /// 🔴 С 04.10 по 20.10 здесь стояло `|| _hintsUsed > 0`, и любая подсказка делала партию учебной —
  /// так у «Релакс» (L76–L79) каждая решённая доска с одной подсказкой не засчитывалась.
  bool get _assisted => _answersRevealed;
  String? _avoidAnswerId;
  bool _rejectIndependent(String id) => id == _avoidAnswerId || _revealed.contains(id);
  bool get _introFinished =>
      _growingSide && _won && !_assisted &&
      _modeStars != null && _endLevel == sudokuGrowthSteps &&
      widget.onRegularLevels != null;

  Future<void> _openRegularLevels() async {
    if (!_introFinished) return;
    await widget.state.set(
      sudokuSizeTrackKey(widget.mode!, widget.state.activeProfile),
      'legacy',
    );
    if (mounted) widget.onRegularLevels!();
  }

  void _newIndependentBoard() {
    if (_solution != null) _avoidAnswerId = _answerId;
    if (_setupReplay && _won && !_assisted) {
      _setupReplay = false;
      _sideAttemptStep = null;
      final resume = widget.mode != null
          ? _resumeMode()
          : _onRoad ? _resumeLadder()
          : _map != null ? _resumeLadder(juniorSize: true) : Future.value(false);
      unawaited(resume.then((restored) {
        if (mounted && !restored) _deal();
      }));
      return;
    }
    _deal();
  }

  void _beginAttempt() {
    _resetOutcome();
    _answersRevealed = _solution != null && _revealed.contains(_answerId);
  }

  void _resetOutcome() {
    _endLevel = null;
    _roadWinCounted = false;
    _modeStars = null;
    _modeJourney = null;
    _settlingWin = false;
  }

  /// 🔴 ЗНАЧКИ ВМЕСТО ЦИФР (задача f1e1ff9c): предпочтение игрока и набор значков
  /// выданной доски. Внутри игра живёт цифрами — значок меняет только то, что видно.
  SkinChoice _choice = const SkinChoice(SudokuSkin.digits);
  SudokuSymbols _symbols = SudokuSymbols.digits(9);
  int _dealSeed = 1;

  String get _skinKey => SharedState.gamePreferenceKey('sudoku_skin');

  /// Значки для доски лестницы или пилота; у режимов («Небоскрёбы», «Неравенства»)
  /// цифры — высоты и неравенства без чисел не читаются.
  void _applySymbols(SudokuBoard? board, int seed) {
    _dealSeed = seed;
    _symbols = board == null || widget.mode != null
        ? SudokuSymbols.digits(board?.n ?? 9)
        : symbolsFor(
            skin: _choice.skin,
            style: _choice.style,
            variant: board.variant,
            solution: board.solution,
            language: widget.state.language,
            seed: seed,
          );
  }

  /// Что реально видно на доске — для отчёта партии (буквы на термометрах не ставятся,
  /// поэтому выбор игрока и показанное могут расходиться).
  String? get _skinShown => _symbols.images != null
      ? (_symbols.isDigits ? 'drawn:${_choice.style}' : SudokuSkin.animals.name)
      : _symbols.isDigits
          ? null
          : SudokuSkin.letters.name;

  /// Купленные в магазине наборы — общая память с вебом (frontend/src/services/cosmetics.ts).
  List<String> get _unlocked {
    final raw = widget.state.get('${SharedState.prefix}cosmetics_unlocked_${widget.state.activeProfile}');
    if (raw == null || raw.isEmpty) return const [];
    try {
      return (jsonDecode(raw) as List).cast<String>();
    } catch (_) {
      return const [];
    }
  }

  /// Название набора — литералами: ключ, собранный из переменной, в словарь сборки не
  /// попадает, и экран показал бы сам ключ.
  static String _styleName(String st) => switch (st) {
        'rainbow' => L.t('cosName_digits_rainbow'),
        'pastel' => L.t('cosName_digits_pastel'),
        'neon' => L.t('cosName_digits_neon'),
        'elegant' => L.t('cosName_digits_elegant'),
        _ => L.t('digitsCandy'),
      };

  /// «Стиль цифр»: обычные, буквы (только где положены), пять рисованных наборов веба.
  Future<void> _pickSkin() async {
    final board = _board;
    final profile = widget.state.activeProfile, unlocked = _unlocked;
    final picked = await showModalBottomSheet<SkinChoice>(
      context: context,
      showDragHandle: true,
      // Лист растёт по содержимому: по умолчанию он режется на 9/16 экрана, и последние
      // наборы уходили за край — выбор, который надо искать прокруткой (замер пробой 30.09).
      isScrollControlled: true,
      builder: (ctx) {
        Widget option(Key key, SkinChoice c, Widget leading, String title, {bool enabled = true}) {
          final on = c.name == _choice.name;
          return ListTile(
            key: key,
            leading: leading,
            title: Text(title),
            enabled: enabled,
            trailing: on ? const Icon(Icons.check) : (enabled ? null : const Icon(Icons.lock_outline)),
            onTap: enabled ? () => Navigator.of(ctx).pop(c) : null,
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                option(const Key('skin-digits'), const SkinChoice(SudokuSkin.digits),
                    const Icon(Icons.pin_outlined), L.t('digitsPlain')),
                if (board != null && skinApplies(board.variant))
                  option(const Key('skin-letters'), const SkinChoice(SudokuSkin.letters),
                      const Icon(Icons.abc), L.t('sudokuSkinLetters')),
                if (board != null && skinApplies(board.variant))
                  option(const Key('skin-animals'), const SkinChoice(SudokuSkin.animals),
                      Image.asset(animalImage(0), width: 32, height: 32), L.t('sudokuSkinAnimals')),
                for (final st in digitStyles)
                  option(
                    Key('skin-drawn-$st'),
                    SkinChoice(SudokuSkin.drawn, st),
                    Image.asset(digitImage(st, 5), width: 32, height: 32),
                    _styleName(st),
                    enabled: styleOwned(st, profile, unlocked),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    widget.state.set(_skinKey, picked.name);
    setState(() {
      _choice = picked;
      _applySymbols(_board, _dealSeed);
    });
  }

  /// Переделки — как у веба: в клетке стояла цифра, и её сменили или стёрли.
  /// Веб пишет это число в каждую победу (`backtrack_count`) — «решал неуверенно».
  int _backtracks = 0;

  /// Когда раздана доска — от этого считается время партии в отчёте.
  /// Начало партии по ИГРОВЫМ часам (мс): пауза и разбор поверх игры время партии не
  /// съедают (гейт game_clock_discipline_test, #74).
  int _startedAt = gameNow();

  int get _elapsed => (gameNow() - _startedAt) ~/ 1000;
  bool _won = false;

  /// Итог боя с боссом этой партии: `null` — боя не было.
  bool? _boss;

  /// Ступень лестницы в ДРУГОЙ игре (181–212: «Кошки», сетки Тэтхэма) — вместо доски карточка
  /// «Начать». `null` — ступень своя, с доской.
  LadderTransit? _gameStep;

  /// Пройдена последняя ступень лестницы — дальше генератор (карточка вместо доски).
  bool _ladderDone = false;
  bool _lost = false;

  /// 🔴 СТУПЕНЬ СЫГРАННОЙ ПАРТИИ — ДЛЯ ШАПКИ, ПОКА НА ЭКРАНЕ ИТОГ. [LevelLadder.win] поднимает
  /// ступень сразу, и до 21.10 над решённой доской с «Далее» шапка уже показывала следующую
  /// (замер: «Кошки», ступень 1 → «Уровень: 2»). Тот же дефект веба чинила ветка 17.09
  /// `sudoku/cleared-card-level`, в натив он переехал вместе с экраном.
  int? _endLevel;

  int get _hudLevel => _won ? (_endLevel ?? _ladder.level) : _ladder.level;
  String? _failure;

  /// 🔴 ВТОРАЯ ЖИЗНЬ И КУПЛЕННАЯ ПОДСКАЗКА (задача 576405e7, решение Дениса 08.10).
  ///
  /// Ошибки кончились, а в кошельке есть штука — партия не обрывается, а ЗАМИРАЕТ и
  /// спрашивает ([_deathOffer]), как в «Мишенях». Потраченная жизнь даёт ровно одну ошибку
  /// сверх ступени ([_errorCap]); сами ошибки остаются в записи. Одна на партию.
  /// Это дополнительная жизнь, а не показ решения: решённая доска засчитывается.
  /// Купленная подсказка — помощь, как бесплатная: ступень засчитывается (правило #355, 20.10).
  late final _wallet = AbilityWallet(widget.state);
  bool _deathOffer = false;
  bool _lifeSpent = false;

  /// Списание в полёте — второе нажатие не проходит (у веба — `spendingRef`).
  bool _spending = false;

  /// Сколько подсказок в этой партии куплено сверх бесплатных — в отчёт и в снимок.
  int _boughtHints = 0;

  /// Ввод закрыт: партия кончилась или ждёт решения о второй жизни.
  bool get _halted => _won || _lost || _deathOffer;

  /// Порог провала: ступень плюс одна, если вторая жизнь потрачена.
  int get _errorCap => errorLimit + (_lifeSpent ? 1 : 0);

  late final SessionLaunch _sessionLaunch;

  @override
  void initState() {
    super.initState();
    _sessionLaunch = SessionLaunch.capture();
    _ownedLaunch = GamePreset.isWarmup || GamePreset.isTransit;
    _preschoolWorkout = widget.junior && GamePreset.isPreschoolWorkout;
    _guestResume = widget.junior || widget.mode == SideMode.free
        ? TrailCheckpoint.current(widget.state, host: 'sudoku') : null;
    _road = sudokuRoadOf(widget.state.get(sudokuRoadKey(widget.state.activeProfile))) ?? defaultSudokuRoad;
    _ladder = _ladderUpTo(SudokuLevels.fallbackLast);
    _boot();
  }

  /// 🔴 ПОТОЛОК ЛЕСТНИЦЫ — ИЗ ДАННЫХ, А НЕ ЧИСЛОМ В КОДЕ (01.10.2026, задача 5b0b7ca2).
  /// Здесь стояло `maxLevel: 92`: ступени 93–96 «немецкого шёпота» выгрузились, а победа
  /// на 92-й оставляла человека на 92-й навсегда — новые ступени были бы недостижимы.
  /// Поймала проба нажатиями `sudoku_whisper_screen_test.dart`, а не пробы данных.
  ///
  /// Хранилище — дороги (`SudokuRoadStore`): лестница читает уровень ВЫБРАННОЙ дороги с
  /// переносом пройденного вниз и пишет только её счётчик. На обычной дороге ключ прежний.
  ///
  /// 🔴 ПОТОЛОК — НА ОДНУ ВЫШЕ ПОСЛЕДНЕЙ СТУПЕНИ (задача a72d652a, 21.10.2026). Победа на последней
  /// ступени (212) оставляла человека на ней же, и он переигрывал «Заполнение» уровня 4 по кругу;
  /// генератор включался только из меню паузы. «Ступень за последней» значит «лестница пройдена»:
  /// экран предлагает генератор (`_ladderDoneCard`).
  LevelLadder _ladderUpTo(int last, [SudokuLevels? levels]) =>
      LevelLadder(gameId: 'sudoku', store: SudokuRoadStore(widget.state, _road), maxLevel: last + 1, lastLevel: last, sectors: _sectors(last, levels ?? _levels));

  /// Секторы карты «Судоку» — отрезки лестницы с одним вариантом правил («Диагональ», «Небоскрёбы»…);
  /// ступени выше досок (в других играх) — общими секторами каркаса. Данные игры, вид — каркаса.
  List<LevelSector>? _sectors(int last, SudokuLevels? levels) {
    if (levels == null) return null;
    final out = <LevelSector>[];
    if (levels.hasTrailOrder) {
      String? previous;
      for (var n = 1; n <= levels.lastStep; n++) {
        final guest = _gameStepAt(levels, n);
        final group = guest == null ? levels.config(n).variant : guest.game;
        final name = guest == null
            ? variantTitle(group)
            : L.t(_gameTitleKey(guest.game));
        if (out.isNotEmpty && group == previous) {
          final sector = out.last;
          out[out.length - 1] = LevelSector(
            from: sector.from, to: n, name: sector.name, landmark: sector.landmark,
          );
        } else {
          // Pilot only at the first Cats sector of the ordered Sudoku trail.
          // Require the real route too: a future reorder must not mislabel it.
          out.add(LevelSector(
            from: n, to: n, name: name,
            landmark: n == 93 && Uri.tryParse(guest?.game ?? '')?.path == '/games/cats'
                ? LevelSectorLandmark(
                    towerAsset: 'assets/trail_landmarks/meowdoku-tower.webp',
                    guideAsset: 'assets/trail_landmarks/meowdoku-guide.webp',
                    destination: L.t('sudokuTrailMeowdoku'),
                  )
                : null,
          ));
        }
        previous = group;
      }
      return out;
    }
    for (var n = 1; n <= levels.lastLevel; n++) {
      final v = levels.config(n).variant;
      if (out.isNotEmpty && levels.config(out.last.from).variant == v) {
        out[out.length - 1] = LevelSector(from: out.last.from, to: n, name: out.last.name);
      } else {
        out.add(LevelSector(from: n, to: n, name: variantTitle(v)));
      }
    }
    if (last > levels.lastLevel) {
      out.addAll(defaultLevelSectors(last).where((s) => s.to > levels.lastLevel).map((s) =>
          LevelSector(from: math.max(s.from, levels.lastLevel + 1), to: s.to, name: s.name)));
    }
    return out;
  }

  Future<void> _boot() async {
    final original = await SudokuLevels.load();
    SudokuTrailProfile? trail;
    if (widget.useAuthoredTrail && !_ownedLaunch && widget.mode == null && !widget.junior) {
      try {
        trail = await openSudokuTrail(widget.state, original);
        if (trail != null && !_showSetup && !await trail.remember(widget.state)) {
          trail = null;
        }
      } catch (error) {
        // A malformed order must not overwrite the previous map or progress.
        debugPrint('Sudoku trail not opened: $error');
        trail = null;
      }
    }
    final levels = trail?.levels ?? original;
    TrailCreditService? credit;
    if (trail != null) {
      try {
        credit = await sudokuCreditService(widget.state);
        await credit.recover(sudokuCreditHub, trail.profile);
      } catch (error) {
        // A credit retry must never block opening the underlying trail.
        debugPrint('Sudoku trail credit not ready: ${error.runtimeType}');
      }
    }
    AdaptiveTrailController? adaptive;
    if (trail != null) {
      final playable = trail.roster;
      final steps = [
        for (var position = 1; position <= levels.lastStep; position++)
          SudokuTrailStep.fromJson(levels.transitRow(position)!),
      ];
      adaptive = AdaptiveTrailController(
        state: widget.state,
        profile: trail.profile,
        hub: sudokuCreditHub,
        taskIds: steps.map((step) => step.taskId).toList(),
        gameOf: playable.gameOfId,
        enabledGames: () => trail!.enabledGames,
        enabledTask: (id) => trail!.isEnabledTask(id),
        earnedSteps: () => _ladder.best - 1,
      );
      await adaptive.load();
    }
    _ladder = _ladderUpTo(levels.lastStep, levels);
    await _ladder.load();
    // The authored ladder still owns earned progress. A skipped guest only
    // changes the personal queue, so restore its open task as an attempt.
    _trailQueueActive = false;
    if (adaptive != null) {
      final saved = await _ladder.stars();
      final personal = adaptive.resumeAfterSkip(
        stars: {
          for (final entry in saved.entries)
            if (entry.key >= 1 && entry.key <= adaptive.taskIds.length)
              adaptive.taskIds[entry.key - 1]: entry.value,
        },
        nextIndex: _ladder.level - 1,
      );
      if (personal != null) {
        _trailQueueActive = true;
        _ladder.restoreAttemptLevel(personal.index + 1);
      }
    }
    await WordokuWords.load();
    // Лестница нужна и в режиме: потолок подсказок берётся по номеру ступени — ровно
    // так же, как в веб-половине (там в режиме `level` держит номер ступени).
    final modes = widget.mode == null && !widget.junior ? null
        : isVariantMode(widget.mode) ? await loadVariantBoards(widget.mode!, original)
        : await SideModes.load();
    final kids = widget.junior ? await KidsBoards.load() : null;
    if (widget.mode == SideMode.classic) await PuzzleModes.load();
    if (!mounted) return;
    setState(() {
      _levels = levels;
      _legacyLevels = original;
      _trailProfile = trail;
      _adaptive = adaptive;
      _trailCredit = credit;
      final savedSkin = widget.state.get(_skinKey);
      _choice = _preschoolWorkout || (widget.junior && savedSkin == null)
          ? const SkinChoice(SudokuSkin.animals)
          : SkinChoice.parse(savedSkin);
      _pool = buildPool(original);
      final store = GeneratorStore(widget.state);
      _genStore = store;
      _shadow = GeneratorShadow(store);
      _levelsOfTemplate = levelsByTemplate(original);
      // Карточка авторской тропы всегда открывает карту. Старый флаг пилота
      // остаётся в профиле, но не выбирает маршрут вместо игрока.
      // Войти в генератор по-прежнему можно явным действием из паузы.
      _pilot = !widget.useAuthoredTrail && widget.mode == null &&
          !widget.junior && store.enabled;
      if (_pilot) _pilotWins = store.load().adaptiveWins;
      _sideModes = modes;
      if (widget.mode case final mode?) {
        final regularSteps = modes!.authoredSteps(mode);
        _sideProgress = SideProgress(widget.state, mode, regularSteps: regularSteps == 0 ? null : regularSteps);
        if (modes.sizesFor(mode).length == sudokuGrowthSteps) {
          _growthProgress = SideProgress(widget.state, mode, sizeGrowth: true);
          final profile = widget.state.activeProfile;
          final recordedChoice = widget.state.get(sudokuSizeTrackKey(mode, profile));
          final savedGrowth = ResumeStore(widget.state, sudokuGrowthId(mode), sudokuResumeVersion);
          final chooseGrowth = mode != SideMode.classic && widget.showLevelSetup &&
                  (mode != SideMode.free || recordedChoice == 'growth') &&
                  prefersSudokuGrowth(widget.state, mode) &&
                  (!GamePreset.flag('resume') ||
                      recordedChoice == 'growth' ||
                      savedGrowth.peek() != null ||
                      _growthProgress!.step > 1);
          if (GamePreset.sudokuTrailIntro || (!_ownedLaunch && chooseGrowth)) {
            _sideSizeChoice = _growthChoice;
          }
        }
        if (mode == SideMode.classic && !_ownedLaunch) {
          _map = SudokuMapProgress.classic(widget.state);
          _classic = ClassicBoards(modes, original);
        }
        if (GamePreset.isTransit) {
          final currentSide = _side!;
          _sideAttemptStep = GamePreset.num('lvl', currentSide.step)
              .clamp(1, currentSide.last);
        }
      }
      if (kids != null) {
        _kids = kids;
        _junior = JuniorProgress(widget.state, kids.steps.length);
        if (!_ownedLaunch) {
          _map = SudokuMapProgress.junior(widget.state, juniorOneMap(kids, modes!));
        }
        if (_preschoolWorkout) {
          _sideAttemptStep = 1;
        } else if (_guestResume != null) {
          _sideAttemptStep = GamePreset.num('lvl', 1).clamp(1, kids.steps.length);
        }
      }
      if (_showSetup) _loadSetupStars();
    });
    if (_showSetup) return;
    if (!_ownedLaunch && _onRoad && await _resumeLadder()) return;
    if ((!_ownedLaunch || _guestResume != null) && widget.mode != null && await _resumeMode()) return;
    if (_guestResume != null && widget.junior && await _resumeLadder(juniorGuest: true)) return;
    if (_map != null && widget.junior && await _resumeLadder(juniorSize: true)) return;
    _deal();
  }

  @override
  void dispose() {
    _persist();   // уход с экрана — с живым временем, а не с тем, что было на прошлом ходу
    unawaited(_feedback.dispose());
    super.dispose();
  }

  /// 🔴 НЕЗАКОНЧЕННАЯ ПАРТИЯ — формат веба (resume.dart; сверка 138f7818, п.3). У лестницы слот
  /// веба (`sudoku`), у режима — свой (`sudoku_<режим>`): ход в режиме не стирает доску лестницы.
  late final ResumeStore _resume = ResumeStore(
    widget.state,
    widget.mode == null ? sudokuGameId : '${sudokuGameId}_${sideModeName(widget.mode!)}',
    sudokuResumeVersion,
  );
  ResumeStore? _attemptResume;

  /// Older builds kept one slot. Keep it when it matches, and give another
  /// road or free preset a separate slot rather than replacing that board.
  Future<Map<String, Object?>?> _loadResume({
    String? alternate,
    required bool Function(Map<String, Object?>) sameSlot,
  }) async {
    final old = await _resume.load(preserveInvalid: widget.showLevelSetup);
    if (alternate != null && (old == null || !sameSlot(old))) {
      final scoped = ResumeStore(widget.state, alternate, sudokuResumeVersion);
      final saved = await scoped.load(preserveInvalid: widget.showLevelSetup);
      if (saved != null || old != null) {
        _attemptResume = scoped;
        return saved;
      }
    }
    _attemptResume = _resume;
    return old;
  }

  /// Вариант правил доски режима — как его понимает проверка хода.
  String _modeVariant(SideMode mode, SideBoard board) => switch (mode) {
        SideMode.killer => 'killer',
        SideMode.free || SideMode.classic || SideMode.animals => board.geometry.regions == null ? 'none' : 'jigsaw',
        _ => sideModeName(mode),
      };

  /// Записать (или стереть, если партия кончилась). Лестница и режимы; пилот и малыши не
  /// сохраняются. Без ожидания — экран не ждёт диска между касаниями.
  void _persist() {
    if (_setupReplay || (_ownedLaunch && _guestResume == null)) return;
    final board = _board, side = _sideBoard, mode = widget.mode;
    final modeGame = mode != null && side != null;
    final juniorGuest = widget.junior && _guestResume != null;
    final juniorSize = board != null && _juniorSize(board.level);
    if (!(modeGame || ((_onRoad || juniorGuest || juniorSize) && board != null)) || _grid.isEmpty) return;
    final slot = juniorSize ? _juniorSizeResume : _attemptResume ?? _resume;
    final guest = _guestResume;
    if (_won || _lost) {
      unawaited(guest?.clear() ?? slot.clear());
      return;
    }
    final snapshot = sudokuSnapshot(
      mode: modeGame ? sideModeName(mode) : juniorGuest ? 'junior'
          : juniorSize ? sideModeName(SideMode.animals) : 'levels',
      level: modeGame ? side.step : juniorSize ? _map!.at(board.level).level : board!.level,
      road: modeGame || juniorSize ? defaultSudokuRoad.name : _road.name,
      variant: modeGame ? _modeVariant(mode, side) : board!.variant,
      n: _n,
      br: side?.br ?? board!.br,
      bc: side?.bc ?? board!.bc,
      puzzle: side?.puzzle ?? board!.puzzle,
      solution: _solution!,
      grid: _grid,
      given: _given,
      colors: _colors,
      marks: _marks,
      geometry: side?.geometryJson ?? board!.geometryJson,
      errors: _errors,
      hintUses: _hintsUsed,
      paidHints: _paidHints,
      answersRevealed: _answersRevealed,
      secondLife: _lifeSpent,
      boughtHints: _boughtHints,
      hintMax: _hintMax,
      backtracks: _backtracks,
      elapsed: _elapsed,
      moves: [
        for (final h in _history)
          (
            kind: switch (h.kind) { _StepKind.digit => 'digit', _StepKind.mark => 'pencil', _StepKind.color => 'color', _StepKind.swept => 'swept' },
            r: h.r,
            c: h.c,
            from: h.was,
            to: h.to,
          ),
      ],
    );
    if (_onRoad) unawaited(keepSudokuHelpersSetting(widget.state, _helpersSetting));
    unawaited(guest?.save(snapshot) ?? slot.save(snapshot));
  }

  /// Поднять партию выбранной дороги и ступени, не заменяя доску другой
  /// дороги. Банк узнаём по ступени, как при раздаче.
  Future<bool> _resumeLadder({bool juniorGuest = false, bool juniorSize = false}) async {
    final levels = _levels;
    final junior = juniorGuest || juniorSize;
    final place = juniorSize ? _modeStep : null;
    if (place != null && !_juniorSize(place)) return false;
    final saved = juniorGuest ? _guestResume?.read() : juniorSize
        ? await _juniorSizeResume.load(preserveInvalid: widget.showLevelSetup)
        : await _loadResume(
      alternate: 'sudoku_road_${_road.name}',
      sameSlot: (raw) => sudokuFromSnapshot(raw)?.road == _road.name,
    );
    if (levels == null || saved == null || !mounted) return false;
    final r = sudokuFromSnapshot(saved, mode: juniorGuest ? 'junior'
        : juniorSize ? sideModeName(SideMode.animals) : 'levels');
    final level = juniorGuest ? _sideAttemptStep
        : place != null ? _map!.at(place).level : _ladder.level;
    if (r == null || r.level != level || (!juniorSize && r.road != _road.name)) return false;
    final cfg = levels.config(r.level);
    final board = SudokuBoard(
      level: place ?? r.level,
      n: r.n,
      br: r.br,
      bc: r.bc,
      variant: r.variant,
      puzzle: r.puzzle,
      solution: r.solution,
      geometry: r.boardGeometry,
      geometryJson: r.geometry,
      rating: !junior && cfg.fromBank ? levels.bankRating(r.level, shift: sudokuRoadShift(_road)) : null,
    );
    setState(() {
      _board = board;
      _resetOutcome();
      _applySymbols(board, juniorGuest ? _guestResume!.seed : board.level);
      _failure = null;
      _grid = r.grid;
      _given = r.given;
      _history
        ..clear()
        ..addAll([
          for (final m in r.moves)
            _Step(
              switch (m.kind) { 'pencil' => _StepKind.mark, 'color' => _StepKind.color, 'swept' => _StepKind.swept, _ => _StepKind.digit },
              m.r,
              m.c,
              m.from,
              m.to,
            ),
        ]);
      _marks = r.marks;
      _colors = r.colors;
      _pencil = false;
      _paint = null;
      _selected = null;
      _errors = r.errors;
      _whyKey = null;
      _hintsUsed = r.hintUses;
      _paidHints
        ..clear()
        ..addAll(r.paidHints);
      // Подсказка ответов не показывает. Снимок с подсказками несёт флаг и запись в реестре от
      // правила 04.10–20.10 («подсказка = раскрытие»): учитель работает на ОТДЕЛЬНОЙ доске, так
      // что на этой доске их могла поставить только подсказка — по ним партию не судим.
      _answersRevealed = r.answersRevealed || (r.hintUses == 0 && _revealed.contains(_answerId));
      _backtracks = r.backtracks;
      // Время — с НАКОПЛЕННОГО: часы между сессиями ушли вперёд, а партия всё это время стояла.
      _startedAt = gameNow() - r.elapsed * 1000;
      _won = false;
      _boss = null;
      _lost = false;
      _deathOffer = false;
      _lifeSpent = r.secondLife;
      _boughtHints = r.boughtHints;
    });
    if (_answersRevealed) await _revealed.mark(_answerId);
    _reofferIfOut();
    if (!junior) _recordDeal(board);
    return true;
  }

  /// Поднять партию режима. Чужая ступень не поднимается (например, в «Свободно» выбран
  /// другой пресет) — тогда раздаётся своя доска, и снимок она перезапишет.
  Future<bool> _resumeMode() async {
    final mode = widget.mode, side = _side;
    if (mode == null || side == null) return false;
    final step = _fixedSideSize == null ? _modeStep : 1;
    final size = _sideFieldSize(step);
    final Map<String, Object?>? saved;
    if (_guestResume case final guest?) {
      saved = guest.read();
    } else if (size != null) {
      final slot = _sizedResume(size);
      _attemptResume = slot;
      saved = await slot.load(preserveInvalid: widget.showLevelSetup);
    } else {
      saved = await _loadResume(
        alternate: mode == SideMode.free ? 'sudoku_free_preset_$step'
            : _map != null ? sudokuGrowthId(mode) : null,
        sameSlot: (raw) => sudokuFromSnapshot(raw, mode: sideModeName(mode))?.level == step,
      );
    }
    if (!mounted) return false;
    SudokuResumed? decode(Map<String, Object?>? raw) =>
        raw == null ? null : sudokuFromSnapshot(raw, mode: sideModeName(mode));
    final own = decode(saved);
    final r = own?.level == step ? own : decode(_tathamSave(step));
    if (r == null || r.level != step || (size != null && r.n != size)) return false;
    final board = SideBoard(
      step: r.level,
      n: r.n,
      br: r.br,
      bc: r.bc,
      puzzle: r.puzzle,
      solution: r.solution,
      geometry: r.boardGeometry,
      geometryJson: r.geometry,
    );
    setState(() {
      _sideBoard = board;
      if (mode == SideMode.animals) _symbols = SudokuSymbols.animals(board.n);
      _resetOutcome();
      _failure = null;
      _grid = r.grid;
      _given = r.given;
      _history
        ..clear()
        ..addAll([
          for (final m in r.moves)
            _Step(
              switch (m.kind) { 'pencil' => _StepKind.mark, 'color' => _StepKind.color, 'swept' => _StepKind.swept, _ => _StepKind.digit },
              m.r,
              m.c,
              m.from,
              m.to,
            ),
        ]);
      _marks = r.marks;
      _colors = r.colors;
      _pencil = false;
      _paint = null;
      _selected = null;
      _errors = r.errors;
      _whyKey = null;
      _hintsUsed = r.hintUses;
      _paidHints
        ..clear()
        ..addAll(r.paidHints);
      // Подсказка ответов не показывает. Снимок с подсказками несёт флаг и запись в реестре от
      // правила 04.10–20.10 («подсказка = раскрытие»): учитель работает на ОТДЕЛЬНОЙ доске, так
      // что на этой доске их могла поставить только подсказка — по ним партию не судим.
      _answersRevealed = r.answersRevealed || (r.hintUses == 0 && _revealed.contains(_answerId));
      _backtracks = r.backtracks;
      _startedAt = gameNow() - r.elapsed * 1000;   // время — с накопленного
      _won = false;
      _boss = null;
      _lost = false;
      _deathOffer = false;
      _lifeSpent = r.secondLife;
      _boughtHints = r.boughtHints;
    });
    if (_answersRevealed) await _revealed.mark(_answerId);
    _reofferIfOut();
    return true;
  }

  /// Снимок лёг в момент предложения второй жизни (ошибки на пороге, партия не проиграна):
  /// поднятая партия снова спрашивает — или проигрывает, если штуки уже нет.
  void _reofferIfOut() {
    if (mounted && _errors >= _errorCap) setState(_outOfLives);
  }

  /// Ступень малышей; `null` — обычная игра.
  JuniorProgress? _junior;

  /// Доски малышей из выгрузки; `null` — обычная игра.
  KidsBoards? _kids;

  /// Раздача малышей: доска 4×4 своей ступени, значки — как у лестницы.
  void _dealJunior() {
    final junior = _junior, kids = _kids;
    if (junior == null || kids == null) return;
    final seed = _guestResume?.seed ?? DateTime.now().millisecondsSinceEpoch; // wall-clock: зерно новой личной раздачи малышей
    final board = sudokuDistinctBoard<SudokuBoard>(
      draw: (i) => _juniorBoard(_sideAttemptStep ?? _map?.current ?? junior.step, seed + i),
      identity: (b) => sudokuAnswerId(b.puzzle, b.solution),
      reject: _guestResume == null ? _rejectIndependent : (_) => false,
    );
    if (board == null) {
      setState(() { _board = null; _grid = const []; _failure = _noBoards; });
      return;
    }
    setState(() {
      _board = board;
      _beginAttempt();
      _applySymbols(board, seed);
      _failure = null;
      _grid = [for (final row in board.puzzle) [...row]];
      _given = [for (final row in board.puzzle) [for (final v in row) v != 0]];
      _history.clear();
      _resetNotes(board.n);
      _selected = null;
      _errors = 0;
      _whyKey = null;
      _startedAt = gameNow();
      _hintsUsed = 0;
      _paidHints.clear();
      _backtracks = 0;
      _won = false;
      _lost = false;
      _deathOffer = false;
      _lifeSpent = false;
      _boughtHints = 0;
    });
    if (_guestResume != null || _juniorSize(board.level)) _persist();
  }

  /// Победа малышей: отчёт с режимом и ступенью, следующая ступень — свой счётчик.
  void _juniorWin() {
    final junior = _junior;
    if (junior == null) return;
    final step = _board?.level ?? junior.step;
    final report = _juniorReport(step);
    unawaited(SessionReport.send(
      launch: _sessionLaunch,
      gameType: 'sudoku',
      score: _score(step),
      timeSeconds: _elapsed,
      mode: report.mode,
      errors: _errors,
      details: {
        'errors': _errors,
        'completed': true,
        'hint_uses': _hintsUsed,
        'backtrack_count': _backtracks,
        'level': report.level,
        'variant': 'junior',
        if (_skinShown != null) 'skin': _skinShown,
        if (_lifeSpent) 'second_life': true,
      },
    ));
    _finishFiniteMode(step);
  }

  void _deal() {
    _feedback.clear();
    if (widget.junior) {
      _dealJunior();
      return;
    }
    final mode = widget.mode;
    if (mode != null) {
      final modes = _sideModes, side = _side;
      if (modes == null || side == null) return;
      final seed = _guestResume?.seed ?? DateTime.now().millisecondsSinceEpoch; // wall-clock: зерно новой личной раздачи режима
      final step = _fixedSideSize == null ? _modeStep : 1;
      final size = _sideFieldSize(step);
      final board = sudokuDistinctBoard<SideBoard>(
        draw: (i) => size != null
            ? modes.sizedBoard(mode, size, step: step, seed: seed + i)
            : _modeBoard(step, seed: seed + i, authored: i == 0),
        identity: (b) => sudokuAnswerId(b.puzzle, b.solution),
        reject: _guestResume == null ? _rejectIndependent : (_) => false,
      );
      setState(() {
        _sideBoard = board;
        if (mode == SideMode.animals && board != null) _symbols = SudokuSymbols.animals(board.n);
        _beginAttempt();
        _failure = board == null ? _noBoards : null;
        _grid = board == null ? const [] : [for (final row in board.puzzle) [...row]];
        _given = board == null ? const [] : [for (final row in board.puzzle) [for (final v in row) v != 0]];
        _history.clear();
        _resetNotes(board?.n ?? 0);
        _selected = null;
        _errors = 0;
        _whyKey = null;
        _startedAt = gameNow();
        _hintsUsed = 0;
        _paidHints.clear();
        _backtracks = 0;
        _won = false;
        _boss = null;
        _lost = false;
        _deathOffer = false;
        _lifeSpent = false;
        _boughtHints = 0;
      });
      _persist();   // новая доска режима — сразу своим снимком
      return;   // теневой шаг генератора живёт на лестнице, а не в режимах
    }
    if (_pilot) {
      _dealPilot();
      return;
    }
    final levels = _levels;
    if (levels == null) return;
    final done = _ladder.level > levels.lastStep;
    final step = done ? null : _gameStepAt(levels, _ladder.level);
    if (done || step != null) {
      setState(() {
        _ladderDone = done;
        _gameStep = step;
        _board = null;
        _failure = null;
        _grid = const [];
        _won = false;
        _boss = null;
      });
      return;
    }
    _gameStep = null;
    _ladderDone = false;
    final seed = DateTime.now().millisecondsSinceEpoch; // wall-clock: зерно раздачи
    final board = sudokuDistinctBoard<SudokuBoard>(
      draw: (i) => levels.boardFor(_ladder.level, seed: seed + i, road: _road),
      identity: (b) => sudokuAnswerId(b.puzzle, b.solution),
      reject: _rejectIndependent,
    );
    setState(() {
      _board = board;
      _beginAttempt();
      _applySymbols(board, seed);
      _failure = board == null ? _noBoards : null;
      _grid = board == null ? const [] : [for (final row in board.puzzle) [...row]];
      _given = board == null ? const [] : [for (final row in board.puzzle) [for (final v in row) v != 0]];
      _history.clear();
      _resetNotes(board?.n ?? 0);
      _selected = null;
      _errors = 0;
      _whyKey = null;
      _startedAt = gameNow();
      _hintsUsed = 0;
      _paidHints.clear();
      _backtracks = 0;
      _won = false;
      _boss = null;
      _lost = false;
      _deathOffer = false;
      _lifeSpent = false;
      _boughtHints = 0;
    });
    _recordDeal(board);
    _persist();   // новая доска сразу ложится своим снимком, как в вебе
  }

  /// Записать теневой выбор: какой шаблон выдала лестница и что предложил бы генератор.
  void _recordDeal(SudokuBoard? board) {
    final shadow = _shadow;
    if (shadow == null || board == null) return;
    _dealId = 'lv${_ladder.level}-${DateTime.now().millisecondsSinceEpoch}'; // wall-clock: id партии
    _givenTemplate = templateForBoard(
      variant: board.variant,
      fromBank: board.rating != null,
      bankRating: board.rating ?? 0,
      tier: board.tier,
    );
    shadow.recordDeal(
      level: _ladder.level,
      given: _givenTemplate!,
      pool: _pool,
      // Прописанная дорога «Обычная» — у теневого шага та же поблажка по умолчанию.
      mode: Leniency.normal,
    );
  }

  /// Исход настоящей партии — в рейтинг генератора, по шаблону ВЫДАННОЙ доски.
  void _recordOutcome(Outcome outcome) {
    final shadow = _shadow, given = _givenTemplate;
    if (shadow == null || given == null) return;
    // 🔴 После первого включения пилота его рейтинг и счёт побед — только его партии.
    // Иначе выключил пилот, прошёл три ступени лестницы — и номер пилота вырос на три
    // (§4.3: «иначе победам припишется чужой счёт»). Журнал выбора тень ведёт дальше.
    if (_genStore?.pilotStarted ?? false) return;
    shadow.recordOutcome(
      given: given,
      outcome: outcome,
      eventId: _dealId,
      errors: _errors,
      hints: _hintsUsed,
    );
  }

  /// Раздача пилота: шаблон выбирает рейтинг, доску даёт ступень той же трудности.
  ///
  /// `repeat` — кнопка «ещё раз эту же»: ТОТ ЖЕ шаблон, а не выбор по его рейтингу
  /// (почему — `lastTemplate` в engine.dart), и доска по возможности не та же самая.
  /// ⚠️ ЗАВИСАТЬ НЕЛЬЗЯ (§8.5): нет шаблона или доски — берётся доска текущей ступени
  /// лестницы, проверенная; перебор досок ограничен восемью попытками.
  void _dealPilot({bool repeat = false}) {
    final levels = _legacyLevels, store = _genStore;
    if (levels == null || store == null) return;
    final s = store.load();
    var t = repeat ? lastTemplate(s, _pool) : null;
    t ??= pickNext(s, _pool, Leniency.normal);
    _attempt = repeat ? _attempt + 1 : 0;
    final seed = DateTime.now().millisecondsSinceEpoch + _attempt; // wall-clock: зерно раздачи
    final dealt = t == null
        ? null
        : boardForTemplate(levels, _levelsOfTemplate, t, seed, avoid: repeat ? _board : null);
    var board = dealt?.board;
    final currentSource = _levels?.sourceLevelAt(_ladder.level) ?? levels.lastLevel;
    var source = dealt?.level ?? currentSource;
    if (board == null) {
      source = currentSource;
      board = levels.boardFor(source, seed: seed);
      t = templateForLevel(levels, source);
    }
    if (board != null && _rejectIndependent(sudokuAnswerId(board.puzzle, board.solution))) {
      final level = source;
      board = sudokuDistinctBoard<SudokuBoard>(
        draw: (i) => levels.boardFor(level, seed: seed + i),
        identity: (b) => sudokuAnswerId(b.puzzle, b.solution),
        reject: _rejectIndependent,
      );
    }
    setState(() {
      _board = board;
      _beginAttempt();
      _applySymbols(board, seed);
      _pilotTemplate = t;
      _pilotLevel = source;
      _pilotSeed = seed;
      _pilotWins = s.adaptiveWins;
      _repeatable = null;
      // Микросекунды, а не зерно: две раздачи в одну миллисекунду дали бы один id,
      // и второй исход движок отбросил бы как повтор (идемпотентность по eventId).
      _pilotEventId = 'gen-${DateTime.now().microsecondsSinceEpoch}'; // wall-clock: id партии
      _failure = board == null ? _noBoards : null;
      _grid = board == null ? const [] : [for (final row in board.puzzle) [...row]];
      _given = board == null ? const [] : [for (final row in board.puzzle) [for (final v in row) v != 0]];
      _history.clear();
      _resetNotes(board?.n ?? 0);
      _selected = null;
      _errors = 0;
      _whyKey = null;
      _startedAt = gameNow();
      _hintsUsed = 0;
      _paidHints.clear();
      _backtracks = 0;
      _won = false;
      _boss = null;
      _lost = false;
      _deathOffer = false;
      _lifeSpent = false;
      _boughtHints = 0;
    });
  }

  /// Исход партии пилота: в рейтинг и счётчик побед пилота, в статистику — с пометкой
  /// пути. ⚠️ Лестницу НЕ трогает: адаптивная партия не открывает прописанную ступень
  /// (§8.1, приёмка §9.8), и восстановление уровня не должно принять её за ступень —
  /// поэтому режим `adaptive`, а не `level-N`, и в подробностях нет `level`.
  void _pilotFinish(Outcome outcome) {
    final store = _genStore, t = _pilotTemplate;
    if (store == null || t == null) return;
    final next = applyOutcome(
      store.load(),
      OutcomeEvent(
        eventId: _pilotEventId,
        task: TaskId(
          gameId: 'sudoku',
          templateId: t.id,
          difficultyBand: t.band,
          generatorVersion: generatorAlgorithmVersion,
          seed: '$_pilotSeed',
        ),
        outcome: outcome,
        errors: _errors,
        hints: _hintsUsed,
        seconds: _elapsed,
        at: DateTime.now(), // wall-clock: отметка события — от неё считается перерыв в игре
      ),
      template: t,
    );
    store.save(next);
    _pilotWins = next.adaptiveWins;
    _repeatable = outcome == Outcome.failed ? lastTemplate(next, _pool) : null;
    final won = outcome != Outcome.failed;
    unawaited(SessionReport.send(
      launch: _sessionLaunch,
      gameType: 'sudoku',
      score: won ? _score(_pilotLevel) : 0,
      timeSeconds: _elapsed,
      difficulty: _difficultyFor(_pilotLevel),
      mode: 'adaptive',
      errors: _errors,
      details: {
        'errors': _errors,
        'completed': won,
        if (!won) 'failed_out': true,
        'hint_uses': _hintsUsed,
        'backtrack_count': _backtracks,
        'progression_kind': 'adaptive',
        // Снимок состояния после партии (§8.7): где жить рейтингу — на телефоне или ещё
        // на сервере — открытый вопрос проекта (§5, п.2), но с этими полями сервер уже
        // держит всё, чтобы восстановить счёт пилота после переустановки: event_id —
        // защита от двойного применения, рейтинг и неуверенность — канонический снимок.
        'event_id': _pilotEventId,
        'skill_rating': (next.skillRating * 10).round() / 10,
        'rating_uncertainty': (next.ratingUncertainty * 10).round() / 10,
        'adaptive_wins': next.adaptiveWins,
        'template_id': t.id,
        'difficulty_band': t.band,
        'generator_version': generatorAlgorithmVersion,
        'seed': _pilotSeed,
        'source_level': _pilotLevel,
        'variant': _board?.variant ?? 'none',
        'repeat': _attempt > 0,
        if (_skinShown != null) 'skin': _skinShown,
      },
    ));
  }

  /// Включить или выключить пилот. Первое включение — старт от трудности ТЕКУЩЕЙ
  /// ступени, номер с нуля (решение Дениса 23.09.2026, В3); повторное — продолжение.
  /// Сменить дорогу между партиями: запомнить выбор, взять уровень новой дороги (с
  /// переносом пройденного вниз) и раздать её доску. Как `switchRoad` веб-экрана.
  Future<void> _switchRoad(SudokuRoad next) async {
    final levels = _levels;
    if (next == _road || levels == null) return;
    _setupReplay = false;
    await widget.state.set(sudokuRoadKey(widget.state.activeProfile), next.name);
    _road = next;
    _ladder = _ladderUpTo(levels.lastStep, levels);
    await _ladder.load();
    if (mounted && !await _resumeLadder() && mounted) _deal();
  }

  void _togglePilot() {
    final store = _genStore, levels = _legacyLevels;
    if (store == null || levels == null || widget.mode != null) return;
    final on = !_pilot;
    if (on && !store.pilotStarted) {
      final source = _levels?.sourceLevelAt(_ladder.level) ?? levels.lastLevel;
      store.save(startFromLadder(levels, math.min(source, levels.lastLevel)));
      store.markPilotStarted();
    }
    store.setEnabled(on);
    setState(() => _pilot = on);
    _deal();
  }

  /// Клетка под туманом (туман войны, efb63126). Выбрать её нельзя и так — касание закрытой клетки
  /// выключено на доске; а вот ВЫБРАННАЯ клетка уходит под туман, когда отмена снимает цифру, что
  /// её расчистила, — ставить в неё тогда нельзя (`_place`).
  bool _fogged(int r, int c) {
    final fog = (_sideBoard?.geometry ?? _board?.geometry)?.fog, solution = _solution;
    if (fog == null || solution == null || r >= _grid.length) return false;
    return !fogRevealed(fog, _grid, solution)[r][c];
  }

  /// Доска клеток Шрёдингера: в клетке до двух цифр 0–9 (код `schroCode`), клавиша «0» (задача f46c796c).
  bool get _isSchro => _sideBoard == null
      ? _board?.variant == 'schrodinger'
      : widget.mode == SideMode.schrodinger;

  void _select(int r, int c) {
    if (_halted) return;
    final paint = _paint;
    if (paint != null) {
      _paintCell(r, c, paint);
      return;
    }
    if (_selected != (r: r, c: c)) GameSoundScope.play(GameSound.selection);
    setState(() {
      _selected = (r: r, c: c);
      _clearHelp();
    });
  }

  /// Пустые пометки и раскраска под доску стороны [n].
  ///
  /// ⚠️ РАЗМЕР БЕРЁТСЯ У ДОСКИ, А НЕ У ДЕВЯТКИ: на лестнице есть 6×6, и матрица 9×9
  /// под ними молча ловила бы обращение за край при раскраске правого столбца.
  void _resetNotes(int n) {
    _marks = n == 0 ? const [] : emptyPencilMarks(n);
    _colors = n == 0 ? const [] : emptyCellColors(n);
    _pencil = false;
    _paint = null;
    _clearHelp();
  }

  /// Покрасить клетку. Повтор того же цвета снимает метку.
  void _paintCell(int r, int c, int color) {
    if (r >= _colors.length || c >= _colors[r].length) return;
    setState(() {
      final was = _colors[r][c];
      _colors[r][c] = toggleCellColor(was, color);
      _history.add(_Step(_StepKind.color, r, c, was, _colors[r][c]));
    });
    _persist();
  }

  /// Нажатие клавиши: в карандаше — пометка, иначе цифра. Решает общий разбор,
  /// тот же, что у веб-половины: три игры раздела обязаны вести себя одинаково.
  void _onKey(int value) {
    final sel = _selected;
    final route = routeDigitPress(
      pencil: _pencil,
      hasSelection: sel != null,
      given: sel != null && _given[sel.r][sel.c],
      blocked: _halted,
    );
    switch (route) {
      case PencilRoute.ignore:
        return;
      case PencilRoute.pencil:
        _mark(sel!.r, sel.c, value);
      case PencilRoute.digit:
        _place(value);
    }
  }

  /// Пометка карандашом. Ластик (0) чистит клетку целиком — одно движение вместо девяти.
  void _mark(int r, int c, int digit) {
    if (r >= _marks.length || c >= _marks[r].length) return;
    if (_helpers && digit > 0 && !hasPencilMark(_marks, r, c, digit)) {
      final stop = _helperBoard().blocker(r, c, digit);
      if (stop != null) {
        setState(() {
          _helpConflict = stop.at;
          final d = _symbols.glyph(digit);
          _helpNote = (error: true, text: switch (stop.unit) {
            SudokuUnit.row => L.f('sudokuNoteInRow', {'d': d}),
            SudokuUnit.col => L.f('sudokuNoteInCol', {'d': d}),
            SudokuUnit.box => L.f('sudokuNoteInBox', {'d': d}),
          });
        });
        return;
      }
    }
    setState(() {
      _clearHelp();
      final was = _marks[r][c];
      _marks[r][c] = pencilInput(was, digit, max: _isSchro ? pencilMaxDigitWithZero : pencilMaxDigit);
      _history.add(_Step(_StepKind.mark, r, c, was, _marks[r][c]));
    });
    _persist();
  }

  /// Поставить цифру. Ошибкой считается расхождение с решением — так же, как в вебе:
  /// доска там уже проверена на единственность, поэтому «не по решению» и есть ошибка.
  void _place(int value) {
    final solution = _solution;
    final sel = _selected;
    if (solution == null || sel == null || _halted) return;
    if (_given[sel.r][sel.c]) return;   // подсказку задания не трогаем
    if (_fogged(sel.r, sel.c)) return;   // отмена вернула туман над выбранной клеткой
    if (_isSchro) {
      _placeSchro(sel, solution, value);
      return;
    }

    final correct = solution[sel.r][sel.c];
    final right = value == 0 || value == correct;
    unawaited(_feedback.show(value, value == 0 ? 0 : correct, right: right,
        move: value == 0 ? GameSound.landing : _closesLine(sel, solution) ? GameSound.group : null));
    setState(() {
      final was = _grid[sel.r][sel.c];
      if (was != 0 && was != value) _backtracks += 1;
      _clearHelp();
      if (value != 0 && value == correct) _dropStaleMarks(sel.r, sel.c, value);
      _history.add(_Step(_StepKind.digit, sel.r, sel.c, was, value));
      _grid[sel.r][sel.c] = value;
      if (value != 0 && solution[sel.r][sel.c] == value) _whyKey = null;
      if (value != 0 && solution[sel.r][sel.c] != value) {
        _whyKey = _rejectWhy(sel.r, sel.c, value);
        _errors += 1;
        if (_errors >= _errorCap) _outOfLives();
        return;
      }
      _checkWin();
    });
    _persist();
  }

  /// Верная цифра закрывает строку или столбец: остальные клетки там уже верны.
  bool _closesLine(({int r, int c}) at, List<List<int>> solution) {
    bool ok(int r, int c) => (r == at.r && c == at.c) || _grid[r][c] == solution[r][c];
    return _grid[at.r][at.c] != solution[at.r][at.c] &&
        (Iterable<int>.generate(_n).every((c) => ok(at.r, c)) || Iterable<int>.generate(_n).every((r) => ok(r, at.c)));
  }

  /// Ход клетки Шрёдингера: клавиша добавляет цифру или убирает её; «Стереть» чистит клетку. Ошибка —
  /// только ДОБАВЛЕННАЯ цифра, которой нет в ответе: одна верная из пары — клетка не дописана, не ошибка.
  void _placeSchro(({int r, int c}) sel, List<List<int>> solution, int value) {
    final was = _grid[sel.r][sel.c];
    final next = value == 0 ? 0 : schroToggle(was, value);
    if (next == was) return;
    final added = schroDigits(next).length > schroDigits(was).length;
    final wrong = added && schroWrong(next, solution[sel.r][sel.c]);
    unawaited(_feedback.show(value, wrong ? null : value, right: !wrong));
    setState(() {
      _history.add(_Step(_StepKind.digit, sel.r, sel.c, was, next));
      _grid[sel.r][sel.c] = next;
      if (wrong) {
        final d = value % 10;
        _whyKey = schroConflict(_grid, sel.r, sel.c, d) ? null : 'sudokuWhyNotLocal';
        _errors += 1;
        if (_errors >= _errorCap) _outOfLives();
        return;
      }
      _whyKey = null;
      _checkWin();
    });
    _persist();
  }

  void _erase() => _onKey(0);

  /// Помощник: верная цифра стирает ставшие лишними пометки. Шаги ложатся в историю ПЕРЕД
  /// цифрой ([_StepKind.swept]), и одна отмена возвращает всё разом. Подсказка в историю не
  /// пишется — и её чистка тоже. Зовётся внутри `setState`.
  void _dropStaleMarks(int r, int c, int digit, {bool record = true}) {
    if (!_helpers) return;
    final stale = _helperBoard().staleMarks(_marks, r, c, digit);
    for (final p in stale) {
      final was = _marks[p.r][p.c];
      _marks[p.r][p.c] = was & ~(1 << (digit - 1));
      if (record) _history.add(_Step(_StepKind.swept, p.r, p.c, was, _marks[p.r][p.c]));
    }
    // Пометка, скрытая под стоящей цифрой, стирается молча: человек её не видит.
    final seen = stale.where((p) => _grid[p.r][p.c] == 0).length;
    if (seen > 0) _helpNote = (error: false, text: L.f('sudokuMarksCleared', {'n': '$seen'}));
  }

  /// Ошибки кончились. Штука в кошельке есть, а жизнь в этой партии ещё не тратили — партия
  /// замирает и спрашивает; иначе — проигрыш. Зовётся внутри `setState`.
  ///
  /// ⚠️ Автосписания нет нарочно, как у «Мишеней»: молча списать штуку значит забрать её у
  /// того, кто, может, и хотел закончить. Остаток виден на карточке до нажатия.
  void _outOfLives() {
    if (!_lifeSpent && _wallet.count(AbilityWallet.secondLife) > 0) {
      _deathOffer = true;
      return;
    }
    _lose();
  }

  void _lose() {
    _deathOffer = false;
    _lost = true;
    if (_assisted) {
      _reportEducational(completed: false);
    } else if (_pilot) {
      _pilotFinish(Outcome.failed);
    } else {
      _recordOutcome(Outcome.failed);
      _reportLoss();
    }
  }

  /// Потратить жизнь и продолжить. Разрешение даёт СПИСАНИЕ, а не остаток до него: штуки не
  /// оказалось — карточка остаётся, кнопка гаснет по нулю.
  Future<void> _takeLife() async {
    if (_spending || _lifeSpent || !_deathOffer) return;
    setState(() => _spending = true);
    final ok = await _wallet.spend(AbilityWallet.secondLife);
    if (!mounted) return;
    setState(() {
      _spending = false;
      if (!ok) return;
      _lifeSpent = true;
      _deathOffer = false;
    });
    _persist();
  }

  void _declineLife() {
    if (!_deathOffer) return;
    setState(_lose);
    _persist();
  }

  /// Раздача уровня, выбранного на ОБЩЕЙ карте каркаса ([GameShell.playLevel]): потолок (`best`)
  /// выбор не трогает. На дороге счётчик хранит только максимум (`SudokuRoadStore`), поэтому
  /// выбранный уровень играется до конца захода — прогресс не теряется.
  Future<void> _playPicked(int level) => restartGuarded(context, live: _live, deal: () => _playLevel(level));

  Future<void> _playLevel(int level) async {
    await _ladder.pick(level);
    if (level >= _ladder.best) _setupReplay = false;
    if (mounted) _deal();
  }

  /// Правило доски на экране: у режима — сам режим («Свободно» правила не добавляет), у лестницы,
  /// пилота и малышей — вариант выданной доски.
  String get _ruleNow {
    final mode = widget.mode;
    if (mode == SideMode.killer) return 'killer';
    if (mode == SideMode.free) return 'none';
    if (mode != null) return sideModeName(mode);
    return _board?.variant ?? 'none';
  }

  /// Есть ли у правила доски своя справка (текст правила в словаре).
  bool get _hasRuleHelp => _ruleNow != 'none' && sudokuRuleTextKey(_ruleNow) != null;

  /// Карточка «новое правило» — пока человек её не закрыл и пока партия идёт. Если правило
  /// умещается в своё имя в полосе («🐱 рядом с 🐭» у «Мяу — друзья»), карточка его бы только
  /// повторила — её нет, правило остаётся в паузе.
  bool get _ruleBanner =>
      _hasRuleHelp &&
      !_won &&
      !_lost &&
      L.t(sudokuRuleTextKey(_ruleNow)!) != _ruleTitle() &&
      !sudokuRuleSeen(widget.state, _ruleNow);

  String _ruleTitle() => _ruleNow == 'killer' ? L.t('sudokuModeKiller') : variantTitle(_ruleNow);

  /// «Видел правило» — тот же флаг, что ставит веб (`psygames_sudoku_rulehint_<правило>`).
  void _ackRule() {
    widget.state.set(sudokuRuleSeenKey(_ruleNow), '1');
    if (mounted) setState(() {});
  }

  Future<void> _openRuleHelp() async {
    final rule = _ruleNow;
    _ackRule();
    await showSudokuRuleHelp(context, rule: rule, title: _ruleTitle(), n: _n);
  }

  /// Причина отказа на той доске, что в игре: режим (небоскрёбы, неравенства) или лестница.
  String? _rejectWhy(int r, int c, int v) {
    final side = _sideBoard, mode = widget.mode;
    if (side != null && mode != null) {
      return rejectionKey(_grid, r, c, v,
          n: side.n, br: side.br, bc: side.bc, variant: _modeVariant(mode, side), geometry: side.geometry);
    }
    final b = _board;
    if (b == null) return null;
    return rejectionKey(_grid, r, c, v, n: b.n, br: b.br, bc: b.bc, variant: b.variant, geometry: b.geometry);
  }

  void _undo() {
    if (_history.isEmpty || _halted) return;
    setState(() {
      _clearHelp();
      final last = _history.removeLast();
      switch (last.kind) {
        case _StepKind.digit:
          _grid[last.r][last.c] = last.was;
          while (_history.isNotEmpty && _history.last.kind == _StepKind.swept) {
            final swept = _history.removeLast();
            _marks[swept.r][swept.c] = swept.was;
          }
        case _StepKind.mark || _StepKind.swept:
          _marks[last.r][last.c] = last.was;
        case _StepKind.color:
          _colors[last.r][last.c] = last.was;
      }
    });
    _persist();
  }

  /// Подсказка: открывает выбранную клетку по решению. Число подсказок на уровень
  /// задаёт лестница (`hintMax`), как в вебе.
  ///
  /// Бесплатные кончились — тратится купленная («Подсказка («Судоку»)», задача 576405e7): она
  /// продаёт помощь, а не ступень — уровень с подсказкой засчитывается, рейтинг не растёт. Клетку
  /// задания и уже верную не открываем — подсказка ушла бы впустую.
  Future<void> _hint() async {
    final solution = _solution;
    if (_helpers && solution != null && !_halted) {
      // Сначала — почему. Подсказка тратится за объяснение (решение Дениса 25.12.2026):
      // иначе его читают даром и ставят цифру сами. Кнопка «Поставить» уже ничего не стоит.
      final board = _helperBoard();
      var why = board.hint(_selected);
      if (why == null) return;
      if (!_paidHints.contains(why.r * _n + why.c)) {
        if (_freeHintsLeft + _boughtLeft > 0) {
          if (!await _payHint(why.r * _n + why.c) || _halted) return;
        } else {
          final paid = _paidOpen;
          if (paid == null) return;
          why = board.hint(paid)!;
        }
      }
      final shown = why;
      setState(() {
        _clearHelp();
        _pencil = false;
        _paint = null;
        _selected = (r: shown.r, c: shown.c);
        _hintShown = shown;
      });
      return;
    }
    await _spendHint();
  }

  /// Оплаченная, но ещё пустая клетка.
  SudokuCellRef? get _paidOpen {
    for (final i in _paidHints) {
      if (_grid[i ~/ _n][i % _n] == 0) return (r: i ~/ _n, c: i % _n);
    }
    return null;
  }

  /// Потратить подсказку за объяснение клетки: бесплатную, а когда они кончились — купленную.
  Future<bool> _payHint(int cell) async {
    if (_spending) return false;
    if (_freeHintsLeft == 0) {
      setState(() => _spending = true);
      final ok = await _wallet.spend(AbilityWallet.sudokuHint);
      if (!mounted) return false;
      setState(() => _spending = false);
      if (!ok) return false;
      _boughtHints += 1;
    }
    _hintsUsed += 1;
    _paidHints.add(cell);
    _persist();
    return true;
  }

  /// Открыть выбранную клетку: бесплатной подсказкой, а когда они кончились — купленной.
  Future<void> _spendHint() async {
    final solution = _solution;
    final sel = _selected;
    if (solution == null || sel == null || _halted) return;
    // A no-op reveals nothing: don't consume a hint, buy one, or turn a clean
    // attempt into practice when the selected cell is given/already correct.
    if (_given[sel.r][sel.c] || _grid[sel.r][sel.c] == solution[sel.r][sel.c]) return;
    if (_hintsUsed >= _hintMax) {
      unawaited(_buyHint());
      return;
    }
    _openCell();
  }

  Future<void> _buyHint() async {
    if (_spending) return;
    setState(() => _spending = true);
    final ok = await _wallet.spend(AbilityWallet.sudokuHint);
    if (!mounted) return;
    setState(() => _spending = false);
    if (!ok) return;
    _boughtHints += 1;
    _openCell();
  }

  void _openCell() {
    final solution = _solution;
    final sel = _selected;
    if (solution == null || sel == null || _halted) return;
    if (_given[sel.r][sel.c] || _grid[sel.r][sel.c] == solution[sel.r][sel.c]) return;
    setState(() {
      // ⚠️ ПОДСКАЗКА В ИСТОРИЮ НЕ ПИШЕТСЯ — так в веб-половине (handleHint,
      // app/games/sudoku.tsx:1433: истории не касается вовсе), и это осмысленно:
      // отменить подсказку значит вернуть клетку, не вернув потраченную подсказку.
      // 🔴 Моя первая редакция шаг писала, и писала НЕВЕРНО — клала в «было» саму
      // разгадку, поэтому отмена ставила ту же цифру заново и выглядела сломанной.
      _clearHelp();
      _grid[sel.r][sel.c] = solution[sel.r][sel.c];
      _dropStaleMarks(sel.r, sel.c, solution[sel.r][sel.c], record: false);
      if (!_paidHints.contains(sel.r * _n + sel.c)) _hintsUsed += 1;
      _checkWin();
    });
    _persist();
  }

  /// Карандаш и цвет ВЫКЛЮЧАЮТ ДРУГ ДРУГА. Иначе в цвете нажатие цифры уходило бы
  /// в пометки, а касание клетки красило — два разных ответа на одно действие.
  void _togglePencil() => setState(() {
        _pencil = !_pencil;
        if (_pencil) _paint = null;
      });

  /// Включение цвета выбирает первый цвет палитры: режим без выбранного цвета —
  /// это режим, в котором касание клетки ничего не делает.
  void _togglePaint() => setState(() {
        _paint = _paint == null ? 0 : null;
        if (_paint != null) _pencil = false;
      });

  int get _freeHintsLeft => (_hintMax - _hintsUsed).clamp(0, math.max(0, _hintMax));
  int get _boughtLeft => _wallet.count(AbilityWallet.sudokuHint);

  /// Потолок подсказок берётся по номеру ступени — как в веб-половине.
  int get _hintMax {
    final levels = _levels;
    if (levels == null) return 0;
    if (isVariantMode(widget.mode)) {
      return levels.config(variantLadderLevels(levels, widget.mode!).first).hintMax;
    }
    final level = widget.mode != null ? (_map?.current ?? _side?.step ?? 1) : (_pilot ? _pilotLevel : _ladder.level);
    final hints = (_pilot ? _legacyLevels ?? levels : levels).config(level).hintMax;
    return _onRoad ? sudokuRoadHintMax(hints, _road) : hints;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // ОТЧЁТ ПАРТИИ — задача 24cecc5c.
  //
  // 🔴 ПАРТИЯ, КОТОРАЯ НЕ ДОШЛА ДО ОТЧЁТА, ДЛЯ СТАТИСТИКИ И ЗАРЯДКИ НЕ СУЩЕСТВУЕТ.
  // Первая редакция экрана отправляла отчёт только через лестницу — и только на
  // победе в обычных уровнях. Проигрыш и победа в «Небоскрёбах»/«Неравенствах» не
  // доходили никуда: в статистике их нет, шаг зарядки на них не засчитывался.
  //
  // Форма отчёта — ТА ЖЕ, что пишет веб (app/games/sudoku.tsx, saveSession на победе
  // и на проигрыше): game_type 'sudoku', режим `level-N[-вариант]` или `towers-N`,
  // очки по той же формуле. Разойдутся — партия ляжет в статистику под другим именем.
  // ─────────────────────────────────────────────────────────────────────────

  /// Имя режима партии в отчёте: `level-12` или `level-12-thermo`, как в вебе.
  String _levelMode(int level) {
    final v = _board?.variant ?? 'none';
    return v == 'none' ? 'level-$level' : 'level-$level-$v';
  }

  /// Полоса трудности — та же разбивка, что у веба.
  String _difficultyFor(int level) => level <= 4 ? 'easy' : level <= 9 ? 'medium' : 'hard';

  /// Очки — формула веба: база растёт со ступенью, ошибки, время и подсказки её режут.
  int _score(int level) =>
      math.max(0, (1500 + level * 150 - _errors * 50 - _elapsed * 2 - _hintsUsed * 50).round());

  /// ⚠️ ПРОИГРЫШ ИДЁТ МИМО ЛЕСТНИЦЫ, И ЭТО НАМЕРЕННО. `LevelLadder.fail` после трёх
  /// провалов подряд опускает уровень, а веб-судоку уровень за проигрыши НЕ опускает
  /// (замер: в app/games/sudoku.tsx и sudoku-roads.ts нет ни счёта провалов, ни
  /// понижения). Пошли проигрыш через лестницу — нативная половина начала бы ронять
  /// человеку уровень, которого веб не трогал.
  void _reportLoss() {
    // Малыши — свой отчёт той же формы, что победа: иначе проигрыш на доске 4×4 ушёл бы
    // в статистику уровнем обычной лестницы, на котором человек вовсе не играл.
    final junior = _junior;
    if (widget.junior && junior != null) {
      final report = _juniorReport(_board?.level ?? junior.step);
      unawaited(SessionReport.send(
        launch: _sessionLaunch,
        gameType: 'sudoku',
        score: 0,
        timeSeconds: _elapsed,
        mode: report.mode,
        errors: _errors,
        details: {
          'errors': _errors,
          'completed': false,
          'failed_out': true,
          'level': report.level,
          'variant': 'junior',
          if (_skinShown != null) 'skin': _skinShown,
          if (_lifeSpent) 'second_life': true,
        },
      ));
      return;
    }
    final mode = widget.mode;
    final level = mode == null ? _ladder.level : (_sideBoard?.step ?? _side?.step ?? 1);
    unawaited(SessionReport.send(
      launch: _sessionLaunch,
      gameType: 'sudoku',
      score: 0,
      timeSeconds: _elapsed,
      difficulty: mode == null ? _difficultyFor(level) : _modeDifficulty(mode, level),
      mode: mode == null ? _levelMode(level) : _modeKey(mode, level),
      errors: _errors,
      details: {
        'errors': _errors,
        'completed': false,
        'failed_out': true,
        'level': level,
        'variant': mode == null ? (_board?.variant ?? 'none') : sideModeName(mode),
        if (mode == null) 'road': _onRoad ? _road.name : defaultSudokuRoad.name,
        if (mode == null) 'lives': errorLimit,
        if (_skinShown != null) 'skin': _skinShown,
        if (_lifeSpent) 'second_life': true,
      },
    ));
  }

  /// Имя партии в отчёте — как у веба: режимы-лестницы `<режим>-<ступень>`, «Свободно» —
  /// `9x9` с трудностью отдельно (app/games/sudoku.tsx, saveSession). «Киллер» в вебе писался
  /// `killer-<сложность>` — наследие трёх кнопок; у лестницы осмысленна ступень.
  String _modeKey(SideMode mode, int step) {
    if (mode == SideMode.free && !_growingSide && _fixedSideSize == null) {
      final n = freePreset(step).size;
      return '${n}x$n';
    }
    final size = _fixedSideSize;
    if (_growingSide) return '${mode.name}-growth-$step';
    return size == null ? '${sideModeName(mode)}-$step' : '${mode.name}-${size}x$size';
  }

  String? _modeDifficulty(SideMode mode, int step) =>
      mode == SideMode.free && !_growingSide && _fixedSideSize == null ? freePreset(step).difficulty : null;

  /// Победа в режиме — своя мини-лестница, но отчёт обязан уйти так же, как у уровней.
  void _reportModeWin(int step) {
    final mode = widget.mode!;
    unawaited(SessionReport.send(
      launch: _sessionLaunch,
      gameType: 'sudoku',
      score: _score(step),
      timeSeconds: _elapsed,
      difficulty: _modeDifficulty(mode, step),
      mode: _modeKey(mode, step),
      errors: _errors,
      details: {
        'errors': _errors,
        'completed': true,
        'hint_uses': _hintsUsed,
        'backtrack_count': _backtracks,
        'level': step,
        'variant': sideModeName(mode),
        if (_lifeSpent) 'second_life': true,
      },
    ));
  }

  void _finishFiniteMode(int step) {
    final current = _finiteCurrent;
    final last = _finiteLast;
    if (_ownedLaunch) {
      if (GamePreset.isTransit) {
        LevelLadder.reportOutcome(true, stars: sudokuStars(_errors), gameId: 'sudoku');
      }
      return;
    }
    if (current == null || last == null) return;
    final stepKey = widget.junior ? _junior!.key : _side!.key;
    final board = widget.junior ? _board : _sideBoard;
    final earned = sudokuStars(_errors);
    _settlingWin = true;
    unawaited(() async {
      try {
        final result = _map != null ? await _map!.recordWin(step, earned) : await recordFiniteSudokuWin(
          state: widget.state,
          gameId: _finiteId,
          stepKey: stepKey,
          played: step,
          current: current,
          last: last,
          stars: earned,
          replay: _setupReplay,
        );
        if (mounted && _won && identical(board, widget.junior ? _board : _sideBoard)) {
          setState(() {
            _endLevel = step;
            _modeStars = result.stars;
            _modeJourney = result.journey;
          });
        }
      } on StateError catch (error, stack) {
        FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack));
      } finally {
        if (mounted && identical(board, widget.junior ? _board : _sideBoard)) {
          setState(() => _settlingWin = false);
        }
      }
    }());
  }

  void _checkWin() {
    if (_won || _lost) return;
    final solution = _solution;
    if (solution == null) return;
    for (var r = 0; r < _n; r++) {
      for (var c = 0; c < _n; c++) {
        if (_grid[r][c] != solution[r][c]) return;
      }
    }
    _won = true;
    if (_assisted) {
      _reportEducational(completed: true);
      return;
    }
    if (widget.mode != null) {
      final step = _sideBoard?.step ?? _side?.step ?? 1;
      _reportModeWin(step);
      _finishFiniteMode(step);
      return;
    }
    if (widget.junior) {
      _juniorWin();
      return;
    }
    // Подсказками доигранная партия рейтинг не повышает — это правило движка, не экрана.
    // Дополнительная жизнь не подставляет ответ и не меняет тип победы.
    final helped = _hintsUsed > 0;
    if (_pilot) {
      _pilotFinish(helped ? Outcome.assisted : Outcome.passed);
      return;
    }
    _recordOutcome(helped ? Outcome.assisted : Outcome.passed);
    final level = _ladder.level;
    _endLevel = level;
    // Трудность и подробности — как у веба (app/games/sudoku.tsx, saveSession победы).
    // До 30.09 лестница умела слать только номер: трудностью уходило «54», а не «hard»,
    // и без дороги — история сравнила бы уровень 12 лёгкой и тяжёлой дорог между собой.
    unawaited(_winWithBoss(() => _ladder.win(
      score: _score(level),
      timeSeconds: _elapsed,
      errors: _errors,
      mode: _levelMode(level),
      difficulty: _difficultyFor(level),
      details: {
        'errors': _errors,
        'completed': true,
        'hint_uses': _hintsUsed,
        'backtrack_count': _backtracks,
        'level': level,
        'variant': _board?.variant ?? 'none',
        'road': _onRoad ? _road.name : defaultSudokuRoad.name,
        'lives': errorLimit,
        if (_skinShown != null) 'skin': _skinShown,
        if (_lifeSpent) 'second_life': true,
      },
      // Звёзды карты считаются по реальному числу ошибок, включая потраченную жизнь.
      stars: sudokuStars(_errors),
    )));
  }

  /// One gate before every progression branch. Reports remain visible as
  /// practice, but cannot earn a level, adaptive rating or independent score.
  void _reportEducational({required bool completed}) {
    final level = widget.junior ? (_board?.level ?? _junior?.step ?? 1)
        : widget.mode != null ? (_sideBoard?.step ?? _side?.step ?? 1)
        : _pilot ? _pilotLevel : _ladder.level;
    unawaited(SessionReport.send(
      launch: _sessionLaunch,
      gameType: 'sudoku', score: 0, timeSeconds: _elapsed, errors: _errors,
      mode: widget.junior ? _juniorReport(level).mode
          : widget.mode != null ? _modeKey(widget.mode!, level)
          : _pilot ? 'adaptive' : _levelMode(level),
      details: {
        'lesson': true, 'answers_revealed': true, 'independent': false,
        'completed': false, 'practice_completed': completed,
        'hint_uses': _hintsUsed, 'errors': _errors,
        if (_boughtHints > 0) 'bought_hints': _boughtHints,
        if (_lifeSpent) 'second_life': true,
        'variant': widget.mode != null ? sideModeName(widget.mode!) : _board?.variant,
      },
    ));
  }

  /// Победа и веха. Уровень берётся у лестницы ДО победы, «засчитано ли» — из её ответа
  /// (не пресет зарядки, не партия с разбором): экран этих признаков сам не придумывает.
  /// Веха — только строка `boss` файла лестницы; формулы шага в экране нет, иначе у мест
  /// боссов было бы две правды.
  Future<void> _winWithBoss(Future<bool> Function() win) async {
    final played = _ladder.level;
    final board = _board;
    _settlingWin = true;
    try {
      final counted = await win();
      if (_trailQueueActive) {
        if (counted && !_setupReplay) {
          await _adaptive?.recordOutcome(_trailTaskId(played), passed: true, self: true);
        }
        await _returnToTrailQueue(played);
      }
      if (!mounted || !identical(board, _board) || !_won) return;
      setState(() => _roadWinCounted = counted);
      if (counted && !_setupReplay) await _bossAfter(played);
    } finally {
      if (mounted && identical(board, _board)) setState(() => _settlingWin = false);
    }
  }

  /// Ступень выше досок, у которой в файле переходов строка-игра. Ниже досок строка-игра
  /// не действует: доска своей ступени главнее (план сдвигается, когда правила приходят раньше).
  static LadderTransit? _gameStepAt(SudokuLevels levels, int level) =>
      (levels.hasTrailOrder || level > levels.lastLevel)
          ? LadderTransit.levelOf(levels.transitRow(level)) : null;

  /// 🔴 СТУПЕНЬ В ДРУГОЙ ИГРЕ (задача a72d652a). Хозяин — сама лестница «Судоку»: победа там
  /// даёт ей +1 (`LevelTransition.play`), провал оставляет на ступени. Босс после ступени — тот
  /// же, что после доски: строка `boss` файла лестницы.
  Future<void> _playGameStep() async {
    if (_gameStep == null || _openingGameStep) return;
    _openingGameStep = true;
    try {
      // Отзыв 21.12.2026: журнал зачёта тропы впереди лестницы — переходим на его
      // позицию и продолжаем С НЕЁ, а не оставляем карточку на второе «Начать».
      // Переход один: после перестановки позиции журнала и лестницы совпадают;
      // повторный разнос — дефект журнала, тогда честно остаётся карточка новой
      // позиции, но бесконечного цикла нет.
      var hops = 0;
      while (mounted) {
        final step = _gameStep;
        if (step == null) return;
        final played = _ladder.level;
        final trail = _trailProfile;
        final credit = _trailCredit;
        if (trail != null &&
            trail.profile == widget.state.activeProfile &&
            credit != null &&
            !_ladder.isReplay &&
            _resume.peek() == null) {
          final next = credit.nextTrailPosition(
            hub: sudokuCreditHub,
            profile: trail.profile,
            from: played,
            last: trail.levels.lastStep,
            taskIdAt: (position) => _gameStepAt(trail.levels, position)?.taskId,
            protected: (position) => position <= SudokuTrailPlan.fixedThrough,
          );
          if (next != played) {
            if (++hops > 1) return;
            await _ladder.setLevel(next);
            if (mounted) _deal();
            continue;
          }
        }
        if (step.taskId != null) await _adaptive?.recordShown(step.taskId!);
        if (!mounted) return;
        final outcome = await LevelTransition.play(
          context,
          state: widget.state,
          host: _ladder,
          step: step,
          credit: step.taskId == null ||
                  trail?.profile != widget.state.activeProfile
              ? null
              : credit?.guest(sudokuCreditHub, step.taskId!),
          skipAction: _adaptive == null ? null : () {},
        );
        if (!mounted) return;
        if (outcome == TransitOutcome.skipped && _adaptive != null) {
          _openingGameStep = false;
          await _skipTrailCurrent(fromSetup: false);
          return;
        }
        if (outcome == TransitOutcome.passed) {
          if (step.taskId != null) {
            await _adaptive?.recordOutcome(step.taskId!, passed: true, self: true);
          }
          if (await _returnToTrailQueue(played)) {
            _setupReplay = false;
            _setupPick = null;
          }
          await _bossAfter(played);
        }
        if (outcome == TransitOutcome.passedAndPaused) {
          if (step.taskId != null) {
            await _adaptive?.recordOutcome(step.taskId!, passed: true, self: true);
          }
          await _returnToTrailQueue(played);
          _startedFromSetup = false;
        }
        if (mounted) _deal();
        return;
      }
    } finally {
      _openingGameStep = false;
    }
  }

  /// Название игры ступени — ключ словаря по адресу: «Кошки» и режимы головоломок Тэтхэма.
  static String _gameTitleKey(String game) {
    if (game.startsWith('/games/cats')) return 'catsTitle';
    final uri = Uri.tryParse(game);
    if (uri?.path == '/games/sudoku-samurai') return 'samuraiTitle';
    if (uri?.path == '/games/sudoku-fractal') return 'fractalTitle';
    final mode = uri?.queryParameters['mode'];
    if (uri?.path == '/games/sudoku') {
      return switch (mode) {
        'towers' => 'sudokuTowersTitle',
        'unequal' => 'sudokuUnequalTitle',
        'killer' => 'sudokuModeKiller',
        'free' => 'sudokuModeFree',
        'junior' => 'sudokuJuniorTitle',
        _ => 'sdkNextStage',
      };
    }
    return mode == null ? 'sdkNextStage' : 'puzzles${mode.replaceAll(' ', '')}';
  }

  Widget _gameStepCard(LadderTransit step) => Center(
        key: const Key('ladderstep-card'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${L.t('sdkHudStage')} ${_ladder.level}', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(L.t(_gameTitleKey(step.game)),
                  key: const Key('ladderstep-game'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text('${L.t('level')} ${step.gameLevel ?? 1}', key: const Key('ladderstep-level')),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('ladderstep-go'),
                onPressed: _playGameStep,
                child: Text(L.t('start')),
              ),
            ],
          ),
        ),
      );

  /// Вся лестница пройдена: дальше — доски генератора под уровень человека (старт — от трудности
  /// последней доски лестницы, см. `startFromLadder`). Кнопка та же, что в меню паузы.
  Widget _ladderDoneCard() => Center(
        key: const Key('ladderdone-card'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(L.t('sudokuLadderComplete'),
                  textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('ladderdone-pilot'),
                onPressed: _togglePilot,
                child: Text(L.t('sudokuPilotOn'), textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      );

  /// Босс после пройденной ступени [played] — по строке `boss` файла лестницы.
  Future<void> _bossAfter(int played) async {
    final row = _levels?.transitRow(played);
    if (row?['boss'] != true) return;
    final big = LadderTransit.bossOf(row);
    if (big != null) {
      await _offerLadderBoss(played, big);
      return;
    }
    final beaten = await openBossRound(context, type: nextSudokuBoss(_bossRnd), color: GameColors.of(context).highlight);   // цвет боя — роль подсветки (в Classic тот же #7F7FD5)
    if (mounted) setState(() => _boss = beaten);
  }

  final _bossRnd = math.Random();

  /// Босс из файла лестницы — приглашение, а не принуждение: партия длинная, уровень уже
  /// засчитан, «Позже» ничего не отнимает. Игра и её уровень — из строки (`LadderTransit.bossOf`).
  ///
  /// ⚠️ ХОЗЯИН БОССА — ВРЕМЕННАЯ ЛЕСТНИЦА В ПАМЯТИ, НЕ [_ladder]. Босс плана не держит
  /// (`blocks: false`), и переход на любом возврате делает хозяину +1. Победа на доске
  /// свой +1 уже дала — с [_ladder] хозяином человек перепрыгнул бы ступень.
  Future<void> _offerLadderBoss(int level, LadderTransit boss) async {
    final text = _ladderBossText[boss.game];
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('ladderboss-offer'),
        title: Text('⚔️ ${L.t('bossTitle')}: ${text == null ? '' : L.t(text.$1)}'),
        content: text == null ? null : Text(L.t(text.$2)),
        actions: [
          TextButton(
            key: const Key('ladderboss-later'),
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(L.t('updLater')),
          ),
          FilledButton(
            key: const Key('ladderboss-go'),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(L.t('megaBossGo')),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    final host = LevelLadder(gameId: 'sudoku', store: MemoryLevelStore(), maxLevel: _ladder.maxLevel);
    await host.pick(level);   // метка партии босса — ступень, на которой он встретился
    if (!mounted) return;
    await LevelTransition.play(context, state: widget.state, host: host, step: boss);
  }

  /// 🔴 РАЗБОР СУДОКУ: ПОЧЕМУ ЭТА ЦИФРА, А НЕ «ВОТ ОТВЕТ».
  ///
  /// Шаги считает `sudokuLessonSteps`; экран отвечает за два: собрать текст приёма
  /// из своего словаря (у приёмов подстановки — ключом их не передать) и нарисовать
  /// доску СВОИМ же виджетом, чтобы разбор выглядел как партия.
  ///
  /// Разбор использует отдельный пример той же ступени, а не ответы партии.
  String _teachText(String key, Map<String, String> args, SudokuSymbols symbols) {
    var out = switch (key) {
      'teachSudokuNaked' => L.t('teachSudokuNaked'),
      'teachSudokuHiddenRow' => L.t('teachSudokuHiddenRow'),
      'teachSudokuHiddenCol' => L.t('teachSudokuHiddenCol'),
      'teachSudokuHiddenBox' => L.t('teachSudokuHiddenBox'),
      _ => L.t('teachSudokuPlain'),
    };
    for (final e in args.entries) {
      // Цифра в тексте разбора — тем же значком, что на доске: «цифре Л», а не «цифре 5»,
      // которой человек на доске не видит.
      final v = e.key == 'd' ? symbols.glyph(int.tryParse(e.value) ?? 0) : e.value;
      out = out.replaceAll('{${e.key}}', v.isEmpty ? e.value : v);
    }
    return out;
  }

  /// Заголовок один на экран и на разбор — имя режима.
  ///
  /// 🔴 С 24.09 (коммит b658621d4) у режимов здесь стояло `L.t('teachTitle')`: над
  /// «Небоскрёбами» и «Неравенствами» было написано «Разбор по шагам». Теперь — имя режима
  /// теми же ключами, что у карточек развилки (задача 55b97845).
  String get _title => widget.junior ? L.t('sudokuJuniorTitle') : switch (widget.mode) {
        null => L.t('sudoku'),
        SideMode.towers => L.t('sudokuTowersTitle'),
        SideMode.unequal => L.t('sudokuUnequalTitle'),
        SideMode.killer => L.t('sudokuModeKiller'),
        SideMode.free => L.t('sudokuModeFree'),
        SideMode.classic => L.t('sudokuClassicStandalone'),
        SideMode.animals => L.t('sudokuJuniorTitle'),
        final mode => L.t(sudokuVariantNameKey(mode)),
      };

  /// «Киллер» и «Свободно» — классическая доска (у киллера — с суммами): её рисует обычная
  /// доска лестницы, у которой суммы и тонировка групп уже есть (`variant_decor.dart`).
  bool get _sideUsesSudokuBoard => switch (widget.mode) {
    SideMode.killer || SideMode.free || SideMode.classic || SideMode.animals => true,
    final mode => isVariantMode(mode),
  };

  SudokuBoard _asLadderBoard(SideBoard side) => SudokuBoard(
        level: side.step,
        n: side.n,
        br: side.br,
        bc: side.bc,
        variant: _modeVariant(widget.mode!, side),
        puzzle: side.puzzle,
        solution: side.solution,
        geometry: side.geometry,
        tier: side.tier,
      );

  /// Пресет «Свободно» словами: «9×9 · Medium».
  String _freeLabel(int step) {
    final p = freePreset(step);
    return '${p.size}×${p.size} · ${L.t(p.difficulty)}';
  }

  Future<void> _chooseFree(int step) async {
    final side = _side;
    if (side == null) return;
    await widget.state.set(side.key, '$step');
    if (mounted && !await _resumeMode() && mounted) _deal();
  }

  Future<void> _openLesson() async {
    if (_solution == null || _grid.isEmpty) return;
    final activeId = _answerId;
    final seed = DateTime.now().microsecondsSinceEpoch; // wall-clock: зерно учебной раздачи
    // Select from the SAME step/road/template source. Never alter digits or
    // geometry to fake another puzzle: variant constraints may depend on them.
    final lessonStep = _sideBoard?.step;
    final size = lessonStep == null ? null : _sideFieldSize(lessonStep);
    final side = widget.mode == null ? null : sudokuDistinctBoard<SideBoard>(
      draw: (i) => size != null
          ? _sideModes?.sizedBoard(widget.mode!, size, step: lessonStep!, seed: seed + i)
          : _modeBoard(lessonStep ?? _modeStep, seed: seed + i),
      identity: (b) => sudokuAnswerId(b.puzzle, b.solution),
      reject: (id) => id == activeId,
    );
    final board = widget.mode != null ? null : sudokuDistinctBoard<SudokuBoard>(
      draw: (i) => widget.junior
          ? _juniorBoard(_board?.level ?? _modeStep, seed + i)
          : (_pilot ? _legacyLevels : _levels)?.boardFor(_pilot ? _pilotLevel : _ladder.level,
              seed: seed + i, road: _pilot ? defaultSudokuRoad : _road),
      identity: (b) => sudokuAnswerId(b.puzzle, b.solution),
      reject: (id) => id == activeId,
    );
    if (board == null && side == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L.t('sudokuLessonUnavailable'))));
      return;
    }
    final puzzle = side?.puzzle ?? board!.puzzle;
    final solution = side?.solution ?? board!.solution;
    final n = side?.n ?? board!.n;
    final br = side?.br ?? board!.br;
    final bc = side?.bc ?? board!.bc;
    final geometry = side?.geometry ?? board!.geometry;
    final variant = side != null ? _modeVariant(widget.mode!, side) : board!.variant;
    final symbols = widget.mode == SideMode.animals ? SudokuSymbols.animals(n)
        : board == null ? SudokuSymbols.digits(n) : symbolsFor(
      skin: _choice.skin, style: _choice.style, variant: board.variant,
      solution: solution, language: widget.state.language, seed: seed,
    );
    final steps = sudokuLessonSteps(
      say: (key, args) => _teachText(key, args, symbols),
      grid: puzzle, solution: solution, n: n, br: br, bc: bc,
      candidates: (g, r, c) => [for (var d = 1; d <= n; d++)
        if (isValid(g, r, c, d, n, br, bc, variant: variant, geometry: geometry)) d],
    );
    if (steps.isEmpty) return;
    // Persist BEFORE displaying the first answer. This board must never be
    // redealt as an independent attempt, even after exit/restart/profile change.
    await _revealed.mark(sudokuAnswerId(puzzle, solution));
    if (!mounted) return;
    final given = [for (final row in puzzle) [for (final v in row) v != 0]];
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: '$_title · ${L.t('sudokuPracticeExample')}',
        // Правило ЭТОЙ доски: базовое и вариант, если он выдан.
        rule: [
          widget.mode == SideMode.animals ? L.t('sudokuAnimalsRule') : L.f('sudokuBaseRule', {'n': '$n'}),
          if (_hasRuleHelp && widget.mode != SideMode.animals) L.t(sudokuRuleTextKey(_ruleNow)!),
        ].join('\n\n'),
        steps: steps,
        onNewBoard: _newIndependentBoard,
        newBoardLabel: L.t('sudokuTryIndependently'),
        board: (context, sideLen, shown) {
          final i = shown.clamp(0, steps.length - 1);
          final m = steps[i].payload as SudokuMove;
          final marks = [for (var r = 0; r < n; r += 1) List<int>.filled(n, 0)];
          final colors = [for (var r = 0; r < n; r += 1) List<int>.filled(n, 0)];
          if (side != null && _sideUsesSudokuBoard) {
            return SudokuBoardView(
              board: _asLadderBoard(side),
              grid: m.grid, given: given, marks: marks, colors: colors,
              selected: (r: m.r, c: m.c), height: sideLen,
              onTap: (_, _) {}, symbols: symbols,
            );
          }
          if (widget.mode != null && side != null) {
            return ModeBoard(
              board: side,
              mode: widget.mode!,
              grid: m.grid,
              given: given,
              marks: marks,
              colors: colors,
              selected: (r: m.r, c: m.c),
              height: sideLen,
              onTap: (_, _) {},
            );
          }
          final asMode = ladderModeOf(board!);
          if (asMode != null) {
            return ModeBoard(
              board: ladderAsSide(board),
              mode: asMode,
              grid: m.grid,
              given: given,
              marks: marks,
              colors: colors,
              selected: (r: m.r, c: m.c),
              height: sideLen,
              onTap: (_, _) {},
            );
          }
          return SudokuBoardView(
            board: board,
            grid: m.grid,
            given: given,
            marks: marks,
            colors: colors,
            selected: (r: m.r, c: m.c),
            height: sideLen,
            onTap: (_, _) {},
            symbols: symbols,
          );
        },
      ),
    ));
  }

  /// В партии есть что терять: ход, пометка, цвет, ошибка или подсказка — и она не кончилась.
  /// Тогда выход, «Заново», смена дороги, пилота и пресета спрашивают (leave_guard.dart; веб —
  /// `liveGame && touched`, sudoku.tsx; сверка 138f7818 п.2).
  bool get _live => (_history.isNotEmpty || _errors > 0 || _hintsUsed > 0) && !_won && !_lost;

  void _loadSetupStars() {
    _setupStars = _onRoad
        ? _ladder.stars()
        : _map != null ? _map!.readStars()
        : _finiteCurrent == null ? null : SharedLevelStore(widget.state).readStars(_finiteId);
  }

  // Keep the sample stable while the carousels scroll. No deal, solve session,
  // symbol preference, or timer is changed by building a preview.
  final _setupExamples = <(int, SudokuRoad), SudokuBoard?>{};
  final _setupSideExamples = <(int, int?), SideBoard?>{};

  SudokuResumed? _peekSetupSave(SudokuRoad road, int level) {
    if (_juniorSize(level)) {
      final raw = _juniorSizeResume.peek();
      final saved = raw == null ? null
          : sudokuFromSnapshot(raw, mode: sideModeName(SideMode.animals));
      return saved?.level == _map!.at(level).level ? saved : null;
    }
    if (widget.junior || _pilot) return null;
    final mode = widget.mode;
    final name = mode == null ? 'levels' : sideModeName(mode);
    SudokuResumed? decode(Map<String, Object?>? raw) =>
        raw == null ? null : sudokuFromSnapshot(raw, mode: name);
    if (_sideFieldSize(level) case final size?) {
      final saved = decode(_sizedResume(size).peek());
      return saved != null && saved.level == level && saved.n == size ? saved : null;
    }
    final primary = _resume.peek();
    var match = decode(primary);
    final alternate = mode == SideMode.free
        ? 'sudoku_free_preset_$level'
        : _map != null ? sudokuGrowthId(mode!)
        : mode == null ? 'sudoku_road_${road.name}' : null;
    final belongs = mode == SideMode.free || _map != null
        ? match?.level == level
        : match?.road == road.name;
    if (alternate != null && !belongs) {
      match = decode(ResumeStore(widget.state, alternate, sudokuResumeVersion).peek());
    }
    if (match?.level != level) match = decode(_tathamSave(level));
    if (match?.level != level || (mode == null && match?.road != road.name)) {
      return null;
    }
    return match;
  }

  Widget? _setupField(SudokuLevels levels, SudokuRoad road, int level, int initial) {
    final mode = widget.mode;
    if (_onRoad && !levels.hasBoardAt(level)) {
      final transit = _gameStepAt(levels, level);
      if (transit == null) return null;
      return Padding(
        key: const Key('sudoku-transit-preview'),
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.extension_outlined, size: 32),
            const SizedBox(height: 8),
            Text(L.t(_gameTitleKey(transit.game)), textAlign: TextAlign.center),
            Text('${L.t('level')} ${transit.gameLevel ?? 1}'),
          ],
        ),
      );
    }
    final size = _sideFieldSize(level);
    final saved = (_fixedSideSize != null || level == initial || mode == SideMode.free)
        ? _peekSetupSave(road, level)
        : null;
    // Образец — по номеру в своей записи: у прежнего игрока на карте то же поле, что было.
    final seed = saved?.level ?? 7301 + (_map?.at(level).level ?? level);
    SudokuBoard? board;
    SideBoard? side;
    if (mode != null) {
      side = saved == null
          ? _setupSideExamples.putIfAbsent(
              (level, size), () => size == null
                  ? _modeBoard(level, seed: seed, authored: true)
                  : _sideModes?.sizedBoard(mode, size, step: level, seed: seed),
            )
          : SideBoard(
              step: saved.level, n: saved.n, br: saved.br, bc: saved.bc,
              puzzle: saved.puzzle, solution: saved.solution,
              geometry: saved.boardGeometry, geometryJson: saved.geometry,
            );
      if (side == null) return null;
      if (_sideUsesSudokuBoard) {
        board = _asLadderBoard(side);
      }
    } else {
      if (saved != null) {
        board = SudokuBoard(
          level: saved.level, n: saved.n, br: saved.br, bc: saved.bc,
          variant: saved.variant, puzzle: saved.puzzle, solution: saved.solution,
          geometry: saved.boardGeometry, geometryJson: saved.geometry,
        );
      } else {
        final source = _pilot ? _ladder.level : level;
        if (!widget.junior && !levels.hasBoardAt(source)) return null;
        board = _setupExamples.putIfAbsent(
          (source, road),
          () => widget.junior
              ? _juniorBoard(source, seed)
              : levels.boardFor(source, seed: seed, road: road),
        );
      }
      if (board == null) return null;
    }

    final puzzle = board?.puzzle ?? side!.puzzle;
    final grid = saved?.grid ?? puzzle;
    final given = saved?.given ?? [
      for (final row in puzzle) [for (final digit in row) digit != 0],
    ];
    final variantMode = mode == null && board != null ? ladderModeOf(board) : mode;
    const sideLength = 256.0;
    final Widget picture;
    if (variantMode == SideMode.towers || variantMode == SideMode.unequal) {
      picture = ModeBoard(
        board: side ?? ladderAsSide(board!),
        mode: variantMode!,
        grid: grid, given: given, marks: saved?.marks ?? const [], colors: saved?.colors ?? const [],
        selected: null, height: sideLength,
      );
    } else {
      final skin = _setupSkin ?? _choice;
      picture = SudokuBoardView(
        board: board!,
        grid: grid, given: given, marks: saved?.marks ?? const [], colors: saved?.colors ?? const [],
        selected: null, height: sideLength,
        symbols: mode != null ? null : symbolsFor(
          skin: skin.skin, style: skin.style, variant: board.variant,
          solution: board.solution, language: widget.state.language, seed: seed,
        ),
      );
    }
    return Semantics(
      key: Key(saved == null ? 'sudoku-sample-preview' : 'sudoku-resume-preview'),
      label: size == null ? '$_title · ${L.t('level')} $level' : '$_title · $size×$size',
      excludeSemantics: true,
      child: IgnorePointer(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox.square(dimension: sideLength, child: picture),
        ),
      ),
    );
  }

  String _trailTaskId(int position) => SudokuTrailStep.fromJson(
    _levels!.transitRow(position)!,
  ).taskId;

  /// После «Пропустить» человек идёт по личной очереди впереди записанного уровня, а победа
  /// снимает выбранную ступень. Без возврата игра открывала старый уровень и затирала им
  /// начатую партию (отзыв 28.12.2026).
  Future<bool> _returnToTrailQueue(int played) async {
    final adaptive = _adaptive, trail = _trailProfile, ladder = _ladder;
    if (!_trailQueueActive || adaptive == null || trail == null) return false;
    final saved = await ladder.stars();
    final last = trail.levels.lastStep;
    if (!mounted || saved.length >= last) return false;
    final pick = adaptive.pickNext(
      stars: {
        for (final entry in saved.entries)
          if (entry.key <= last) _trailTaskId(entry.key): entry.value,
      },
      nextIndex: played,
    );
    ladder.restoreAttemptLevel(pick.index + 1);
    return true;
  }

  Future<void> _skipTrailCurrent({required bool fromSetup}) async {
    final adaptive = _adaptive;
    final levels = _levels;
    if (adaptive == null || levels == null || _openingGameStep ||
        _startingFromSetup || _editingTrailSettings) {
      return;
    }
    final current = fromSetup ? _setupPick ?? _ladder.level : _ladder.level;
    if (current < 1 || current > levels.lastStep) return;
    _openingGameStep = true;
    try {
      await adaptive.recordSkipped(_trailTaskId(current), hasAttempt: !fromSetup);
      if (!mounted) return;
      final saved = await _ladder.stars();
      final stars = {
        for (final entry in saved.entries)
          if (entry.key <= levels.lastStep)
            _trailTaskId(entry.key): entry.value,
      };
      final pick = adaptive.pickNext(stars: stars, nextIndex: current - 1);
      _trailQueueActive = true;
      _ladder.restoreAttemptLevel(pick.index + 1);
      _setupReplay = false;
      _setupPick = null;
      await adaptive.recordShown(_trailTaskId(pick.index + 1));
      if (!mounted) return;
      _openingGameStep = false;
      if (fromSetup) {
        await _startSetup();
      } else {
        _deal();
        if (_gameStep != null) await _playGameStep();
      }
    } finally {
      _openingGameStep = false;
    }
  }

  Future<void> _startSetup() async {
    final levels = _levels;
    if (_startingFromSetup || _editingTrailSettings || levels == null) return;
    final road = _setupRoad ?? _road;
    final picked = _setupPick;
    setState(() => _startingFromSetup = true);
    final trail = _trailProfile;
    if (trail != null && !await trail.remember(widget.state)) {
      if (!mounted) return;
      setState(() => _startingFromSetup = false);
      await _boot();
      return;
    }
    if (_onRoad && road != _road) {
      await widget.state.set(sudokuRoadKey(widget.state.activeProfile), road.name);
      if (!mounted) return;
      _road = road;
      _ladder = _ladderUpTo(levels.lastStep, levels);
      await _ladder.load();
    }
    if (!mounted) return;
    if (_onRoad && picked != null && picked != _ladder.level && picked <= _ladder.best) {
      // A replay must not replace the saved unfinished board on the main path.
      _setupReplay = true;
      _ladder.selectForSetup(picked);
    } else if (_finiteCurrent case final current?) {
      _setupReplay = picked != null && picked != current;
      _sideAttemptStep = _setupReplay ? picked : null;
    } else if (widget.mode == SideMode.free && picked != null && picked != _side?.step) {
      await widget.state.set(_side!.key, '$picked');
    }
    if (widget.mode case final mode? when _fixedSideSize == null && _growthProgress != null) {
      await widget.state.set(
        sudokuSizeTrackKey(mode, widget.state.activeProfile),
        _growingSide ? 'growth' : 'legacy',
      );
    }
    final skin = _setupSkin;
    if (skin != null && skin.name != _choice.name) {
      await widget.state.set(_skinKey, skin.name);
      _choice = skin;
    }
    if (!mounted) return;
    var resumed = false;
    if (!_setupReplay) {
      if (_onRoad) resumed = await _resumeLadder();
      if (widget.mode != null) resumed = await _resumeMode();
      if (_map != null && widget.junior) resumed = await _resumeLadder(juniorSize: true);
    }
    if (!mounted) return;
    setState(() {
      _startedFromSetup = true;
      _startingFromSetup = false;
    });
    if (resumed) return;
    if (mounted) _deal();
  }

  Future<void> _editTrailSettings() async {
    final trail = _trailProfile;
    final roster = trail?.roster;
    if (trail == null || roster == null || !trail.canConfigure || _editingTrailSettings || _startingFromSetup) return;
    setState(() => _editingTrailSettings = true);
    try {
      final next = await showTrailSettings(
        context, games: roster.games, defaultGames: trail.defaultGames,
        modes: roster.modes, families: familiesOf('/games/sudoku-hub'),
        current: trail.settings ?? TrailProfileScheduleState(),
        defaultLevelsPerGame: null,
      );
      if (next == null || !mounted || !await trail.updateSettings(widget.state, next)) return;
      if (!mounted) return;
      _setupPick = null;
      await _boot();
    } finally {
      if (mounted) setState(() => _editingTrailSettings = false);
    }
  }

  String? _sizeRules(BoardGeometry geometry, int br) {
    if (geometry.regions != null) return L.t('sudokuGrowthIrregularRegions');
    if (br == 1) return L.t('sudokuGrowthNoRectangles');
    return null;
  }

  SideBoard? _sizedSetupBoard(int level) {
    final size = _sideFieldSize(level);
    if (size == null) return null;
    return _setupSideExamples.putIfAbsent(
      (level, size), () => _sideModes?.sizedBoard(widget.mode!, size, step: level, seed: 7301 + level),
    );
  }

  Widget _levelSetup(SudokuLevels levels) {
    final road = _setupRoad ?? _road;
    final mode = widget.mode;
    final last = _onRoad ? levels.lastStep : _finiteLast;
    final initial = _onRoad
        ? road == _road ? _ladder.level : effectiveRoadLevel(widget.state, widget.state.activeProfile, road)
        : _finiteCurrent ?? _side?.step ?? _pilotWins + 1;
    final best = _onRoad && road == _road ? _ladder.best : _map?.best ?? initial;
    final pick = _fixedSideSize != null ? 1 : _setupPick ?? initial;
    final selected = last == null ? pick : pick.clamp(1, last);
    final preview = _setupField(levels, road, selected, initial);
    final sized = _sizedSetupBoard(selected);
    final own = _map == null ? null
        : widget.junior ? _setupExamples[(selected, road)] : _setupSideExamples[(selected, null)];
    final sizeRules = switch (own) {
      final SudokuBoard b => _sizeRules(b.geometry, b.br),
      final SideBoard b => _sizeRules(b.geometry, b.br),
      _ => sized == null ? null : _sizeRules(sized.geometry, sized.br),
    };
    final rules = switch (mode) {
      SideMode.towers => L.t('sudokuTowersHubDesc'),
      SideMode.unequal => L.t('sudokuUnequalHubDesc'),
      SideMode.killer => L.t('sudokuKillerHubDesc'),
      SideMode.free => L.t('sudokuFreeHubDesc'),
      SideMode.classic || SideMode.animals || null => L.t('sudokuDesc'),
      final mode => L.t(sudokuRuleTextKey(mode.name)!),
    };
    final canUseSymbols = widget.junior ||
        (_onRoad && levels.hasBoardAt(selected) && skinApplies(levels.config(selected).variant));
    final choices = <(String, String, String)>[
      ('digits', L.t('digitsPlain'), 'setup-symbol-digits'),
      if (canUseSymbols) ('letters', L.t('sudokuSkinLetters'), 'setup-symbol-letters'),
      if (canUseSymbols) ('animals', L.t('sudokuSkinAnimals'), 'setup-symbol-animals'),
      for (final style in digitStyles)
        if (styleOwned(style, widget.state.activeProfile, _unlocked))
          (SkinChoice(SudokuSkin.drawn, style).name, _styleName(style), 'setup-symbol-$style'),
    ];
    return GameShell(
      title: _title,
      hud: [
        if (_sideFieldSize(selected) case final size?)
          HudItem(label: L.t('gridSize'), value: '$size×$size', icon: Icons.grid_on)
        else if (mode != SideMode.free)
          HudItem(label: L.t('level'), value: '$selected', icon: Icons.trending_up),
      ],
      levelMap: false,
      allowPause: false,
      auroraTransparentField: true,
      hudTrailing: _trailProfile?.canConfigure == true
          ? IconButton(
              key: const Key('hub-trail-settings'),
              icon: const Icon(Icons.settings_outlined),
              tooltip: L.t('settings'),
              onPressed: _startingFromSetup || _editingTrailSettings ? null : _editTrailSettings,
            )
          : null,
      skipAction: _adaptive == null
          ? null
          : () => _skipTrailCurrent(fromSetup: true),
      startAction: GameStartAction(onTap: _startingFromSetup || _editingTrailSettings ? null : _startSetup),
      field: (context, height) => SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: math.max(0, height - 36)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GameSetupPreview(
                key: const Key('sudoku-setup-preview'),
                art: null,
                previewHeight: GameSetupPreview.trailHeight,
                fallback: preview ?? const Icon(Icons.grid_on, size: 56),
              ),
              if (mode != null && mode != SideMode.classic && mode != SideMode.animals && _sideModes!.sizesFor(mode).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: SetupChoice<int?>(
                    label: L.t('gridSize'),
                    options: [
                      if (_growthProgress != null)
                        (_growthChoice, '${L.t('levelMap')} · 4×4 → 9×9', 'setup-${mode.name}-growth'),
                      (null, L.t('levelMap'), 'setup-${mode.name}-ladder'),
                      for (final size in _sideModes!.sizesFor(mode))
                        (size, '$size×$size', 'setup-${mode.name}-size-$size'),
                    ],
                    value: _sideSizeChoice,
                    onPick: (size) {
                      if (_startingFromSetup) return;
                      setState(() {
                        _sideSizeChoice = size;
                        _setupPick = null;
                        _loadSetupStars();
                      });
                    },
                  ),
                ),
              if (last != null) Padding(
                padding: const EdgeInsets.only(top: 18),
                child: FutureBuilder<Map<int, int>>(
                  future: _setupStars,
                  builder: (context, snapshot) => LevelSetupTrail(
                    key: ValueKey((road, _growingSide)),
                    current: selected,
                    best: best.clamp(1, last),
                    last: last,
                    stars: snapshot.data ?? const {},
                    onPick: (level) {
                      if (!_startingFromSetup) setState(() => _setupPick = level);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 18),
              if (_onRoad) SetupChoice<SudokuRoad>(
                label: L.t('difficultyLabel'),
                options: [
                  for (final option in SudokuRoad.values)
                    (option, L.t(sudokuRoadNameKey(option)), 'setup-road-${option.name}'),
                ],
                value: road,
                onPick: (option) {
                  if (_startingFromSetup) return;
                  setState(() {
                    _setupRoad = option;
                    _setupPick = null;
                  });
                },
              ),
              if (_onRoad && road == SudokuRoad.normal) SwitchListTile(
                key: const Key('setup-sudoku-helpers'),
                title: Text(L.t('sudokuHelpers')),
                subtitle: Text(L.t('sudokuHelpersDesc')),
                value: _helpersSetting,
                onChanged: _startingFromSetup ? null : _setHelpers,
              ),
              if (mode == SideMode.free && _sideSizeChoice == null) SetupChoice<int>(
                label: L.t('difficultyLabel'),
                options: [
                  for (var step = 1; step <= sideStepsOf(SideMode.free); step++)
                    (step, _freeLabel(step), 'setup-free-$step'),
                ],
                value: selected,
                onPick: (step) {
                  if (!_startingFromSetup) setState(() => _setupPick = step);
                },
              ),
              if (mode == null) ...[
                const SizedBox(height: 12),
                SetupChoice<String>(
                  label: L.t('digitStyle'),
                  options: choices,
                  value: (_setupSkin ?? _choice).name,
                  onPick: (name) {
                    if (!_startingFromSetup) setState(() => _setupSkin = SkinChoice.parse(name));
                  },
                ),
              ],
              const SizedBox(height: 12),
              Text(rules, textAlign: TextAlign.center),
              if (sizeRules != null)
                Text(sizeRules, key: const Key('sudoku-size-geometry'), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final levels = _levels;
    if (levels != null && _showSetup) return _levelSetup(levels);
    final board = _board;
    final cfg = levels?.config(_ladder.level);
    // Правило доски: у режима — его имя, у лестницы — имя варианта ступени, у пилота и
    // малышей — вариант выданной доски (ступень лестницы здесь ни при чём).
    final variant = (_pilot || widget.junior) ? _board?.variant : cfg?.variant;
    final ruleLabel = widget.mode != null
        ? variantTitle(sideModeName(widget.mode!))
        : (variant != null && variant != 'none' ? variantTitle(variant) : null);

    return LeaveGuard(
      live: _live,
      saved: _onRoad || (board != null && !_setupReplay && _juniorSize(board.level)) || (widget.mode != null && !_setupReplay && !_ownedLaunch),
      child: GameShell(
      // Карта уровней — ОБЩАЯ, каркаса; игра отдаёт только когда она есть и как раздать уровень.
      levelMap: widget.mode == null && !widget.junior && !_pilot && _levels != null,
      playLevel: _playPicked,
      skipAction: _adaptive == null || !_startedFromSetup || _won || _lost
          ? null
          : () => _skipTrailCurrent(fromSetup: false),
      // Пилот Codex «стекло и камни» (31.10): поле прозрачное на фоне рамки, пауза — камень.
      auroraTransparentField: true,
      auroraJewelPause: true,
      suppressAnswerCue: _won && _endLevel != null && !_assisted,
      practice: _assisted,
      title: _title,
      // 🔴 «?» В ШАПКЕ — ПРАВИЛО ЭТОЙ ДОСКИ (отзыв 0c682daf, 10.10: «Небоскрёбы», «ничего не понятно»).
      // Без этого каркас брал правило по адресу, и для `?mode=towers` это описание карточки каталога
      // «Подсказки на краях: сколько зданий видно», а правило с примером жило только в карточке
      // «новое правило» (один раз) и в паузе. Классика своей справки правила не имеет — у неё «?»
      // по-прежнему ведёт к правилу игры по адресу.
      onRules: _hasRuleHelp ? _openRuleHelp : null,
      onLesson: _solution == null || _grid.isEmpty ? null : _openLesson,
      hud: [
        // ⚠️ Подпись одна и та же на оба случая: новая строка в коде — это новый долг
        // храповика подписей, а «Уровень» уже переведён на двенадцать языков.
        HudItem(
          label: _fixedSideSize == null ? L.t('level') : L.t('gridSize'),
          // У пилота номер — счётчик побед: только растёт, конца нет (решение 18.09).
          value: _fixedSideSize != null ? '$_n×$_n' : widget.junior
              ? '${board?.level ?? _finiteCurrent ?? 1}/${_finiteLast ?? 1}'
              : widget.mode == SideMode.free && !_growingSide
                  ? _freeLabel(_side?.step ?? 1)
                  : widget.mode != null
                      ? '${_sideBoard?.step ?? _side?.step ?? 1}/${_finiteLast ?? sideStepsOf(widget.mode!)}'
                      : _pilot ? '${_pilotWins + 1}' : '$_hudLevel',
          icon: _pilot ? Icons.auto_awesome : Icons.trending_up,
        ),
        HudItem(label: L.t('errors'), value: '$_errors/$_errorCap', icon: Icons.close),
        if (ruleLabel != null) HudItem(label: L.t('simonRule'), value: ruleLabel, icon: Icons.rule),
      ],
      field: (context, fieldHeight) {
        final ready = widget.mode == null ? levels != null : _sideModes != null;
        if (!ready) return const Center(child: CircularProgressIndicator());
        final side = _sideBoard;
        final gameStep = _gameStep;
        if (widget.mode == null && _ladderDone && !_pilot && !widget.junior) return _ladderDoneCard();
        if (widget.mode == null && gameStep != null && !_pilot && !widget.junior) return _gameStepCard(gameStep);
        if (widget.mode == null ? board == null : side == null) {
          return Center(child: Text(_failure ?? L.t('sdkBoardFailed')));
        }
        // Карточка «новое правило» забирает свою полосу у поля — доска не уезжает под неё.
        final banner = _ruleBanner;
        final sizeRules = side != null && (_map != null || _sideFieldSize(side.step) != null)
            ? _sizeRules(side.geometry, side.br)
            : board != null && _juniorSize(board.level) ? _sizeRules(board.geometry, board.br) : null;
        final noteHeight = sizeRules == null ? 0.0 : 44.0;
        final height = fieldHeight - (banner ? SudokuRuleBanner.height : 0) - noteHeight;
        Widget withBanner(Widget boardView) => !banner && sizeRules == null
            ? boardView
            : Column(children: [
                if (banner)
                  SudokuRuleBanner(rule: _ruleNow, onMore: _openRuleHelp, onClose: _ackRule),
                if (sizeRules != null)
                  SizedBox(
                    height: noteHeight,
                    child: Center(child: Text(sizeRules,
                      key: const Key('sudoku-live-size-geometry'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    )),
                  ),
                Expanded(child: boardView),
              ]);
        if (_sideUsesSudokuBoard) {
          return withBanner(SudokuBoardView(
            board: _asLadderBoard(side!),
            grid: _grid,
            given: _given,
            marks: _marks,
            colors: _colors,
            selected: _selected,
            height: height,
            onTap: _select,
            help: _boardHelp,
            symbols: widget.mode == SideMode.animals ? _symbols : null,
          ));
        }
        if (widget.mode != null) {
          return withBanner(ModeBoard(
            board: side!,
            mode: widget.mode!,
            grid: _grid,
            given: _given,
            marks: _marks,
            colors: _colors,
            selected: _selected,
            height: height,
            onTap: _select,
          ));
        }
        // Небоскрёбы и неравенства — варианты ЛЕСТНИЦЫ (блоки 153+, письмо раздела уровней 2d8320ed):
        // кольцо подсказок и знаки между клетками рисует поле режимов, а не общее поле.
        final asMode = ladderModeOf(board!);
        if (asMode != null) {
          return withBanner(ModeBoard(
            board: ladderAsSide(board),
            mode: asMode,
            grid: _grid,
            given: _given,
            marks: _marks,
            colors: _colors,
            selected: _selected,
            height: height,
            onTap: _select,
          ));
        }
        return withBanner(SudokuBoardView(
          board: board,
          grid: _grid,
          given: _given,
          marks: _marks,
          colors: _colors,
          selected: _selected,
          height: height,
          onTap: _select,
          symbols: _symbols,
          help: _boardHelp,
        ));
      },
      // 🔴 ЧЕТЫРЕ ЗНАЧКА, КАК В ВЕБЕ, А НЕ ТРИ. Первая редакция нативного экрана
      // увезла к людям только отмену, «заново» и подсказку — без карандаша и цвета
      // (кадр Дениса 24.09: «где интерфейс прежний, с которым мы так долго возились»,
      // «кнопки для заметок, закраски и прочего»). Порядок и смысл — веб-половины
      // (app/games/sudoku.tsx:2311): отмена с глубиной, подсказка с остатком,
      // карандаш и цвет — залитыми, когда включены.
      auxRow: AuxBar(children: [
        AuxAction(
          icon: Icons.undo,
          jewelAssetId: 'undo',
          label: L.t('btn_undo'),
          count: _history.isEmpty ? null : _history.where((h) => h.kind != _StepKind.swept).length,
          onPressed: _history.isEmpty || _halted ? null : _undo,
        ),
        AuxAction(
          icon: Icons.lightbulb_outline,
          jewelAssetId: 'hint',
          label: L.t('btn_hint'),
          tint: GameColors.of(context).hint,
          // Остаток — бесплатные плюс купленные: купленная подсказка — та же кнопка.
          count: _hintMax > 0 || _boughtLeft > 0 ? _freeHintsLeft + _boughtLeft : null,
          onPressed: ((_freeHintsLeft + _boughtLeft > 0 || (_helpers && _paidOpen != null)) && (_selected != null || _helpers) && !_halted && !_spending)
              ? _hint
              : null,
        ),
        AuxAction(
          key: const Key('pencil'),
          jewelAssetId: 'notes',
          icon: _pencil ? Icons.edit : Icons.edit_outlined,
          label: L.t('sudokuPencilMode'),
          active: _pencil,
          onPressed: _halted ? null : _togglePencil,
        ),
        AuxAction(
          key: const Key('paint'),
          jewelAssetId: 'color',
          icon: _paint != null ? Icons.palette : Icons.palette_outlined,
          label: L.t('sudokuColorMode'),
          active: _paint != null,
          onPressed: _halted ? null : _togglePaint,
        ),
        // Тот же `restartGuarded(... _deal)`, что «Начать заново» в паузе ниже, — под «Авророй» только в паузе.
        AuxAction(icon: Icons.refresh, label: L.t('restart'), inPause: true, onPressed: () => restartGuarded(context, live: _live, deal: _deal)),
      ]),
      toolbar: (board == null && _sideBoard == null)
          ? null
          : _hintShown != null && !_halted
          ? SudokuHintPanel(
              key: const Key('sudoku-hint-panel'),
              why: _hintShown!,
              glyph: _symbols.glyph,
              onClose: () => setState(_clearHelp),
              onPlace: _spending ? null : _openCell,
            )
          : _Toolbar(
              feedback: _feedback,
              why: _whyKey == null ? null : L.t(_whyKey!),
              note: _helpNote,
              left: _helpers ? _helperBoard().left : null,
              n: _n,
              zero: _isSchro,
              won: _won,
              lost: _lost,
              playedLevel: _lost ? _sideBoard?.step ?? board?.level :
                  _won && !_assisted && (_roadWinCounted || _modeStars != null) ? _endLevel : null,
              advanceLadder: _onRoad ? _ladder : null,
              earnedStars: _modeStars,
              journey: _modeJourney,
              pending: _settlingWin,
              owned: _ownedLaunch,
              score: _won && !_assisted ? '${L.t('score')}: ${_score(_endLevel ?? _sideBoard?.step ?? board?.level ?? 1)}' : null,
              offer: _deathOffer
                  ? SecondLifeOffer(
                      left: _wallet.count(AbilityWallet.secondLife),
                      onTake: _spending ? null : _takeLife,
                      onDecline: _declineLife,
                    )
                  : null,
              lifeNote: _lifeSpent ? L.t('sudokuSecondLifeUsed') : null,
              onDigit: _onKey,
              onErase: _erase,
              onNext: _introFinished ? _openRegularLevels : _newIndependentBoard,
              nextLabel: _introFinished ? L.t('sudokuRegularLevels')
                  : _assisted ? L.t('sudokuTryIndependently')
                  : _won && (_fixedSideSize != null ||
                       (_growingSide && _endLevel == sudokuGrowthSteps))
                      ? L.t('sdkNewGame') : null,
              auto: _growingSide && _modeJourney != null,
              onRepeat: (_pilot && _lost && _repeatable != null)
                  ? () => _dealPilot(repeat: true)
                  : null,
              paint: _paint,
              onPaint: (i) => setState(() => _paint = i),
              label: _symbols.glyph,
              icon: _symbols.images == null
                  ? null
                  : (v) {
                      // Значение без картинки (мышь «Мяу», пока её рисуют) — клавиша берёт глиф.
                      final src = _symbols.image(v);
                      return src == null ? null : Image.asset(src, width: 30, height: 30, semanticLabel: '$v');
                    },
              wonNote: _won && _assisted ? L.t('sudokuPracticeOnly') : _won && _symbols.word != null
                  ? L.t('sudokuHiddenWord').replaceAll('{w}', _symbols.word!)
                  : null,
              boss: _won ? _boss : null,
              // Провал — словами и с числом ступени, как в вебе: «Ошибок: 2 из 2…».
              lostNote: _lost ? L.t('outOfLivesHint').replaceAll('{n}', '$_errorCap') : null,
            ),
      pauseActions: [
        PauseAction(label: L.t('sdkStartOver'), icon: Icons.refresh, onPressed: () => restartGuarded(context, live: _live, deal: _deal)),
        // Правило доски — окно со схемой, как бейдж варианта у веба (b5df5096 п.5).
        if (_hasRuleHelp)
          PauseAction(label: '${L.t('simonRule')}: ${_ruleTitle()}', icon: Icons.rule, onPressed: _openRuleHelp),
        if (widget.mode == null && !widget.junior && _genStore != null)
          PauseAction(
            label: _pilot ? L.t('sudokuPilotOff') : L.t('sudokuPilotOn'),
            icon: _pilot ? Icons.trending_up : Icons.auto_awesome,
            onPressed: () => restartGuarded(context, live: _live, deal: _togglePilot),
            group: 'levels',
          ),
        // Дорога сложности — между партиями, как переключатель веб-экрана: рядом с каждой
        // её уровень, видный ДО выбора (перенос пройденного вниз без этих чисел не понять).
        if (_onRoad && _levels != null)
          for (final r in SudokuRoad.values)
            PauseAction(
              label: '${L.t(sudokuRoadNameKey(r))} · ${L.t('label_level_short')}'
                  '${effectiveRoadLevel(widget.state, widget.state.activeProfile, r)}',
              icon: r == _road ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              onPressed: () => restartGuarded(context, live: _live, deal: () => _switchRoad(r)),
              group: 'levels',
            ),
        if (_onRoad && _road == SudokuRoad.normal)
          PauseAction(
            label: L.t('sudokuHelpers'),
            icon: _helpersSetting ? Icons.check_box : Icons.check_box_outline_blank,
            onPressed: () => _setHelpers(!_helpersSetting),
          ),
        // «Стиль цифр»: буквы внутри — только на правилах без числового смысла
        // (symbols.dart); рисованные цифры — везде, это всё ещё цифры.
        if (widget.mode == null && board != null)
          PauseAction(label: L.t('digitStyle'), icon: Icons.style_outlined, onPressed: _pickSkin),
        // «Свободно»: размер и сложность — выбор человека, как кнопки веб-экрана.
        if (widget.mode == SideMode.free && _sideSizeChoice == null)
          for (var step = 1; step <= sideStepsOf(SideMode.free); step++)
            PauseAction(
              label: _freeLabel(step),
              icon: step == (_side?.step ?? 1) ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              onPressed: () => restartGuarded(context, live: _live, deal: () => _chooseFree(step)),
            ),
      ],
    ));
  }
}

/// Что именно вернёт отмена: цифру, пометку или цвет.
/// `swept` — пометка, которую стёр помощник: возвращается вместе с цифрой, стоящей в ленте за ней.
enum _StepKind { digit, mark, color, swept }

/// Один шаг истории. Хранит ТО, ЧТО БЫЛО, а не то, что стало: отмена ставит обратно.
class _Step {
  const _Step(this.kind, this.r, this.c, this.was, this.to);

  final _StepKind kind;
  final int r;
  final int c;
  final int was;

  /// Что стало — нужно снимку партии (лента веба хранит from и to).
  final int to;
}

/// Имя правила для полосы счётчиков: короткое, чтобы не рвало строку.
/// Подсветка клетки Шрёдингера: ошибка — цифра, которой нет в ответе; одна верная цифра из пары —
/// клетка не дописана, не ошибка (общая `sudokuCellLook` сравнивает код целиком).
SudokuCellLook schroLook(SudokuBoard board, SudokuCellLook look, int v, int r, int c) {
  if (board.variant != 'schrodinger') return look;
  return (selected: look.selected, sameValue: look.sameValue, sameLine: look.sameLine,
      wrong: v != 0 && schroWrong(v, board.solution[r][c]));
}

/// Доска лестницы, которую рисует поле режимов: небоскрёбы (кольцо подсказок) и неравенства (знаки
/// между клетками). `null` — общее поле.
SideMode? ladderModeOf(SudokuBoard b) => switch (b.variant) {
      'towers' => SideMode.towers,
      'unequal' => SideMode.unequal,
      _ => null,
    };

/// Доска лестницы в форме доски режима — те же поля, ступень — номер уровня.
SideBoard ladderAsSide(SudokuBoard b) => SideBoard(
      step: b.level, n: b.n, br: b.br, bc: b.bc, puzzle: b.puzzle, solution: b.solution,
      geometry: b.geometry, geometryJson: b.geometryJson, tier: b.tier,
    );

String variantTitle(String variant) => switch (variant) {
      'diagonal' => L.t('sdkRule_diagonal'),
      'antiknight' => L.t('sdkRule_antiknight'),
      'hyper' => L.t('sdkRule_hyper'),
      'nonconsec' => L.t('sdkRule_nonconsec'),
      'jigsaw' => L.t('sdkRule_jigsaw'),
      'antiking' => L.t('sdkRule_antiking'),
      'evenodd' => L.t('sdkRule_evenodd'),
      'kropki' => L.t('sdkRule_kropki'),
      'sandwich' => L.t('sdkRule_sandwich'),
      'thermo' => L.t('sdkRule_thermo'),
      'arrow' => L.t('sdkRule_arrow'),
      'thermocage' => L.t('sdkRule_thermocage'),
      'killer' => L.t('sdkRule_killer'),
      'unequal' => L.t('sdkRule_unequal'),
      'towers' => L.t('sdkRule_towers'),
      'thermoknight' => L.t('sdkRule_thermoknight'),
      'sandparity' => L.t('sdkRule_sandparity'),
      'killerdiag' => L.t('sdkRule_killerdiag'),
      'whisper' => L.t('sdkRule_whisper'),
      'renban' => L.t('sdkRule_renban'),
      'regionsum' => L.t('sdkRule_regionsum'),
      'palindrome' => L.t('sdkRule_palindrome'),
      'between' => L.t('sdkRule_between'),
      'lockout' => L.t('sdkRule_lockout'),
      'xv' => L.t('sdkRule_xv'),
      'argyle' => L.t('sdkRule_argyle'),
      'littlekiller' => L.t('sdkRule_littlekiller'),
      'xsums' => L.t('sdkRule_xsums'),
      'cipher' => L.t('sdkRule_cipher'),
      'fog' => L.t('sdkRule_fog'),
      'chaos' => L.t('sdkRule_chaos'),
      'schrodinger' => L.t('sdkRule_schrodinger'),
      'doublers' => L.t('sdkRule_doublers'),
      'wordoku' => L.t('sudokuSkinLetters'),
      'animals' => L.t('sudokuSkinAnimals'),
      'negators' => L.t('sdkRule_negators'),
      'friends' => L.t('sdkRule_friends'),
      _ => L.t('sdkRule_none'),
    };

/// Доска: квадрат внутри высоты, которую дал каркас.
class SudokuBoardView extends StatelessWidget {
  const SudokuBoardView({
    super.key,
    required this.board,
    required this.grid,
    required this.given,
    required this.marks,
    required this.colors,
    required this.selected,
    required this.height,
    this.onTap,
    this.symbols,
    this.help,
    this.polishedVariantClues = false,
  });

  /// Помощники: подсветка пометок, мешающая цифра, объяснение подсказки.
  final SudokuBoardHelp? help;
  final bool polishedVariantClues;

  final SudokuBoard board;
  final List<List<int>> grid;
  final List<List<bool>> given;
  final List<List<int>> marks;
  final List<List<int>> colors;
  final ({int r, int c})? selected;
  final double height;
  final void Function(int r, int c)? onTap;

  /// Значки вместо цифр (`symbols.dart`); `null` — цифры.
  final SudokuSymbols? symbols;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, c) {
        // 🔴 Сторона — от МЕНЬШЕГО из высоты каркаса и ширины. Ровно этого не делала
        // веб-версия: считала от окна, и доска вылезала под ряд цифр.
        final avail = (height < c.maxWidth ? height : c.maxWidth) - 16;
        final n = board.n;
        final g = board.geometry;
        // Суммы сэндвича и X-суммы — одной формы ({rows, cols}) и одной вёрсткой: полосой над доской и
        // слева, как в вебе (`clueCols` 0,6 клетки). Ключ — с именем правила.
        final sw = g.sandwich ?? g.xsums;
        final swKey = g.sandwich != null ? 'sandwich' : 'xsums';
        final lk = g.littleKiller;
        // Малый киллер — кольцом сверху, слева и справа (стрелки смотрят только вниз): поле 0,75 клетки,
        // по ширине два поля. 0,6 не хватило: «24» со стрелкой вылезали на 9 px (проба 320 px).
        final cell = avail / (n + (sw != null ? 0.6 : 0) + (lk != null ? 1.5 : 0));
        final side = cell * n;
        final gutter = avail - side;
        final cages = g.cages;
        int? cageSumAt(int r, int col) {
          if (cages == null) return null;
          final id = cages.cageOf[r][col];
          if (id < 0 || id >= cages.anchor.length || cages.anchor[id] != r * n + col) return null;
          if (board.variant == 'killerdiag' && id < cages.cells.length) {
            final cells = cages.cells[id];
            // Проверяем исходные цифры, чтобы ход игрока не скрывал сумму.
            if (cells.isNotEmpty && cells.every((p) => board.puzzle[p[0]][p[1]] != 0)) return null;
          }
          return cages.sum[id];
        }

        Widget clue(String key, int v, double w, double h) => SizedBox(
              width: w,
              height: h,
              child: Center(
                child: Text(
                  v < 0 ? '' : '$v', // −1 — сумма спрятана прореживанием
                  key: Key(key),
                  style: TextStyle(fontSize: cell * 0.34, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
                ),
              ),
            );

        // Туман: что открыто — выводится из сетки (верные цифры расчищают крест), см. fogRevealed.
        final fogOpen = g.fog == null ? null : fogRevealed(g.fog!, grid, board.solution);
        final selectedIndex = selected == null ? -1 : selected!.r * n + selected!.c;
        final clonePeers = !polishedVariantClues || selectedIndex < 0 ? const <int>{} : {
          for (final (a, b) in g.clonePairs)
            if (a == selectedIndex) b else if (b == selectedIndex) a,
        };
        Widget boardGrid = SizedBox(
          width: side,
          height: side,
          child: Stack(children: [
            Column(
              children: [
                for (var r = 0; r < n; r++)
                  SizedBox(
                    height: cell,
                    child: Row(
                      children: [
                        for (var col = 0; col < n; col++)
                          _Cell(
                            size: cell,
                            row: r,
                            col: col,
                            board: board,
                            value: grid[r][col],
                            given: given[r][col],
                            mask: r < marks.length && col < marks[r].length ? marks[r][col] : 0,
                            paint: r < colors.length && col < colors[r].length
                                ? colors[r][col]
                                : noSudokuColor,
                            selected: selected != null && selected!.r == r && selected!.c == col,
                            look: schroLook(board, sudokuCellLook(grid, board.solution, selected, r, col), grid[r][col], r, col),
                            scheme: scheme,
                            onTap: onTap,
                            glyph: symbols?.glyph,
                            image: symbols?.image,
                            decor: cellDecorFor(g, r, col),
                            cageSum: cageSumAt(r, col),
                            letter: cipherLetterAt(g, r, col),
                            polishedVariantClues: polishedVariantClues,
                            clonePeer: clonePeers.contains(r * n + col),
                            fogged: fogOpen != null && !fogOpen[r][col],
                            help: help,
                            borderClue: g.chaos == null || g.chaos![r][col] < 0 ? null : g.chaos![r][col],
                          ),
                      ],
                    ),
                  ),
              ],
            ),
            // Диагонали, узор аргайла и доп. зоны «гипера» — цельными линиями поверх доски, как в вебе.
            if (const ['diagonal', 'killerdiag', 'hyper', 'argyle'].contains(board.variant))
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    key: Key(switch (board.variant) { 'hyper' => 'hyper-layer', 'argyle' => 'argyle-layer', _ => 'diagonal-layer' }),
                    painter: BoardLinesPainter(
                      diagonals: board.variant == 'diagonal' || board.variant == 'killerdiag',
                      hyper: board.variant == 'hyper',
                      argyle: board.variant == 'argyle',
                      n: n,
                      ink: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            // Точки Кропки — поверх клеток: они на грани, рисунок клетки срезал бы половину.
            if (g.kropki != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    key: const Key('kropki-layer'),
                    painter: KropkiPainter(dots: kropkiDots(g.kropki!, n, cell), cell: cell),
                  ),
                ),
              ),
            // XV — буквы на гранях, так же поверх клеток.
            if (g.xv != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    key: const Key('xv-layer'),
                    painter: XvPainter(
                      marks: xvMarks(g.xv!, n, cell),
                      cell: cell,
                      surface: scheme.surface,
                      ink: scheme.onSurface,
                    ),
                  ),
                ),
              ),
          ]),
        );
        if (lk != null) {
          // Гнездо поля → подсказка; стрелка — значком, а не символом шрифта.
          final ring = cell * 0.75;
          final bySlot = {for (final k in lk) '${k.slot.side}${k.slot.i}': k};
          Widget lkClue(String side, int i, double w, double h) {
            final k = bySlot['$side$i'];
            return SizedBox(
              width: w,
              height: h,
              child: k == null
                  ? null
                  : Padding(
                      key: Key('lk-$side-$i'),
                      padding: const EdgeInsets.all(1),
                      // Двузначная сумма со стрелкой обязана влезть в узкое поле при любой ширине экрана.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('${k.sum}',
                                style: TextStyle(fontSize: cell * 0.3, fontWeight: FontWeight.w700, color: scheme.onSurface)),
                            Icon(k.dc == 1 ? Icons.south_east : Icons.south_west, size: cell * 0.22, color: scheme.onSurfaceVariant),
                          ],
                        ),
                      ),
                    ),
            );
          }

          boardGrid = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                lkClue('top', -1, ring, ring),
                for (var col = 0; col < n; col++) lkClue('top', col, cell, ring),
                lkClue('top', n, ring, ring),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Column(children: [for (var r = 0; r < n; r++) lkClue('left', r, ring, cell)]),
                boardGrid,
                Column(children: [for (var r = 0; r < n; r++) lkClue('right', r, ring, cell)]),
              ]),
            ],
          );
        }
        if (sw != null) {
          boardGrid = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: gutter),
                for (var col = 0; col < n; col++) clue('$swKey-col-$col', sw.cols[col], cell, gutter),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Column(children: [
                  for (var r = 0; r < n; r++) clue('$swKey-row-$r', sw.rows[r], gutter, cell),
                ]),
                boardGrid,
              ]),
            ],
          );
        }
        return Center(child: boardGrid);
      },
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.size,
    required this.row,
    required this.col,
    required this.board,
    required this.value,
    required this.given,
    required this.mask,
    required this.paint,
    required this.selected,
    required this.look,
    required this.scheme,
    required this.onTap,
    this.glyph,
    this.image,
    this.decor,
    this.cageSum,
    this.letter,
    this.fogged = false,
    this.borderClue,
    this.help,
    this.polishedVariantClues = false,
    this.clonePeer = false,
  });

  final SudokuBoardHelp? help;

  final double size;
  final int row;
  final int col;
  final SudokuBoard board;

  /// Рисунок варианта под цифрой (`variant_decor.dart`); `null` — рисовать нечего.
  final CellDecor? decor;

  /// Сумма группы — у её угловой клетки; `null` — не угол.
  final int? cageSum;

  /// Буква шифра (A..I) клетки-подсказки: в пустой — крупно вместо цифры, после хода — в углу.
  final String? letter;

  /// Клетка под туманом: ни цифры, ни пометок, касание не выбирает её (туман войны, efb63126).
  final bool fogged;

  /// Самосборка: сколько сторон клетки — граница области; `null` — подсказки нет (задача 6cee3610).
  final int? borderClue;

  /// Значок цифры; `null` — сама цифра.
  final String Function(int)? glyph;

  /// Картинка цифры (рисованный набор); `null` — без картинок.
  final String? Function(int)? image;
  final int value;
  final bool given;

  /// Маска карандашных пометок клетки и её цвет (-1 — без цвета).
  final int mask;
  final int paint;
  final bool selected;
  final bool polishedVariantClues;
  final bool clonePeer;

  /// Подсветка клетки: совпадение с выбранной цифрой, её строка/столбец, ошибка (`highlight.dart`).
  final SudokuCellLook look;
  final ColorScheme scheme;
  final void Function(int r, int c)? onTap;

  /// Толстая черта там, где кончается блок — а у кривых блоков там, где кончается регион.
  BorderSide _side(GameColors gc, bool thick) => BorderSide(
        color: thick ? gc.boardLineStrong : gc.boardLine,
        width: thick ? 2 : 0.5,
      );

  /// Картинка рисованной цифры — по правилу веба: только если клетка не выбрана, не
  /// покрашена и под ней ничего не нарисовано (decorFreeVariants). Иначе текст:
  /// контраст важнее единообразия начертания.
  Widget? _picture() {
    final src = value == 0 ? null : image?.call(value);
    if (src == null || selected || look.wrong || paint >= 0 || !decorFreeVariants.contains(board.variant)) return null;
    return Image.asset(src, width: size * 0.72, height: size * 0.72, semanticLabel: '$value');
  }

  bool _regionEdge(int r1, int c1, int r2, int c2) {
    final regions = board.geometry.regions;
    if (regions == null) return false;
    if (r2 < 0 || c2 < 0 || r2 >= board.n || c2 >= board.n) return true;
    return regions[r1][c1] != regions[r2][c2];
  }

  @override
  Widget build(BuildContext context) {
    final regions = board.geometry.regions;
    // Самосборка: областей на доске нет — толстая черта только по краю, внутри её выводит игрок.
    final noBoxes = regions == null && (board.variant == 'chaos' || board.br == 1);
    final bool thickTop = regions != null
        ? _regionEdge(row, col, row - 1, col)
        : noBoxes ? row == 0 : row % board.br == 0;
    final bool thickLeft = regions != null
        ? _regionEdge(row, col, row, col - 1)
        : noBoxes ? col == 0 : col % board.bc == 0;
    final bool thickBottom = regions != null
        ? _regionEdge(row, col, row + 1, col)
        : row == board.n - 1 || (!noBoxes && (row + 1) % board.br == 0);
    final bool thickRight = regions != null
        ? _regionEdge(row, col, row, col + 1)
        : col == board.n - 1 || (!noBoxes && (col + 1) % board.bc == 0);
    // «Аврора» (пилот Codex 31.10): поле прозрачное — клетки и золотые линии своей палитрой.
    final baseColors = GameColors.of(context);
    final gc = Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora
        ? GameColors.sudokuGlass(baseColors, Theme.of(context).brightness)
        : baseColors;
    final ring = sudokuSelectionRing(context);
    final border = Border(
      top: _side(gc, thickTop),
      left: _side(gc, thickLeft),
      bottom: _side(gc, thickBottom),
      right: _side(gc, thickRight),
    );

    if (fogged) {
      // Туман: черта блоков остаётся — по ней видно, где расчищать, — а содержимого нет. Касание
      // выключено (onTap: null), поэтому ни выбрать клетку, ни поставить в неё цифру нельзя.
      return SizedBox(
        width: size,
        height: size,
        child: Material(
          color: Color.alphaBlend(scheme.outline.withValues(alpha: 0.38), scheme.surface),
          child: InkWell(
            key: Key('${onTap == null ? 'setup-' : ''}cell_${row}_$col'),
            onTap: null,
            child: DecoratedBox(
              decoration: BoxDecoration(border: border),
              child: Center(
                child: Icon(Icons.cloud, key: Key('fog_${row}_$col'), size: size * 0.42,
                    color: scheme.onSurface.withValues(alpha: 0.28)),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Material(
        // ⚠️ ВЫБОР ВИДЕН ПОВЕРХ КРАСКИ, ОШИБКА — ПОВЕРХ ВЫБОРА. Если крашеная клетка перестаёт
        // показывать, что она выбрана, человек в режиме цифр теряет, куда сейчас пишет.
        color: sudokuCellBackground(
          look,
          colors: gc,
          surface: gc.cell,
          dark: scheme.brightness == Brightness.dark,
          cageId: decor?.cageId ?? -1,
          mark: paint >= 0 && paint < sudokuColorCount ? cellColors[paint] : null,
          ring: ring,
        ),
        child: InkWell(
          key: Key('${onTap == null ? 'setup-' : ''}cell_${row}_$col'),
          onTap: onTap == null ? null : () => onTap!(row, col),
          child: DecoratedBox(
            decoration: BoxDecoration(border: border),
            // Цифра ГАСИТ пометки, но не стирает их: убрал цифру — кандидаты
            // снова на месте (visiblePencilDigits, разбор в marks.dart).
            child: Stack(fit: StackFit.expand, children: [
              if (board.geometry.clonePairs.any((pair) =>
                  pair.$1 == row * board.n + col || pair.$2 == row * board.n + col))
                ColoredBox(color: scheme.tertiary.withValues(
                  alpha: clonePeer ? .38 : .15,
                )),
              if (board.geometry.pinocchio[row * board.n + col] case final rumor?)
                Positioned(
                  left: 2, top: 1,
                  child: Text('$rumor',
                    key: Key('suspect-clue-${row}_$col'),
                    style: TextStyle(fontSize: size * .27, fontWeight: FontWeight.w700,
                        color: scheme.tertiary),
                  ),
                ),
              if (board.geometry.flameForbidden.isNotEmpty &&
                  ((row == 0 && col == 0) || (row == board.n - 1 && col == board.n - 1)))
                Positioned(
                  left: 2, top: 1,
                  child: Icon(row == 0 ? Icons.local_fire_department_outlined : Icons.flag_outlined,
                    size: size * .28, color: scheme.tertiary),
                ),
              if (board.geometry.countingCircles.contains(row * board.n + col))
                Center(
                  child: Container(
                    key: Key('counting-circle-${row}_$col'),
                    width: size * (polishedVariantClues ? .74 : .84),
                    height: size * (polishedVariantClues ? .74 : .84),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: polishedVariantClues ? gc.inkPlaced : scheme.tertiary,
                        width: polishedVariantClues ? 2 : 1.5,
                      ),
                    ),
                  ),
                ),
              if (decor != null)
                CustomPaint(
                  key: Key('decor_${row}_$col'),
                  painter: CellDecorPainter(decor: decor!, surface: scheme.surface, row: row, col: col),
                ),
              Center(
              child: value == 0 && mask != 0
                  ? PencilMarksLayer(
                      key: Key('marks_${row}_$col'),
                      mask: mask,
                      value: value,
                      cell: size,
                      color: look.selected && !ring ? gc.onStrong : gc.notesInk,
                      glyph: glyph,
                      withZero: board.variant == 'schrodinger',
                      highlight: help?.highlight ?? 0,
                      highlightColor: gc.highlight,
                    )
                  : _picture() ?? Text(
                      value == 0
                          ? ''
                          : board.variant == 'schrodinger'
                              ? schroDigits(value).join(' ')   // клетка Шрёдингера: одна цифра 0–9 или пара
                              : (glyph?.call(value) ?? '$value'),
                      style: TextStyle(
                        fontSize: board.variant == 'schrodinger' && value >= 100 ? size * 0.34 : size * 0.52,
                        fontWeight: given ? FontWeight.w800 : FontWeight.w500,
                        color: sudokuDigitInk(look, given: given, colors: gc, ring: ring),
                      ),
                    ),
              ),
              if (letter != null)
                value == 0 && mask == 0
                    ? Center(
                        child: Text(
                          letter!,
                          key: Key('letter_${row}_$col'),
                          style: TextStyle(fontSize: size * 0.5, fontWeight: FontWeight.w800, color: scheme.tertiary),
                        ),
                      )
                    : Positioned(
                        right: 3,
                        top: 1,
                        child: Text(
                          letter!,
                          key: Key('letter_${row}_$col'),
                          style: TextStyle(fontSize: size * 0.24 < 8 ? 8 : size * 0.24, fontWeight: FontWeight.w800, color: scheme.tertiary),
                        ),
                      ),
              if (borderClue != null)
                Positioned(
                  left: 2,
                  top: 2,
                  child: Container(
                    key: Key('border-clue-${row}_$col'),
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      border: Border.all(color: scheme.tertiary, width: 1),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      '$borderClue',
                      style: TextStyle(
                        fontSize: size * 0.24 < 8 ? 8 : size * 0.24,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        color: scheme.tertiary,
                      ),
                    ),
                  ),
                ),
              if (cageSum != null)
                Positioned(
                  left: 3,
                  top: 1,
                  child: Text(
                    '$cageSum',
                    key: Key('cage-sum-${row}_$col'),
                    style: TextStyle(
                      fontSize: size * 0.27 < 8 ? 8 : size * 0.27,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (help != null) SudokuCellHelp(help: help!, r: row, c: col, size: size),
              // «Аврора», лист 11: выбор — кольцо роли `selected` поверх клетки, а не заливка.
              if (ring && look.selected && !look.wrong)
                IgnorePointer(
                  child: Container(
                    key: Key('aurora-ring_${row}_$col'),
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      border: Border.all(color: gc.selected, width: 2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Липкий низ: клавиши цифр и «Стереть». Ряды делятся ПОРОВНУ — та же правка, что
/// сделана в веб-версии 23.09 (отзывы Дениса «почему цифры не в два ряда»).
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.feedback,
    this.why,
    this.note,
    this.left,
    this.zero = false,
    required this.n,
    required this.won,
    required this.lost,
    this.offer,
    this.lifeNote,
    required this.onDigit,
    required this.onErase,
    required this.onNext,
    this.playedLevel,
    this.advanceLadder,
    this.earnedStars,
    this.journey,
    this.pending = false,
    this.auto = false,
    this.owned = false,
    this.score,
    this.nextLabel,
    this.onRepeat,
    required this.paint,
    required this.onPaint,
    this.label,
    this.icon,
    this.wonNote,
    this.boss,
    this.lostNote,
  });

  final AnswerFeedback feedback;
  final int n;

  /// Строка помощника над клавишами и счётчик цифр (`helpers.dart`).
  final ({String text, bool error})? note;
  final int Function(int)? left;

  /// Клавиша «0» — у клеток Шрёдингера.
  final bool zero;
  final bool won;
  final bool lost;

  /// Карточка второй жизни ([SecondLifeOffer]) — стоит вместо клавиш, пока человек решает.
  final Widget? offer;

  /// Отметка о потраченной жизни над клавишами и в итоге.
  final String? lifeNote;
  final void Function(int) onDigit;
  final VoidCallback onErase;
  final VoidCallback onNext;
  final LevelLadder? advanceLadder;
  final int? playedLevel;
  final int? earnedStars;
  final RecordedLevelJourney? journey;
  final bool pending;
  final bool auto;
  final bool owned;
  final String? score;
  final String? nextLabel;

  /// «Ещё раз эту же» — только у пилота и только после проигрыша: та же трудность,
  /// другая доска. `null` — кнопки нет (лестница, режимы, победа).
  final VoidCallback? onRepeat;

  /// Выбранный цвет: не `null` — вместо клавиш стоит палитра.
  final int? paint;
  final void Function(int) onPaint;

  /// Надписи клавиш — значками доски.
  final String Function(int)? label;

  /// Картинка клавиши (рисованные наборы); `null` — надпись.
  final Widget? Function(int)? icon;

  /// Строка над кнопкой после победы — спрятанное слово Wordoku.
  final String? wonNote;

  /// Итог боя с боссом (`null` — боя не было): строка «Босс повержен / устоял» в итоге.
  final bool? boss;

  /// Строка над кнопкой после провала — сколько ошибок позволяла ступень.
  final String? lostNote;

  /// Почему последняя цифра не подошла (строка над клавишами); null — строки нет.
  final String? why;

  @override
  Widget build(BuildContext context) {
    final o = offer;
    if (o != null) return o;
    if (pending) return const SizedBox.shrink();
    if (won || lost) {
      final repeat = onRepeat;
      final note = won ? (wonNote ?? lifeNote) : lostNote;
      final label = nextLabel ?? (won ? L.t('sdkNextLevel') : L.t('retry'));
      final details = note == null && boss == null ? null : Column(mainAxisSize: MainAxisSize.min, children: [
        if (note != null)
          Text(note, key: Key(won ? 'hidden-word' : 'lost-note'), textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        if (boss != null) BossOutcomeLine(boss),
      ]);
      // Adaptive retry must retain its same-template action even when the
      // generated board carries a source level from the fixed ladder.
      return LevelResult.adapt(!owned && repeat == null && (playedLevel != null || lost)
          ? LevelOutcomeAdapter(
              passed: won, playedLevel: playedLevel, layout: GameOutcomeLayout.inline,
              advanceLadder: advanceLadder,
              recordedJourney: journey,
              earnedStars: earnedStars,
              score: score,
              playNext: onNext, nextKey: const Key('next'), nextLabel: label,
              auto: auto, details: details,
            )
          : ReportOutcomeAdapter(
              title: won ? L.t('done') : L.t('sameLevelRetry'),
              layout: GameOutcomeLayout.inline,
              announceLoss: lost && !owned,
              score: score,
              details: details,
              action: GameResultAction(key: const Key('next'), label: label,
                  icon: won ? Icons.arrow_forward : Icons.refresh, onTap: onNext),
              moreActions: [
                if (lost && repeat != null)
                  GameResultAction(key: const Key('repeat'), label: L.t('sudokuRepeatSame'), icon: Icons.replay, onTap: repeat),
              ],
            ));
    }
    final keys = SudokuKeys(
        n: n, onDigit: onDigit, onErase: onErase, paint: paint, onPaint: onPaint, label: label, icon: icon, zero: zero,
        feedback: feedback, left: left);
    final w = why, life = lifeNote, help = note;
    if (w == null && life == null && left == null) return keys;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (life != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: Text(life, key: const Key('life-spent-note'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
        ),
      // С помощниками место под строку занято всегда: иначе доска прыгала бы на каждом ходу.
      if (left != null && w == null) SizedBox(
        height: 24,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              help?.text ?? '',
              key: const Key('sudoku-help-note'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: help?.error == true ? Theme.of(context).colorScheme.error : null,
              ),
            ),
          ),
        ),
      ),
      if (w != null) Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
        child: Text(
          w,
          key: const Key('sudoku-why'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.error),
        ),
      ),
      keys,
    ]);
  }
}
