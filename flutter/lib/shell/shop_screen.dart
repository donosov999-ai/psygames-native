import 'dart:async';

import 'package:flutter/material.dart';
import 'package:synapse_pet/synapse_pet.dart' show SynapseFace;

import 'app_haptics.dart';
import 'audio_host.dart' show appSoundOn;
import 'chrome_art.dart';
import 'feedback_fab.dart' show FabRules;
import 'game_colors.dart';
import 'game_effect_audio.dart';
import 'info_screens.dart' show ModelPage, circleBack;
import 'ion_icon.dart';
import 'l10n.dart';
import 'profiles.dart';
import 'screen_ui.dart';
import 'shared_state.dart';
import 'shop_actions.dart';
import 'shop_model.dart';
import 'sound_pack.dart';
import 'stats_model.dart' show activeProfileOf;
import 'tab_chrome.dart';
import 'training_history.dart' show Wall, deviceWall;
import 'web_theme.dart';

/// «МАГАЗИН» (задача 9424da3a; правило 4e679f41).
///
/// The application reads and writes its existing wallet through Dart.
/// The companion web route remains responsible for browser history and
/// refreshing its audio/theme caches, not for purchases.
class ShopScreen extends StatefulWidget {
  const ShopScreen({
    super.key,
    required this.origin,
    this.state,
    this.ownModel = true,
    this.active = true,
    this.syncWrites,
  });
  static const route = '/shop';

  /// Адрес раздачи веб-сборки — картинки товаров приходят путями от неё.
  final String origin;

  /// Общая память. Нет — экран рисует модель страницы.
  final SharedState? state;

  /// Считать модель на Dart (вариант Б). Пробы рисунка по модели веба выключают.
  final bool ownModel;
  final bool active;
  final Future<void> Function(List<String>)? syncWrites;

  /// Часы экрана (миг «сейчас» и местное время — сутки ставки). Пробы подменяют.
  @visibleForTesting
  static int Function() now = () => DateTime.now().millisecondsSinceEpoch;
  @visibleForTesting
  static Wall wall = deviceWall;

  /// Звуковой движок прослушивания наборов. Пробы подставляют свой.
  @visibleForTesting
  static GameSoundBackend? Function(SoundPack pack) soundBackend = (pack) => FlameSoundBackend(pack: pack);

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final _own = ValueNotifier<Map<String, Object?>?>(null);
  ShopData? _data;
  bool _failed = false;
  Timer? _debounce;

  /// Открытая вкладка раздела (`null` — все) — `cat` веба.
  String? _cat;

  /// Ставка сгорела на этом показе. Запись `peekWager` стирает сразу (свой или страницы), а объяснение
  /// веб держит до следующей перезагрузки состояния — то есть до первого действия на экране.
  bool _lost = false;
  bool _busy = false;
  final _tapClock = Stopwatch()..start();
  (String, String?, String)? _recentAction;
  int _lastTapMs = -1000;
  String? _note;
  String? _noteProfile;
  int _revision = 0;

  /// Модель страницы, чьё «сгорела» уже взято: после действия старая модель не должна вернуть объяснение.
  Map<String, Object?>? _lostFrom;

  bool get _ownOn => widget.ownModel && widget.state != null;
  bool get _nativeActions => _ownOn && widget.syncWrites != null;

  @override
  void initState() {
    super.initState();
    if (!_ownOn) return;
    ScreenUi.model(ShopScreen.route).addListener(_refresh);
    widget.state!.writes.addListener(_onWrite);
    ShopData.load().then(
      (d) {
        _data = d;
        _refresh();
      },
      onError: (Object e) {
        debugPrint('ShopScreen: own model data failed, using the page model ($e)');
        _failed = true;
        _refresh();
      },
    );
  }

  void _onWrite() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), _refresh);
  }

  Future<void> _refresh() async {
    final s = widget.state, d = _data;
    if (!mounted || s == null || !widget.active) return;
    final revision = ++_revision;
    final page = ScreenUi.model(ShopScreen.route).value;
    if (_failed) {
      _own.value = page;
      return;
    }
    if (d == null) return;
    try {
      final ps = Profiles.current.list.isEmpty ? await Profiles.load() : Profiles.current;
      if (!mounted || !widget.active || revision != _revision) return;
      final pid = activeProfileOf(ps, s).id;
      var wager = await peekShopWager(s, pid, now: ShopScreen.now(), wall: ShopScreen.wall);
      if (wager.kind == 'lost' && _nativeActions) {
        await widget.syncWrites!([ShopActions.wagerKey]);
      }
      if (!mounted || !widget.active || revision != _revision || pid != s.activeProfile) return;
      if (_noteProfile != pid) {
        _note = null;
        _lost = false;
        _noteProfile = pid;
      }
      if (wager.kind == 'lost') _lost = true;
      if (!_nativeActions && pageSawLostWager(page) && !identical(page, _lostFrom)) {
        _lost = true;
        _lostFrom = page;
      }
      if (wager.kind == 'none' && _lost) wager = (kind: 'lost', daysDone: 0);
      final own = shopModelFrom(s, d, profiles: ps, language: s.language, wager: wager,
          cat: _cat ?? (_catalog ? 'ability' : null), showCatalogDetails: _catalog);
      _own.value = _nativeActions ? {...own, 'note': _note} : withShopPageEvents(own, page);
    } catch (e) {
      debugPrint('ShopScreen: own model failed, using the page model ($e)');
      _failed = true;
      if (mounted) _own.value = page;
    }
  }

  bool get _catalog => mounted && _ownOn && ChromeArt.aurora(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ownOn) unawaited(_refresh());
  }

  @override
  void didUpdateWidget(covariant ShopScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _note = null;
      unawaited(_refresh());
    }
  }

  @override
  void dispose() {
    if (_ownOn) {
      ScreenUi.model(ShopScreen.route).removeListener(_refresh);
      widget.state!.writes.removeListener(_onWrite);
    }
    _debounce?.cancel();
    _own.dispose();
    _listening++;
    unawaited(_audio?.dispose());
    super.dispose();
  }

  void _act(String action, [List<Object?> args = const []]) {
    if (_nativeActions && action != 'back' && action != 'cat') {
      unawaited(_perform(action, args.firstOrNull as String?));
      return;
    }
    // Любое действие, кроме вкладки, у веба перезагружает состояние — объяснение сгоревшей ставки уходит.
    if (action != 'cat') {
      _lost = false;
      _lostFrom = ScreenUi.model(ShopScreen.route).value;
    }
    ScreenUi.act(ShopScreen.route, action, args);
  }

  GameEffectAudio? _audio;
  int _listening = 0;

  /// Дать послушать набор: «верно», «ошибка», «победа» — со своей вибрацией. До покупки и при надевании.
  /// Тумблеры «Звук» и «Вибрация» действуют и здесь.
  Future<void> _listen(String? id) async {
    final state = widget.state;
    final pack = SoundPack.byValue([
      for (final c in _data?.cosmetics ?? const <Map<String, Object?>>[]) if (c['id'] == id) c['value'],
    ].firstOrNull);
    if (state == null || pack == null) return;
    final turn = ++_listening;
    await _audio?.dispose();
    if (!mounted || turn != _listening) return;
    final audio = _audio = GameEffectAudio(backend: ShopScreen.soundBackend(pack), enabled: () => appSoundOn(state));
    final haptics = AppHaptics(state, pack: pack);
    for (final (sound, touch) in [
      (GameSound.correct, haptics.hit),
      (GameSound.wrong, haptics.miss),
      (GameSound.victory, haptics.win),
    ]) {
      if (!mounted || turn != _listening) return;
      audio.emit(sound, 'listen$turn');
      unawaited(touch());
      await Future<void>.delayed(const Duration(milliseconds: 620));
    }
  }

  Future<void> _perform(String action, String? id) async {
    final data = _data, state = widget.state;
    if (_busy || !widget.active || data == null || state == null) return;
    final profile = state.activeProfile;
    final signature = (action, id, profile);
    final now = _tapClock.elapsedMilliseconds;
    if (_recentAction == signature && now - _lastTapMs < 350) return;
    _recentAction = signature;
    _lastTapMs = now;
    setState(() => _busy = true);
    try {
      final result = await ShopActions(state, data).perform(
        action, id: id, profile: profile, today: ShopScreen.wall(ShopScreen.now()),
      );
      if (result.changed.isNotEmpty) await widget.syncWrites!(result.changed);
      // «Тапни «Надеть» — сразу слышно» (shopSoundSection).
      if (action == 'toggle' && result.changed.contains(ShopActions.soundKey) && state.get(ShopActions.soundKey) != null) {
        unawaited(_listen(id));
      }
      if (!mounted || state.activeProfile != profile) return;
      _lost = false;
      _noteProfile = profile;
      _note = result.note;
      await _refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Вкладка — своя: модель пересчитывается сразу; странице — то же действие, чтобы её модель не расходилась.
  void _pickCat(Object? id) {
    if (!_catalog) _act('cat', [id]);
    if (!_ownOn) return;
    _cat = id is String ? id : null;
    _refresh();
  }

  @override
  Widget build(BuildContext context) => ModelPage(
    route: ShopScreen.route,
    screenKey: 'shop-screen',
    own: _ownOn ? _own : null,
    mainTab: _catalog,
    builder: (context, m) {
      final web = WebTheme.of(context);
      final catalog = _catalog;
      final theme = Theme.of(context);
      final primary = cssColor(m['primary'], theme.colorScheme.primary);
      final chrome = ChromePalette.of(theme.brightness == Brightness.dark);
      final roles = GameColors.of(context);
      Color abilityTile(Color accent) =>
          Color.alphaBlend(accent.withValues(alpha: .18), web.surface);
      String url(String u) => u.startsWith('http') ? u : '${widget.origin}$u';

      Widget btn(String key, {required String label, String? cost, required bool enabled, required Color fill, Color? border, Color text = Colors.white, VoidCallback? onTap}) =>
          Semantics(
            button: true,
                    enabled: enabled && !_busy,
            label: cost == null ? label : '$label, $cost',
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey(key),
              behavior: HitTestBehavior.opaque,
                onTap: enabled && !_busy ? onTap : null,
              child: Opacity(
                opacity: enabled || catalog ? 1 : 0.6,
                child: Container(
                  constraints: BoxConstraints(minHeight: 48, minWidth: catalog ? 76 : 92, maxWidth: catalog ? 116 : double.infinity),
                  padding: EdgeInsets.symmetric(horizontal: catalog ? 9 : 16, vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: catalog && cost != null
                        ? (enabled ? chrome.goldSoft : web.background)
                        : fill,
                    border: catalog && cost != null
                        ? Border.all(color: enabled ? chrome.gold : web.border)
                        : border == null ? null : Border.all(color: border, width: 1.5),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: cost == null
                      ? Text(label, textAlign: TextAlign.center, style: TextStyle(color: text, fontWeight: FontWeight.w800, fontSize: 13))
                      : Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(cost, textAlign: TextAlign.center,
                              style: TextStyle(color: enabled ? chrome.onPrimary : web.text, fontWeight: FontWeight.w800, fontSize: 13)),
                          const SizedBox(height: 3),
                          Text(label, textAlign: TextAlign.center,
                              style: TextStyle(color: enabled ? chrome.onPrimary : web.textSecondary, fontWeight: FontWeight.w700, fontSize: 12)),
                        ]),
                ),
              ),
            ),
          );

      Widget swatch(Map<String, Object?> s) {
        final kind = s['kind'];
        Widget box({Color? color, Widget? child, BoxBorder? border}) => Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color ?? web.background,
            borderRadius: BorderRadius.circular(12),
            border: border,
          ),
          child: child,
        );
        switch (kind) {
          case 'icon':
            return box(
              color: s['background'] as Color?,
              child: IonIcon(_s(s['icon']), size: 22, color: cssColor(s['color'], primary)),
            );
          case 'frame':
            return box(
              border: Border.all(color: cssColor(s['color']), width: 3),
              child: IonIcon('person', size: 16, color: web.textSecondary),
            );
          case 'text':
            return box(child: Text(_s(s['text']), style: const TextStyle(fontSize: 20)));
          case 'image':
            return ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: box(
                child: Image(image: _picture(_s(s['uri']), url), width: 38, height: 38, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
              ),
            );
          case 'coat':
            // Цвет шерсти — на самом коте, а не квадратом краски.
            return box(child: ExcludeSemantics(child: SynapseFace(coat: cssColor(s['color']), size: 36)));
          case 'digits':
            return box(child: Image.network(url(_s(s['uri'])), width: 34, height: 34, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox()));
          default:
            return box(color: cssColor(s['color'], web.border));
        }
      }

      Widget row(String key, {required Widget lead, required List<Widget> texts, required List<Widget> buttons, Color? edge, double edgeW = 1, VoidCallback? onDetails}) =>
          Container(
            key: ValueKey(key),
            margin: const EdgeInsets.only(bottom: 10),
            padding: EdgeInsets.all(catalog ? 11 : 14),
            decoration: BoxDecoration(
              color: web.surface,
              border: Border.all(color: edge ?? web.border, width: edgeW),
              borderRadius: BorderRadius.circular(16),
            ),
            child: LayoutBuilder(builder: (context, space) {
              final narrow = catalog &&
                  (space.maxWidth < 270 || MediaQuery.textScalerOf(context).scale(14) > 18);
              final copy = Column(crossAxisAlignment: CrossAxisAlignment.start, children: texts);
              final actions = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: buttons);
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(spacing: catalog ? 10 : 14, children: [
                lead,
                Expanded(child: onDetails == null ? copy : InkWell(onTap: onDetails, child: copy)),
                // Кнопки столбца — одной ширины, как у веба (столбец RN растягивает детей по ширине).
                if (!narrow && buttons.isNotEmpty) IntrinsicWidth(child: actions),
                ]),
                if (narrow && buttons.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Align(alignment: AlignmentDirectional.centerEnd, child: Wrap(spacing: 6, runSpacing: 6, children: buttons)),
                ],
              ]);
            }),
          );
      Widget name(Object? v) => Text(_s(v), style: TextStyle(color: web.text, fontWeight: FontWeight.w700, fontSize: 15));
      Widget desc(Object? v) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(_s(v), style: TextStyle(color: web.textSecondary, fontSize: 12, height: 16 / 12)),
      );
      Widget price(Object? v, {bool dim = false}) => Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Text(_s(v), style: TextStyle(color: dim ? web.textSecondary : web.text, fontSize: 13, fontWeight: FontWeight.w700)),
      );
      Widget section(Object? v, {double top = 20}) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 14),
        child: Text(_s(v), style: TextStyle(color: web.textSecondary, fontSize: 13, height: 1.5)),
      );
      Widget hint(Object? v, {double top = 14, double bottom = 0}) => Padding(
        padding: EdgeInsets.only(top: top, bottom: bottom),
        child: Text(_s(v), textAlign: TextAlign.center, style: TextStyle(color: web.textSecondary, fontSize: 12, height: 1.5)),
      );

      final children = <Widget>[];
      final note = m['note'];
      if (note != null) {
        children.add(Container(
          key: const ValueKey('shop-note'),
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: web.surface,
            border: Border.all(color: primary, width: 1.5),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Semantics(liveRegion: true, child: Text(_s(note), style: TextStyle(color: web.text, fontSize: 13, height: 1.5))),
        ));
      }

      final ab = m['abilities'] is Map ? _map(m['abilities']) : null;
      String? cost(Map<String, Object?> item) => catalog && item['cost'] != null
          ? L.f('shopPricePoints', {'n': _s(item['cost'])})
          : null;
      if (ab != null) {
        if (catalog) {
          children.add(Text(L.t('a11yCatAbility'), style: TextStyle(color: web.text, fontWeight: FontWeight.w800, fontSize: 20)));
          children.add(section(m['earnHint'], top: 4));
        } else {
          children.add(section(ab['title'], top: 0));
        }
        final rows = _list(ab['rows']);
        if (catalog) {
          const order = ['sudoku_hint', 'practice_run', 'second_life', 'streak_shield'];
          int rank(Map<String, Object?> a) {
            final n = order.indexOf(_s(a['id']));
            return n < 0 ? order.length : n;
          }
          rows.sort((a, b) => rank(a).compareTo(rank(b)));
        }
        for (final a in rows) {
          final buy = _map(a['buy']);
          final use = a['use'] is Map ? _map(a['use']) : null;
          final short = switch (a['id']) {
            'sudoku_hint' => (L.t('shopHintShort'), L.t('shopHintCopy'), abilityTile(roles.hint)),
            'practice_run' => (_s(a['name']), L.t('shopPracticeCopy'), abilityTile(roles.link)),
            'second_life' => (L.t('shopLifeShort'), L.t('shopLifeCopy'), abilityTile(roles.wrong)),
            'streak_shield' => (_s(a['name']), L.t('shopShieldCopy'), abilityTile(roles.highlight)),
            _ => (_s(a['name']), _s(a['desc']), web.background),
          };
          children.add(row(
            'shop-ability-${a['id']}',
            lead: swatch({'kind': 'icon', 'icon': a['icon'], if (catalog) ...{
              'background': short.$3,
              'color': '#152a38',
            }}),
            texts: catalog
                ? [name(short.$1), desc(short.$2), desc(a['stock'] ?? a['price'])]
                : [name(a['name']), desc(a['desc']), price(a['price'])],
            onDetails: catalog ? () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(_s(a['name'])),
                content: Text(_s(a['desc'])),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context), child: Text(L.t('close'))),
                ],
              ),
            ) : null,
            buttons: [
              btn('shop-ability-buy-${a['id']}',
                  label: _s(buy['label']),
                  cost: cost(a),
                  enabled: buy['enabled'] == true,
                  fill: buy['enabled'] == true ? primary : web.border,
                  onTap: () => _act('buyAbility', [a['id']])),
              if (use != null)
                btn('shop-ability-use-${a['id']}',
                    label: _s(use['label']),
                    enabled: use['ready'] == true,
                    fill: Colors.transparent,
                    border: use['ready'] == true ? primary : web.border,
                    text: use['ready'] == true ? primary : web.textSecondary,
                    onTap: () => _act('useShield')),
            ],
          ));
        }
        children.add(hint(ab['hint'], top: 4, bottom: 6));
        final w = _map(ab['wager']);
        final active = w['active'] == true;
        final wbtn = w['btn'] is Map ? _map(w['btn']) : null;
        children.add(row(
          'shop-wager',
          edge: active ? primary : null,
          edgeW: active ? 2 : 1,
          lead: swatch({'kind': 'icon', 'icon': 'flame', 'color': active ? '#f59e0b' : m['primary']}),
          texts: [
            name(w['title']),
            if (active) ...[
              price(w['day']),
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(_s(w['dots']), style: TextStyle(color: web.textSecondary, fontSize: 15, letterSpacing: 2)),
              ),
            ] else
              desc(w['desc']),
          ],
          buttons: [
            if (wbtn != null)
              btn('shop-wager-place',
                  label: _s(wbtn['label']),
                  enabled: wbtn['enabled'] == true,
                  fill: wbtn['enabled'] == true ? primary : web.border,
                  onTap: () => _act('wager')),
          ],
        ));
      }

      for (final (i, sec) in _list(m['sections']).indexed) {
        children.add(section(sec['title'], top: i == 0 && sec['first'] == true ? 0 : 20));
        for (final it in _list(sec['items'])) {
          final accent = cssColor(it['accent'], primary);
          final on = it['on'] == true;
          final owned = it['owned'] == true;
          final b = _map(it['btn']);
          children.add(row(
            'shop-item-${it['id']}',
            edge: on ? accent : null,
            edgeW: on ? 2 : 1,
            lead: sec['type'] == 'sound'
                ? Semantics(
                    button: true,
                    label: '${L.t('srsListen')}: ${_s(it['name'])}',
                    excludeSemantics: true,
                    child: GestureDetector(
                      key: Key('shop-listen-${it['id']}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => unawaited(_listen(it['id'] as String?)),
                      child: SizedBox.square(
                        dimension: 44,
                        child: Center(child: swatch({..._map(it['swatch']), 'icon': 'play'})),
                      ),
                    ),
                  )
                : swatch(_map(it['swatch'])),
            texts: [name(it['name']), desc(it['desc']), if (!catalog || owned) price(it['price'], dim: owned)],
            buttons: [
              if (owned)
                btn('shop-equip-${it['id']}',
                    label: _s(b['label']),
                    enabled: true,
                    fill: on ? accent : Colors.transparent,
                    border: accent,
                    text: on ? Colors.white : accent,
                    onTap: () => _act('toggle', [it['id']]))
              else
                btn('shop-buy-${it['id']}',
                    label: _s(b['label']),
                  cost: cost(it),
                    enabled: b['enabled'] == true,
                    fill: b['enabled'] == true ? primary : web.border,
                    onTap: () => _act('buy', [it['id']])),
            ],
          ));
        }
      }
      children.add(hint(m['earnHint']));

      if (catalog) {
        final chosen = _cat ?? 'ability';
        final tabs = [
          ('ability', L.t('a11yCatAbility')),
          ('appearance', L.t('shopAppearance')),
          ('pet', L.t('tabPet')),
        ];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AuroraTabHeader(
            route: ShopScreen.route, title: _s(m['title']),
            leading: circleBack(context, 'shop-back', _s(m['back']), _s(m['backIcon']), () => _act('back'), filled: false),
          ),
          Expanded(child: ListView(
            key: const ValueKey('shop-list'),
            padding: EdgeInsets.fromLTRB(16, 12, 16, FabRules.clearance),
            children: [
              Container(
                key: const ValueKey('shop-balance'),
                decoration: ChromeArt.panel(context),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(spacing: 14, children: [
                  const Image(image: AssetImage('assets/aurora_game_chrome/home_icons_approved/shop.png'), width: 46, height: 46, excludeFromSemantics: true),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(L.t('shopBalance'), style: TextStyle(color: web.textSecondary, fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 3),
                    Text(L.f('shopPricePoints', {'n': _s(m['balance'])}), style: TextStyle(color: web.text, fontWeight: FontWeight.w800, fontSize: 25)),
                  ])),
                ]),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(builder: (context, width) {
                final stacked = width.maxWidth < 310 || MediaQuery.textScalerOf(context).scale(14) > 18;
                final tabWidth = stacked ? width.maxWidth : (width.maxWidth - 12) / 3;
                return Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final (id, label) in tabs)
                    Semantics(
                      selected: id == chosen,
                      button: true,
                      child: SizedBox(width: tabWidth, child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          key: ValueKey('shop-cat-$id'),
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _pickCat(id),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 46),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
                            decoration: id == chosen
                                ? BoxDecoration(image: ChromeArt.actionOn(context, compact: true))
                                : BoxDecoration(color: web.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: web.border)),
                            child: Text(label, textAlign: TextAlign.center, style: TextStyle(
                              color: id == chosen ? chrome.onPrimary : web.text, fontWeight: FontWeight.w800, fontSize: 13)),
                          ),
                        ),
                      )),
                    ),
                ]);
              }),
              const SizedBox(height: 17),
              ...children,
            ],
          )),
        ]);
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              children: [
                circleBack(context, 'shop-back', _s(m['back']), _s(m['backIcon']), () => _act('back')),
                Expanded(
                  child: Text(
                    _s(m['title']),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: web.text),
                  ),
                ),
                Container(
                  key: const ValueKey('shop-balance'),
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: web.surface,
                    border: Border.all(color: web.border),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 5,
                    children: [
                      const Text('⭐', style: TextStyle(fontSize: 15)),
                      Text(_s(m['balance']), style: TextStyle(color: web.text, fontWeight: FontWeight.w800, fontSize: 15)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in _list(m['cats']))
                  Semantics(
                    button: true,
                    selected: c['on'] == true,
                    label: _s(c['label']),
                    excludeSemantics: true,
                    child: GestureDetector(
                      key: ValueKey('shop-cat-${c['id'] ?? 'all'}'),
                      onTap: () => _pickCat(c['id']),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: c['on'] == true ? primary : web.surface,
                          border: Border.all(color: c['on'] == true ? primary : web.border, width: 1.5),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: IonIcon(_s(c['icon']), size: 18, color: c['on'] == true ? Colors.white : web.textSecondary),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              key: const ValueKey('shop-list'),
              padding: EdgeInsets.fromLTRB(20, 0, 20, FabRules.clearance),
              children: children,
            ),
          ),
        ],
      );
    },
  );
}

/// Темы карты лежат в приложении: их миниатюра не ждёт сеть.
ImageProvider _picture(String uri, String Function(String) url) => uri.contains('/level-map-themes/')
    ? AssetImage('assets/map-themes/${uri.split('/').last}')
    : NetworkImage(url(uri)) as ImageProvider;

Map<String, Object?> _map(Object? v) => v is Map ? Map<String, Object?>.from(v) : const {};
List<Map<String, Object?>> _list(Object? v) => v is List ? [for (final x in v) _map(x)] : const [];
String _s(Object? v) => v == null ? '' : '$v';
