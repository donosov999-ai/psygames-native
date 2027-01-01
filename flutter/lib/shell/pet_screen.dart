import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:synapse_pet/synapse_pet.dart' show SynapseEvent, SynapseLife, SynapseLook, SynapseNeed, SynapseNeedBars;

import 'feedback_fab.dart' show FabRules;
import 'info_screens.dart' show ModelPage, circleBack;
import 'ion_icon.dart';
import 'l10n.dart';
import 'pet_cat.dart';
import 'pet_model.dart';
import 'pet_materialization.dart';
import 'pet_gem_console.dart';
import 'design_template.dart';
import 'chrome_art.dart';
import 'aurora_readability.dart';
import 'tab_chrome.dart';
import 'pilot_press_response.dart' show uiMotionPilot;
import 'profiles.dart';
import 'screen_ui.dart';
import 'section_header_surface.dart';
import 'shared_state.dart';
import 'training_history.dart' show Wall, deviceWall;
import 'walking_pet.dart' show PetFrames, PetSpec;
import 'web_theme.dart';
import '../synapse/synapse_feed.dart';

/// «ПИТОМЕЦ» ПО МОДЕЛИ ВЕБА (задача d1e147b0; правило 4e679f41).
///
/// Стадию, полосу роста, кормление за очки, мытьё раз в день, замки обликов, совет по слабой шкале и
/// реплики считает веб под оболочкой (`app/pet.tsx`). Портрет — готовые описания кадров на каждое
/// действие (`petRenderSpec`), рисует их тот же [PetFrames], что и гуляку; лакомство — эмодзи облика и
/// точка рта от веба, полёт — кривой `PetTreat` (0,9 с, к концу тает). Нажатия — действия веба.
/// Размеры — из `styles` веб-экрана.
///
/// Синапс: одна короткая реплика ниже сцены. Если есть фактическая реплика
/// после партии, показываем её первой; следующая — только по кнопке речи.
/// 🔴 ВАРИАНТ Б (задача d6a60b02): есть [state] — модель «Питомца» считается на Dart (`pet_model.dart`)
/// из общей памяти и пересчитывается по каждой записи (кормление, мытьё, облик — их пишет страница);
/// что сделало нажатие (действие на портрете, лакомство, реплика, подпись запертого облика), ложится
/// поверх со страницы. Свой расчёт не удался — модель страницы, как раньше.
class PetScreen extends StatefulWidget {
  const PetScreen({
    super.key,
    required this.origin,
    this.state,
    this.ownModel = true,
    this.active = true,
  });
  final bool active;
  static const route = '/pet';

  /// Считать модель на Dart (вариант Б). Пробы рисунка по модели веба выключают.
  final bool ownModel;

  /// Часы экрана (миг «сейчас» и местное время). Пробы подменяют.
  @visibleForTesting
  static int Function() now = () => DateTime.now().millisecondsSinceEpoch;
  @visibleForTesting
  static Wall wall = deviceWall;

  /// Адрес раздачи веб-сборки — кадры приходят путями от неё.
  final String origin;

  /// Общая память: реплики Синапса. Нет — пузырь только с приветствием веба.
  final SharedState? state;

  @override
  State<PetScreen> createState() => _PetScreenState();
}

typedef _M = Map<String, Object?>;
_M _map(Object? v) => v is Map ? Map<String, Object?>.from(v) : const {};
List<_M> _list(Object? v) =>
    v is List ? [for (final x in v) _map(x)] : const [];
String _s(Object? v) => v == null ? '' : '$v';

const _violet = Color(0xFF8A68F5);

class _PetStages extends StatelessWidget {
  const _PetStages({required this.total});
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final stages = [L.t('petStage1'), L.t('petStage2'), L.t('petStage3')];
    final current = petStageThresholds.lastIndexWhere((at) => total >= at);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        key: const ValueKey('pet-growth-stages'),
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 4,
        children: [
          for (var i = 0; i < stages.length; i++)
            Semantics(
              selected: current == i,
              child: Chip(
                key: ValueKey('pet-growth-stage-${i + 1}'),
                avatar: Icon(
                  current == i
                      ? Icons.auto_awesome
                      : (i < current ? Icons.check : Icons.lock_outline),
                  size: 15,
                ),
                backgroundColor: current == i
                    ? colors.secondaryContainer
                    : null,
                label: Text('${stages[i]} · ${petStageThresholds[i]}'),
              ),
            ),
        ],
      ),
    );
  }
}

class _PetRankCard extends StatelessWidget {
  const _PetRankCard({required this.rank});
  final _M rank;

  @override
  Widget build(BuildContext context) {
    final level = (rank['level'] as num?)?.toInt() ?? 0;
    final thresholds = (rank['thresholds'] as List? ?? const [])
        .whereType<num>()
        .toList();
    return OutlinedButton(
      key: const ValueKey('pet-level'),
      onPressed: thresholds.isEmpty
          ? null
          : () => showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (context) => SizedBox(
                height: min(560, MediaQuery.sizeOf(context).height * .76),
                child: ListView.builder(
                  key: const ValueKey('pet-rank-ladder'),
                  itemCount: thresholds.length,
                  itemBuilder: (_, i) => ListTile(
                    key: ValueKey('pet-rank-$i'),
                    selected: i == level,
                    leading: Icon(i <= level ? Icons.star : Icons.lock_outline),
                    title: Text(L.t('levelTitle$i')),
                    subtitle: Text('${L.t('level')} $i'),
                    trailing: Text('${thresholds[i]} ⭐'),
                  ),
                ),
              ),
            ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 112, maxWidth: 194),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _s(rank['title']),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${L.t('level')} $level · ${rank['balance']} ⭐',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 5),
              LinearProgressIndicator(
                value: (rank['progress'] as num?)?.toDouble(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The speech is in normal layout below the portrait. Unrelated rebuilds must
/// neither restart its timer nor resurrect a phrase that has already expired.
class _PetSpeech extends StatefulWidget {
  const _PetSpeech({
    required this.active,
    required this.text,
    required this.revision,
    required this.factual,
  });
  final bool active, factual;
  final String text;
  final int revision;

  @override
  State<_PetSpeech> createState() => _PetSpeechState();
}

class _PetSpeechState extends State<_PetSpeech> {
  Timer? _timer;
  bool _visible = false;

  void _start() {
    _timer?.cancel();
    _visible = widget.active && widget.text.trim().isNotEmpty;
    if (!_visible) return;
    final seconds = (3 + widget.text.runes.length / 15).clamp(5, 12).ceil();
    _timer = Timer(Duration(seconds: seconds), () {
      if (mounted) setState(() => _visible = false);
    });
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(covariant _PetSpeech oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active ||
        widget.text != oldWidget.text ||
        widget.revision != oldWidget.revision) {
      _start();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.text.trim().isEmpty) return const SizedBox.shrink();
    final web = WebTheme.of(context);
    // Сказанное гаснет, а место остаётся: иначе кнопки ниже подпрыгивают под пальцем
    // и вместо танца нажимается соседний трюк.
    return Visibility(
      visible: _visible,
      maintainState: true,
      maintainAnimation: true,
      maintainSize: true,
      child: Semantics(
        liveRegion: true,
        child: Container(
          key: _visible ? const ValueKey('pet-bubble') : null,
          constraints: const BoxConstraints(maxWidth: 340),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          decoration: BoxDecoration(
            color: web.surface,
            border: Border.all(color: web.border),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            widget.text,
            key: _visible && widget.factual ? const ValueKey('pet-synapse-line') : null,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, height: 1.3, color: web.text),
          ),
        ),
      ),
    );
  }
}

class _PetScreenState extends State<PetScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  bool _editing = false;
  bool _foreground = true;
  int _speechRevision = 0;
  String? _manualLine, _lastGreeting, _lookCursor;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (mounted && _foreground != foreground) {
      setState(() {
        _foreground = foreground;
      });
    }
  }

  @override
  void didUpdateWidget(covariant PetScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active) {
      _lookCursor = null;
    } else if (!oldWidget.active) {
      _manualLine = null;
      _line = 0;
      _bubble = null;
      if (_ownOn) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.active) unawaited(_refresh());
        });
      }
    }
  }

  final _name = TextEditingController();
  late final AnimationController _treat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _treatShown = false;

  /// Какая реплика Синапса в пузыре.
  int _line = 0;

  // ── Своя модель (вариант Б) ──
  final _own = ValueNotifier<Map<String, Object?>?>(null);
  PetData? _data;
  bool _failed = false;
  Timer? _debounce;

  /// Реплика пузыря — одна на показ экрана, как `pickReaction` веба на фокусе.
  String? _bubble;

  bool get _ownOn => widget.ownModel && widget.state != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!_ownOn) return;
    ScreenUi.model(PetScreen.route).addListener(_refresh);
    widget.state!.writes.addListener(_onWrite);
    PetData.load().then(
      (d) {
        _data = d;
        _refresh();
      },
      onError: (Object e) {
        debugPrint(
          'PetScreen: own model data failed, using the page model ($e)',
        );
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
    if (!mounted || s == null) return;
    final page = ScreenUi.model(PetScreen.route).value;
    if (_failed) {
      _own.value = page;
      return;
    }
    if (d == null) return;
    try {
      final ps = Profiles.current.list.isEmpty
          ? await Profiles.load()
          : Profiles.current;
      _bubble ??= _lastGreeting = pickPetBubble(
        d,
        s.language,
        last: _lastGreeting,
      );
      final own = petModelFrom(
        s,
        d,
        profiles: ps,
        now: PetScreen.now(),
        wall: PetScreen.wall,
        language: s.language,
        bubble: _bubble!,
      );
      if (mounted) {
        final merged = withPetPageEvents(own, page);
        // The page's greeting is static; use it only for a live care reaction.
        if (_s(_map(page?['portrait'])['state'])
            case 'eat' || 'groom' || 'wiggle') {
          _own.value = merged;
        } else {
          _own.value = {...merged, 'bubble': _bubble};
        }
      }
    } catch (e) {
      debugPrint('PetScreen: own model failed, using the page model ($e)');
      _failed = true;
      if (mounted) _own.value = page;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownOn) {
      ScreenUi.model(PetScreen.route).removeListener(_refresh);
      widget.state!.writes.removeListener(_onWrite);
    }
    _debounce?.cancel();
    _holdEnd?.cancel();
    _playEnd?.cancel();
    _life.dispose();
    _own.dispose();
    _name.dispose();
    _treat.dispose();
    super.dispose();
  }

  // ── Векторный кот живёт сам (`SynapseLife`): спит, работает, играет, радуется уходу. ──
  // Движение ухода играется целиком, а новый облик показывается, когда оно закончилось.
  late final SynapseLife _life = SynapseLife(
    look: () => widget.state == null ? SynapseLook.neutral : PetCat.look(widget.state!),
    now: PetCat.now,
  )..addListener(() {
    if (mounted) setState(() {});
  });
  String? _seenState;
  SynapseLook? _held;
  Timer? _holdEnd;
  DateTime? _cheeredFor;

  /// Облик «до» снимаем в миг нажатия: запись об уходе приходит раньше, чем движение, и кот
  /// мылся бы уже чистым.
  void _hold() {
    final s = widget.state;
    if (s == null) return;
    _held = PetCat.look(s);
    _holdEnd?.cancel();
    _holdEnd = Timer(const Duration(milliseconds: 1500), _release);
  }

  void _release() {
    if (mounted) setState(() => _held = null);
  }

  /// Страница включила действие — играем его движение до конца, даже если она вернулась в покой раньше.
  void _syncMotion(String state) {
    if (state == _seenState) return;
    _seenState = state;
    if (state.isEmpty || state == 'idle') return;
    if (widget.state case final s? when state == 'eat' || state == 'groom' || state == 'wiggle') {
      unawaited(PetCat.mark(s, state == 'wiggle' ? SynapseNeed.love : null));
    }
    _holdEnd?.cancel();
    _life.act(
      PetCat.motionOf(state),
      event: switch (state) {
        'eat' when widget.state == null => SynapseEvent.fed,
        'groom' => SynapseEvent.washed,
        'wiggle' => SynapseEvent.petted,
        _ => null,
      },
      settle: switch (widget.state) {
        final s? when state == 'eat' => () => PetCat.settle(s),
        _ => null,
      },
      onDone: _release,
    );
  }

  /// Сам по себе кот живёт, пока экран на виду. Под открытой игрой замирает,
  /// иначе праздновал бы за её спиной. Пришли сразу с тренировки — радуется ей.
  Widget _needs(Map<String, Object?> m, WebColors web) {
    final s = widget.state!;
    bool can(String id) => id == 'feed'
        ? _map(m['feed'])['fed'] != true
        : _list(m['care']).any((c) => c['id'] == id && c['enabled'] == true);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 390),
        child: SynapseNeedBars(
          key: const ValueKey('pet-needs'),
          care: PetCat.care(s, PetCat.now()),
          belly: PetCat.belly(s),
          locale: s.language,
          clock: PetCat.now,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: web.text),
          track: web.border,
          onTap: (n) {
            final id = switch (n) {
              SynapseNeed.food => 'feed',
              SynapseNeed.clean => 'wash',
              SynapseNeed.love => 'stroke',
              SynapseNeed.fun => 'play',
              SynapseNeed.sleep || SynapseNeed.toilet => null,
            };
            if (id != null && can(id)) _act(id);
          },
        ),
      ),
    );
  }

  void _syncLife(bool cat, bool onTop) {
    final on = cat && onTop && widget.active && _foreground && !MediaQuery.disableAnimationsOf(context);
    _life.run(on);
    final s = widget.state;
    if (!on || s == null || _life.busy) return;
    final now = PetCat.now(), played = PetCat.lastPlayed(s, now);
    if (played == null || played == _cheeredFor) return;
    _cheeredFor = played;
    if (now.difference(played) < const Duration(minutes: 10)) _life.act('happy', event: SynapseEvent.trained);
  }

  void _act(String a, [List<Object?> args = const []]) {
    if (a == 'feed' || a == 'wash') _hold();
    if (a == 'play') return _playWithPet();
    ScreenUi.actWhenReady(PetScreen.route, a, args);
  }

  /// «Поиграть» — с самим питомцем: кот гоняет шарик и перестаёт грустить, другой экран не открывается
  /// (одинаково во всех приложениях). Веб об этой кнопке не знает.
  void _playWithPet() {
    if (_playing) return;
    if (widget.state case final s?) unawaited(PetCat.play(s));
    setState(() => _playing = true);
    _playEnd = Timer(SynapseLife.cycle('play'), () {
      if (mounted) setState(() => _playing = false);
    });
    _life.act('play', event: SynapseEvent.trained);
  }

  bool _playing = false;
  Timer? _playEnd;

  void _save() {
    setState(() => _editing = false);
    _act('saveName', [_name.text]);
  }

  /// Лакомство летит, когда веб включил «ест», и сбрасывается, когда выключил.
  void _syncTreat(bool on, bool reduced) {
    if (on == _treatShown) return;
    _treatShown = on;
    if (!on) {
      _treat.value = 0;
    } else if (reduced) {
      _treat.value =
          0.85; // щадящий режим: сразу у рта, без полёта (как `PetTreat`)
    } else {
      _treat.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) => ModelPage(
    route: PetScreen.route,
    screenKey: 'pet-screen',
    mainTab: true,
    own: _ownOn ? _own : null,
    builder: (context, m) {
      final onTop = ModalRoute.isCurrentOf(context) ?? true;
      final web = WebTheme.of(context);
      final win = MediaQuery.sizeOf(context);
      // Портрет — как у веба: на телефоне 220, на широком 300, но не выше трети окна.
      final portrait = ChromeArt.aurora(context)
          ? min(min(win.width * .74, 340.0), (win.height * .38).roundToDouble())
          : min(
              win.width >= 768 ? 300.0 : 220.0,
              (win.height * 0.34).roundToDouble(),
            );
      final p = _map(m['portrait']);
      final specs = _map(p['specs']);
      // У робота и созвездия своего шарика нет: пока играют, они радуются.
      final state = _playing && PetSpec.fromJson(specs['idle'])?.catMotion == null ? 'wiggle' : _s(p['state']);
      final spec =
          PetSpec.fromJson(specs[state]) ?? PetSpec.fromJson(specs['idle']);
      final cat = spec?.catMotion != null;
      // У векторного кота своя миска — отдельное лакомство не летит.
      final treat = !cat && p['treat'] is Map ? _map(p['treat']) : null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _syncTreat(treat != null, MediaQuery.disableAnimationsOf(context));
          if (cat) _syncMotion(_s(p['state']));
          _syncLife(cat, onTop);
        }
      });

      Widget gapped(List<Widget> ws) =>
          Column(mainAxisSize: MainAxisSize.min, spacing: 6, children: ws);

      // ── Шапка: «назад», имя (тап — правка), место справа ──
      final headerControls = Padding(
        padding: ChromeArt.aurora(context)
            ? const EdgeInsets.symmetric(horizontal: 5, vertical: 2)
            : const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            if (!ChromeArt.aurora(context))
              circleBack(
                context,
                'pet-back',
                _s(m['back']),
                _s(m['backIcon']),
                () => _act('back'),
              ),
            Expanded(
              child: Center(
                child: _editing
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 8,
                        children: [
                          Flexible(
                            child: ConstrainedBox(
                              constraints: ChromeArt.aurora(context)
                                  ? BoxConstraints(
                                      minWidth: 40,
                                      maxWidth: min(
                                        220,
                                        max(40, win.width - 216),
                                      ),
                                    )
                                  : const BoxConstraints(
                                      minWidth: 140,
                                      maxWidth: 220,
                                    ),
                              child: IntrinsicWidth(
                                child: TextField(
                                  key: const ValueKey('pet-name-field'),
                                  controller: _name,
                                  autofocus: true,
                                  maxLength:
                                      (m['nameMax'] as num?)?.toInt() ?? 20,
                                  textAlign: TextAlign.center,
                                  onSubmitted: (_) => _save(),
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: web.text,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    counterText: '',
                                    hintText: _s(m['namePlaceholder']),
                                    hintStyle: TextStyle(
                                      color: web.textSecondary,
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 2,
                                    ),
                                    enabledBorder: UnderlineInputBorder(
                                      borderSide: BorderSide(
                                        color: web.border,
                                        width: 1.5,
                                      ),
                                    ),
                                    focusedBorder: UnderlineInputBorder(
                                      borderSide: BorderSide(
                                        color: web.border,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Semantics(
                            button: true,
                            label: _s(m['apply']),
                            excludeSemantics: true,
                            child: GestureDetector(
                              key: const ValueKey('pet-name-save'),
                              onTap: _save,
                              child: Container(
                                width: 48,
                                height: 48,
                                decoration: const BoxDecoration(
                                  color: _violet,
                                  shape: BoxShape.circle,
                                ),
                                child: const Center(
                                  child: IonIcon(
                                    'checkmark',
                                    size: 20,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Semantics(
                        button: true,
                        label: _s(m['rename']),
                        child: GestureDetector(
                          key: const ValueKey('pet-name'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() {
                            _name.text = _s(m['nameRaw']);
                            _editing = true;
                          }),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 6,
                              children: [
                                Flexible(
                                  child: Text(
                                    _s(m['name']),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: web.text,
                                    ),
                                  ),
                                ),
                                IonIcon(
                                  'pencil-outline',
                                  size: 15,
                                  color: web.textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            if (!ChromeArt.aurora(context)) const SizedBox(width: 44),
          ],
        ),
      );
      final header = ChromeArt.aurora(context)
          ? AuroraTabHeader(route: '/pet', title: L.t('tabPet'))
          : SectionHeaderSurface(child: headerControls);

      // ── Портрет с лакомством ──
      final mouth = treat == null ? null : _map(treat['mouth']);
      final portraitBox = SizedBox.square(
        key: const ValueKey('pet-portrait'),
        dimension: portrait,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (spec != null)
              Positioned.fill(
                child: PetMaterialization(
                  active: widget.active,
                  enabled:
                      uiMotionPilot &&
                      Theme.of(context)
                              .extension<UiTemplateTheme>()
                              ?.template ==
                          UiTemplate.aurora,
                  child: PetFrames(
                    key: ValueKey(
                      // Кот переходит между движениями плавно — виджет у него один.
                      cat
                          ? 'pet-frames-cat'
                          : 'pet-frames-$state',
                    ),
                    spec: spec,
                    motion: _life.motion,
                    look: _held,
                    size: portrait,
                    origin: widget.origin,
                    still:
                        MediaQuery.disableAnimationsOf(context) ||
                        !widget.active,
                  ),
                ),
              ),
            if (treat != null && mouth != null)
              AnimatedBuilder(
                animation: _treat,
                builder: (context, _) {
                  final v = Curves.easeOutQuad.transform(_treat.value);
                  final fade = v < 0.75 ? 1.0 : 1 - (v - 0.75) / 0.25;
                  final scale = v < 0.75 ? 1.0 : 1 - 0.8 * (v - 0.75) / 0.25;
                  return Positioned(
                    key: const ValueKey('pet-treat'),
                    left:
                        ((mouth['x'] as num?) ?? 0) / 100 * portrait -
                        portrait * 0.09 +
                        portrait * 0.18 * (1 - v),
                    top:
                        ((mouth['y'] as num?) ?? 0) / 100 * portrait -
                        portrait * 0.09 +
                        portrait * 0.28 * (1 - v),
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: fade.clamp(0, 1),
                        child: Transform.scale(
                          scale: scale.clamp(0.2, 1),
                          child: Text(
                            _s(treat['emoji']),
                            style: TextStyle(fontSize: portrait * 0.18),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      );

      // ── Рост ──
      final growth = m['growth'] is Map ? _map(m['growth']) : null;
      final growthBox = growth == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SizedBox(
                width: min(win.width * 0.82, 320),
                child: Column(
                  spacing: 5,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: Container(
                        key: const ValueKey('pet-growth'),
                        height: 6,
                        color: web.border,
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: ((growth['frac'] as num?) ?? 0)
                              .toDouble()
                              .clamp(0, 1),
                          child: Container(color: _violet),
                        ),
                      ),
                    ),
                    Text(
                      _s(growth['text']),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: web.text),
                    ),
                  ],
                ),
              ),
            );

      // ── Кормление и забота ──
      final feed = _map(m['feed']);
      final fed = feed['fed'] == true;
      final feedBtn = Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Semantics(
          button: true,
          enabled: !fed,
          hint: feed['needMore'] == null ? null : _s(feed['needMore']),
          child: GestureDetector(
            key: const ValueKey('pet-feed'),
            onTap: fed ? null : () => _act('feed'),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 20),
              decoration: BoxDecoration(
                color: fed ? web.surface : _violet,
                border: Border.all(
                  color: fed ? web.border : _violet,
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              // По ширине текста и по центру строки, как у веба: кнопка не растягивается на всю ширину.
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _s(feed['label']),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: fed ? web.textSecondary : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      Widget hint(Object? v, {Key? key}) => Padding(
        key: key,
        padding: const EdgeInsets.only(top: 3),
        child: Text(
          _s(v),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: web.textSecondary),
        ),
      );
      // «🍪 Feed · 40 ⭐» → значок, слово и цена по отдельности.
      final feedLabel = _s(feed['label']);
      final feedParts = RegExp(r'^(\S+)\s+(.+?)\s*·\s*(.+)$').firstMatch(feedLabel);
      List<PetAction> actions() => [
        PetAction(
          id: 'pet-feed',
          emoji: feedParts?[1] ?? '🍪',
          title: feedParts?[2] ?? feedLabel,
          badge: feedParts?[3],
          alert: feed['needMore'] != null,
          semantics: feedLabel,
          hint: feed['needMore'] == null ? null : _s(feed['needMore']),
          primary: true,
          onTap: fed ? null : () => _act('feed'),
        ),
        for (final c in _list(m['care']))
          PetAction(
            id: 'pet-care-${c['id']}',
            // Прозрачные пузыри на светлой плашке не видны.
            emoji: switch (c['id']) {
              'wash' => '🧼',
              'play' => '🎾', // тот же мячик, что на шкале «Веселье»
              _ => _s(c['emoji']),
            },
            title: _s(c['label']),
            badge: switch (c['id']) {
              'wash' when c['enabled'] != true => '✓',
              _ => null,
            },
            semantics: _s(c['a11y']),
            onTap: c['enabled'] == true ? () => _act('${c['id']}') : null,
          ),
      ];
      final careRow = Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
        child: Row(
          spacing: 8,
          children: [
            for (final c in _list(m['care']))
              Expanded(
                child: Semantics(
                  button: true,
                  enabled: c['enabled'] == true,
                  label: _s(c['a11y']),
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: ValueKey('pet-care-${c['id']}'),
                    onTap: c['enabled'] == true
                        ? () => _act('${c['id']}')
                        : null,
                    child: Opacity(
                      opacity: c['enabled'] == true ? 1 : 0.5,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 56),
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 4,
                        ),
                        decoration: BoxDecoration(
                                color: web.surface,
                                border: Border.all(
                                  color: c['accent'] == true
                                      ? _violet
                                      : web.border,
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 1),
                              child: Text(
                                _s(c['emoji']),
                                style: const TextStyle(fontSize: 24),
                              ),
                            ),
                            Text(
                              _s(c['label']),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: web.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );

      // Locked looks can be previewed, but cannot change the saved companion.
      final skins = _list(m['skins']);
      final index = skins.indexWhere((sk) => sk['id'] == _lookCursor);
      final current = skins.indexWhere((sk) => sk['on'] == true);
      final showing = index >= 0 ? index : max(0, current);
      final shownSkin = skins.isEmpty ? null : skins[showing];
      final previewSpec = showing != current && shownSkin != null
          ? PetSpec.fromJson(shownSkin['still'])
          : null;
      final picture = previewSpec == null
          ? portraitBox
          : SizedBox.square(
              key: const ValueKey('pet-portrait'),
              dimension: portrait,
              child: PetFrames(
                key: ValueKey('pet-preview-${shownSkin!['id']}'),
                spec: previewSpec,
                size: portrait,
                origin: widget.origin,
                still: true,
              ),
            );
      Widget arrow(int delta) {
        final target = skins[(showing + delta) % skins.length];
        return IconButton.filledTonal(
          key: ValueKey(delta < 0 ? 'pet-skin-prev' : 'pet-skin-next'),
          tooltip: _s(target['a11y']),
          icon: Icon(delta < 0 ? Icons.chevron_left : Icons.chevron_right),
          onPressed: () {
            setState(() {
              _lookCursor = _s(target['id']);
            });
            if (target['locked'] != true) _act('skin', [target['id']]);
          },
        );
      }

      final selector = Row(
        key: const ValueKey('pet-look-selector'),
        textDirection: TextDirection.ltr,
        children: [
          if (skins.length > 1) arrow(-1),
          Expanded(
            child: ClipRect(
              child: FittedBox(
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                child: picture,
              ),
            ),
          ),
          if (skins.length > 1) arrow(1),
        ],
      );

      // ── Уровень, совет, шкалы ──
      Widget statusBox(Object? big, Object? small, String key) => Container(
        key: ValueKey(key),
        constraints: const BoxConstraints(minWidth: 112),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        decoration: ChromeArt.aurora(context)
            ? ChromeArt.panel(context)
            : BoxDecoration(
                color: web.surface,
                border: Border.all(color: web.border),
                borderRadius: BorderRadius.circular(15),
              ),
        child: Column(
          children: [
            Text(
              _s(big),
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: web.text,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Text(
                _s(small),
                style: TextStyle(fontSize: 11.5, color: web.textSecondary),
              ),
            ),
          ],
        ),
      );
      final synapse = widget.state == null
          ? const <String>[]
          : SynapseFeed.linesFor(widget.state!);
      final factual = _manualLine == null && _line < synapse.length;
      final phrase =
          _manualLine ?? (factual ? synapse[_line] : _s(m['bubble']));
      final speechBox = _PetSpeech(
        active: widget.active && _foreground,
        text: phrase,
        factual: factual,
        revision: _speechRevision,
      );
      void sayNext() {
        setState(() {
          _speechRevision++;
          if (factual && _line + 1 < synapse.length) {
            _line++;
          } else {
            final data = _data;
            _manualLine = data == null
                ? _s(m['bubble'])
                : pickPetBubble(
                    data,
                    widget.state?.language ?? L.locale,
                    last: phrase,
                  );
          }
        });
      }

      final lookRow = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (shownSkin?['locked'] == true)
            const Icon(Icons.lock_outline, size: 16),
          Flexible(
            child: Text(
              _s(shownSkin?[shownSkin['locked'] == true ? 'a11y' : 'label']),
              key: const ValueKey('pet-current-look'),
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, color: web.text),
            ),
          ),
          if (!cat || widget.state == null) IconButton(
            key: const ValueKey('pet-synapse-next'),
            tooltip: L.t('synapseNextLine'),
            onPressed: sayNext,
            icon: const Icon(Icons.chat_bubble_outline, size: 19),
          ),
        ],
      );
      final advice = m['advice'] is Map ? _map(m['advice']) : null;
      final adviceColor = advice == null
          ? _violet
          : cssColor(advice['color'], _violet);
      final aurora = ChromeArt.aurora(context);
      final body = <Widget>[
        if (aurora)
          PetGemConsole(
            name: headerControls,
            stage:
                '${petStageThresholds.where((n) => (int.tryParse(_s(m['total'])) ?? 0) >= n).length}/${petStageThresholds.length}',
            portrait: selector,
            look: lookRow,
            actions: actions(),
          )
        else ...[
          SizedBox(height: portrait, child: selector),
          lookRow,
        ],
        // У кота вместо случайных фраз — его шкалы: говорит он в окнах победы и поражения.
        if (cat && widget.state != null) _needs(m, web) else speechBox,
        if (!aurora) ...[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              _s(m['stageName']),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: web.text,
              ),
            ),
          ),
          Text(
            _s(m['stageHint']),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: web.textSecondary),
          ),
        ],
        ?growthBox,
        if (!aurora) ...[
          feedBtn,
          if (feed['needMore'] != null)
            hint(feed['needMore'], key: const ValueKey('pet-feed-hint')),
          careRow,
        ],
        // У кота это говорят шкалы и он сам: «Перекормлен» рядом с пустой сытостью только путает.
        if ((!cat || widget.state == null) && m['lookReason'] != null)
          hint(m['lookReason'], key: const ValueKey('pet-look-reason')),
        _PetStages(total: int.tryParse(_s(m['total'])) ?? 0),
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              if (m['profileRank'] is Map)
                _PetRankCard(rank: _map(m['profileRank']))
              else
                statusBox(m['level'], m['levelLabel'], 'pet-level'),
              statusBox(m['total'], m['totalLabel'], 'pet-total'),
            ],
          ),
        ),
        if (advice != null)
          Semantics(
            button: true,
            label: _s(advice['a11y']),
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey('pet-advice'),
              onTap: () => _act('advice'),
              child: Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: web.surface,
                  border: Border.all(color: adviceColor, width: 1.5),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      _s(advice['title']),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: adviceColor,
                      ),
                    ),
                    Text(
                      _s(advice['body']),
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 19 / 13.5,
                        color: web.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              for (final k in _list(m['skills']))
                Container(
                  key: ValueKey('pet-skill-${k['key']}'),
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 14,
                  ),
                  decoration: ChromeArt.aurora(context)
                      ? ChromeArt.panel(context)
                      : BoxDecoration(
                          color: web.surface,
                          border: Border.all(color: web.border),
                          borderRadius: BorderRadius.circular(15),
                        ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                _s(k['label']),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: web.text,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _s(k['value']),
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                  color: cssColor(k['color']),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          height: 7,
                          color: web.border,
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: (((k['value'] as num?) ?? 0) / 100)
                                .clamp(0, 1)
                                .toDouble(),
                            child: Container(color: cssColor(k['color'])),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Expanded(
            child: SingleChildScrollView(
              key: const ValueKey('pet-list'),
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                AuroraReadability.tab(context, PetScreen.route)
                    ? AuroraReadability.bottomGap
                    : FabRules.clearance,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: gapped(body),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
