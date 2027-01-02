/// Экран «Косынки» — карточный пасьянс в разделе «Сортировка».
///
/// Ход — НАЖАТИЕМ, а не перетаскиванием: карта сама уходит в «дом», а если туда нельзя —
/// на первый подходящий столбец. Для 45+ это главное отличие от перетаскивания мелких
/// карт по телефону. Отмена — без ограничений, подсказка — три на партию.
///
/// Раздача уровня — из списка решаемых (`assets/card_solitaire/klondike_seeds.json`,
/// собирает `tools/gen_klondike_seeds.dart`): первая партия всегда выигрышна.
/// Уровни 1–30 открывают колоду по одной карте, дальше — по три.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/game_effect_audio.dart';
import '../../shell/game_sound_family.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_checkpoint.dart';
import 'klondike.dart';
import 'suit_glyph.dart';

/// Ступень, с которой колода открывается по три карты.
const klondikeDrawThreeFrom = 31;

/// Сиды решаемых раздач.
class KlondikeSeeds {
  const KlondikeSeeds(this.draw1, this.draw3);
  final List<int> draw1;
  final List<int> draw3;

  static KlondikeSeeds? _loaded;

  /// Список читается один раз за запуск; разобранный держится в памяти
  /// (и не зависит от кеша ассетов, который между пробами не завершается).
  static Future<KlondikeSeeds> load({AssetBundle? bundle}) async {
    if (bundle == null && _loaded != null) return _loaded!;
    final raw = await (bundle ?? rootBundle).loadString(
      'assets/card_solitaire/klondike_seeds.json',
      cache: false,
    );
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final seeds = KlondikeSeeds(
      List<int>.from(j['draw1'] as List),
      List<int>.from(j['draw3'] as List),
    );
    if (bundle == null) _loaded = seeds;
    return seeds;
  }

  /// Раздача ступени: (сид, по сколько открывать). Список кончился — по кругу.
  ({int seed, int draw}) forLevel(int level) {
    if (level < klondikeDrawThreeFrom) {
      return (seed: draw1[(level - 1) % draw1.length], draw: 1);
    }
    return (
      seed: draw3[(level - klondikeDrawThreeFrom) % draw3.length],
      draw: 3,
    );
  }
}

class CardSolitaireScreen extends StatefulWidget {
  const CardSolitaireScreen({super.key, required this.state, this.debugSeed});
  final SharedState state;

  /// Только для проб: своя раздача (по одной карте) вместо раздачи уровня.
  @visibleForTesting
  final int? debugSeed;

  @override
  State<CardSolitaireScreen> createState() => _CardSolitaireScreenState();
}

class _CardSolitaireScreenState extends State<CardSolitaireScreen> {
  late final LevelLadder _ladder;
  late final _feedback = AnswerFeedback(
    widget.state,
    adapter: const ContinuousAnswerFeedbackAdapter(),
  );
  KlondikeSeeds? _seeds;
  Klondike? _game;
  final List<Klondike> _history = [];

  /// Те же ходы записью [KMove.encode] — для продолжения шага тропы с места.
  final List<String> _moves = [];
  TrailCheckpoint? _trail;
  int _playedLevel = 1;
  int _hints = 0;
  int _undos = 0;
  KMove? _hint;
  bool? _countedWin;

  /// Последний ход нажатием: какая карта ушла, куда ещё могла и какая цель выбрана.
  /// Повторное нажатие на ту же карту переносит её к следующей цели.
  ({PlayingCard card, List<KMove> options, int index})? _lastTap;

  static const _hintsPerDeal = 3;

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: 'card_solitaire',
      store: SharedLevelStore(widget.state),
    );
    _trail = TrailCheckpoint.current(widget.state, host: 'sorting_hub_trail');
    _boot();
  }

  @override
  void dispose() {
    unawaited(_feedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    final seeds = await KlondikeSeeds.load();
    if (!mounted) return;
    setState(() {
      _seeds = seeds;
      _deal();
      _resume();
    });
  }

  /// Шаг тропы, прерванный на середине, продолжается с того же расклада: раздача
  /// уровня переигрывается по записанным ходам. Хоть один незаконный ход — запись
  /// чужая, остаётся чистая раздача.
  void _resume() {
    final saved = _trail?.read();
    if (saved == null ||
        saved['level'] != _playedLevel ||
        widget.debugSeed != null) {
      return;
    }
    final codes = saved['moves'];
    if (codes is! List) return;
    final g = _game!.copy();
    final history = <Klondike>[];
    for (final code in codes) {
      final m = code is String ? KMove.decode(code) : null;
      if (m == null || !g.isLegal(m)) return;
      history.add(g.copy());
      g.apply(m);
    }
    if (g.won) return;
    _game = g;
    _history.addAll(history);
    _moves.addAll(codes.cast<String>());
    _hints = saved['hints'] as int? ?? 0;
    _undos = saved['undos'] as int? ?? 0;
  }

  void _saveTrail() {
    final g = _game;
    if (_trail case final trail?
        when g != null && !g.won && widget.debugSeed == null) {
      unawaited(
        trail.save({
          'level': _playedLevel,
          'moves': List.of(_moves),
          'hints': _hints,
          'undos': _undos,
        }),
      );
    }
  }

  void _deal() {
    _playedLevel = _ladder.level;
    final d = _seeds!.forLevel(_playedLevel);
    final debug = widget.debugSeed;
    _game = debug != null
        ? Klondike.deal(debug)
        : Klondike.deal(d.seed, drawCount: d.draw);
    _history.clear();
    _moves.clear();
    _hints = 0;
    _undos = 0;
    _hint = null;
    _countedWin = null;
    _lastTap = null;
    _ladder.startIndependentAttempt();
  }

  void _restart() => setState(() {
    final g = _history.isEmpty ? _game : _history.first;
    _game = g!.copy();
    _history.clear();
    _moves.clear();
    _hint = null;
    _countedWin = null;
    _lastTap = null;
    _saveTrail();
  });

  void _do(KMove m) {
    final g = _game!;
    _history.add(g.copy());
    _moves.add(m.encode());
    g.apply(m);
    _hint = null;
    _lastTap = null;
    if (g.won) {
      unawaited(_finish());
    } else {
      _saveTrail();
    }
  }

  Future<void> _finish() async {
    final counted = await _ladder.win(errors: _hints);
    await _trail?.clear();
    if (mounted) setState(() => _countedWin = counted);
  }

  void _undo() {
    if (_history.isEmpty) return;
    setState(() {
      _game = _history.removeLast();
      _moves.removeLast();
      _undos++;
      _saveTrail();
      _hint = null;
      _lastTap = null;
    });
  }

  void _showHint() {
    if (_hints >= _hintsPerDeal) return;
    final h = hintKlondike(_game!);
    setState(() {
      _hint = h;
      if (h != null) _hints++;
    });
    _saveTrail();
  }

  /// Учебка от текущего расклада: подсказка делает до восьми ходов, на каждом
  /// шаге подсвечена карта и сказано, почему она идёт именно туда.
  Future<void> _openLesson() async {
    final from = _game;
    if (from == null || from.won) return;
    final plan = klondikeLesson(from);
    final steps = [
      for (final s in plan)
        LessonStep(text: _teach(s.before, s.move), payload: s),
      LessonStep(text: L.t('cardSolitaireTeachEnd')),
    ];
    LessonUsed.mark();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('cardSolitaire'),
          steps: steps,
          board: (context, side, shown) {
            final i = shown.clamp(0, steps.length - 1);
            final at = i < plan.length ? plan[i].before : _after(from, plan);
            return IgnorePointer(
              child: KlondikeBoard(
                game: at,
                height: side,
                hint: i < plan.length ? plan[i].move : null,
              ),
            );
          },
        ),
      ),
    );
  }

  static Klondike _after(
    Klondike from,
    List<({Klondike before, KMove move})> plan,
  ) {
    if (plan.isEmpty) return from;
    return plan.last.before.copy()..apply(plan.last.move);
  }

  static String _teach(Klondike g, KMove m) {
    if (m.isDraw) return L.t('cardSolitaireTeachDraw');
    final card = '${g.cardsOf(m.source!)!.first}';
    switch (m.target!) {
      case ToFoundation():
        return L.f('cardSolitaireTeachHome', {'c': card});
      case ToColumn(:final column):
        final top = g.columns[column].top;
        if (top == null) return L.f('cardSolitaireTeachKing', {'c': card});
        return L.f('cardSolitaireTeachColumn', {'c': card, 't': '$top'});
    }
  }

  /// Лучший ход для выбранного источника: сперва «дом», потом столбец с картами, потом пустой.
  void _tap(Source s) {
    final g = _game!;
    if (g.won) return;
    final card = g.cardsOf(s)?.first;
    final last = _lastTap;
    // Повторное нажатие на только что переложенную карту — к следующей цели.
    if (card != null &&
        last != null &&
        last.card == card &&
        last.options.length > 1 &&
        _history.isNotEmpty) {
      final next = (last.index + 1) % last.options.length;
      final home = _history.last.foundations.fold(0, (sum, n) => sum + n);
      setState(() {
        _game = _history.removeLast();
        _moves.removeLast();
        _do(last.options[next]);
        _lastTap = (card: card, options: last.options, index: next);
      });
      _moveCue(home);
      return;
    }
    final options = g.tapTargets(s);
    if (options.isEmpty || card == null) {
      unawaited(_feedback.show(false, true));
      return;
    }
    final home = _atHome;
    setState(() {
      _do(options.first);
      _lastTap = (card: card, options: options, index: 0);
    });
    _moveCue(home);
  }

  /// Карта ушла в «дом» — звук сбора, легла в столбец — звук карты.
  void _moveCue(int homeBefore) => unawaited(_feedback.show(true, true,
      move: _atHome > homeBefore ? GameSound.group : GameSound.landing));

  int get _atHome => _game!.foundations.fold(0, (sum, n) => sum + n);

  void _tapStock() {
    final g = _game!;
    if (g.won || !g.canDraw()) return;
    setState(() => _do(const KMove.draw()));
    unawaited(GameCues(widget.state).move());
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final won = g.won;
    return GameShell(
      title: L.t('cardSolitaire'),
      onLesson: won ? null : _openLesson,
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$_playedLevel',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('cardSolitaireHome'),
          value: '${g.foundations.fold<int>(0, (a, b) => a + b)}/52',
          // Каркас меряет плашку по образцу; «888» уже, чем «0/52», — значение обрезалось.
          widthSample: '52/52',
          icon: Icons.home_outlined,
        ),
      ],
      field: (context, h) => won && _countedWin != null
          ? SizedBox(height: h, child: _outcome())
          : KlondikeBoard(
              game: g,
              height: h,
              hint: _hint,
              onStock: _tapStock,
              onSource: _tap,
            ),
      auxRow: won
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  key: const Key('klondike-undo'),
                  icon: Icons.undo_rounded,
                  label: L.t('btn_undo'),
                  onPressed: _history.isEmpty ? null : _undo,
                ),
                AuxAction(
                  key: const Key('klondike-hint'),
                  icon: Icons.lightbulb_outline,
                  label: L.t('btn_hint'),
                  tint: SolitairePalette.hint,
                  count: _hintsPerDeal - _hints,
                  onPressed: _hints < _hintsPerDeal ? _showHint : null,
                ),
              ],
            ),
      pauseActions: [
        if (!won)
          PauseAction(
            label: L.t('restart'),
            icon: Icons.refresh,
            onPressed: _restart,
          ),
      ],
    );
  }

  Widget _outcome() => LevelResult.adapt(
    LevelOutcomeAdapter(
      passed: true,
      playedLevel: _playedLevel,
      advanceLadder: _ladder,
      score: '${L.t('btn_hint')}: $_hints · ${L.t('btn_undo')}: $_undos',
      playNext: () => setState(_deal),
      nextKey: const ValueKey('klondike-next'),
    ),
  );
}

/// Поле: колода, сброс, четыре «дома», семь столбцов. Без состояния.
class KlondikeBoard extends StatelessWidget {
  const KlondikeBoard({
    super.key,
    required this.game,
    required this.height,
    this.hint,
    this.onStock,
    this.onSource,
  });

  final Klondike game;
  final double height;
  final KMove? hint;
  final VoidCallback? onStock;
  final void Function(Source source)? onSource;

  bool _hinted(Source s) => hint != null && !hint!.isDraw && hint!.source == s;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 5.0;
        final w = ((box.maxWidth - gap * 8) / 7).clamp(30.0, 92.0);
        // Кадры 19.12: при 1,42 и веере 28 % карты занимали треть поля, ниже — пусто.
        final ch = w * 1.5;
        final topH = ch;
        final colTop = topH + 12;
        final avail = height - colTop - 8;
        double x(int i) =>
            gap + i * (w + gap) + (box.maxWidth - (gap * 8 + w * 7)) / 2;

        // Сжатие веера: закрытые 14 % высоты карты, открытые 40 % (видны значение и масть
        // крупно — для 45+), но не выше поля.
        final fanned = <({double down, double up})>[];
        for (final c in game.columns) {
          var down = ch * 0.14, up = ch * 0.40;
          final open = c.cards.length - c.hidden;
          final need = c.hidden * down + (open > 0 ? (open - 1) * up : 0) + ch;
          if (need > avail && c.cards.length > 1) {
            final k = (avail - ch) / (need - ch);
            down *= k;
            up *= k;
          }
          fanned.add((down: down, up: up));
        }
        var contentBottom = colTop + ch;
        for (var i = 0; i < game.columns.length; i++) {
          final column = game.columns[i];
          final fan = fanned[i];
          final open = column.cards.length - column.hidden;
          final bottom =
              colTop +
              column.hidden * fan.down +
              (open > 0 ? open - 1 : 0) * fan.up +
              ch;
          if (bottom > contentBottom) contentBottom = bottom;
        }
        final offsetY = height > contentBottom
            ? (height - contentBottom) / 2
            : 0.0;

        final children = <Widget>[];
        // Колода.
        final hintDraw = hint?.isDraw ?? false;
        children.add(
          Positioned(
            left: x(0),
            top: 0,
            child: GestureDetector(
              key: const Key('klondike-stock'),
              onTap: onStock,
              child: game.stock.isEmpty
                  ? _Slot(
                      width: w,
                      height: ch,
                      icon: game.waste.isEmpty ? null : Icons.refresh_rounded,
                      glow: hintDraw,
                    )
                  : CardFace.back(width: w, height: ch, glow: hintDraw),
            ),
          ),
        );
        // Сброс: при «по три» видны верхние три.
        final shown = game.waste.length < 3
            ? game.waste
            : game.waste.sublist(game.waste.length - 3);
        final visible = game.drawCount == 3
            ? shown
            : (game.waste.isEmpty ? const <PlayingCard>[] : [game.waste.last]);
        for (var i = 0; i < visible.length; i++) {
          final isTop = i == visible.length - 1;
          children.add(
            Positioned(
              left: x(1) + i * w * 0.22,
              top: 0,
              child: GestureDetector(
                key: isTop ? const Key('klondike-waste') : null,
                onTap: isTop ? () => onSource?.call(const FromWaste()) : null,
                child: CardFace(
                  card: visible[i],
                  width: w,
                  height: ch,
                  glow: isTop && _hinted(const FromWaste()),
                ),
              ),
            ),
          );
        }
        // Дома.
        for (final s in Suit.values) {
          final top = game.foundationTop(s);
          children.add(
            Positioned(
              left: x(3 + s.index),
              top: 0,
              child: GestureDetector(
                key: Key('klondike-home-${s.name}'),
                onTap: top == null
                    ? null
                    : () => onSource?.call(FromFoundation(s)),
                child: top == null
                    ? _Slot(width: w, height: ch, suit: s)
                    : CardFace(card: top, width: w, height: ch),
              ),
            ),
          );
        }
        // Столбцы.
        for (var c = 0; c < 7; c++) {
          final col = game.columns[c];
          final f = fanned[c];
          if (col.isEmpty) {
            children.add(
              Positioned(
                left: x(c),
                top: colTop,
                child: _Slot(width: w, height: ch, label: 'K'),
              ),
            );
          }
          var y = colTop;
          for (var i = 0; i < col.cards.length; i++) {
            final open = i >= col.hidden;
            final src = FromColumn(c, i);
            children.add(
              Positioned(
                left: x(c),
                top: y,
                child: GestureDetector(
                  key: Key('klondike-card-$c-$i'),
                  onTap: open ? () => onSource?.call(src) : null,
                  child: open
                      ? CardFace(
                          card: col.cards[i],
                          width: w,
                          height: ch,
                          glow: _hinted(src),
                        )
                      : CardFace.back(width: w, height: ch),
                ),
              ),
            );
            y += open ? f.up : f.down;
          }
        }
        return SizedBox(
          height: height,
          width: box.maxWidth,
          child: Transform.translate(
            offset: Offset(0, offsetY),
            child: Stack(children: children),
          ),
        );
      },
    );
  }
}

/// Карта. Своё оформление: крупное достоинство и масть в углу и масть в центре —
/// читается и на маленьком экране, и без очков.
class CardFace extends StatelessWidget {
  const CardFace({
    super.key,
    required PlayingCard this.card,
    required this.width,
    required this.height,
    this.glow = false,
  });
  const CardFace.back({
    super.key,
    required this.width,
    required this.height,
    this.glow = false,
  }) : card = null;

  final PlayingCard? card;
  final double width;
  final double height;
  final bool glow;

  static const red = SolitairePalette.red;
  static const black = SolitairePalette.black;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(width * 0.12);
    final border = Border.all(
      color: glow ? SolitairePalette.glow : SolitairePalette.shadow,
      width: glow ? 3 : 1,
    );
    final c = card;
    if (c == null) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: r,
          border: border,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: SolitairePalette.back,
          ),
        ),
        child: Center(
          child: Container(
            width: width * 0.62,
            height: height * 0.72,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(width * 0.08),
              border: Border.all(color: SolitairePalette.backEdge),
            ),
          ),
        ),
      );
    }
    final color = c.red ? red : black;
    return Semantics(
      label: '${c.rankLabel} ${c.suit.glyph}',
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: SolitairePalette.face,
          borderRadius: r,
          border: border,
        ),
        child: Stack(
          children: [
            Positioned(
              left: width * 0.08,
              top: height * 0.02,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    c.rankLabel,
                    style: TextStyle(
                      fontSize: width * 0.38,
                      fontWeight: FontWeight.w800,
                      color: color,
                      height: 1.1,
                    ),
                  ),
                  SizedBox(width: width * 0.03),
                  SuitGlyph(suit: c.suit, size: width * 0.25, color: color),
                ],
              ),
            ),
            Positioned.fill(
              top: height * 0.34,
              child: Center(
                child: SuitGlyph(
                  suit: c.suit,
                  size: width * 0.56,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Пустое место: колода (значок «по кругу»), дом масти (бледная масть), пустой столбец («K»).
class _Slot extends StatelessWidget {
  const _Slot({
    required this.width,
    required this.height,
    this.suit,
    this.icon,
    this.label,
    this.glow = false,
  });
  final double width;
  final double height;
  final Suit? suit;
  final IconData? icon;
  final String? label;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = scheme.onSurface.withValues(alpha: 0.35);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.12),
        border: Border.all(
          color: glow ? SolitairePalette.glow : fg,
          width: glow ? 3 : 1.2,
        ),
      ),
      child: Center(
        child: suit != null
            ? SuitGlyph(suit: suit!, size: width * 0.5, color: fg)
            : icon != null
            ? Icon(icon, color: fg, size: width * 0.5)
            : Text(
                label ?? '',
                style: TextStyle(
                  fontSize: width * 0.4,
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}
