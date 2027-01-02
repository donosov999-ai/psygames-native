/// КАРТА УРОВНЕЙ — ВЕРНУТЬСЯ НА ПРОЙДЕННЫЙ (перенос смысла `LevelProgressMap` веба).
///
/// 🔴 С 11.11.2026 — ОБЩИЙ КОМПОНЕНТ КАРКАСА (задача 8e90ac74): в вебе тропинка стояла у 76 игр, в нативе
/// осталась у трёх «Судоку». Теперь её открывает пауза любой игры с лестницей ([GameShell], пункт
/// «Карта уровней» в «Уровни · Сложность»), звёзды пишет [LevelLadder.win]. Родилась здесь, в «Судоку»:
///
/// 🔴 ПОВОД — сверка «веб против натива» 138f7818, строки 101 («Судоку»), 199 («Самурай»),
/// 303 («Фрактал»), все «высокая»; задача b5df5096 п.4. В нативе уровень только рос сам
/// (`LevelLadder.win`), вернуться на лёгкий, переиграть пройденный, увидеть путь — было нельзя,
/// хотя `LevelLadder.pick` в каркасе есть. Денис: «тропинки прохождения уровней как это в
/// играх делают (там можно вернуться к боссу или какой-то интересной части)».
///
/// Лента узлов 1…последний: пройденные (≤ лучшего) нажимаются, текущий выделен, дальше —
/// закрыто; звёзды — общая запись с вебом (`psygames_<игра>_stars_<профиль>`, `levelStars.ts`):
/// победа пишет лучшее, карта читает. Нажатие отдаёт номер уровня; что с ним делать (`pick` +
/// раздача, вопрос «Заново?» при живой партии) — решает экран. Потолок (`best`) выбор не
/// трогает — как у веба.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'app_look.dart';
import 'aurora_glass.dart';
import 'aux_action.dart';
import 'game_shell.dart';
import 'game_clock.dart';
import 'game_preset.dart';
import 'level_access.dart';
import 'level_ladder.dart' show LevelLadder, LevelSector;
import 'level_result.dart' show LevelResult;
import 'chrome_art.dart';
import 'design_template.dart';
import 'game_colors.dart';
import 'game_pet.dart' show PetHost;
import 'pet_cat.dart';
import 'l10n.dart';
import 'reward_effects.dart' show reducedRewardMotion;
import 'shared_state.dart';
import 'victory_style.dart';

final _shownUnlocks = Expando<({int from, int to, int stars})>();
final _presentingUnlock = Expando<bool>();

/// Celebrate on the field, show the result, then animate the unlocked path.
abstract final class VictoryTrailTiming {
  static const celebration = Duration(milliseconds: 360);
  static const result = Duration(milliseconds: 1650);
  static const departure = Duration(milliseconds: 700);
  static const walk = Duration(milliseconds: 1150);
  static const destination = Duration(milliseconds: 1400);
}

/// One animation and lifecycle path for every confirmed step, including
/// finite ladders whose progress is stored outside LevelLadder.
Future<bool> presentLevelJourney(
  BuildContext context, {
  required ({int from, int to, int stars}) unlock,
  required int best,
  required int last,
  required Map<int, int> stars,
  bool open = false,
  List<LevelSector>? sectors,
}) async {
  final origin = ModalRoute.of(context);
  if (origin?.isCurrent == false) return false;
  final release = holdGame();
  try {
    final destination = await showLevelMap(
      context,
      current: unlock.to,
      best: best,
      last: last,
      open: open,
      stars: {
        ...stars,
        if ((stars[unlock.from] ?? 0) < unlock.stars) unlock.from: unlock.stars,
      },
      sectors: sectors,
      advanceFrom: unlock.from,
    );
    return context.mounted && origin?.isCurrent != false &&
        destination == unlock.to;
  } finally {
    release();
  }
}

/// Present the confirmed unlock once. Returns false if the player backed out
/// or the origin went away. A later explicit Continue may start without
/// repeating the animation. The shared result controller owns this handoff.
Future<bool> presentLevelAdvance(BuildContext context, LevelLadder ladder) async {
  if (!LevelResult.effects || GamePreset.isWarmup || GamePreset.isTransit) {
    return true;
  }
  final unlock = ladder.lastUnlock;
  if (_presentingUnlock[ladder] ?? false) return false;
  if (unlock == null || _shownUnlocks[ladder] == unlock) return true;
  final route = ModalRoute.of(context);
  if (route?.isCurrent == false) return false;
  final stars = await ladder.stars();
  if (!context.mounted || route?.isCurrent == false ||
      ladder.lastUnlock != unlock) {
    return false;
  }
  if (_shownUnlocks[ladder] == unlock) return false;
  _shownUnlocks[ladder] = unlock;
  _presentingUnlock[ladder] = true;
  final window = LevelAccess.window(
    best: ladder.best, maxLevel: ladder.maxLevel, lastLevel: ladder.lastLevel,
  );
  try {
    final arrived = await presentLevelJourney(
      context,
      unlock: unlock,
      best: math.max(ladder.best, unlock.to),
      last: window.last,
      open: window.open,
      stars: stars,
      sectors: ladder.sectors,
    );
    return context.mounted &&
        (route?.isCurrent ?? true) &&
        arrived &&
        ladder.lastUnlock == unlock;
  } finally {
    _presentingUnlock[ladder] = null;
  }
}

/// Compact victory summary. Opening it leads to the same full replay map as
/// the game header, not a second copy of the path or a mandatory extra screen.
class VictoryLevelTrail extends StatelessWidget {
  const VictoryLevelTrail({
    super.key,
    required this.played,
    required this.current,
    required this.openMap,
  });

  final int played;
  final int current;
  final VoidCallback openMap;

  @override
  Widget build(BuildContext context) {
    final roles = GameColors.of(context);
    return OutlinedButton(
      key: const Key('level-result-open-map'),
      onPressed: openMap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(Icons.map_outlined, size: 20),
            Text(L.t('levelMap')),
            Text('$played', style: TextStyle(color: roles.reward)),
            if (current != played) ...[
              const Icon(Icons.chevron_right_rounded, size: 19),
              Text('$current', key: const Key('level-result-map-current')),
            ],
          ],
        ),
      ),
    );
  }
}

/// Draw the award without relying on the active font's Unicode star glyphs.
class LevelAwardStars extends StatelessWidget {
  const LevelAwardStars({
    super.key,
    required this.earned,
    required this.color,
    this.size = 34,
    this.spacing = 5,
    this.showUnfilled = true,
  });

  final int earned;
  final Color color;
  final double size, spacing;
  final bool showUnfilled;

  @override
  Widget build(BuildContext context) {
    final count = earned.clamp(0, 3);
    final length = showUnfilled ? 3 : count;
    return Semantics(
      label: L.f('pairsKidsStars', {'n': '$count'}),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: spacing,
        children: [
          for (var i = 0; i < length; i++)
            Icon(i < count ? Icons.star_rounded : Icons.star_outline_rounded,
              color: color, size: size),
        ],
      ),
    );
  }
}

String _starsKey(SharedState state, String gameId) =>
    '${SharedState.prefix}${gameId}_stars_${SharedState.progressProfile(state.activeProfile)}';

/// Звёзды по уровням (общая запись с вебом, `levelStars.ts`); пусто — побед со звёздами не было.
Map<int, int> levelStarsOf(SharedState state, String gameId) => decodeLevelStars(state.get(_starsKey(state, gameId)));

/// Записать звёзды пройденного уровня — как `saveLevelStars` веба: держится лучший результат.
/// Победы пишет [LevelLadder.win] сам; эта функция — для проб и переноса.
Future<void> saveLevelStars(SharedState state, String gameId, int level, int stars) async {
  final map = Map<int, int>.of(levelStarsOf(state, gameId));
  if ((map[level] ?? 0) >= stars) return;
  map[level] = stars;
  await state.set(_starsKey(state, gameId), encodeLevelStars(map));
}

/// Ключи общих названий — литералами: встраиватель переводов (`embed-l10n.mjs`) берёт только видимые ключи.
const _sectorKeys = [
  'levelSector1', 'levelSector2', 'levelSector3', 'levelSector4', 'levelSector5', //
  'levelSector6', 'levelSector7', 'levelSector8', 'levelSector9', 'levelSector10',
];

/// Секторы по умолчанию: по 10 уровней, общие игровые названия (10 имён, дальше — по кругу с «II», «III»).
List<LevelSector> defaultLevelSectors(int last, {int size = 10}) {
  const roman = ['', ' II', ' III', ' IV', ' V', ' VI', ' VII', ' VIII', ' IX', ' X'];
  return [
    for (var i = 0, from = 1; from <= last; i++, from += size)
      LevelSector(
        from: from,
        to: math.min(last, from + size - 1),
        name: '${L.t(_sectorKeys[i % 10])}${roman[math.min(i ~/ 10, roman.length - 1)]}',
      ),
  ];
}

/// Открыть карту; вернёт выбранный уровень или null при закрытии. В переходе
/// [advanceFrom] возвращает новый уровень только после завершения показа.
///
/// 🔴 ВИД — «ТРОПИНКА» КАК В ИГРАХ-САГАХ, В ЦВЕТАХ И МАТЕРИАЛЕ ТЕМЫ (Денис 11.11.2026: «надо к такой
/// ближе, только в нашем цвете и стиле под тему»). Экран целиком: извилистая дорога снизу вверх,
/// круглые узлы, над пройденными дуга из трёх звёзд, на текущем — маркер игрока. «Аврора» — её фон,
/// камни-кнопки, золото паузы и стеклянная шапка; Classic — цвета своей темы. Одно место на все игры.
Future<int?> showLevelMap(
  BuildContext context, {
  required int current,
  required int best,
  required int last,
  Map<int, int> stars = const {},
  bool open = false,
  List<LevelSector>? sectors,
  int? advanceFrom,
}) {
  final top = last < best ? best : last;
  final still = advanceFrom != null && reducedRewardMotion(context);
  Widget map() => _LevelMap(
      current: current,
      best: best,
      last: last,
      stars: stars,
      open: open,
      advanceFrom: advanceFrom,
      still: still,
      sectors: [for (final s in sectors ?? defaultLevelSectors(top)) if (s.from <= top) s],
    );
  // On a transition map only arrival returns the target; Back returns null.
  return Navigator.of(context).push<int>(still
      ? PageRouteBuilder<int>(
          fullscreenDialog: true,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => map(),
        )
      : MaterialPageRoute<int>(
          fullscreenDialog: true,
          builder: (_) => map(),
        ));
}

class _LevelMap extends StatefulWidget {
  const _LevelMap({required this.current, required this.best, required this.last, required this.stars, this.open = false, this.sectors = const [], this.advanceFrom, required this.still});

  final int current, best, last;
  final Map<int, int> stars;
  final List<LevelSector> sectors;
  final int? advanceFrom;
  final bool still;

  /// Лестница без потолка: заголовок «Уровень N» без «из …», впереди — несколько закрытых узлов.
  final bool open;

  @override
  State<_LevelMap> createState() => _LevelMapState();
}

/// Краски карты: «Аврора» — палитра стекла и золота; Classic — схема темы.
class _MapColors {
  _MapColors(BuildContext context)
      : aurora = ChromeArt.aurora(context),
        dark = Theme.of(context).brightness == Brightness.dark,
        scheme = Theme.of(context).colorScheme,
        reward = GameColors.of(context).reward;
  final bool aurora, dark;
  final ColorScheme scheme;
  final Color reward;
  ChromePalette get p => ChromePalette.of(dark);

  Color get text => aurora ? p.text : scheme.onSurface;
  Color get textSoft => aurora ? p.textSecondary : scheme.onSurfaceVariant;
  Color get road => aurora ? (dark ? p.glass : p.ringFill) : scheme.surfaceContainerHigh;
  Color get roadEdge => aurora ? p.gold : scheme.outline;
  Color get dash => aurora ? p.goldSoft : scheme.primary;
  Color get star => aurora ? ChromePilot.jewelStar : reward;
  Color get starOff => textSoft.withValues(alpha: .35);

  BoxDecoration passed() => aurora
      ? AuroraGlass.ring(dark)
      : BoxDecoration(shape: BoxShape.circle, color: scheme.primaryContainer, border: Border.all(color: scheme.primary, width: 2));
  BoxDecoration currentNode() => aurora
      ? AuroraGlass.pause(dark)
      : BoxDecoration(shape: BoxShape.circle, color: scheme.primary, boxShadow: [BoxShadow(color: scheme.primary.withValues(alpha: .5), blurRadius: 14)]);
  BoxDecoration locked() => BoxDecoration(
        shape: BoxShape.circle,
        color: road.withValues(alpha: .75),
        border: Border.all(color: roadEdge.withValues(alpha: .35), width: 1.4),
      );
  Color get onPassed => aurora ? p.text : scheme.onPrimaryContainer;
  Color get onCurrent => aurora ? p.onPrimary : scheme.onPrimary;
}

class _LevelMapState extends State<_LevelMap>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const _step = 110.0, _bottomPad = 150.0, _topPad = 150.0, _node = 58.0, _currentNode = 72.0, _gap = 76.0;
  final _scroll = ScrollController();
  AnimationController? _walk;
  bool _placed = false;
  bool _positioned = false;
  bool _travel = false;
  bool _arrived = false;
  bool _foreground = true;
  bool _routeCurrent = false;
  bool _finishing = false;
  Timer? _advanceTimer;
  int get _current => _arrived || widget.still
      ? widget.current
      : (widget.advanceFrom ?? widget.current);

  LevelSector? get _arrivalSector {
    if (widget.advanceFrom != widget.current - 1) return null;
    for (final s in widget.sectors) {
      if (s.from == widget.current && s.landmark != null) return s;
    }
    return null;
  }

  double _scrollTo(int level, double viewport) {
    // Keep the destination and the greeting in view together on short phones.
    final reveal = _arrivalSector?.from == level ? 44.0 : 0.0;
    return (_height - _yOf(level) - viewport / 2 - reveal)
        .clamp(0.0, _scroll.position.maxScrollExtent);
  }

  bool get _canRunJourney =>
      mounted && _positioned && _foreground && _routeCurrent && !_finishing;

  void _syncJourney() {
    if (widget.advanceFrom == null) return;
    if (!_canRunJourney) {
      _advanceTimer?.cancel();
      _advanceTimer = null;
      _walk?.stop(canceled: false);
      return;
    }
    if (widget.still || _arrived) {
      // Waits are restarted if covered: the player always gets a readable
      // beat at the destination, even after a long interruption.
      _wait(VictoryTrailTiming.destination, _finishAdvance);
    } else if (_travel) {
      final walk = _walk!;
      if (!walk.isAnimating) walk.forward();
    } else {
      _wait(VictoryTrailTiming.departure, () {
        _travel = true;
        _walk!.forward();
      });
    }
  }

  void _wait(Duration delay, VoidCallback run) {
    _advanceTimer ??= Timer(delay, () {
      _advanceTimer = null;
      if (_canRunJourney) run();
    });
  }

  void _followWalk() {
    if (!_canRunJourney || !_scroll.hasClients) return;
    final position = _scroll.position;
    final viewport = position.viewportDimension;
    final from = _scrollTo(widget.advanceFrom!, viewport);
    final to = _scrollTo(widget.current, viewport);
    final progress = Curves.easeInOutCubic.transform(_walk!.value);
    final target = from + (to - from) * progress;
    if ((position.pixels - target).abs() > .001) position.jumpTo(target);
  }

  void _walkStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted || _arrived) return;
    setState(() => _arrived = true);
    _syncJourney();
  }

  void _finishAdvance() {
    if (!_canRunJourney || ModalRoute.isCurrentOf(context) != true) return;
    _finishing = true;
    Navigator.of(context).pop(widget.current);
  }

  @override
  void initState() {
    super.initState();
    if (widget.advanceFrom == null) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    if (!widget.still) {
      _walk = AnimationController(
        vsync: this,
        duration: VictoryTrailTiming.walk,
        animationBehavior: AnimationBehavior.preserve,
      )..addListener(_followWalk)
       ..addStatusListener(_walkStatus);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.advanceFrom == null) return;
    _routeCurrent = ModalRoute.isCurrentOf(context) == true;
    _syncJourney();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncJourney();
  }

  int get _last => widget.last < widget.best ? widget.best : widget.last;
  /// Начала секторов после первого: перед каждым — зазор под плашку с названием.
  late final Set<int> _starts = {for (final s in widget.sectors) if (s.from > 1) s.from};
  double get _height => _bottomPad + (_last - 1) * _step + _gapsUpTo(_last) + _topPad;
  double _gapsUpTo(int n) => _starts.where((s) => s <= n).length * _gap;
  double _yOf(int n) => _height - _bottomPad - (n - 1) * _step - _gapsUpTo(n);

  /// Центр узла n (1…последний) в координатах полотна: снизу вверх, ЗМЕЙКОЙ — дорога ходит от края
  /// к краю (Денис 11.11: «более извилистую… змейкой»): четверть оборота синуса на узел, размах —
  /// почти вся ширина за вычетом узла и звёзд.
  Offset _at(int n, double width) {
    final amp = math.max(0.0, math.min(width / 2 - 70, 170.0));
    return Offset(width / 2 + amp * math.sin((n - 1) * math.pi / 2.6), _yOf(n));
  }

  void _toCurrent() {
    if (!_scroll.hasClients) return;
    final viewport = _scroll.position.viewportDimension;
    final target = _height - _yOf(widget.current) - viewport / 2;
    _scroll.animateTo(target.clamp(0.0, _scroll.position.maxScrollExtent),
        duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    if (widget.advanceFrom != null) WidgetsBinding.instance.removeObserver(this);
    _advanceTimer?.cancel();
    _walk?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Лента встаёт на текущем уровне, как у веба: текущий узел — посередине экрана.
  void _placeOnCurrent(double viewport) {
    if (_placed) return;
    _placed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.jumpTo(_scrollTo(_current, viewport));
      _positioned = true;
      _syncJourney();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = _MapColors(context);
    final from = widget.advanceFrom;
    final travelling = from != null;
    final theme = AppLook.mapTheme.value;
    final levelValue = travelling || widget.open ? '$_current' : '${widget.current}/$_last';
    // 🔴 ШАПКА И НИЖНИЙ РЯД — ОБЩИЕ, КАРКАСА (канон APP_CHROME_DESIGN_STANDARD_REF.md §1, §3): карта — экран
    // на [GameShell], как любая игра. Своей шапки и своего тулбара у карты нет (ошибка 11.11, Денис:
    // «верхний ты тоже изменил… правило дизайна читал?»). Кнопки карты — в общий тулбар через [AuxBar].
    return GameShell(
      title: L.t('levelMap'),
      hud: [HudItem(label: L.t('level'), value: levelValue, icon: Icons.trending_up)],
      levelMap: false,
      intermission: travelling,
      auroraTransparentField: true,
      fieldBackground: theme == null ? null : _themeBackdrop(theme, c),
      auxRow: travelling ? null : AuxBar(children: [
        AuxAction(key: const Key('level-map-current'), icon: Icons.my_location_rounded, label: L.t('level'), onPressed: _toCurrent),
        AuxAction(key: const Key('level-map-play'), icon: Icons.play_arrow_rounded, label: L.t('start'), onPressed: () => Navigator.of(context).pop()),
      ]),
      field: (context, _) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
          // На картинке из магазина подпись терялась (замер 02.01.2027: контраст от 2,4), поэтому под ней плашка.
          child: DecoratedBox(
            key: const Key('level-map-hint'),
            decoration: theme == null
                ? const BoxDecoration()
                : BoxDecoration(color: _veil(c).withValues(alpha: .86), borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: theme == null ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Text(
                travelling ? '${L.t('sdkNextLevel')} · $from → ${widget.current}' : L.t('tapNodeToReplay'),
                key: travelling ? const Key('level-advance-trail') : null,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: c.textSoft),
              ),
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            _placeOnCurrent(box.maxHeight);
            final w = box.maxWidth;
            final arrival = (_arrived || widget.still) ? _arrivalSector : null;
            return SingleChildScrollView(
              key: const Key('level-map'),
              controller: _scroll,
              physics: travelling ? const NeverScrollableScrollPhysics() : null,
              reverse: true,
              child: SizedBox(
                width: w,
                height: _height,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _Road([for (var n = 1; n <= _last; n++) _at(n, w)], travelling ? _current : widget.best, c)),
                  ),
                  for (final s in widget.sectors)
                    if (s.landmark != null) _towerAt(s, w),
                  for (final s in widget.sectors) _sectorAt(s, w, c),
                  if (arrival != null) _greetingAt(arrival, w, c),
                  for (var n = 1; n <= _last; n++) _nodeAt(n, _at(n, w), c),
                  _synapse(w, c, VictoryStyle.of(context)),
                ]),
              ),
            );
          }),
        ),
      ]),
    );
  }

  Color _veil(_MapColors c) => (c.aurora ? auroraToken('background', dark: c.dark) : null) ?? c.scheme.surface;

  /// Тема из магазина — картинка за картой под дымкой цвета фона, чтобы узлы и подписи читались.
  Decoration _themeBackdrop(String theme, _MapColors c) => BoxDecoration(
        color: _veil(c),
        image: DecorationImage(
          image: AssetImage('assets/map-themes/$theme.webp'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(_veil(c).withValues(alpha: c.dark ? .6 : .45), BlendMode.srcOver),
          onError: (_, _) {}, // неизвестная тема — ровный фон, а не ошибка на экране
        ),
      );

  Widget _synapse(double width, _MapColors c, VictoryStyle style) {
    const size = 72.0;
    final from = widget.advanceFrom ?? widget.current;
    final to = widget.current;
    double beside(Offset node) => node.dx < width / 2 ? 63 : -63;
    Widget at(Offset point, Widget child) => Positioned(
      left: (point.dx - size / 2).clamp(0.0, math.max(0, width - size)),
      top: point.dy - size / 2 - 8,
      width: size,
      height: size,
      child: IgnorePointer(child: child),
    );
    final (a, b) = (_at(from, width), _at(to, width));
    if (widget.still || widget.advanceFrom == null) {
      return at(b.translate(beside(b), 0), _TrailSynapse(color: c.star));
    }
    final (p, q) = _roadControls(
      _at(math.max(from - 1, 1), width), a, b,
      _at(math.min(to + 1, _last), width),
    );
    return AnimatedBuilder(
      animation: _walk!,
      builder: (_, _) {
        final time = _walk!.value;
        final t = Curves.easeInOutCubic.transform(time);
        // De Casteljau sampling of the same cubic the map paints underneath.
        final ab = Offset.lerp(a, p, t)!;
        final bc = Offset.lerp(p, q, t)!;
        final cd = Offset.lerp(q, b, t)!;
        final point = Offset.lerp(
          Offset.lerp(ab, bc, t), Offset.lerp(bc, cd, t), t,
        )!;
        // Stand beside each node so the number and its earned stars stay
        // unobstructed, then walk onto the road in between.
        final endOffset = math.cos(math.pi * t);
        final side = (beside(a) * (1 - t) + beside(b) * t) * endOffset * endOffset;
        return at(point.translate(side, -style.synapseLift(time)), _TrailSynapse(
          color: c.star,
          frame: time > 0 && time < 1 ? (time * 12).floor() % 6 : null,
          facesLeft: b.dx < a.dx,
          preloadWalk: true,
        ));
      },
    );
  }

  double _sectorY(LevelSector s) =>
      _yOf(s.from) + _step / 2 + (s.from > 1 ? _gap / 2 : 18);

  Widget _towerAt(LevelSector s, double w) {
    final side = _at(s.from, w).dx <= w / 2;
    final extent = math.min(100.0, w * .27);
    return Positioned(
      left: side ? null : 24,
      right: side ? 24 : null,
      bottom: _height - _sectorY(s) + 22,
      width: extent,
      height: extent * 1.2,
      child: IgnorePointer(
        child: Image.asset(
          s.landmark!.towerAsset,
          key: Key('level-sector-landmark-${s.from}'),
          excludeFromSemantics: true,
        ),
      ),
    );
  }

  Widget _greetingAt(LevelSector s, double w, _MapColors c) {
    final landmark = s.landmark!;
    // The card sits on the unused opposite side of the preceding approach.
    final besideLeft = _at(s.from - 1, w).dx >= w / 2 - 1;
    final title = L.t('levelMapSectorCleared');
    final subtitle = L.f('levelMapSectorNext', {'name': landmark.destination});
    return Positioned(
      left: besideLeft ? 12 : null,
      right: besideLeft ? null : 12,
      top: _sectorY(s) + 26,
      width: math.min(140.0, math.max(80.0, w / 2 - 48)),
      child: IgnorePointer(
        child: Semantics(
          key: Key('level-sector-greeting-${s.from}'),
          liveRegion: true,
          label: '$title. $subtitle',
          excludeSemantics: true,
          child: Column(children: [
            Image.asset(landmark.guideAsset, height: 66, fit: BoxFit.contain),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              decoration: c.aurora
                  ? AuroraGlass.panel(c.dark, radius: 12, glow: true)
                  : BoxDecoration(
                      color: c.scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
              child: Column(
                children: [
                  Text(title, textAlign: TextAlign.center,
                      style: TextStyle(color: c.text, fontSize: 13, fontWeight: FontWeight.w800)),
                  Text(subtitle, textAlign: TextAlign.center,
                      style: TextStyle(color: c.textSoft, fontSize: 11)),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// Плашка сектора поперёк дороги — под первым узлом сектора, в зазоре перед ним.
  Widget _sectorAt(LevelSector s, double w, _MapColors c) {
    final y = _sectorY(s);
    final reached = s.from <= widget.best;
    return Positioned(
      left: 24,
      right: 24,
      top: y - 22,
      height: 44,
      child: Container(
        key: Key('level-sector-${s.from}'),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: c.aurora
            ? AuroraGlass.panel(c.dark, radius: 16, glow: reached)
            : BoxDecoration(color: c.scheme.secondaryContainer, borderRadius: BorderRadius.circular(16)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Flexible(
            child: Text(s.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: reached ? c.text : c.textSoft)),
          ),
          const SizedBox(width: 10),
          Text(s.from == s.to ? '${s.from}' : '${s.from}–${s.to}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.textSoft)),
        ]),
      ),
    );
  }

  Widget _nodeAt(int n, Offset at, _MapColors c) {
    // The animation's focus moves from the played level to the next one.
    // Access already changed when the win was saved; don't draw a false lock
    // on the destination while Synapse is on its way.
    final open = LevelAccess.unlocked(n, best: widget.best, last: widget.last);
    final isCurrent = n == _current;
    final size = isCurrent ? _currentNode : _node;
    final s = (widget.stars[n] ?? 0).clamp(0, 3);
    return Positioned(
      left: at.dx - 60,
      top: at.dy - size / 2 - 26,
      width: 120,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(height: 24, child: open && s > 0 ? _StarArc(key: Key('level-stars-$n'), count: s, c: c) : null),
        _MapGem(
          level: n,
          colors: c,
          size: size,
          open: open,
          current: isCurrent,
          onPick: LevelAccess.canPick(
              n, current: _current, best: widget.best, last: widget.last,
              readOnly: widget.advanceFrom != null,
          )
              ? () => Navigator.of(context).pop(n)
              : null,
        ),
      ]),
    );
  }
}

class _MapGem extends StatelessWidget {
  const _MapGem({
    required this.level, required this.colors, required this.size,
    required this.open, required this.current, this.onPick,
  });

  final int level;
  final _MapColors colors;
  final double size;
  final bool open, current;
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onPick != null,
    enabled: open,
    selected: current,
    label: '${L.t('level')} $level',
    onTap: onPick,
    excludeSemantics: true,
    child: GestureDetector(
      key: Key('level-node-$level'),
      behavior: HitTestBehavior.opaque,
      onTap: onPick,
      child: Container(
        width: size, height: size, alignment: Alignment.center,
        decoration: current ? colors.currentNode() : (open ? colors.passed() : colors.locked()),
        child: open
            ? Padding(
                padding: const EdgeInsets.all(4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('$level', style: TextStyle(
                    fontSize: current ? 26 : 21,
                    fontWeight: FontWeight.w800,
                    color: current ? colors.onCurrent : colors.onPassed,
                    shadows: current ? null : [Shadow(color: Colors.black.withValues(alpha: .35), blurRadius: 2)],
                  )),
                ),
              )
            : Icon(Icons.lock_rounded, size: 20, color: colors.textSoft),
      ),
    ),
  );
}

/// Choose an unlocked level for a mode on a shared ladder. If the player has
/// not reached this mode yet, its first level is available only as practice.
int setupLevelForMode<T>({
  required int selected,
  required int unlocked,
  required int last,
  required T mode,
  required T Function(int) modeForLevel,
}) {
  if (modeForLevel(selected) == mode) return selected;
  int? closest;
  for (var level = 1; level <= math.min(last, unlocked); level++) {
    if (modeForLevel(level) == mode &&
        (closest == null || (selected - level).abs() < (selected - closest).abs())) {
      closest = level;
    }
  }
  if (closest != null) return closest;
  for (var level = 1; level <= last; level++) {
    if (modeForLevel(level) == mode) return level;
  }
  return selected;
}

/// Binds the common horizontal map to a real ladder without selecting or
/// writing a level until the owning setup screen consumes the choice.
class LadderSetupTrail extends StatefulWidget {
  const LadderSetupTrail({
    super.key,
    required this.ladder,
    required this.current,
    this.onPick,
  });

  final LevelLadder ladder;
  final int current;
  final ValueChanged<int>? onPick;

  @override
  State<LadderSetupTrail> createState() => _LadderSetupTrailState();
}

class _LadderSetupTrailState extends State<LadderSetupTrail> {
  static void _noPick(int _) {}
  late var _stars = widget.ladder.stars();

  @override
  void didUpdateWidget(LadderSetupTrail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ladder != widget.ladder) _stars = widget.ladder.stars();
  }

  @override
  Widget build(BuildContext context) {
    final ladder = widget.ladder;
    final best = ladder.best.clamp(1, ladder.maxLevel);
    final last = LevelAccess.window(
      best: best, maxLevel: ladder.maxLevel, lastLevel: ladder.lastLevel,
      compact: true,
    ).last;
    final content = FutureBuilder<Map<int, int>>(
      future: _stars,
      builder: (context, snapshot) => LevelSetupTrail(
        current: widget.current.clamp(1, last),
        best: math.min(best, last),
        last: last,
        stars: snapshot.data ?? const {},
        onPick: widget.onPick ?? _noPick,
        readOnly: widget.onPick == null,
      ),
    );
    final frame = GameShell.auroraFrameOf(context);
    return frame == null ? content : Theme(data: frame, child: content);
  }
}

/// Horizontal view of the same map for an entry/setup screen. Selecting an
/// unlocked gem is a local choice until the game's own Start action is used.
class LevelSetupTrail extends StatefulWidget {
  const LevelSetupTrail({
    super.key, required this.current, required this.best, required this.last,
    required this.stars, required this.onPick, this.readOnly = false,
    this.isUnlocked, this.canSelect, this.allowPickCurrent = false,
  });

  final int current, best, last;
  final Map<int, int> stars;
  final ValueChanged<int> onPick;
  final bool readOnly;
  final bool Function(int)? isUnlocked;
  final bool Function(int)? canSelect;
  final bool allowPickCurrent;

  @override
  State<LevelSetupTrail> createState() => _LevelSetupTrailState();
}

class _LevelSetupTrailState extends State<LevelSetupTrail> {
  static const _step = 73.0;
  late final _scroll = ScrollController(
    initialScrollOffset: math.max(0, widget.current - 3) * _step,
  );

  @override
  void didUpdateWidget(LevelSetupTrail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.current == widget.current) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      final start = (widget.current - 1) * _step;
      if (start >= position.pixels &&
          start + _step <= position.pixels + position.viewportDimension) {
        return;
      }
      final offset = (start - (position.viewportDimension - _step) / 2)
          .clamp(0.0, position.maxScrollExtent);
      _scroll.jumpTo(offset);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _MapColors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(L.t('levelMap'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        SizedBox(
          height: 98,
          child: ListView.builder(
            key: const Key('setup-level-trail'),
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            itemExtent: _step,
            itemCount: widget.last,
            itemBuilder: (context, index) {
              final n = index + 1;
              final active = n == widget.current;
              final open = widget.isUnlocked?.call(n) ??
                  LevelAccess.unlocked(n, best: widget.best, last: widget.last);
              final stars = widget.stars[n] ?? 0;
              final rtl = Directionality.of(context) == TextDirection.rtl;
              return Stack(
                alignment: Alignment.topCenter,
                children: [
                  PositionedDirectional(
                    top: 60,
                    start: index == 0 ? _step / 2 : -10,
                    end: n == widget.last ? _step / 2 : -10,
                    child: LayoutBuilder(builder: (_, size) => CustomPaint(
                      painter: _Road(
                        rtl ? [Offset(size.maxWidth, 0), Offset.zero] : [Offset.zero, Offset(size.maxWidth, 0)],
                        open ? 2 : 1, c, scale: .48,
                      ),
                    )),
                  ),
                  Column(
                    children: [
                      SizedBox(height: 32, child: open && stars > 0
                          ? _StarArc(key: Key('setup-level-stars-$n'), count: stars, c: c)
                          : null),
                      SizedBox(
                        height: 56,
                        child: Center(child: _MapGem(
                          level: n, colors: c, size: active ? 54 : 48,
                          open: open, current: active,
                          onPick: open && (!active || widget.allowPickCurrent) &&
                                  !widget.readOnly &&
                                  (widget.canSelect?.call(n) ?? true)
                              ? () => widget.onPick(n)
                              : null,
                        )),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Дуга из трёх звёзд над узлом: средняя выше, заработанные — золото, остальные — контур.
class _StarArc extends StatelessWidget {
  const _StarArc({super.key, required this.count, required this.c});
  final int count;
  final _MapColors c;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == 1 ? 6 : 0),
              child: Icon(
                i < count ? Icons.star_rounded : Icons.star_outline_rounded,
                size: i == 1 ? 24 : 20,
                color: i < count ? c.star : c.starOff,
                shadows: i < count ? [Shadow(color: c.star.withValues(alpha: .6), blurRadius: 6)] : null,
              ),
            ),
        ],
      );
}

/// Тот же векторный кот, что на экране «Питомец»: стоит у узла и идёт по дороге.
class _TrailSynapse extends StatelessWidget {
  const _TrailSynapse({
    required this.color,
    this.frame,
    this.facesLeft = false,
    this.preloadWalk = false,
  });

  final Color color;
  final int? frame;
  final bool facesLeft;
  final bool preloadWalk;

  @override
  Widget build(BuildContext context) {
    final moving = frame != null;
    return LayoutBuilder(
      key: const Key('level-map-synapse'),
      builder: (context, box) => Transform.flip(
        flipX: facesLeft && moving,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Шаг собран заранее, поэтому на старте пути кот не пропадает.
            for (final (i, motion, on) in [(0, 'idle', !moving), if (preloadWalk) (1, 'side-walk', moving)])
              Opacity(
                key: ValueKey('level-map-synapse-frame-$i'),
                opacity: on ? 1 : 0,
                child: PetCatBody(state: PetHost.state, motion: motion, size: box.biggest.shortestSide, still: !on),
              ),
          ],
        ),
      ),
    );
  }
}

(Offset, Offset) _roadControls(Offset p0, Offset p1, Offset p2, Offset p3) =>
    (p1 + (p2 - p0) / 6, p2 - (p3 - p1) / 6);

/// Дорога через центры узлов: золотая кромка, стеклянное полотно, пунктир по оси. Пройденный участок —
/// ярче, впереди — приглушённо.
class _Road extends CustomPainter {
  _Road(this.points, this.best, this.c, {this.scale = 1});
  final List<Offset> points;
  final int best;
  final _MapColors c;
  final double scale;

  Path _through(List<Offset> pts) {
    final path = Path();
    if (pts.isEmpty) return path;
    path.moveTo(pts.first.dx, pts.first.dy);
    // Сплайн Катмулла — Рома: на развороте дорога идёт дугой, а не прямой между двумя узлами у края.
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i == 0 ? 0 : i - 1], p1 = pts[i], p2 = pts[i + 1], p3 = pts[i + 2 < pts.length ? i + 2 : i + 1];
      final (c1, c2) = _roadControls(p0, p1, p2, p3);
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path;
  }

  void _dashed(Canvas canvas, Path path, Paint paint) {
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 22) {
        canvas.drawPath(m.extractPath(d, d + 11), paint);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final split = best.clamp(1, points.length);
    final done = _through(points.sublist(0, split));
    final ahead = _through(points.sublist(split - 1));
    Paint stroke(Color color, double w) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final (path, alpha) in [(ahead, .45), (done, 1.0)]) {
      canvas.drawPath(path, stroke(Colors.black.withValues(alpha: .22 * alpha), 46)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      canvas.drawPath(path, stroke(c.roadEdge.withValues(alpha: .9 * alpha), 40));
      canvas.drawPath(path, stroke(c.road.withValues(alpha: alpha == 1 ? .96 : .7), 34));
      _dashed(canvas, path, stroke(c.dash.withValues(alpha: .75 * alpha), 3.5));
    }
  }

  @override
  bool shouldRepaint(_Road old) => old.points != points || old.best != best || old.c.dark != c.dark || old.c.aurora != c.aurora || old.scale != scale;
}
