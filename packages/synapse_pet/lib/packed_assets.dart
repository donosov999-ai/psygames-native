import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lottie/lottie.dart';

import 'src/look.dart';
import 'src/pose_codec.dart';
import 'src/wear.dart';

LottieComposition _compose(PoseJob job) => LottieComposition.parseJsonBytes(buildPose(job));

/// Векторный Синапс: в пакете лежит облегчённый набор `assets/synapse/vector/*.json.gz`, а поза
/// собирается из него в фоне вместе с обликом. Логические имена прежние — `assets/synapse/synapse-<поза>.json`.
/// Свои папки и чужие пакеты идут мимо, обычным Lottie.
class SynapseAssets {
  static const _root = 'assets/synapse/', _packageRoot = 'packages/synapse_pet/$_root';

  /// Движения, которые в наборе хранятся как «то же задом наперёд».
  static const reversed = {
    'front-lie-lie-out': 'front-lie-lie-in',
    'front-lie-lie-wake': 'front-lie-lie-doze',
    'get-up': 'lie-down',
    'lie-lie-out': 'lie-lie-in',
    'lie-lie-wake': 'lie-lie-doze',
    'rise': 'settle',
    'side-get-up': 'side-lie-down',
    'side-rise': 'side-settle',
  };

  static final _bundles = Expando<_VectorBundle>();

  static bool usesPacked(String file, String? package) =>
      package == 'synapse_pet' &&
      file.startsWith('${_root}synapse-') &&
      file.endsWith('.json') &&
      !file.substring(_root.length).contains('/');

  static _VectorBundle _vector(AssetBundle base) => base is _VectorBundle ? base : _bundles[base] ??= _VectorBundle(base);

  static AssetBundle bundleFor(String file, {String? package = 'synapse_pet', AssetBundle? bundle}) {
    final base = bundle ?? rootBundle;
    return usesPacked(file, package) ? _vector(base) : base;
  }

  /// Осталось для совместимости: распаковка теперь внутри [bundleFor].
  static LottieDecoder? decoderFor(String file, {String? package = 'synapse_pet'}) => null;

  /// [weightFrom] — кот меняет вес от него до `look.weight` за одно проигрывание.
  static AssetLottie provider(String file,
          {String? package = 'synapse_pet', AssetBundle? bundle, SynapseLook look = SynapseLook.neutral, double? weightFrom}) =>
      usesPacked(file, package)
          ? _VectorLottie(file, _vector(bundle ?? rootBundle), look, weightFrom)
          : AssetLottie(file, package: package, bundle: bundle ?? rootBundle);
}

class _VectorLottie extends AssetLottie {
  _VectorLottie(super.assetName, this.vector, this.look, this.weightFrom) : super(package: 'synapse_pet', bundle: vector);
  final _VectorBundle vector;
  final SynapseLook look;
  final double? weightFrom;

  @override
  Future<LottieComposition> load({BuildContext? context}) => vector.composition(
      assetName.substring('${SynapseAssets._root}synapse-'.length, assetName.length - '.json'.length), look, weightFrom);

  @override
  bool operator ==(Object other) =>
      other is _VectorLottie && other.assetName == assetName && other.vector == vector && other.look == look && other.weightFrom == weightFrom;
  @override
  int get hashCode => Object.hash(assetName, vector, look, weightFrom);
}

class _VectorBundle extends CachingAssetBundle {
  _VectorBundle(this.base);
  final AssetBundle base;

  /// Готовые позы: держим последние, чтобы «привет → покой» не собирать заново.
  static const _keep = 8;
  final _ready = LinkedHashMap<Object, LottieComposition>();

  /// Общие файлы держим байтами, а не незавершённым запросом: чужой запрос может не вернуться никогда.
  final _shared = <String, Uint8List>{};

  Future<Uint8List> _file(String name) async {
    final data = await base.load('${SynapseAssets._packageRoot}vector/$name.json.gz');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<Uint8List> _common(String name) async => _shared[name] ??= await _file(name);

  Future<PoseJob> _job(String name, SynapseLook look, double? weightFrom) async {
    final source = SynapseAssets.reversed[name] ?? name;
    final plain = look.isNeutral && (weightFrom ?? 0) == 0;
    final files = await Future.wait([_file('synapse-$source'), _common('art'), if (!plain) _common('looks')]);
    return PoseJob(source, files[0], source != name, files[1], plain ? null : files[2],
        weightFrom ?? look.weight, weightFrom == null ? null : look.weight, look.dirt, look.sad, look.coat == null ? null : [look.coat!.r, look.coat!.g, look.coat!.b],
        SynapseWear.all.contains(look.wear) ? look.wear : null, look.age);
  }

  Future<LottieComposition> composition(String name, SynapseLook look, double? weightFrom) {
    final key = (name, look, weightFrom);
    final ready = _ready.remove(key);
    if (ready != null) return SynchronousFuture(_ready[key] = ready);
    return _build(key, name, look, weightFrom);
  }

  Future<LottieComposition> _build(Object key, String name, SynapseLook look, double? weightFrom) async {
    final c = await compute(_compose, await _job(name, look, weightFrom));
    c.images[wearImage]?.loadedImage = await _worn(look.wear!);
    _ready[key] = c;
    if (_ready.length > _keep) _ready.remove(_ready.keys.first);
    return c;
  }

  final _wear = <String, ui.Image>{};
  Future<ui.Image> _worn(String wear) async {
    final ready = _wear[wear];
    if (ready != null) return ready;
    final data = await base.load('${SynapseAssets._packageRoot}wear/$wear.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return _wear[wear] = image;
  }

  /// Обычный Lottie-JSON по прежнему имени — для тех, кто читает файл сам.
  @override
  Future<ByteData> load(String key) async {
    const prefix = '${SynapseAssets._packageRoot}synapse-';
    if (key.startsWith(prefix) && key.endsWith('.json')) {
      final name = key.substring(prefix.length, key.length - '.json'.length);
      if (!name.contains('/')) return ByteData.sublistView(await compute(buildPose, await _job(name, SynapseLook.neutral, null)));
    }
    return base.load(key);
  }
}
