import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/catalog_screen.dart';
import 'package:psygames_flutter/shell/crystal_palette.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_pet.dart';
import 'package:psygames_flutter/shell/gem_palette_material.dart';
import 'package:psygames_flutter/shell/gem_palette_presets.dart';
import 'package:psygames_flutter/shell/feedback_fab.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/main_tab_backdrop.dart';
import 'package:psygames_flutter/shell/native_tabs.dart';
import 'package:psygames_flutter/shell/pet_screen.dart';
import 'package:psygames_flutter/shell/screen_ui.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/stats_screen.dart';
import 'package:psygames_flutter/shell/tab_chrome.dart';
import 'package:psygames_flutter/shell/warmup_screens.dart';
import 'package:psygames_flutter/shell/walking_pet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RealHttp extends HttpOverrides {}

Map<String, dynamic> data(String p) =>
    (jsonDecode(File(p).readAsStringSync()) as Map).cast<String, dynamic>();

void main() {
  const capture = bool.fromEnvironment('CAPTURE_TABS');
  const readableCapture = String.fromEnvironment('AURORA_CAPTURE_DIR');
  const workoutReview = String.fromEnvironment('WORKOUT_REVIEW_DIR');
  const previewProfile = String.fromEnvironment('PROFILE_CHROME_PREVIEW');
  const motion = bool.fromEnvironment('CAPTURE_MOTION');
  const playCapture = bool.fromEnvironment('CAPTURE_PET_PLAY');
  HttpServer? server;
  final clients = <HttpClient>[];
  final host = Object();
  setUpAll(() async {
    NativeTabs.use(data('assets/tabs.json'));
    if (readableCapture != '' || workoutReview != '') {
      await GemPaletteEngine.initialize();
    }
    if ((capture || readableCapture != '' || workoutReview != '') && Platform.isMacOS) {
      for (final pair in [
        ('PreviewArial', '/System/Library/Fonts/Supplemental/Arial.ttf'),
        (
          'MaterialIcons',
          '/opt/homebrew/share/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ),
        ('Ionicons', 'assets/fonts/Ionicons.ttf'),
        ('Apple Color Emoji', '/System/Library/Fonts/Apple Color Emoji.ttc'),
      ]) {
        await (FontLoader(pair.$1)..addFont(
              Future.value(File(pair.$2).readAsBytesSync().buffer.asByteData()),
            ))
            .load();
      }
    }
  });
  tearDown(() async {
    debugNetworkImageHttpClientProvider = null;
    for (final client in clients) {
      client.close(force: true);
    }
    clients.clear();
    await server?.close(force: true);
    server = null;
    ScreenUi.reset();
    WarmupUi.run = null;
    TabChromeHost.unbind(host);
    PetHost.unbind(host);
    PetBridge.reset();
  });

  for (final brightness in Brightness.values) {
    for (final route in ['/games', '/warmup-picker', '/statistics', '/pet']) {
      for (final config in [
        (width: 390.0, locale: 'en', scale: 1.0),
        (width: 320.0, locale: 'en', scale: 2.0),
        (width: 320.0, locale: 'ar', scale: 1.0),
        (width: 390.0, locale: 'ru', scale: 1.0),
        if (readableCapture != '' && route == '/games')
          (width: 430.0, locale: 'ru', scale: 1.0),
      ]) {
        testWidgets(
          'real $route ${brightness.name}: ${config.width} ${config.locale} x${config.scale}',
          (t) async {
            final petActive = ValueNotifier(false);
            addTearDown(petActive.dispose);
            final reviewHubs = readableCapture.isNotEmpty && route == '/games';
            final reviewWorkout = workoutReview.isNotEmpty && route == '/warmup-picker';
            t.view.physicalSize = Size(config.width * 2, config.width == 430 ? 1864 : 1688);
            t.view.devicePixelRatio = 2;
            addTearDown(t.view.reset);
            SharedPreferences.setMockInitialValues({
              'language': 'en',
              if (previewProfile.isNotEmpty) ...{
                'psygames_active_profile': previewProfile,
                crystalEnabledKey: '1',
              },
            });
            final state = await SharedState.open();
            L.useForTest(
              config.locale,
              data('assets/l10n/${config.locale}.json').cast<String, String>(),
            );
            ScreenUi.reset();
            ScreenUi.run = (_) async {};
            WarmupUi.run = (_) async {};
            final stats = data('test/fixtures/stats_model_en.json');
            ScreenUi.model('/statistics').value = stats;
            final pet =
                (data('test/fixtures/pet_dart_fresh.json')['model'] as Map)
                    .cast<String, Object?>();
            final portrait = (pet['portrait'] as Map).cast<String, Object?>();
            pet['portrait'] = {...portrait, 'state': 'idle', 'treat': null};
            ScreenUi.model('/pet').value = pet;
            WarmupUi.picker.value = data(
              workoutReview != '' && route == '/warmup-picker'
                  ? '$workoutReview/workout-catalog.json'
                  : 'test/fixtures/warmup_model_from_screen_en.json',
            );
            await t.runAsync(() async {
              server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
              server!.listen((request) async {
                final path = request.uri.path;
                final marker = path.indexOf('/images/pet/');
                final image = marker < 0
                    ? null
                    : File('../frontend/assets${path.substring(marker)}');
                if (image != null && await image.exists()) {
                  request.response.headers.contentType = ContentType(
                    'image',
                    'webp',
                  );
                  request.response.add(await image.readAsBytes());
                } else {
                  request.response.statusCode = 404;
                }
                await request.response.close();
              });
            });
            debugNetworkImageHttpClientProvider = () {
              final c = HttpOverrides.runWithHttpOverrides(
                () => HttpClient(),
                _RealHttp(),
              );
              clients.add(c);
              return c;
            };
            TabChromeHost.bind(host, (_) {});
            TabChromeHost.update(host, route);
            final origin = 'http://127.0.0.1:${server!.port}';
            PetHost.bind(
              host,
              state,
              origin,
              const AlwaysStoppedAnimation<int>(0),
            );
            if (reviewHubs) {
              PetBridge.run = (js) async {
                final id = RegExp(r'"(pet\d+)"').firstMatch(js)?.group(1);
                if (id == null) return;
                PetBridge.accept({
                  'op': 'petAnswer',
                  'id': id,
                  'data': js.contains('"config"') ? {
                    'size': 56,
                    'walks': false,
                    'specs': {'idle': {'uris': ['/assets/images/pet/cat/idle0.webp'], 'frames': 1}},
                  } : null,
                });
              };
            }
            final page = switch (route) {
              '/games' => CatalogScreen(
                state: state,
                embedded: true,
                onOpen: (_) {},
              ),
              '/statistics' => StatsScreen(onTab: (_) {}),
              '/pet' => ValueListenableBuilder<bool>(
                valueListenable: petActive,
                builder: (_, active, _) =>
                    PetScreen(origin: origin, ownModel: false, active: active),
              ),
              _ => const WarmupPickerScreen(),
            };
            var theme = appShellTheme(
              state,
              brightness: brightness,
              templateOverride: UiTemplate.aurora,
            );
            if (capture || readableCapture != '' || workoutReview != '') {
              theme = theme.copyWith(
                textTheme: theme.textTheme.apply(
                  fontFamily: 'PreviewArial',
                  fontFamilyFallback: const ['Apple Color Emoji'],
                ),
              );
            }
            if (previewProfile.isEmpty && (readableCapture.isNotEmpty || reviewWorkout)) {
              final stone = brightness == Brightness.dark ? 'black-diamond' : 'diamond';
              theme = theme.copyWith(extensions: [
                ...theme.extensions.values,
                CrystalPalette(enabled: true, recipe: extraGemPresets.firstWhere((p) => p.id == stone)),
              ]);
            }
            await t.pumpWidget(
              MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: theme,
                builder: (c, child) => MediaQuery(
                  data: MediaQuery.of(c).copyWith(
                    disableAnimations: !motion,
                    textScaler: TextScaler.linear(config.scale),
                  ),
                  child: Directionality(
                    textDirection: config.locale == 'ar'
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    child: child!,
                  ),
                ),
                home: Scaffold(
                  bottomNavigationBar: NativeTabBar(
                    active: route,
                    onTap: (_) {},
                    accent: Colors.amber,
                  ),
                  body: Stack(
                    children: [
                      Positioned.fill(
                        child: MainTabBackdrop(state: state, origin: origin, child: page),
                      ),
                      if (reviewHubs)
                        WalkingPet(
                          origin: origin,
                          lift: NativeTabs.height,
                          onOpenPet: () {},
                          onOpenRoute: (_) {},
                          accent: Colors.amber,
                        ),
                      if (!reviewWorkout && (readableCapture.isEmpty || reviewHubs))
                        FeedbackFab(state: state, onOpen: () {}),
                    ],
                  ),
                ),
              ),
            );
            // Real assets and loopback sprites load asynchronously; no fake screenshot overlay.
            for (var i = 0; i < 12; i++) {
              await t.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 40)),
              );
              await t.pump(const Duration(milliseconds: 50));
            }
            expect(find.byType(AuroraTabHeader), findsOneWidget);
            if (route == '/warmup-picker') {
              expect(t.widget<Scaffold>(find.byKey(const Key('warmup-picker'))).backgroundColor, Colors.transparent);
            } else if (route == '/games') {
              final body = find.descendant(of: find.byType(CatalogScreen), matching: find.byType(Material)).first;
              expect(t.widget<Material>(body).color, Colors.transparent);
            } else {
              final key = route == '/pet' ? 'pet-screen' : 'stats-screen';
              expect(t.widget<Material>(find.byKey(ValueKey(key))).color, Colors.transparent);
            }
            expect(t.takeException(), isNull);
            final name = route.substring(1).replaceAll('-', '_');
            if (motion &&
                brightness == Brightness.dark &&
                config.width == 390 &&
                config.locale == 'en') {
              TabChromeHost.update(host, '/home');
              await t.pump();
              petActive.value = true;
              TabChromeHost.update(host, route);
              if (route == '/warmup-picker') {
                final m = data(
                  'test/fixtures/warmup_model_from_screen_en.json',
                );
                final slots = m['slots'] as List;
                (slots[0] as Map)['on'] = false;
                (slots[1] as Map).addAll(<String, dynamic>{
                  'on': true,
                  'durs': (slots[0] as Map)['durs'],
                  'steps': (slots[0] as Map)['steps'],
                });
                WarmupUi.picker.value = m;
              }
              await t.pump();
              for (var frame = 0; frame < 28; frame++) {
                await expectLater(
                  find.byType(MaterialApp),
                  matchesGoldenFile(
                    'preview/motion/$name-${frame.toString().padLeft(2, '0')}.png',
                  ),
                );
                await t.pump(const Duration(milliseconds: 40));
              }
            } else {
              petActive.value = true;
              await t.pump();
            }
            final save =
                capture && config.width == 390 && config.locale == 'en';
            if (reviewWorkout &&
                config.locale == 'ru' && config.width == 390) {
              final calls = <String>[];
              WarmupUi.run = (js) async => calls.add(js);
              final slots = [
                for (final slot in ['morning', 'day', 'evening', 'night'])
                  if (File('$workoutReview/workout-$slot.json').existsSync()) slot,
              ];
              for (final slot in ['', ...slots]) {
                final model = slot.isEmpty ? 'workout-catalog' : 'workout-$slot';
                if (slot.isNotEmpty) {
                  await t.tap(find.byKey(Key('warmup-card-$slot')));
                  expect(calls.last, contains('picker.pick("$slot")'));
                }
                WarmupUi.picker.value = data('$workoutReview/$model.json');
                await t.pumpAndSettle();
                if (slot.isNotEmpty) {
                  for (var frame = 0; frame < 12; frame++) {
                    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 35)));
                    await t.pump();
                  }
                  final connected = find.byKey(const ValueKey('workout-connected-program'));
                  expect(connected, findsOneWidget);
                  for (final key in [
                    'warmup-card-$slot',
                    'workout-hero-art-$slot',
                    'workout-step-grid',
                  ]) {
                    expect(find.descendant(of: connected, matching: find.byKey(Key(key))), findsOneWidget);
                  }
                  final chipTops = {
                    for (final minute in [5, 10, 15])
                      t.getTopLeft(find.byKey(Key('warmup-durs-$slot-$minute'))).dy,
                  };
                  expect(chipTops, hasLength(1));
                  if (slot == 'night') {
                    final tile = find.byKey(const ValueKey('workout-step-0'));
                    expect(t.widget<OutlinedButton>(tile).onPressed, isNotNull);
                    expect(find.descendant(of: tile, matching: find.byType(Image)), findsOneWidget);
                  }
                }
                await expectLater(find.byType(MaterialApp), matchesGoldenFile(
                  Uri.file('$workoutReview/$model-${brightness.name}.png'),
                ));
              }
              await t.tap(find.byKey(const ValueKey('workout-step-0')));
              await t.pumpAndSettle();
              expect(find.byKey(const Key('game-rules')), findsOneWidget);
              await t.tap(find.byKey(const Key('game-rules-close')));
              await t.pumpAndSettle();
              expect(find.byKey(const Key('warmup-details-night')), findsOneWidget);
              var count = find.descendant(
                of: find.byKey(const ValueKey('workout-step-grid')),
                matching: find.byType(OutlinedButton),
              ).evaluate().length;
              for (final minutes in [10, 15]) {
                final file = '$workoutReview/workout-night-$minutes.json';
                if (!File(file).existsSync()) continue;
                await t.tap(find.byKey(Key('warmup-durs-night-$minutes')));
                expect(calls.last, contains('picker.dur("night",$minutes)'));
                WarmupUi.picker.value = data(file);
                await t.pumpAndSettle();
                final grid = find.byKey(const ValueKey('workout-step-grid'));
                final tiles = find.descendant(of: grid, matching: find.byType(OutlinedButton));
                expect(tiles.evaluate().length, greaterThan(count));
                count = tiles.evaluate().length;
                expect(find.byKey(const ValueKey('workout-connected-program')), findsOneWidget);
              }
              WarmupUi.picker.value = data('$workoutReview/workout-night.json');
              await t.pumpAndSettle();
              final ownHead = (WarmupUi.picker.value!['ownHead'] as Map)['title'] as String;
              final ownTitle = find.text(ownHead);
              await t.scrollUntilVisible(ownTitle, 240, scrollable: find.byType(Scrollable).first);
              await t.pumpAndSettle();
              await expectLater(find.byType(MaterialApp), matchesGoldenFile(
                Uri.file('$workoutReview/workout-own-${brightness.name}.png'),
              ));
            }
            if (readableCapture.isNotEmpty &&
                (config.width == 390 || (config.width == 430 && reviewHubs)) &&
                config.locale == 'ru') {
              final suffix = config.width == 430 ? '-430' : '';
              await expectLater(find.byType(MaterialApp), matchesGoldenFile(
                Uri.file('$readableCapture/$name-${brightness.name}$suffix.png'),
              ));
            }
            if (save) {
              await expectLater(
                find.byType(MaterialApp),
                matchesGoldenFile('preview/$name-${brightness.name}-top.png'),
              );
            }
            if (playCapture &&
                route == '/pet' &&
                brightness == Brightness.dark &&
                config.width == 390 &&
                config.locale == 'en') {
              await t.tap(find.byKey(const ValueKey('pet-care-play')));
              await t.pump();
              for (var frame = 0; frame < 8; frame++) {
                await expectLater(
                  find.byType(MaterialApp),
                  matchesGoldenFile(
                    'preview/motion/pet_play-${frame.toString().padLeft(2, '0')}.png',
                  ),
                );
                await t.tap(find.byKey(const ValueKey('pet-play-toy')));
                await t.pump(const Duration(milliseconds: 100));
              }
              await t.tap(find.byKey(const ValueKey('pet-play-close')));
              await t.pump();
              expect(find.byKey(const ValueKey('pet-play-toy')), findsNothing);
            }
            final scrollKey = switch (route) {
              '/games' => 'catalog-list',
              '/statistics' => 'stats-summary',
              '/pet' => 'pet-list',
              _ => '',
            };
            final scroll = scrollKey.isEmpty
                ? find.byType(Scrollable).first
                : find
                      .descendant(
                        of: find.byKey(ValueKey(scrollKey)),
                        matching: find.byType(Scrollable),
                      )
                      .first;
            await t.drag(scroll, const Offset(0, -430));
            await t.pump(const Duration(milliseconds: 500));
            expect(
              find.byKey(const ValueKey('native-tab-bar')),
              findsOneWidget,
            );
            if (save) {
              await expectLater(
                find.byType(MaterialApp),
                matchesGoldenFile(
                  'preview/$name-${brightness.name}-scrolled.png',
                ),
              );
            }
            if (route == '/statistics') {
              await t.tap(find.byKey(const ValueKey('stats-tab-history')));
              await t.pump();
              if (save) {
                await expectLater(
                  find.byType(MaterialApp),
                  matchesGoldenFile(
                    'preview/$name-${brightness.name}-history.png',
                  ),
                );
              }
            }
            expect(t.takeException(), isNull);
            await t.pumpWidget(const SizedBox());
            debugNetworkImageHttpClientProvider = null;
            for (final client in clients) {
              client.close(force: true);
            }
            clients.clear();
            await t.pump(const Duration(seconds: 16));
          },
        );
      }
    }
  }
}
