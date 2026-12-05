import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _captureOrigin = String.fromEnvironment('PSY_BUGFX_CAPTURE_ORIGIN');
const _legacy = bool.fromEnvironment('PSY_BUGFX_RECT_LEGACY');
const _board = Key('board');
const _retry = Key('puzzle-solution-retry');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Future<SharedState> open(
    WidgetTester t,
    String mode,
    GlobalKey shot, {
    double largeText = 1,
  }) async {
    GamePreset.clear();
    addTearDown(GamePreset.clear);
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1560);
    t.view.padding = const FakeViewPadding(top: 44, bottom: 30);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_puzzles_${mode.toLowerCase()}_level_nzt48': '1',
      'psygames_sound_enabled': 'false',
    });
    final state = await SharedState.open();
    await L.load('ru');
    await t.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(largeText)),
            child: child!,
          ),
          home: PuzzlesScreen(state: state, mode: mode, seed: 20261202),
        ),
      ),
    );
    for (var i = 0; i < 80 && find.byKey(_board).evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 75));
    }
    expect(find.byKey(_board), findsOneWidget);
    await t.pumpAndSettle();
    return state;
  }

  if (!_legacy) {
    testWidgets(
      'personal Palisade: keep HUD, reject a solved preview, restart and play',
      (t) async {
        final shot = GlobalKey();
        final semantics = t.ensureSemantics();
        final reports = <Map<String, dynamic>>[];
        SessionReport.sink = (body) async =>
            reports.add(jsonDecode(body) as Map<String, dynamic>);
        addTearDown(() => SessionReport.sink = null);
        final state = await open(t, 'Palisade', shot, largeText: 1.65);
        final level = '${L.t('puzzleHudLevel')}: 1/4';
        final dimensions = '${L.t('puzzleHudBoard')}: 5×5, области по 5 клеток';
        expect(find.bySemanticsLabel(level), findsOneWidget);
        final boardDetails = find.bySemanticsLabel(dimensions);
        if (boardDetails.evaluate().isEmpty) {
          await t.tap(find.byKey(const Key('game-hud-more')));
          await t.pumpAndSettle();
          expect(boardDetails, findsOneWidget);
          await t.tapAt(const Offset(15, 20));
          await t.pumpAndSettle();
        } else {
          expect(find.text('5×5 · 5'), findsOneWidget);
        }

        final stars = state.get('psygames_puzzles_palisade_stars_nzt48');
        final initialPos = PuzzlesScreen.debugEngine!.statePos;
        await t.tap(find.bySemanticsLabel(L.t('puzzleShowSolution')));
        await t.pumpAndSettle();
        final retry = find.byKey(_retry);
        expect(retry.hitTestable(), findsOneWidget);
        expect(
          find.descendant(of: retry, matching: find.text(L.t('sdkStartOver'))),
          findsOneWidget,
        );
        expect(PuzzlesScreen.debugEngine!.status, 1);
        expect(find.byKey(const Key('next')), findsNothing);
        expect(state.get('psygames_puzzles_palisade_level_nzt48'), '1');
        expect(state.get('psygames_puzzles_palisade_stars_nzt48'), stars);
        expect(reports.single['details'], containsPair('solver_used', true));
        expect(reports.single['details'], containsPair('passed', false));
        await _capture(shot, 'palisade-solution');

        await t.tap(retry);
        await t.pumpAndSettle();
        expect(retry, findsNothing);
        expect(find.bySemanticsLabel(level), findsOneWidget);
        final engine = PuzzlesScreen.debugEngine!;
        expect(engine.status, 0);
        expect(engine.statePos, initialPos);
        final rect = t.getRect(find.byKey(_board));
        for (final (x, y) in [(.22, .13), (.32, .13), (.41, .13), (.50, .30)]) {
          if (engine.statePos > initialPos) break;
          await t.tapAt(rect.topLeft + Offset(rect.width * x, rect.height * y));
          await t.pump();
        }
        expect(
          engine.statePos,
          greaterThan(initialPos),
          reason: 'fresh Palisade accepts player moves',
        );
        expect(
          reports,
          hasLength(1),
          reason: 'retrying is not a scored attempt',
        );
        expect(state.get('psygames_puzzles_palisade_stars_nzt48'), stars);
        expect(t.takeException(), isNull);
        await _capture(shot, 'palisade-retry');
        semantics.dispose();
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('Rectangles 7×7: measure physical grid and exercise both edges', (
    t,
  ) async {
    final shot = GlobalKey();
    await open(t, 'Rectangles', shot);
    final board = find.byKey(_board);
    final paint = find
        .descendant(of: board, matching: find.byType(CustomPaint))
        .first;
    final p = t.widget<CustomPaint>(paint).painter! as PuzzlePainter;
    final bounds = t.getRect(board);
    final engine = PuzzlesScreen.debugEngine!;
    final ink = puzzleInkBounds(p.frame, engine.size)!;
    final matrix = PuzzleViewport.fit(bounds.size, engine.size, p.viewport);
    final left = bounds.left + matrix.origin.dx + ink.left * matrix.scale;
    final right = bounds.left + matrix.origin.dx + ink.right * matrix.scale;
    final gridWidth = right - left;
    debugPrint(
      'RECT_METRICS baseline=$_legacy logicalViewport=${t.view.physicalSize / t.view.devicePixelRatio} '
      'inkWidth=$gridWidth margins=$left,${360 - right}',
    );
    final modeSize = t.widget<GameShell>(find.byType(GameShell)).hud[1].value;
    expect(modeSize, matches(RegExp(r'\b7\s*[x×]\s*7\b')));
    if (_legacy) {
      expect(p.viewport, isNull);
      expect(gridWidth, lessThan(310));
    } else {
      expect(p.viewport, ink);
      expect(gridWidth, greaterThan(345));
    }
    final screenField = t.getRect(find.byKey(const Key('game-field')));
    final bottomBar = t.getRect(find.byKey(const Key('game-bar-aurora')));
    expect(screenField.contains(bounds.topLeft), isTrue);
    expect(bounds.bottom, lessThan(bottomBar.top));
    expect(find.byKey(const Key('game-pause')).hitTestable(), findsOneWidget);
    await _capture(shot, _legacy ? 'rectangles-before' : 'rectangles-after');
    if (!_legacy) {
      Offset cell(int x, int y) =>
          bounds.topLeft +
          Offset((x + .5) * bounds.width / 7, (y + .5) * bounds.height / 7);
      final initial = engine.statePos;
      Future<void> draw(Offset a, Offset b) async {
        final gesture = await t.startGesture(a);
        await gesture.moveTo(Offset.lerp(a, b, .5)!);
        await t.pump(const Duration(milliseconds: 140));
        await gesture.moveTo(b);
        await gesture.up();
        await t.pump();
      }

      await draw(cell(0, 0), cell(1, 1));
      expect(
        engine.statePos,
        greaterThan(initial),
        reason: 'touch reaches top-left edge cells',
      );
      final first = engine.statePos;
      await draw(cell(6, 6), cell(5, 5));
      expect(
        engine.statePos,
        greaterThan(first),
        reason: 'touch reaches bottom-right edge cells',
      );
      await t.tap(find.bySemanticsLabel(L.t('btn_undo')));
      await t.pumpAndSettle();
      expect(engine.statePos, first, reason: 'the shared toolbar stays usable');
      await _capture(shot, 'rectangles-edge-move');
    }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}

Future<void> _capture(GlobalKey shot, String name) async {
  if (_captureOrigin.isEmpty) return;
  final uri = Uri.parse(
    '$_captureOrigin/${Platform.isIOS ? 'ios' : 'android'}-$name.png',
  );
  expect(uri.scheme, 'http');
  expect(uri.host, '127.0.0.1');
  final boundary =
      shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 2);
  final client = HttpClient();
  try {
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    final request = await client.postUrl(uri);
    request.headers.contentType = ContentType('image', 'png');
    request.add(png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes));
    final result = await request.close();
    await result.drain<void>();
    expect(result.statusCode, HttpStatus.created);
  } finally {
    client.close(force: true);
    image.dispose();
  }
}
