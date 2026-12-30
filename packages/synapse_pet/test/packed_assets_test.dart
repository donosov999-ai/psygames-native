import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:synapse_pet/synapse_pet.dart';
import 'asset_bundle_native.dart'
    if (dart.library.js_interop) 'asset_bundle_web.dart';

class _RawBundle extends CachingAssetBundle {
  static final bytes = utf8.encode(jsonEncode({
    'v': '5.7.4',
    'w': 64,
    'h': 64,
    'fr': 30,
    'ip': 0,
    'op': 60,
    'layers': [
      {
        'ty': 1,
        'ind': 1,
        'sw': 64,
        'sh': 64,
        'sc': '#ff00ff',
        'ks': {
          'o': {'a': 0, 'k': 100},
          'r': {'a': 0, 'k': 0},
          'p': {
            'a': 0,
            'k': [0, 0, 0]
          },
          'a': {
            'a': 0,
            'k': [0, 0, 0]
          },
          's': {
            'a': 0,
            'k': [100, 100, 100]
          }
        },
        'ip': 0,
        'op': 60,
        'st': 0
      }
    ]
  }));
  final requested = <String>[];
  @override
  Future<ByteData> load(String key) async {
    requested.add(key);
    if (key.endsWith('.json'))
      return ByteData.sublistView(Uint8List.fromList(bytes));
    return actualTestBundle.load(key);
  }
}

class _BrokenBundle extends CachingAssetBundle {
  _BrokenBundle({required this.images});

  /// Нет общих рисунков (true) или самой позы (false).
  final bool images;
  @override
  Future<ByteData> load(String key) {
    if (images ? key.endsWith('art.json.gz') : key.contains('/vector/synapse-')) {
      throw FlutterError('Intentional fixture asset failure');
    }
    return actualTestBundle.load(key);
  }
}

void main() {
  testWidgets(
      'настоящий набор пакета: 52 позы, 3 мордочки шапки, 4 вещи, влезает в бюджет, каждая поза рисуется',
      (t) async {
    t.view.physicalSize = const Size(180, 180);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    // Browser asset fetches use the real event loop, not widget fake time.
    final manifest = (await t
        .runAsync(() => AssetManifest.loadFromAssetBundle(actualTestBundle)))!;
    // Package self-tests declare root keys; real app consumers declare package
    // keys. Both must enumerate the actual manifest, never a calculated list.
    final prefix = manifest.listAssets().any(
            (key) => key.startsWith('packages/synapse_pet/assets/synapse/'))
        ? 'packages/synapse_pet/assets/synapse/'
        : 'assets/synapse/';
    final keys = manifest
        .listAssets()
        .where((key) => key.startsWith(prefix))
        .toList()
      ..sort();
    final stored = {
      for (final key in keys)
        if (RegExp(r'/vector/synapse-(.+)\.json\.gz$').firstMatch(key) case final m?) m[1]!
    };
    final poses = {...stored, ...SynapseAssets.reversed.keys}.toList()..sort();
    expect(poses, hasLength(52));
    expect(stored, containsAll(SynapseAssets.reversed.values));
    expect(stored.intersection(SynapseAssets.reversed.keys.toSet()), isEmpty);
    expect(keys.where((key) => key.endsWith('.png')), hasLength(7));
    expect(keys.where((key) => key.endsWith('.json')), isEmpty);
    expect(keys, hasLength(stored.length + 2 + 7));
    var actualBytes = 0, frames = 0;
    for (final key in keys) {
      actualBytes +=
          (await t.runAsync(() => actualTestBundle.load(key)))!.lengthInBytes;
    }
    debugPrint('PACKED BUNDLE LOADED: ${keys.length} files/$actualBytes bytes');
    expect(actualBytes, lessThanOrEqualTo(4300000));
    final shot = GlobalKey();
    for (final pose in poses) {
      final basename = 'synapse-$pose.json';
      final composition = (await t.runAsync(() => SynapseAssets.provider(
              'assets/synapse/$basename',
              bundle: actualTestBundle)
          .load()))!;
      for (final image in composition.images.values) {
        expect(image.loadedImage, isNotNull,
            reason: '$basename/${image.fileName}');
      }
      for (final phase in [0.0, .25, .5, .75, .99]) {
        await t.pumpWidget(MaterialApp(
            home: Center(
                child: RepaintBoundary(
                    key: shot,
                    child: SizedBox.square(
                        dimension: 150,
                        child: Lottie(
                            composition: composition,
                            controller: AlwaysStoppedAnimation(phase),
                            animate: false,
                            frameRate: FrameRate.max))))));
        await t.runAsync(() async {
          final boundary =
              shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1);
          final data =
              await image.toByteData(format: ui.ImageByteFormat.rawRgba);
          final pixels =
              data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
          expect(
              [for (var i = 3; i < pixels.length; i += 4) pixels[i]]
                  .any((v) => v > 12),
              isTrue,
              reason: '$basename/$phase blank');
          image.dispose();
        });
        expect(t.takeException(), isNull);
        frames++;
      }
    }
    debugPrint(
        'PACKED ACTUAL ASSET BUNDLE: ${keys.length} files/$actualBytes bytes/$frames nonempty rendered frames');
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final package in <String?>[null, 'host_app']) {
    testWidgets('custom rawJSON stays compatible (package:$package)',
        (t) async {
      final bundle = _RawBundle();
      const name = 'assets/custom/synapse-idle.json';
      expect(SynapseAssets.usesPacked(name, package), isFalse);
      expect(SynapseAssets.bundleFor(name, package: package, bundle: bundle),
          same(bundle));
      expect(SynapseAssets.decoderFor(name, package: package), isNull);
      final composition = await t.runAsync(() =>
          SynapseAssets.provider(name, package: package, bundle: bundle)
              .load());
      expect(composition!.duration, const Duration(seconds: 2));
      expect(bundle.requested,
          contains(package == null ? name : 'packages/$package/$name'));
      expect(bundle.requested.any((key) => key.endsWith('.gz')), isFalse);
      final c = SynapseController(advisor: Advisor(locale: 'en'));
      await t.pumpWidget(DefaultAssetBundle(
          bundle: bundle,
          child: MaterialApp(
              home: SynapsePet(
                  controller: c,
                  assetsDir: 'assets/custom',
                  assetsPackage: package))));
      for (var i = 0;
          i < 20 && t.widgetList<Lottie>(find.byType(Lottie)).isEmpty;
          i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      expect(find.byType(Lottie), findsOneWidget);
      expect(find.byKey(const Key('synapse-asset-error')), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      c.dispose();
    });
  }

  for (final images in [false, true]) {
    for (final locale in ['ru', 'en']) {
      testWidgets(
          '$locale visible error for missing ${images ? 'art' : 'pose'}',
          (t) async {
        final c = SynapseController(advisor: Advisor(locale: locale));
        await t.pumpWidget(DefaultAssetBundle(
            bundle: _BrokenBundle(images: images),
            child: MaterialApp(home: SynapsePet(controller: c))));
        for (var i = 0;
            i < 30 &&
                find.byKey(const Key('synapse-asset-error')).evaluate().isEmpty;
            i++) {
          await t.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)));
          await t.pump();
        }
        expect(find.byKey(const Key('synapse-asset-error')), findsOneWidget);
        expect(find.byTooltip(SynapseLabels.of(locale).assetError),
            findsOneWidget);
        expect(t.takeException(), isNull);
        expect(c.pose, SynapsePose.idle);
        await t.pumpWidget(const SizedBox.shrink());
        c.dispose();
      });
    }
  }
}
