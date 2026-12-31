/// Synapse pet for Flutter apps: the Lottie rig, a speech bubble with fact-grounded lines,
/// "Next" to page through them, sleep and wake with real lie-down / get-up transitions.
///
/// © 2026 Denis Onosov (ODV999). All rights reserved. Proprietary — not open source; any use only under
/// written agreement with the copyright holder (see LICENSE of the repository that ships this file).
///
/// The app gives two things: the facts of a saved game ([SynapseController.onGameSaved]) and a place
/// on screen. Everything else — what to say, which pose, when to stay silent — is here, the same for
/// PsyGames, Smart Alarm and Chess & Go.
///
/// Assets are owned by this package. Consumers pin its Git revision and copy no poses.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:lottie/lottie.dart';
import 'package:synapse_advisor/synapse_advisor.dart';
import 'packed_assets.dart';
import 'src/care.dart';
import 'src/look.dart';

export 'package:synapse_advisor/synapse_advisor.dart';
export 'synapse_avatar.dart';
export 'companion_view.dart';
export 'packed_assets.dart';
export 'src/age.dart' show SynapseAge;
export 'src/care.dart';
export 'src/life.dart';
export 'src/look.dart';
export 'src/needs.dart';
export 'speech.dart';

/// Which way the pet looks. Front for a pet sitting on a screen, side for walking across it.
enum SynapseView { front, side }

/// Poses that exist in the rig. Transitions (lie-down, get-up) are played once, the rest loop.
class SynapsePose {
  static const idle = 'idle',
      walk = 'walk',
      happy = 'happy',
      jump = 'jump',
      wave = 'wave',
      look = 'look',
      eat = 'eat',
      sad = 'sad',
      think = 'think',
      play = 'play',
      wash = 'wash',
      toilet = 'toilet',
      dance = 'dance',
      work = 'work',
      dig = 'dig',
      lick = 'lick',
      bath = 'bath',
      meditate = 'meditate',
      phone = 'phone',
      stroke = 'stroke';

  /// Нарисованы в одном ракурсе: одинаковы для обоих видов.
  static const single = {wash, toilet, dance, work, dig, lick, bath, meditate, phone};
  static const lieDown = 'lie-down', sleep = 'sleep', getUp = 'get-up';
  static const once = {lieDown, getUp, jump};
}

/// State of one pet on screen. Holds the line queue and the pose; persists nothing by itself —
/// the app stores [memory] per profile (`memory.toJson()`).
class SynapseController extends ChangeNotifier {
  SynapseController({
    required this.advisor,
    AdvisorMemory? memory,
    bool enabled = true,
    this.onLine,
    this.paraphraser,
    SynapseCare? care,
    this.onCare,
    this.clock = DateTime.now,
  })  : memory = memory ?? AdvisorMemory(),
        _care = care,
        _enabled = enabled {
    _syncLook();
  }

  /// Уход по единым правилам [SynapseCareRules]. С ним вес, грязь и грусть считаются сами:
  /// [feed], [wash], [bath], [play] и [onGameSaved] отмечаются здесь, цвет остаётся за приложением.
  /// null — вид задаёт приложение через [look].
  SynapseCare? get care => _care;
  set care(SynapseCare? v) {
    if (_disposed) return;
    _care = v;
    refreshCare();
  }

  SynapseCare? _care;

  /// Уход изменился — сохрани `care.toJson()`.
  final void Function(SynapseCare care)? onCare;
  final DateTime Function() clock;

  /// Время идёт и без нажатий: позови, когда приложение или экран кота открылись снова.
  void refreshCare() {
    if (_disposed) return;
    if (_syncLook()) notifyListeners();
  }

  bool _syncLook() {
    final next = _care?.look(clock(), base: _look).stepped;
    if (next == null || next == _look) return false;
    _look = next;
    return true;
  }

  void _tend(SynapseCare Function(SynapseCare care, DateTime now) change) {
    final was = _care;
    if (_disposed || was == null) return;
    final next = change(was, clock());
    _care = next;
    onCare?.call(next);
  }

  /// Сначала движение, новый вид — когда оно закончится или его перебьют.
  void _careAct(String pose, Duration d, SynapseCare Function(SynapseCare care, DateTime now) change) {
    if (_disposed || !_enabled) return;
    _playFor(pose, d);
    _tend(change);
  }

  final Advisor advisor;
  final AdvisorMemory memory;

  /// Called when a line is shown — the app may voice it (off by default in the apps).
  final void Function(Line line)? onLine;

  /// Stage 2: brainkit rephrase of the chosen lines (null = core lines only). Build it with
  /// [SynapseController.brainkit] and the app's token; the lines wait at most its timeout.
  final Paraphraser? paraphraser;

  int _generation = 0;
  bool _disposed = false;

  bool _enabled;
  List<Line> _lines = const [];
  int _index = 0;
  String _pose = SynapsePose.idle;
  bool _asleep = false;

  SynapseLook _look = SynapseLook.neutral;

  /// Как кот выглядит от ухода. Новый вес набирается плавно, прямо на экране.
  SynapseLook get look => _look;
  set look(SynapseLook v) {
    final next = v.stepped;
    if (_disposed || next == _look) return;
    _look = next;
    notifyListeners();
  }

  bool get enabled => _enabled;
  String get pose => _pose;
  bool get asleep => _asleep;
  Line? get current => _index < _lines.length ? _lines[_index] : null;
  bool get hasNext => _index + 1 < _lines.length;

  set enabled(bool v) {
    if (_disposed || v == _enabled) return;
    _invalidate();
    _enabled = v;
    if (!_asleep) _pose = SynapsePose.idle;
    notifyListeners();
  }

  void _invalidate() {
    _generation++;
    _back?.cancel();
    _back = null;
    _lines = const [];
    _index = 0;
  }

  /// A game was saved as a NEW record (not a duplicate, not a demo). The pet reacts with up to three
  /// lines. Cancelled replies never return or change the anti-repeat memory.
  Future<void> onGameSaved(SessionFact fact, List<SessionFact> history,
      {required GameInfo game, List<GameInfo> catalog = const []}) async {
    _tend((c, now) => c.played(now)); // сыгранная партия — тоже игра с котом
    refreshCare();
    if (_disposed || !_enabled) return;
    _invalidate();
    final gen = _generation;
    if (!_asleep) _pose = SynapsePose.idle;
    notifyListeners();
    final pendingMemory = AdvisorMemory.fromJson(memory.toJson());
    var lines = advisor.react(fact, history,
        game: game, catalog: catalog, memory: pendingMemory);
    if (lines.isEmpty) return;
    final p = paraphraser;
    // A generic finished result is not a win. Keep its neutral wording local: the
    // model's name/number validator alone cannot guarantee winner semantics.
    if (p != null && fact.outcome != Outcome.finished) {
      lines = await Future.wait(
          [for (final l in lines) p.rephrase(l, advisor.locale)]);
    }
    if (_disposed || gen != _generation || !_enabled) return;
    memory.replaceWith(pendingMemory);
    _lines = lines;
    _index = 0;
    _asleep = false;
    _pose = poseFor(lines.first);
    onLine?.call(lines.first);
    if (!_disposed && gen == _generation && _enabled) notifyListeners();
  }

  /// Show the next line, or close the bubble after the last one.
  void next() {
    if (_disposed || !_enabled) return;
    final gen = _generation;
    if (hasNext) {
      _index++;
      _pose = poseFor(_lines[_index]);
      onLine?.call(_lines[_index]);
    } else {
      dismiss();
      return;
    }
    if (!_disposed && gen == _generation && _enabled) notifyListeners();
  }

  /// Paraphraser on the shared brainkit with package:http. [token] — the app's own token
  /// (one key per app, passed at build time).
  static Paraphraser brainkit(String token, {String? install}) => Paraphraser(
        token: token,
        install: install,
        post: (url, headers, body) async {
          final r = await http.post(url, headers: headers, body: body);
          return r.statusCode == 200 ? r.body : null;
        },
      );

  void dismiss() {
    if (_disposed) return;
    _invalidate();
    _syncLook();
    if (!_asleep) _pose = SynapsePose.idle;
    notifyListeners();
  }

  /// Cancel speech and in-flight replies when the route/background/consent changes.
  void cancel() => dismiss();

  // ---- Direct commands (no facts, no advisor, no network, no progress) ----
  // For a pet screen and the apps' debug/QA screens: show a pose for a moment and come back to idle.
  // They never invent a game result — speech after a game goes only through [onGameSaved].

  Timer? _back;

  /// How long greeting and food play before the pet returns to idle.
  // Ровно один полный цикл позы: 84, 110, 130, 110 и 150 кадров по 30 в секунду.
  static const greetFor = Duration(milliseconds: 2800);
  static const feedFor = Duration(milliseconds: 3667);

  static const strokeFor = Duration(seconds: 5);
  static const playFor = Duration(milliseconds: 4334);
  static const washFor = Duration(milliseconds: 3667);
  static const toiletFor = Duration(seconds: 5);
  static const danceFor = Duration(seconds: 4);
  static const workFor = Duration(seconds: 6);
  static const digFor = Duration(seconds: 6);
  static const lickFor = Duration(seconds: 5);
  static const bathFor = Duration(milliseconds: 5500);
  static const meditateFor = Duration(seconds: 6);
  static const phoneFor = Duration(seconds: 6);

  /// Back to idle at once; cancels speech, greeting/food and pending replies.
  void idle() {
    if (_disposed) return;
    _invalidate();
    if (_asleep) return; // a sleeping pet stays asleep; call [wake]
    _pose = SynapsePose.idle;
    _syncLook();
    notifyListeners();
  }

  /// Wave hello, then idle. Wakes a sleeping pet first.
  void greet() => _playFor(SynapsePose.wave, greetFor);

  /// Рука трижды гладит по голове: жмурится, тянется под ладонь, летят сердечки. Будит спящего.
  void stroke() => _careAct(SynapsePose.stroke, strokeFor, (c, now) => c.petted(now));

  /// Eat, then idle. Wakes a sleeping pet first.
  void feed() => _careAct(SynapsePose.eat, feedFor, (c, now) => c.fed(now));

  /// Play with the ball, then idle. No facts, rewards or network requests.
  void play() => _careAct(SynapsePose.play, playFor, (c, now) => c.played(now));

  /// Groom, then idle. Uses the same cancellation lifecycle as greeting/food.
  void wash() => _careAct(SynapsePose.wash, washFor, (c, now) => c.washed(now));

  /// Use the litter tray, then idle.
  void toilet() => _playFor(SynapsePose.toilet, toiletFor);

  /// Танцует в чёрных очках.
  void dance() => _playFor(SynapsePose.dance, danceFor);

  /// Печатает за ноутбуком.
  void work() => _playFor(SynapsePose.work, workFor);

  /// Копает лопатой и находит кристалл.
  void dig() => _playFor(SynapsePose.dig, digFor);

  /// Подходит к стеклу и облизывает экран.
  void lick() => _playFor(SynapsePose.lick, lickFor);

  /// Ванна с пеной. Без [care] чистоту меняет приложение: после ванны поставь [look] с `dirt: 0`.
  void bath() => _careAct(SynapsePose.bath, bathFor, (c, now) => c.washed(now));

  /// Медитирует на летающей подушке.
  void meditate() => _playFor(SynapsePose.meditate, meditateFor);

  /// Сидит в телефоне.
  void phone() => _playFor(SynapsePose.phone, phoneFor);

  void _playFor(String pose, Duration d) {
    if (_disposed || !_enabled) return;
    _invalidate();
    final gen = _generation;
    _asleep = false;
    _pose = pose;
    _syncLook();
    notifyListeners();
    _back = Timer(d, () {
      if (!_disposed &&
          _enabled &&
          gen == _generation &&
          _pose == pose &&
          !_asleep) {
        _pose = SynapsePose.idle;
        _syncLook();
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _invalidate();
    _pose = SynapsePose.idle;
    super.dispose();
  }

  /// Lie down and fall asleep (plays the lie-down transition, then the sleep loop).
  void sleep() {
    if (_disposed || !_enabled) return;
    _invalidate();
    if (_asleep) return;
    _asleep = true;
    _pose = SynapsePose.lieDown;
    _syncLook();
    notifyListeners();
  }

  /// Wake up and get up (get-up transition, then idle).
  void wake() {
    if (_disposed || !_enabled) return;
    _invalidate();
    if (!_asleep) return;
    _asleep = false;
    _pose = SynapsePose.getUp;
    notifyListeners();
  }

  /// A one-shot pose finished: move on to its loop.
  void transitionDone() {
    if (_disposed || !_enabled) return;
    if (_pose == SynapsePose.lieDown) {
      _pose = SynapsePose.sleep;
    } else if (_pose == SynapsePose.getUp || _pose == SynapsePose.jump) {
      _pose = current == null ? SynapsePose.idle : poseFor(current!);
    } else {
      return;
    }
    notifyListeners();
  }

  /// What the pet does while saying a line.
  static String poseFor(Line l) => switch (l.kind) {
        LineKind.praise => SynapsePose.happy,
        LineKind.support => SynapsePose.sad,
        LineKind.nextStep => SynapsePose.wave,
        LineKind.technique => SynapsePose.think,
      };
}

/// Labels the widget shows. Built in for every language Synapse speaks; an app may pass its own.
class SynapseLabels {
  const SynapseLabels(
      {required this.next,
      required this.close,
      this.assetError = 'Unable to load Synapse'});
  final String next, assetError;
  final String close;
  static const ru = SynapseLabels(
      next: 'Дальше',
      close: 'Закрыть',
      assetError: 'Не удалось загрузить Синапса');
  static const en = SynapseLabels(next: 'Next', close: 'Close');
  static const all = <String, SynapseLabels>{
    'en': en,
    'ru': ru,
    'es': SynapseLabels(
        next: 'Siguiente',
        close: 'Cerrar',
        assetError: 'No se pudo cargar a Synapse'),
    'pt': SynapseLabels(
        next: 'Próximo',
        close: 'Fechar',
        assetError: 'Não foi possível carregar o Synapse'),
    'de': SynapseLabels(
        next: 'Weiter',
        close: 'Schließen',
        assetError: 'Synapse konnte nicht geladen werden'),
    'fr': SynapseLabels(
        next: 'Suivant',
        close: 'Fermer',
        assetError: 'Impossible de charger Synapse'),
    'it': SynapseLabels(
        next: 'Avanti',
        close: 'Chiudi',
        assetError: 'Impossibile caricare Synapse'),
    'ja': SynapseLabels(
        next: '次へ',
        close: '閉じる',
        assetError: 'Synapseを読み込めませんでした'),
    'ko': SynapseLabels(
        next: '다음',
        close: '닫기',
        assetError: 'Synapse를 불러오지 못했어요'),
    'zh': SynapseLabels(
        next: '下一条',
        close: '关闭',
        assetError: '无法加载 Synapse'),
    'zh-Hant': SynapseLabels(
        next: '下一則',
        close: '關閉',
        assetError: '無法載入 Synapse'),
    'tr': SynapseLabels(
        next: 'İleri',
        close: 'Kapat',
        assetError: 'Synapse yüklenemedi'),
    'vi': SynapseLabels(
        next: 'Tiếp',
        close: 'Đóng',
        assetError: 'Không tải được Synapse'),
    'ar': SynapseLabels(
        next: 'التالي',
        close: 'إغلاق',
        assetError: 'تعذّر تحميل Synapse'),
    'hi': SynapseLabels(
        next: 'आगे',
        close: 'बंद करें',
        assetError: 'Synapse लोड नहीं हो सका'),
    'id': SynapseLabels(
        next: 'Lanjut',
        close: 'Tutup',
        assetError: 'Synapse gagal dimuat'),
    'pl': SynapseLabels(
        next: 'Dalej',
        close: 'Zamknij',
        assetError: 'Nie udało się wczytać Synapse'),
    'th': SynapseLabels(
        next: 'ถัดไป',
        close: 'ปิด',
        assetError: 'โหลด Synapse ไม่สำเร็จ'),
  };

  /// Any spelling of the code works, see [synapseLocale]; an unknown language gets English.
  static SynapseLabels of(String locale) => all[synapseLocale(locale)] ?? en;
}

/// The pet with its bubble. Takes the space it is given; the bubble sits above the pet and never
/// covers anything outside this widget, so the app decides where it is safe to show it.
class SynapsePet extends StatelessWidget {
  const SynapsePet({
    super.key,
    required this.controller,
    this.assetsDir = 'assets/synapse',
    this.assetsPackage = 'synapse_pet',
    this.view = SynapseView.front,
    this.size = 160,
    this.labels,
    this.animationBuilder,
  });

  final SynapseController controller;
  final String assetsDir;

  /// Package that holds the poses. Default — this package itself, so apps copy nothing.
  /// Pass null only if an app deliberately ships its own poses under [assetsDir].
  final String? assetsPackage;
  final SynapseView view;
  final double size;
  final SynapseLabels? labels;

  /// Replaces the Lottie player (tests, or an app that draws the pet itself).
  final Widget Function(
          BuildContext context, String pose, VoidCallback onOnceDone)?
      animationBuilder;

  String _file(String pose) {
    if (SynapsePose.single.contains(pose)) return '$assetsDir/synapse-$pose.json';
    // сон — это лежачий риг: у него свои файлы (synapse-front-lie-*, synapse-lie-*)
    if (pose == SynapsePose.sleep) {
      return '$assetsDir/${view == SynapseView.side ? 'synapse-lie' : 'synapse-front-lie'}-sleep.json';
    }
    return '$assetsDir/${view == SynapseView.side ? 'synapse-side' : 'synapse'}-$pose.json';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.enabled) return SizedBox(width: size, height: size);
        final pose = controller.pose;
        final generation = controller._generation;
        final line = controller.current;
        final l = labels ?? SynapseLabels.of(controller.advisor.locale);
        void done() {
          if (controller.pose == pose && controller._generation == generation) {
            controller.transitionDone();
          }
        }

        final anim = animationBuilder?.call(context, pose, done) ??
            _LottiePose(
                file: _file(pose),
                look: controller.look,
                package: assetsPackage,
                errorText: l.assetError,
                once: SynapsePose.once.contains(pose),
                onDone: done);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (line != null)
              _Bubble(
                  line: line,
                  hasNext: controller.hasNext,
                  labels: l,
                  onNext: controller.next,
                  onClose: controller.dismiss),
            SizedBox(width: size, height: size, child: anim),
          ],
        );
      },
    );
  }
}

/// Одно движение без контроллера и реплик: приложение само решает, что и когда играть.
/// [motion] — имя набора: `idle`, `side-walk`, `dance`, `sleep-back`… Смена движения и веса — плавная.
class SynapseMotion extends StatelessWidget {
  const SynapseMotion(
      {super.key,
      required this.motion,
      required this.size,
      this.look = SynapseLook.neutral,
      this.still = false,
      this.once = false,
      this.onDone});
  final String motion;
  final double size;
  final SynapseLook look;

  /// Первый кадр без движения.
  final bool still;

  /// Сыграть один раз и замереть, затем [onDone].
  final bool once;
  final VoidCallback? onDone;

  /// Длина одного круга движения. Держать движение на экране стоит целое число кругов.
  static const cycles = <String, Duration>{
    'idle': Duration(seconds: 5),
    SynapsePose.wave: SynapseController.greetFor,
    SynapsePose.eat: SynapseController.feedFor,
    SynapsePose.play: SynapseController.playFor,
    SynapsePose.wash: SynapseController.washFor,
    SynapsePose.toilet: SynapseController.toiletFor,
    SynapsePose.dance: SynapseController.danceFor,
    SynapsePose.work: SynapseController.workFor,
    SynapsePose.dig: SynapseController.digFor,
    SynapsePose.lick: SynapseController.lickFor,
    SynapsePose.bath: SynapseController.bathFor,
    SynapsePose.meditate: SynapseController.meditateFor,
    SynapsePose.phone: SynapseController.phoneFor,
    SynapsePose.stroke: SynapseController.strokeFor,
  };

  @override
  Widget build(BuildContext context) {
    final pose = SizedBox.square(
        dimension: size,
        child: _LottiePose(
            file: 'assets/synapse/synapse-$motion.json',
            look: look.stepped,
            package: 'synapse_pet',
            errorText: SynapseLabels.of('en').assetError,
            once: once,
            onDone: onDone ?? () {}));
    return MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still || MediaQuery.disableAnimationsOf(context)), child: pose);
  }
}

class _LottiePose extends StatefulWidget {
  const _LottiePose(
      {required this.file,
      required this.look,
      required this.errorText,
      this.package,
      required this.once,
      required this.onDone});
  final String file, errorText;
  final SynapseLook look;
  final String? package;
  final bool once;
  final VoidCallback onDone;

  @override
  State<_LottiePose> createState() => _LottiePoseState();
}

class _LottiePoseState extends State<_LottiePose>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  AssetBundle? _bundle;
  bool _reduceMotion = false;

  /// Что на экране сейчас. Прежняя поза остаётся, пока новая собирается: пустого кадра нет.
  LottieComposition? _shown;
  _LottiePose? _shownFor;
  bool _failed = false;
  int _request = 0, _playback = 0;
  Timer? _handoff;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    final bundle = DefaultAssetBundle.of(context);
    final motionChanged = reduced != _reduceMotion;
    _reduceMotion = reduced;
    if (bundle != _bundle) {
      _bundle = bundle;
      _load();
    } else if (motionChanged && _shown != null) {
      _play();
    }
  }

  @override
  void didUpdateWidget(covariant _LottiePose old) {
    super.didUpdateWidget(old);
    if (old.file != widget.file || old.package != widget.package || old.look != widget.look) _load();
  }

  /// [settled] — вес уже набран, нужна та же поза без перехода.
  void _load({bool settled = false}) {
    final request = ++_request;
    _handoff?.cancel();
    final target = widget, was = _shownFor;
    final from = !settled &&
            !_reduceMotion &&
            !target.once &&
            was != null &&
            was.look.weight != target.look.weight
        ? was.look.weight
        : null;
    var sync = true;
    SynapseAssets.provider(target.file,
            package: target.package,
            bundle: _bundle,
            look: target.look,
            weightFrom: from)
        .load()
        .then((comp) {
      if (!mounted || request != _request) return;
      if (comp.images.values.any((image) => image.loadedImage == null)) {
        throw StateError('Synapse image is missing');
      }
      void show() {
        void apply() {
          _failed = false;
          _shown = comp;
          _shownFor = target;
          _c.duration = comp.duration;
          _play(growing: from != null);
        }

        sync ? apply() : setState(apply);
      }

      // Жест почти доигран — даём закончить, иначе лапа прыгнет на место.
      final left = was != null && !was.once && was.file != target.file && _c.isAnimating
          ? _c.duration! * (1 - _c.value)
          : Duration.zero;
      if (left > Duration.zero && left < const Duration(milliseconds: 700)) {
        _handoff = Timer(left, () {
          if (mounted && request == _request) show();
        });
      } else {
        show();
      }
    }).catchError((Object _) {
      if (!mounted || request != _request) return;
      sync ? _failed = true : setState(() => _failed = true);
    });
    sync = false;
  }

  void _play({bool growing = false}) {
    final playback = ++_playback, shown = _shownFor!;
    // Смотрим на показанную позу, а не на заказанную: иначе новая «доиграет» раньше, чем появится.
    void finished() {
      if (!mounted || playback != _playback) return;
      if (growing) {
        _load(settled: true);
      } else if (widget.file == shown.file) {
        widget.onDone();
      }
    }

    _c.stop();
    if (_reduceMotion) {
      _c.value = shown.once ? 1 : 0;
      if (shown.once || growing) {
        WidgetsBinding.instance.addPostFrameCallback((_) => finished());
      }
    } else if (shown.once || growing) {
      _c.forward(from: 0).then((_) => finished());
    } else {
      _c.value = 0;
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _request++;
    _playback++;
    _handoff?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Center(
          child: Tooltip(
              message: widget.errorText,
              child: Semantics(
                  label: widget.errorText,
                  liveRegion: true,
                  child: Icon(Icons.broken_image_outlined,
                      key: const Key('synapse-asset-error'),
                      color: Theme.of(context).colorScheme.error))));
    }
    final shown = _shown;
    if (shown == null) return const SizedBox.expand();
    return Lottie(composition: shown, controller: _c, fit: BoxFit.contain);
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(
      {required this.line,
      required this.hasNext,
      required this.labels,
      required this.onNext,
      required this.onClose});
  final Line line;
  final bool hasNext;
  final SynapseLabels labels;
  final VoidCallback onNext;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 280),
      child: Semantics(
        liveRegion: true,
        child: Material(
          color: theme.colorScheme.surfaceContainerHighest,
          elevation: 2,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(line.text, style: theme.textTheme.bodyMedium),
                // перенос, а не ряд: при крупном шрифте на 320 px два текста кнопок не влезают в строку
                Wrap(
                  alignment: WrapAlignment.end,
                  children: [
                    TextButton(onPressed: onClose, child: Text(labels.close)),
                    if (hasNext)
                      TextButton(onPressed: onNext, child: Text(labels.next)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Convenience: a timer that puts the pet to sleep after [idle] without games, for screens where
/// the pet lives (e.g. the Pet tab). Call [touch] on any interaction.
class SynapseNap {
  SynapseNap(this.controller, {this.idle = const Duration(minutes: 3)});
  final SynapseController controller;
  final Duration idle;
  Timer? _t;

  void touch() {
    _t?.cancel();
    if (controller.asleep) controller.wake();
    _t = Timer(idle, controller.sleep);
  }

  void dispose() => _t?.cancel();
}
