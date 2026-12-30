import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:lottie/lottie.dart';

import 'synapse_pet.dart';

/// Compact face from the package-owned canonical rig. No result, XP or network
/// event is created by looking at or touching it. Apps own safe route placement.
class SynapseAvatar extends StatefulWidget {
  const SynapseAvatar({
    super.key,
    required this.controller,
    this.onTap,
    this.active = true,
    this.size = 44,
    this.label = 'Synapse',
    this.assetsPackage = 'synapse_pet',
  }) : assert(size >= 32);

  final SynapseController controller;
  final VoidCallback? onTap;
  final bool active;
  final double size;
  final String label;
  final String? assetsPackage;

  @override
  State<SynapseAvatar> createState() => _SynapseAvatarState();
}

class _SynapseAvatarState extends State<SynapseAvatar>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController motion;
  Timer? blink;
  bool foreground = true, reduced = false, tickerAllowed = true;

  bool get shown => widget.active && widget.controller.enabled && foreground;
  bool get animate =>
      shown && tickerAllowed && !reduced && !widget.controller.asleep;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..addListener(_frame);
    widget.controller.addListener(_changed);
    WidgetsBinding.instance.addObserver(this);
  }

  void _frame() {
    if (mounted) setState(() {});
  }

  void _sync() {
    if (animate) {
      if (blink == null) {
        // Finite bursts with no frame scheduling while resting: a tiny header
        // must not keep a whole alarm app rendering continuously.
        motion.forward(from: 0);
        blink = Timer.periodic(const Duration(seconds: 5), (_) {
          if (animate) motion.forward(from: 0);
        });
      }
    } else {
      blink?.cancel();
      blink = null;
      motion.stop();
    }
  }

  void _changed() {
    _sync();
    _frame();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    tickerAllowed = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didUpdateWidget(covariant SynapseAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    _sync();
    _frame();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_changed);
    blink?.cancel();
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!shown) return SizedBox.square(dimension: widget.size);
    final value = animate ? motion.value : 0.0;
    final pose = widget.controller.pose;
    final happy = {
      SynapsePose.happy,
      SynapsePose.wave,
      SynapsePose.play,
      SynapsePose.eat,
    }.contains(pose);
    final closed = widget.controller.asleep ||
        (!happy && animate && value >= .45 && value < .75);
    final file = closed
        ? 'head-sleep.png'
        : happy
            ? 'head-happy.png'
            : 'head.png';
    return Semantics(
      button: true,
      label: widget.label,
      child: Tooltip(
        message: widget.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (!shown) return;
            widget.controller.greet();
            widget.onTap?.call();
          },
          child: SizedBox.square(
            dimension: widget.size,
            child: Transform.translate(
              offset: Offset(math.sin(value * math.pi * 2) * 1.2, 0),
              child: Transform.rotate(
                angle: math.sin(value * math.pi * 2) * .035,
                child: ExcludeSemantics(
                  child: widget.controller.look.coat != null && widget.assetsPackage != null
                      ? SynapseFace(
                          pose: closed ? 'front-lie-sleep' : happy ? SynapsePose.happy : SynapsePose.idle,
                          coat: widget.controller.look.coat!,
                          size: widget.size)
                      : Image.asset(
                    'assets/synapse/images/synapse/$file',
                    package: widget.assetsPackage,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    errorBuilder: (_, error, stack) =>
                        const Icon(Icons.error_outline),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Голова перекрашенного кота: неподвижный кадр позы, вырезанный по мордочке.
/// Годится и сама по себе — для кнопки в шапке, где свой контроллер не нужен.
class SynapseFace extends StatefulWidget {
  const SynapseFace({super.key, this.pose = SynapsePose.idle, this.coat, this.wear, this.look = SynapseLook.neutral, required this.size});
  final String pose;
  /// null — родной лиловый.
  final Color? coat;
  final String? wear;

  /// Грязь и грусть от ухода; вес на мордочке не показываем.
  final SynapseLook look;
  final double size;
  @override
  State<SynapseFace> createState() => _SynapseFaceState();
}

class _SynapseFaceState extends State<SynapseFace> {
  LottieComposition? shown;
  Rect crop = Rect.zero;
  int request = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    load();
  }

  @override
  void didUpdateWidget(covariant SynapseFace old) {
    super.didUpdateWidget(old);
    if (old.pose != widget.pose || old.coat != widget.coat || old.wear != widget.wear || old.look != widget.look) load();
  }

  void load() {
    final id = ++request, pose = widget.pose, worn = widget.wear ?? widget.look.wear;
    var sync = true;
    SynapseAssets.provider('assets/synapse/synapse-$pose.json',
            bundle: DefaultAssetBundle.of(context), look: widget.look.copyWith(weight: 0, coat: widget.coat, wear: widget.wear).stepped)
        .load()
        .then((c) {
      if (!mounted || id != request) return;
      void apply() {
        shown = c;
        // Где голова на холсте 512×512: у спящего она ниже.
        crop = Rect.fromLTWH(176, pose == 'front-lie-sleep' ? 206 : 128, 264, 264);
        // Колпак выше усиков, бабочка ниже подбородка: кадр шире, чтобы вещь не срезало.
        if (worn == SynapseWear.partyHat) crop = Rect.fromLTWH(crop.left - 14, crop.top - 28, 292, 292);
        if (worn == SynapseWear.bowTie) crop = Rect.fromLTWH(crop.left - 6, crop.top, 276, 276);
      }

      sync ? apply() : setState(apply);
    }).catchError((Object _) {});
    sync = false;
  }

  @override
  Widget build(BuildContext context) {
    final c = shown;
    // Размер свой и до загрузки: внутри колонки высота не ограничена.
    if (c == null) return SizedBox.square(dimension: widget.size);
    final k = widget.size / crop.width;
    return SizedBox.square(
      dimension: widget.size,
      child: ClipRect(
        child: Stack(children: [
        Positioned(
          left: -crop.left * k,
          top: -crop.top * k,
          width: 512 * k,
          height: 512 * k,
          child: Lottie(composition: c, controller: const AlwaysStoppedAnimation(.02),
              animate: false,
              delegates: LottieDelegates(values: [
                // Только голова: лапы, хвост и тень в кадр не лезут.
                for (final n in const ['gem', 'legFL', 'legFR', 'legBL', 'legBR', 'body', 'tail', 'shadow'])
                  ValueDelegate.transformOpacity([n], value: 0),
              ])),
        ),
        ]),
      ),
    );
  }
}
