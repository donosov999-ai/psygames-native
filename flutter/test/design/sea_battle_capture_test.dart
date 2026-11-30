import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/submarines/model.dart';
import 'package:psygames_flutter/games/submarines/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_pet.dart';
import 'package:psygames_flutter/shell/game_shell.dart' show GameExit;
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _output = String.fromEnvironment('SEA_BATTLE_REVIEW_OUTPUT');

class _LocalImages extends HttpOverrides {}

void main() {
  if (_output.isEmpty) {
    test('manual Sea Battle preview', () {}, skip: true);
    return;
  }

  late AssetServer host;
  late HttpClient images;
  setUpAll(() async {
    await L.load('ru');
    final icons = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
    await (FontLoader('MaterialIcons')..addFont(Future.value(icons))).load();
    final arial = File('/System/Library/Fonts/Supplemental/Arial.ttf');
    if (arial.existsSync()) {
      final font = arial.readAsBytesSync().buffer.asByteData();
      for (final family in ['Roboto', '.SF Pro Text']) {
        await (FontLoader(family)..addFont(Future.value(font))).load();
      }
    }
    host = await AssetServer.start();
    images = HttpOverrides.runWithHttpOverrides(
      () => HttpClient(),
      _LocalImages(),
    );
    Directory(_output).createSync(recursive: true);
  });
  tearDownAll(() async {
    images.close(force: true);
    await host.stop();
  });

  for (final theme in Brightness.values) {
    testWidgets('render the active board in ${theme.name}', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(top: 135, bottom: 102);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        uiTemplateKey: 'aurora_v1',
        'language': 'ru',
        'psygames_active_profile': 'nzt48',
        'psygames_submarines_level_nzt48': '3',
      });
      final state = await SharedState.open();
      final key = GlobalKey();
      addTearDown(() {
        PetHost.unbind(key);
        debugNetworkImageHttpClientProvider = null;
        GameExit.feedback = null;
      });
      const seed = 5;
      await tester.runAsync(() async {
        debugNetworkImageHttpClientProvider = () => images;
        PetHost.bind(key, state, host.origin, host.assetRevision);
        GameExit.feedback = () {};
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: appShellTheme(state, brightness: theme),
              home: AuroraGameScope(
                route: '/games/submarines',
                child: SubmarinesScreen(state: state, seed: seed),
              ),
            ),
          ),
        );
        for (var i = 0; i < 22; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
          await tester.pump(const Duration(milliseconds: 24));
        }
      });
      final board = SubBoard.deal(3, Random(seed));
      final sea = board.sea;
      final ships = sea.ships.values.toList();
      final occupied = ships.expand((x) => x).toSet();
      final misses = [
        for (var r = 0; r < sea.size; r++)
          for (var c = 0; c < sea.size; c++)
            if (!occupied.contains((r, c)) &&
                (r + c).isEven &&
                (r == c || r + c == sea.size - 1))
              (r, c),
      ];
      for (final (r, c) in [...misses, ...ships[0], ships[1].first]) {
        await tester.tap(find.byKey(ValueKey('sub-cell-$r-$c')));
        await tester.pump();
      }
      expect(find.byKey(const ValueKey('sub-ship-ship0')), findsOneWidget);
      expect(find.byKey(const ValueKey('sub-ship-ship1')), findsNothing);
      expect(find.byType(GamePet), findsOneWidget);
      expect(find.byKey(const Key('game-feedback')), findsOneWidget);
      final counter = find.text(
        '${misses.length + ships[0].length + 1}/${board.budget}',
      );
      final counterText = find.descendant(
        of: counter,
        matching: find.byType(RichText),
      );
      expect(
        tester.renderObject<RenderParagraph>(counterText).didExceedMaxLines,
        isFalse,
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.runAsync(() async {
        final render =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final shot = await render.toImage(pixelRatio: 2);
        final bytes = await shot.toByteData(format: ui.ImageByteFormat.png);
        await File('$_output/sea-battle-${theme.name}.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        shot.dispose();
      });
      debugNetworkImageHttpClientProvider = null;
      expect(tester.takeException(), isNull);
    });
  }
}
