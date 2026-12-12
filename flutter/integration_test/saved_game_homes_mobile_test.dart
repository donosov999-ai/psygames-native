import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/memory_palace/model.dart';
import 'package:psygames_flutter/games/memory_palace/resume.dart';
import 'package:psygames_flutter/games/memory_palace/screen.dart';
import 'package:psygames_flutter/games/picture_pairs/model.dart';
import 'package:psygames_flutter/games/picture_pairs/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/gem_palette_material.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _capture = ValueKey('saved-game-homes-frame');
const _saveFrames = bool.fromEnvironment('PSYGAMES_SAVE_MOBILE_EVIDENCE');
// Only set on a disposable install: this test seeds the real profile storage.
const _isolated = bool.fromEnvironment('PSYGAMES_ISOLATED_INSTALL');
Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _see(WidgetTester t, Finder f) async {
  final limit = Stopwatch()..start();
  while (f.evaluate().isEmpty && limit.elapsed < const Duration(seconds: 15)) {
    await t.pump(const Duration(milliseconds: 50));
  }
  expect(f, findsWidgets);
}

Future<void> _captureHome(WidgetTester t, String label) async {
  if (!_saveFrames) return;
  final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(_capture));
  final image = await boundary.toImage(pixelRatio: t.view.devicePixelRatio);
  try {
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    final path = '${Directory.systemTemp.path}/$label.png';
    await File(path).writeAsBytes(png.buffer.asUint8List());
    debugPrint('MOBILE_SAVED_HOME: $path');
  } finally {
    image.dispose();
  }
}

Future<void> _mount(
  WidgetTester t,
  SharedState state,
  String route,
  Brightness brightness,
) async {
  await t.pumpWidget(
    RepaintBoundary(
      key: _capture,
      child: MaterialApp(
        theme: appShellTheme(
          state,
          brightness: brightness,
          templateOverride: UiTemplate.aurora,
        ),
        home: AuroraGameScope(
          route: route,
          child: HybridApp.native[route]!(state),
        ),
      ),
    ),
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late SharedState state;
  final reports = <String>[];
  setUpAll(() async {
    await L.load('ru');
    await LevelRules.load();
    await GemPaletteEngine.initialize();
  });
  setUp(() async {
    if (!_isolated) SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    await state.set('psygames_active_profile', 'nzt48');
    await state.set('psygames_sound_enabled', 'false');
    reports.clear();
    SessionReport.sink = (report) async => reports.add(report);
  });
  tearDown(() => SessionReport.sink = null);

  testWidgets(
    'phone: saved Picture Pairs stays hidden and starts on Continue',
    (t) async {
      const level = 2;
      await state.set('psygames_picture_pairs_level_nzt48', '$level');
      final old = PairsGame(level: level, rnd: Random(321));
      final symbol = old.cards.first.symbol;
      for (var i = 0; i < old.cards.length; i++) {
        if (old.cards[i].symbol == symbol) old.tap(i);
      }
      old.settleMatch();
      await ResumeStore(
        state,
        pairsGameId,
        pairsResumeVersion,
      ).save(pairsSnapshot(old, free: false, score: 0, elapsed: 12));
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      state = await SharedState.open();
      final before = state.snapshot();
      await _mount(t, state, '/games/picture-pairs', Brightness.light);
      final resume = _key('pp-resume-choice');
      await _see(t, resume);
      await t.ensureVisible(resume);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(resume.hitTestable());
      await t.pump(const Duration(milliseconds: 300));
      final preview = _key('picture-pairs-setup-field');
      await _see(t, preview);
      expect(find.byTooltip(L.t('puzzleShowSolution')), findsNothing);
      final cards = find.descendant(
        of: preview,
        matching: find.byType(PairCardView),
      );
      expect(
        t.widgetList<PairCardView>(cards).map((w) => w.faceUp),
        old.cards.map((c) => c.matched),
      );
      expect(
        t.widgetList<PairCardView>(cards).every((w) => w.onTap == null),
        isTrue,
      );
      await t.pump(const Duration(seconds: 2));
      expect(state.snapshot(), before);
      expect(reports, isEmpty);
      await _captureHome(t, 'picture-pairs-saved-light');

      await t.tap(_key('pp-start').hitTestable());
      await _see(t, find.byKey(const Key('карта0')));
      expect(preview, findsNothing);
      final live = t
          .widgetList<PairCardView>(find.byType(PairCardView))
          .toList();
      expect(live.map((w) => w.card.symbol), old.cards.map((c) => c.symbol));
      expect(live.map((w) => w.card.matched), old.cards.map((c) => c.matched));
      expect(reports, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'phone: saved Memory Palace recall resumes without revealing placements',
    (t) async {
      const level = 4;
      await state.set('psygames_memory_palace_level_nzt48', '$level');
      final content = MemoryPalaceContent.fromJsonString(
        await rootBundle.loadString('assets/memory-palace.json'),
      );
      final now = DateTime.now().millisecondsSinceEpoch;
      final old =
          MemoryPalaceSession.create(content, 'mobile-resume-fixture', level)
            ..start(now - 15000)
            ..continueToPlacement();
      for (var i = 0; i < old.round.lociCount; i++) {
        old.selectItem(old.round.targetItems[i].id);
        old.selectLocus(i);
      }
      old.confirmPlacements();
      old.startRecall();
      old.selectRecallItem(old.finalizedPlacements!.first, now);
      expect(old.phase, MemoryPalacePhase.recallForward);
      await ResumeStore(
        state,
        memoryPalaceGameId,
        memoryPalaceResumeVersion,
      ).save(memoryPalaceSnapshot(old, level, now)!);
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      state = await SharedState.open();
      final before = state.snapshot();
      await _mount(t, state, '/games/memory-palace', Brightness.dark);
      final preview = _key('memory-palace-setup-field-4');
      await _see(t, preview);
      final candidate = old.round.recallCandidates.first.id;
      expect(_key('setup-candidate-$candidate'), findsOneWidget);
      expect(_key('candidate-$candidate'), findsNothing);
      expect(
        find.byType(PalaceLocusTile),
        findsNothing,
        reason: 'recall must not expose the learned placements',
      );
      await t.pump(const Duration(seconds: 2));
      expect(state.snapshot(), before);
      expect(reports, isEmpty);
      await _captureHome(t, 'memory-palace-saved-dark');

      await t.tap(_key('mp-start').hitTestable());
      await _see(t, _key('candidate-$candidate'));
      expect(preview, findsNothing);
      expect(
        find.text(old.currentRecallLocus!.title(L.locale)),
        findsOneWidget,
      );
      expect(reports, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );
}
