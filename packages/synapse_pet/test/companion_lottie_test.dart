import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:synapse_pet/synapse_pet.dart';

// Actual package player/asset checks, NOT final artistic acceptance.
void main() {
  const reviewFont = String.fromEnvironment('COMPANION_REVIEW_FONT');
  if (reviewFont.isNotEmpty) {
    setUpAll(() async {
      final bytes = await File(reviewFont).readAsBytes();
      final font = FontLoader('CompanionReviewSans')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await font.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    });
  }
  for (final locale in ['ru', 'en']) {
    for (final brightness in Brightness.values) {
      testWidgets('$locale/$brightness real companion at 320px/text2',
          (t) async {
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final c = SynapseController(advisor: Advisor(locale: locale));
        final shot = GlobalKey();
        Widget host(bool reduced) => MaterialApp(
              theme: ThemeData(
                  brightness: brightness,
                  useMaterial3: true,
                  fontFamily:
                      reviewFont.isEmpty ? null : 'CompanionReviewSans'),
              builder: (_, child) => MediaQuery(
                data: MediaQueryData(
                  size: const Size(320, 568),
                  textScaler: const TextScaler.linear(2),
                  disableAnimations: reduced,
                ),
                child: child!,
              ),
              home: RepaintBoundary(
                key: shot,
                child: Scaffold(
                  body: SynapseCompanionView(
                    controller: c,
                    name: locale == 'ru' ? 'Синапс' : 'Synapse',
                    careHeading:
                        locale == 'ru' ? 'Вместе с Синапсом' : 'With Synapse',
                    actionErrorText: locale == 'ru'
                        ? 'Не удалось выполнить действие'
                        : 'Action failed',
                    actions: [
                      SynapseCompanionAction(
                          id: 'greet',
                          label: locale == 'ru' ? 'Привет' : 'Say hello',
                          icon: Icons.waving_hand_outlined,
                          perform: c.greet),
                      SynapseCompanionAction(
                          id: 'feed',
                          label: locale == 'ru' ? 'Покормить' : 'Feed',
                          icon: Icons.restaurant_outlined,
                          perform: c.feed),
                      SynapseCompanionAction(
                          id: 'play',
                          label: locale == 'ru' ? 'Поиграть' : 'Play',
                          icon: Icons.sports_baseball_outlined,
                          perform: c.play),
                      SynapseCompanionAction(
                          id: 'wash',
                          label: locale == 'ru' ? 'Умыться' : 'Groom',
                          icon: Icons.water_drop_outlined,
                          perform: c.wash),
                    ],
                  ),
                ),
              ),
            );
        await t.runAsync(() async {
          await SynapseAssets.provider('assets/synapse/synapse-idle.json',
                  package: 'synapse_pet')
              .load();
          await SynapseAssets.provider('assets/synapse/synapse-wave.json',
                  package: 'synapse_pet')
              .load();
          await SynapseAssets.provider('assets/synapse/synapse-eat.json',
                  package: 'synapse_pet')
              .load();
          for (final pose in ['play', 'wash']) {
            await SynapseAssets.provider('assets/synapse/synapse-$pose.json',
                    package: 'synapse_pet')
                .load();
          }
        });
        // Прежняя поза держится на экране, пока новая собирается: ждём именно свою длину.
        Future<Lottie> loaded([Duration? length]) async {
          for (var i = 0; i < 60; i++) {
            await t.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 20)));
            await t.pump();
            final players = t.widgetList<Lottie>(find.byType(Lottie));
            if (players.isEmpty) continue;
            final ms = players.first.composition!.duration.inMilliseconds;
            if (length == null || (ms - length.inMilliseconds).abs() < 3) {
              return players.first;
            }
          }
          fail('Actual package Lottie composition failed to load');
        }

        await t.pumpWidget(host(false));
        var player = await loaded();
        expect((player.controller! as AnimationController).isAnimating, isTrue);
        await t.pumpWidget(host(true));
        await t.pump();
        player = t.widget<Lottie>(find.byType(Lottie));
        expect(
            (player.controller! as AnimationController).isAnimating, isFalse);
        expect(player.controller!.value, 0);
        final boundary =
            shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await t.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          expect(image.width, 320);
          expect(image.height, 568);
          final out = Directory('build/companion-review')
            ..createSync(recursive: true);
          File('${out.path}/$locale-${brightness.name}-text2.png')
              .writeAsBytesSync(data!.buffer
                  .asUint8List(data.offsetInBytes, data.lengthInBytes));
          image.dispose();
        });
        await t.pumpWidget(host(false));
        await t.pump();
        player = t.widget<Lottie>(find.byType(Lottie));
        expect((player.controller! as AnimationController).isAnimating, isTrue);
        final greet = find.byKey(const Key('synapse-companion-action-greet'));
        await t.ensureVisible(greet);
        await t.tap(greet);
        await t.pump();
        player = await loaded(SynapseController.greetFor);
        expect(
            player.composition!.duration.compareTo(SynapseController.greetFor),
            lessThanOrEqualTo(0));
        expect(c.pose, SynapsePose.wave);
        await t.pump(
            SynapseController.greetFor + const Duration(milliseconds: 50));
        expect(c.pose, SynapsePose.idle);
        final feed = find.byKey(const Key('synapse-companion-action-feed'));
        await t.ensureVisible(feed);
        await t.tap(feed);
        await t.pump();
        player = await loaded(SynapseController.feedFor);
        expect(
            player.composition!.duration.compareTo(SynapseController.feedFor),
            lessThanOrEqualTo(0));
        expect(c.pose, SynapsePose.eat);
        c.idle();
        await t.pump();
        await t.pump(const Duration(seconds: 10));
        expect(c.pose, SynapsePose.idle);
        for (final pose in ['play', 'wash']) {
          final action = find.byKey(Key('synapse-companion-action-$pose'));
          await t.ensureVisible(action);
          await t.tap(action);
          await t.pump();
          final duration = pose == 'play'
              ? SynapseController.playFor
              : SynapseController.washFor;
          player = await loaded(duration);
          expect(c.pose, pose);
          expect(player.composition!.duration.compareTo(duration),
              lessThanOrEqualTo(0));
          await t.pump(duration + const Duration(milliseconds: 20));
          expect(c.pose, SynapsePose.idle);
        }
        expect(c.memory.toJson(), '[]');
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
        c.dispose();
      });
    }
  }
}
