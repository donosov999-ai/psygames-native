/// КАРКАС ЗВУКОВ ИГР: тип игры решает, каким набором она звучит (задача shell-game-sounds-level-up-20270102-915).
///
/// Денис 02.01.2027: «надо единый каркас звуков делать, и там определять, для какого типа игры какой набор
/// подходит». Игра не выбирает файлы и не знает о наборах. Она сообщает событие ([GameCues]), а каркас по
/// адресу открытой игры берёт семейство. Надетый набор из магазина (`SoundPack`) главнее семейства.
///
/// 🔴 НОВАЯ ИГРА: впиши её имя в одну строку [_byGame]. Без этого краснеет `game_sound_family_test.dart`.
/// Файлы — assets/game_sfx_families/<семейство>/, их строит tools/gen-sound-families.py.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../games/world_loops/catalogue.dart';
import '../games/world_loops/mode.dart';
import 'answer_feedback.dart';
import 'app_haptics.dart';
import 'audio_host.dart';
import 'game_effect_audio.dart';
import 'shared_state.dart';

enum GameSoundFamily {
  /// Карты и карточки: шелест, мягкий шлепок о стол.
  cards,

  /// Фишки, кости, кубики, фигуры: сухой деревянный стук.
  blocks,

  /// Шарики, вода, еда: упругая капля.
  drops,

  /// Цифры и буквы: короткая клавиша.
  symbols,

  /// Линии, дороги, петли: щипок струны, который тянется за пальцем.
  lines,

  /// Реакция и забеги: самый короткий и яркий отклик.
  quick,

  /// Слух, чтение, отдых: тихо и без резкого начала, чтобы не мешать заданию.
  calm;

  String asset(GameSound sound) => 'game_sfx_families/$name/${sound.name}.wav';

  /// Семейство по адресу из `HybridApp.native`; `null` — это не игра или её забыли вписать.
  static GameSoundFamily? of(String route) {
    final name = route.split('?').first.split('/').last;
    if (name.endsWith('-runner') || name.endsWith('-3d')) return quick;
    final world = _worldInk[name];
    if (world != null) {
      return switch (world) {
        WorldInk.line || WorldInk.trail || WorldInk.knot || WorldInk.slashes || WorldInk.dashes => lines,
        WorldInk.numbers => symbols,
        WorldInk.regions || WorldInk.shade || WorldInk.stones => blocks,
      };
    }
    if (name == 'puzzles') {
      final query = Uri.tryParse(route)?.queryParameters ?? const {};
      return _familyOf[query['variant']] ?? _familyOf['puzzles:${query['mode'] ?? 'Unruly'}'];
    }
    return _familyOf[name];
  }

  static final _worldInk = {for (final m in worldModes) m.route.split('/').last: m.ink};
  static final _familyOf = {
    for (final MapEntry(key: family, value: names) in _byGame.entries)
      for (final n in names.split(RegExp(r'\s+')))
        if (n.isNotEmpty) n.replaceAll('_', ' '): family,
  };

  /// Имя — последняя часть адреса. У головоломок Тэтхэма — `puzzles:<режим>`, пробел пишется как `_`.
  static const _byGame = <GameSoundFamily, String>{
    cards: '''
      card-solitaire card-layout poker-divider picture-pairs faces-names set-game monster-traits hidden-character
      kids-sort semantic-sort iowa prl wcst memory-palace mnemonics word-pairs vocab-srs rmet find-differences
      goods-sort goods-sort-daily goods-sort-workshop animal-queue dice-poker
      card-order picture-order work-queues''',
    blocks: '''
      mahjong domino-hitori domino-square domino-construction pentomino block-puzzles falling-blocks hanoi
      submarines logical-fleet fish-ships knights-queens find-move chess-blind solitaire-chess scholars-mate
      traffic-jam nurikabe colored-mines mine-field strip-magnets tent-pairs square-gardens tower-minimax
      tower-product rolling-maze program-robot matchstick-math mobile-balance mental-rotation memory-matrix corsi
      spatial-span spatial-lab spatial-keypad-swap spatial-pyramid spatial-polyhedron-fly spatial-fewest-cuts
      spatial-ten-pieces spatial-polygon-corners spatial-triangle-cuts spatial-similar-cuts spatial-digit-reassembly
      spatial-hex-reassembly spatial-weather-vanes spatial-clock-sectors spatial-four-lamps flip-switch-panel
      pyramid-climbers pointing-crowd rectangle-count honeycomb-differences figure-differences jigsaw-latin
      magic-pieces open-pairs rain-clouds street-map darts roll-and-bank
      domino-loop domino-sums domino-abc domino-balance domino-equations magic-mines hex-mine-loop
      number-neighbors inland-map map-boundaries
      puzzles:Dominosa puzzles:Map puzzles:Mines puzzles:Mosaic puzzles:Pattern puzzles:Range puzzles:Light_Up
      puzzles:Tents puzzles:Magnets puzzles:Rectangles puzzles:Palisade puzzles:Pegs puzzles:Slide
      puzzles:Sokoban puzzles:Galaxies puzzles:Cube puzzles:Black_Box puzzles:Fifteen puzzles:Sixteen
      puzzles:Twiddle puzzles:Netslide puzzles:Flip puzzles:Undead
      spatial-beacons spatial-shape-masks spatial-turning-floor spatial-rollers spatial-overpaint
      spatial-moving-target spatial-shape-pairs spatial-picture-assembly spatial-square-counts spatial-pixel-stages
      spatial-part-transform spatial-building-order spatial-zone-search spatial-brick-transfer spatial-tile-language
      spatial-ring-supplies spatial-token-transitions spatial-separating-line''',
    drops: '''
      ball-sort nut-sort water-sort cake-sort pizza-sort cake-place tower-london cats counting-circles quick-count
      object-tracker bart spatial-five-rings spatial-pinball
      puzzles:Unruly puzzles:Flood puzzles:Same_Game puzzles:Guess puzzles:Inertia
      spatial-balloon-frame spatial-flower-copy''',
    symbols: '''
      sudoku sudoku-classic sudoku-linked sudoku-hex-flower sudoku-parity-polyomino sudoku-samurai sudoku-fractal
      sudoku-fractal-deep sudoku-creasing sudoku-alternating-stripes sudoku-flame-path sudoku-pinocchio sudoku-clone
      sudoku-anti-clone kakuro hex-kakuro letter-kakuro kakurasu cross-sums easy-sums number-location
      number-pyramid number-triplets number-slide number-chains magic-edge-sums square-differences
      exact-differences product-search products summon tomtom largest-number balanced-parity arithmetic-square
      long-division broken-calculator suguru-dice invisible-mathrax abc-second abc-diagonal abc-hexagon
      math-slider math-sprint number-bonds counter pattern ospan digit-span n-back sdmt schulte
      anagrams word-connections word-search common-letters letter-weights vowel-letter-pairs word-crossword
      word-labyrinth cloze lexical-decision phonemic-fluency proofreading
      puzzles:Singles puzzles:Keen puzzles:Solo puzzles:Towers puzzles:Unequal puzzles:Filling
      calendar-weekday language-rule meaning-sets''',
    lines: '''
      dots-connect one-line trail-making navigator navigator-stone-route navigator-column-maze navigator-dice-route
      navigator-hex-cycle navigator-hex-rally navigator-jump-sums linesweeper linesweeper-pair grid-ribbons
      arrow-clearance alphabet-link letter-walk kropki-loop-crossword cube-marked-route cube-face-route
      spatial-symmetric-line spatial-section-snake spatial-city-wall spatial-robot-loop spatial-cube-number-loop
      spatial-honeycomb-loops spatial-marked-hex-loop spatial-hidden-snake spatial-striped-snake
      spatial-unique-route spatial-counted-loop spatial-cuboid-snakes spatial-arrow-loop spatial-prime-snakes
      spatial-four-winds spatial-distances spatial-triangle-labels spatial-hex-arrows spatial-slide-pipe
      chess-diogen-111
      puzzles:Signpost puzzles:Loopy puzzles:Pearl puzzles:Slant puzzles:Bridges puzzles:Train_Tracks
      puzzles:Untangle puzzles:Net
      navigator-left-turns navigator-safe-tunnels navigator-arrow-boards navigator-shared-program
      navigator-timed-gates navigator-switching-forks navigator-rail-flow navigator-region-borders
      navigator-layer-crossing navigator-one-way-back navigator-pipe-budget navigator-reverse-route
      navigator-checkpoint-banks navigator-numbered-drawings navigator-complement-links
      spatial-stroke-arrangement spatial-tree-growth spatial-crossing-traces spatial-route-reading
      spatial-pyramid-paths spatial-key-paths spatial-logic-lamps''',
    quick: '''
      stroop stroop-emotional flanker simon go-no-go stop-signal choice-rt posner switching-task targets inhibition
      ant cpt visual-search kids-find number-run search-runner
      stroop-extended flanker-extended simon-extended switching-extended conflict-number-size
      conflict-nested-shapes conflict-opposite conflict-odd-digit''',
    calm: '''
      pause breathing eye-gym reading-span listening-span story-recall pseudoword-echo phoneme-pairs chinese-tones
      dictation rhythm-pitch
      listen-scene''',
  };
}

/// Открытая игра для звукового слоя. Оболочка ставит её вокруг каждой игры, в том числе гостя тропы:
/// пока гость открыт, звучит его семейство, а после возврата — снова хозяина.
class GameSoundScope extends StatefulWidget {
  const GameSoundScope({super.key, required this.state, required this.route, required this.child});

  final SharedState state;
  final String route;
  final Widget child;

  static final _open = <_GameSoundScopeState>[];

  /// Семейство игры на экране.
  static GameSoundFamily? get family => _open.isEmpty ? null : _open.last._family;

  /// Сыграть событие открытой игры. Вне игры — тишина.
  static void play(GameSound sound) {
    if (_open.isNotEmpty) _open.last._play(sound);
  }

  /// Палец ведёт линию через десяток клеток в секунду: отзывается не каждая, иначе выходит треск и жужжание.
  static bool takeMove() => _open.isEmpty || _open.last._takeMove();

  /// Победа на общем итоге: молчит, если игра только что сыграла её сама.
  static void victoryOnce() {
    final last = GameEffectAudio.lastVictory;
    if (last == null || GameEffectAudio.clock.elapsed - last > const Duration(seconds: 4)) play(GameSound.victory);
  }

  @override
  State<GameSoundScope> createState() => _GameSoundScopeState();
}

class _GameSoundScopeState extends State<GameSoundScope> {
  late GameSoundFamily? _family = GameSoundFamily.of(widget.route);
  late final _audio = GameEffectAudio(
    backend: AnswerFeedback.backendFactory(),
    enabled: () => appSoundOn(widget.state),
  );
  Duration? _lastMove;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    GameSoundScope._open.add(this);
  }

  @override
  void didUpdateWidget(GameSoundScope old) {
    super.didUpdateWidget(old);
    if (old.route != widget.route) _family = GameSoundFamily.of(widget.route);
  }

  bool _takeMove() {
    final now = GameEffectAudio.clock.elapsed, last = _lastMove;
    if (last != null && now - last < const Duration(milliseconds: 90)) return false;
    _lastMove = now;
    return true;
  }

  void _play(GameSound sound) => _audio.emit(sound, 'cue${++_seq}');

  @override
  void dispose() {
    GameSoundScope._open.remove(this);
    unawaited(_audio.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// События хода: вибрация и звук одним вызовом. Ставится вместо [AppHaptics] там, где игра сама не зовёт
/// [AnswerFeedback]; тот озвучивает ответ своим звуком, и вместе они звучали бы дважды.
class GameCues extends AppHaptics {
  GameCues(super.state);

  /// Ход принят.
  @override
  Future<void> hit() async {
    if (GameSoundScope.takeMove()) await feel(GameSound.landing);
  }

  /// Взял фишку или карту.
  Future<void> pick() => feel(GameSound.selection);

  /// Несёт или переливает: только звук, рука ждёт приземления.
  Future<void> move() => feel(GameSound.transfer);

  /// Собрал группу, ряд или стопку.
  Future<void> collect() => feel(GameSound.group);

  @override
  Future<void> feel(GameSound event) {
    GameSoundScope.play(event);
    return super.feel(event);
  }
}
