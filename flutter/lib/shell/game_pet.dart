import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

import 'pet_cat.dart';
import 'shared_state.dart';

/// ПИТОМЕЦ В ШАПКЕ НАТИВНОЙ ИГРЫ.
///
/// 🔴 ЧТО ЧИНИТ. Замер 23.09.2026: на перенесённых экранах питомца не было
/// вовсе — `grep pet` по `flutter/lib/shell` давал ноль. Он живёт в веб-половине
/// и пропадал ровно в тот момент, когда человек входил в игру, то есть уже на
/// 36 экранах из 100. Для игрока это выглядит как «питомец исчез», а не как
/// «этот экран переписали».
///
/// 🟢 И ЭТО НЕ СТОИТ НИ БАЙТА ВЕСА. Гибрид уже несёт веб-сборку целиком, а
/// [AssetServer] раздаёт `webp` — значит кадры лежат в приложении и берутся по
/// `http://127.0.0.1:<порт>/assets/images/pet/<облик>/<вид><N>.webp`. Класть их
/// второй раз в ассеты Flutter было бы 4,2 МБ впустую (весь питомец — 15,5 МБ).
/// ⚠️ Отсюда условие: без адреса сервера питомца не показываем — [origin] не
/// имеет умолчания нарочно, чтобы «забыл передать» не превратилось в тихо
/// пустой кружок.
///
/// Соответствие настроения и вида — то же, что в `GamePet.tsx`:
///   верное действие → `jump` · уровень взят → `wave` · ошибка → `sleep`
/// Расходиться нельзя: человек видит обе половины в одном приложении.
enum PetMood { idle, good, bad, win }

const _look = {
  PetMood.idle: 'idle',
  PetMood.good: 'jump',
  PetMood.win: 'wave',
  PetMood.bad: 'sleep',
};

/// Сколько держится реакция, прежде чем вернуться в покой. Числа из `GamePet.tsx`.
const _holdMs = {PetMood.good: 700, PetMood.bad: 900, PetMood.win: 1600};

const _ring = {
  PetMood.idle: Color(0xFFA78BFA),
  PetMood.good: Color(0xFF34D399),
  PetMood.bad: Color(0xFF94A3B8),
  PetMood.win: Color(0xFFFBBF24),
};

/// ГДЕ ВЗЯТЬ КАДРЫ И СОСТОЯНИЕ — СТАВИТ ОБОЛОЧКА, ОДИН РАЗ.
///
/// ⚠️ Иначе каждый из 36 экранов передавал бы адрес сервера и общую память в
/// каркас руками, и тридцать седьмой забыл бы. Каркас берёт их отсюда; не
/// поставлены — питомца просто нет, и это видно по [PetHost.ready].
class PetHost {
  PetHost._();
  static SharedState? state;
  static String? origin;
  static ValueListenable<int>? assetRevision;
  static bool get ready => state != null && origin != null;
  static Object? _owner;

  /// Корневой хост может смениться, сохранив те же state/server. Старый
  /// dispose не должен стереть привязку нового хоста по совпадению полей.
  static void bind(Object owner, SharedState memory, String assetOrigin, ValueListenable<int> revision) {
    _owner = owner;
    state = memory;
    origin = assetOrigin;
    assetRevision = revision;
  }

  static void unbind(Object owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    assetRevision = null;
    state = null;
    origin = null;
  }

  static const _unchanged = AlwaysStoppedAnimation<int>(0);

  /// Retry только внутреннего Image: настроение, кадр, таймеры и prefs остаются.
  static Widget retryingImage(String imageOrigin, String url, Widget Function(Key key) image) =>
      ValueListenableBuilder<int>(
        valueListenable: origin == imageOrigin ? assetRevision ?? _unchanged : _unchanged,
        builder: (_, revision, _) => image(ValueKey((url, revision))),
      );
}

class GamePet extends StatefulWidget {
  const GamePet({
    super.key,
    required this.state,
    required this.origin,
    this.mood = PetMood.idle,
    this.size = 46,
    this.errorPlaceholder,
    this.focusFace = false,
    this.framelessFace = false,
  });

  final SharedState state;

  /// Адрес встроенного сервера раздачи. Без него кадров взять неоткуда.
  final String origin;

  final PetMood mood;
  final double size;
  final bool focusFace;
  final bool framelessFace;
  static const headerSize = 42.0;
  static Color get idleRing => _ring[PetMood.idle]!;
  /// Optional visible fallback for navigation; gameplay keeps its quiet default.
  final Widget? errorPlaceholder;

  /// Включён ли питомец у человека. Ключ общий с веб-половиной.
  static bool enabled(SharedState s) => s.get('${SharedState.prefix}pet_on') != 'false';

  /// Выбранный облик — `getPetSkinChoice` + `resolvePetSkin` веба: робот и созвездие как есть,
  /// всё прочее — кот. ⚠️ Выбор `auto` (эволюция по стадии) тоже значит кот: в путь он шёл
  /// как есть, и `/assets/images/pet/auto/…` давал пустой кружок (замер 07.10.2026).
  static String skin(SharedState s) {
    final v = s.get('${SharedState.prefix}pet_skin');
    return v == 'robot' || v == 'constellation' ? v! : 'cat';
  }

  /// Кадр по исходному имени веба — сервер раздачи найдёт его без хеша экспорта
  /// (`AssetServer.unhashedIndex`).
  static String frameUrl(String origin, SharedState s, PetMood mood) =>
      '$origin/assets/images/pet/${skin(s)}/${_look[mood]}0.webp';

  /// Losing a round uses the cat's actual sad pose. Other skins retain the
  /// available quiet reaction, and the in-game tap reactions stay unchanged.
  static String retryFrameUrl(String origin, SharedState s) => skin(s) == 'cat'
      ? '$origin/assets/images/pet/cat/sad0.webp'
      : frameUrl(origin, s, PetMood.bad);

  @visibleForTesting
  static List<String> frameUrlsForTest(SharedState s) =>
      [for (final m in PetMood.values) frameUrl('http://127.0.0.1', s, m)];

  @override
  State<GamePet> createState() => _GamePetState();
}

class _GamePetState extends State<GamePet> {
  PetMood _shown = PetMood.idle;

  @override
  void didUpdateWidget(GamePet old) {
    super.didUpdateWidget(old);
    if (widget.mood == old.mood || widget.mood == PetMood.idle) return;
    setState(() => _shown = widget.mood);
    final hold = _holdMs[widget.mood] ?? 700;
    Future.delayed(Duration(milliseconds: hold), () {
      // ⚠️ Экран мог закрыться, пока держалась реакция: без проверки это
      // исключение в журнале на каждой быстро закрытой игре.
      if (mounted) setState(() => _shown = PetMood.idle);
    });
  }

  static const _face = {
    PetMood.idle: 'idle',
    PetMood.good: 'happy',
    PetMood.win: 'happy',
    PetMood.bad: 'front-lie-sleep',
  };

  /// Векторный кот: мордочка — в шапках, целиком — в кружке.
  Widget _cat() {
    if (widget.focusFace && widget.framelessFace) {
      return PetCatFace(state: widget.state, motion: _face[_shown]!, size: widget.size);
    }
    // Внутри кольца 2 px с каждой стороны; углы мордочки в круг не помещаются — чуть меньше.
    final inner = widget.size - 4;
    return Container(
      width: widget.size,
      height: widget.size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _ring[_shown]!, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: widget.focusFace
          ? PetCatFace(state: widget.state, motion: _face[_shown]!, size: inner * .86)
          : PetCatBody(state: widget.state, motion: PetCat.motionOf(_look[_shown]!), size: inner, still: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!GamePet.enabled(widget.state)) return const SizedBox.shrink();
    if (GamePet.skin(widget.state) == 'cat') return _cat();
    final url = GamePet.frameUrl(widget.origin, widget.state, _shown);
    final portrait = PetHost.retryingImage(widget.origin, url, (key) => Image.network(
        url,
        key: key,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => widget.errorPlaceholder ?? const SizedBox.shrink(),
      ));
    if (widget.focusFace && widget.framelessFace) {
      return SizedBox.square(
        dimension: widget.size,
        child: HeaderPetFace(frame: url, frameless: true, child: portrait),
      );
    }
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _ring[_shown]!, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: widget.focusFace ? HeaderPetFace(frame: url, child: portrait) : portrait,
    );
  }
}

/// 2× crop of the existing artwork. Centre the eyes and muzzle of each skin
/// instead of magnifying the middle of the whole sprite (often its body).
class HeaderPetFace extends StatelessWidget {
  const HeaderPetFace({
    super.key,
    required this.frame,
    required this.child,
    this.frameless = false,
  });

  final String frame;
  final Widget child;
  final bool frameless;
  static bool isCat(String frame) => frame.contains('/cat/');

  @override
  Widget build(BuildContext context) {
    final bareCat = frameless && isCat(frame);
    final face = Transform.scale(
      key: const ValueKey('header-pet-face-zoom'),
      scale: bareCat ? 1.8 : 2,
      alignment: bareCat
          ? const Alignment(.33, -.55)
          : frame.contains('/robot/')
          ? const Alignment(0, .84)
          : frame.contains('/constellation/')
              ? const Alignment(0, .34)
              : const Alignment(.32, -.24),
      child: child,
    );
    if (bareCat) return ClipPath(clipper: const _CatHeadClip(), child: face);
    return frameless ? ClipRect(child: face) : ClipOval(child: face);
  }
}

/// Preserve the ears / antennae and mask only the tail and shoulders of the
/// existing transparent idle sprite. Coordinates are relative to its 1.8× crop.
class _CatHeadClip extends CustomClipper<Path> {
  const _CatHeadClip();

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..lineTo(w, 0)
      ..lineTo(w, .79 * h)
      ..quadraticBezierTo(.95 * w, .93 * h, .75 * w, .93 * h)
      ..quadraticBezierTo(.54 * w, .96 * h, .36 * w, .91 * h)
      ..quadraticBezierTo(.16 * w, .87 * h, .12 * w, .77 * h)
      ..lineTo(.12 * w, .69 * h)
      ..lineTo(0, .57 * h)
      ..close();
  }

  @override
  bool shouldReclip(_CatHeadClip oldClipper) => false;
}
