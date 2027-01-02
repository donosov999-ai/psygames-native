import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/faces_names/model.dart';
import 'package:psygames_flutter/games/faces_names/screen.dart';
import 'package:psygames_flutter/games/memory_palace/model.dart';
import 'package:psygames_flutter/games/memory_palace/resume.dart';
import 'package:psygames_flutter/games/memory_palace/screen.dart';
import 'package:psygames_flutter/games/mnemonics_practice/content.dart';
import 'package:psygames_flutter/games/mnemonics_practice/household_item_art.dart';
import 'package:psygames_flutter/games/word_pairs/model.dart';
import 'package:psygames_flutter/games/word_pairs/screen.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedState state;
  late SharedLevelStore store;
  late List<String> reports;
  final haptics = <String>[];
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    haptics.clear();
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments as String);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    state = await SharedState.open();
    store = SharedLevelStore(state);
    await L.load('ru');
    reports = [];
    final previousSink = SessionReport.sink;
    SessionReport.sink = (value) async {
      reports.add(value);
    };
    addTearDown(() => SessionReport.sink = previousSink);
    addTearDown(GamePreset.clear);
  });

  test(
    'authored banks have six complete rounds with separate answer keys',
    () async {
      final content = await MnemonicsPracticeContent.load();
      expect(content.eventRoundCount, 6);
      for (final locale in ['ru', 'en']) {
        L.useForTest(locale, const {});
        final years = <String>{};
        for (var i = 0; i < content.eventRoundCount; i++) {
          final pairs = content.eventPairs(i);
          expect(pairs, hasLength(5));
          expect(pairs.map((p) => p.left).toSet(), hasLength(5));
          expect(pairs.every((p) => years.add(p.right)), isTrue);
        }
      }
      expect(content.householdRoute.map((place) => place.order), [
        1,
        2,
        3,
        4,
        5,
      ]);
      expect(content.householdRounds, hasLength(6));
      final ids = content.householdRounds.expand((round) => round).toList();
      expect(ids.toSet(), hasLength(42));
      expect(_palaceContent().items.map((item) => item.id), containsAll(ids));
    },
  );

  test('every household object has a distinct bundled WebP', () async {
    final content = await MnemonicsPracticeContent.load();
    final paths = <String>{};
    for (final id in content.householdRounds.expand((round) => round)) {
      final path = householdPracticeItemAsset(id);
      expect(path, isNotNull, reason: id);
      expect(paths.add(path!), isTrue, reason: path);
      final data = await rootBundle.load(path);
      expect(data.lengthInBytes, greaterThan(1000), reason: path);
      expect(data.getUint32(0), 0x52494646, reason: path); // RIFF
      expect(data.getUint32(8), 0x57454250, reason: path); // WEBP
    }
    expect(paths, hasLength(42));
    expect(householdPracticeItemAsset('unknown'), isNull);
  });

  testWidgets('Event years are matched and can advance without ranked writes', (
    tester,
  ) async {
    await store.writeInt('word_pairs.level', 9);
    await store.writeStars('word_pairs', {8: 3});
    await state.set('word_pairs_translation_ru', 'existing vocabulary history');
    await _open(tester, '/games/word-pairs', WordPairsScreen(state: state));
    final levelIntro = find.byKey(const Key('level-rule-ok')).hitTestable();
    if (levelIntro.evaluate().isNotEmpty) {
      await tester.tap(levelIntro);
      await tester.pumpAndSettle();
    }
    await _tap(tester, 'wp-mode-translation');
    final before = state.snapshot();

    await _enter(tester, 'wp-events-practice');
    await _checkRules(tester, 'Когда запомните их');
    final widgetState = tester.state(find.byType(WordPairsScreen)) as dynamic;
    final round = widgetState.session as WordPairsSession;
    expect(round.pairs, hasLength(5));
    expect(_key('game-time-strip'), findsNothing);
    await _tap(tester, 'wp-check');
    expect(round.right, isNot(round.pairs.map((p) => p.right).toList()));
    final first = round.pairs.first;
    haptics.clear();
    await _tap(tester, 'wp-left-${first.id}');
    expect(haptics, isEmpty);
    await _tap(tester, 'wp-right-${round.pairs[1].right}');
    expect(round.errors, 1);
    expect(round.matched, isEmpty);
    expect(haptics, ['HapticFeedbackType.heavyImpact']);
    await tester.pump(const Duration(milliseconds: 650));
    await state.set(hapticKey, 'false');
    haptics.clear();
    for (final pair in round.pairs) {
      await _tap(tester, 'wp-left-${pair.id}');
      await _tap(tester, 'wp-right-${pair.right}');
      await tester.pump(const Duration(milliseconds: 650));
    }
    await tester.pumpAndSettle();
    expect(_key('level-result'), findsOneWidget);
    expect(await store.readInt('word_pairs.level'), 9);
    expect(await store.readStars('word_pairs'), {8: 3});
    expect(haptics, isEmpty);
    await state.remove(hapticKey);
    expect(state.snapshot(), before);
    expect(reports, isEmpty);
    await _tap(tester, 'wp-events-next');
    final next = widgetState.session as WordPairsSession;
    expect(next.phase, WordPairsPhase.memorize);
    expect(next.pairs.map((p) => p.right), isNot(contains(first.right)));
    await _tap(tester, 'game-back');
    expect(
      tester.widget<ChoiceChip>(_key('wp-mode-translation')).selected,
      isTrue,
    );
  });

  testWidgets(
    'Household route completes both recalls and leaves a saved palace intact',
    (tester) async {
      final stock = _palaceContent();
      await store.writeInt('memory_palace.level', 4);
      await store.writeStars('memory_palace', {3: 2});
      final now = DateTime.now().millisecondsSinceEpoch;
      final ordinary =
          MemoryPalaceSession.create(stock, 'existing-personal-save', 4)
            ..start(now)
            ..continueToPlacement();
      ordinary.selectItem(ordinary.round.targetItems.first.id);
      ordinary.selectLocus(0);
      final resume = ResumeStore(
        state,
        memoryPalaceGameId,
        memoryPalaceResumeVersion,
      );
      final draft = memoryPalaceSnapshot(ordinary, 4, now)!;
      await resume.save(draft);

      await _open(
        tester,
        '/games/memory-palace',
        MemoryPalaceScreen(state: state, content: stock),
      );
      await _enter(tester, 'mp-household-practice');
      await _checkRules(tester, 'пяти мест');
      final widgetState =
          tester.state(find.byType(MemoryPalaceScreen)) as dynamic;
      final round = widgetState.session as MemoryPalaceSession;
      expect(
        round.round.loci.map((place) => place.id),
        everyElement(startsWith('practice-home-')),
      );
      haptics.clear();
      await _tap(tester, 'mp-to-place');
      expect(haptics, ['HapticFeedbackType.selectionClick']);
      final items = round.round.targetItems;
      for (final (index, item) in items.indexed) {
        await _tap(tester, 'item-${item.id}');
        await _tap(tester, 'locus-$index');
      }
      await _tap(tester, 'mp-confirm');
      await state.set(hapticKey, 'false');
      haptics.clear();
      await _tap(tester, 'mp-to-recall');
      expect(haptics, isEmpty);
      await state.set(hapticKey, 'true');
      await _tap(tester, 'game-pause');
      await tester.pumpAndSettle();
      await _tap(tester, 'pause-resume');
      await tester.pumpAndSettle();
      expect(round.phase, MemoryPalacePhase.recallForward);
      expect(await resume.load(), draft);
      for (final (index, item) in items.indexed) {
        if (index == 1) await state.set(hapticKey, 'false');
        haptics.clear();
        await _tap(tester, 'candidate-${item.id}');
        expect(haptics, [if (index == 0) 'HapticFeedbackType.selectionClick']);
        await tester.pump(const Duration(milliseconds: 650));
      }
      await _tap(tester, 'mp-to-reverse');
      for (final item in items.reversed) {
        await _tap(tester, 'candidate-${item.id}');
        await tester.pump(const Duration(milliseconds: 650));
      }
      await tester.pumpAndSettle();
      expect(round.result?.passed, isTrue);
      expect(_key('level-result'), findsOneWidget);
      expect(await store.readInt('memory_palace.level'), 4);
      expect(await store.readStars('memory_palace'), {3: 2});
      expect(await resume.load(), draft);
      expect(reports, isEmpty);
      await _tap(tester, 'mp-household-next');
      final next = widgetState.session as MemoryPalaceSession;
      expect(
        next.round.targetItems.map((item) => item.id),
        everyElement(isNot(isIn(items.map((item) => item.id)))),
      );
      expect(await resume.load(), draft);
      await _tap(tester, 'game-back');
      await _tap(tester, 'mp-start');
      final restored = widgetState.session as MemoryPalaceSession;
      expect(restored.phase, MemoryPalacePhase.place);
      expect(restored.round.seed, ordinary.round.seed);
      expect(restored.placements, ordinary.placements);
    },
  );

  testWidgets(
    'Written names take the shown spelling or a wrong answer, with no ranked win',
    (tester) async {
      final library = FacesNamesLibrary.fromJsonString(
        File('assets/faces-names.json').readAsStringSync(),
      );
      await store.writeInt('faces_names.level', 8);
      await store.writeStars('faces_names', {7: 3});
      await _open(
        tester,
        '/games/faces-names',
        FacesNamesScreen(state: state, library: library),
      );

      await _enter(tester, 'fn-written-practice');
      await _checkRules(tester, 'напишите имя по памяти');
      final puzzle = generateFacesNamesPuzzle(library, 'written-names-0', 1);
      for (final _ in puzzle.studiedPersonIds) {
        await _tap(tester, 'fn-next');
      }
      for (final prompt in puzzle.interferencePrompts) {
        await _tap(tester, 'sum-${prompt.answer}');
        await tester.pump(const Duration(milliseconds: 650));
      }
      for (final (index, trial) in puzzle.trials.indexed) {
        await _tap(tester, 'face-${trial.targetPersonId}');
        await tester.pump(const Duration(milliseconds: 650));
        expect(_key('name-${trial.targetPersonId}'), findsNothing);
        expect(
          tester.widget<IconButton>(_key('fn-written-submit')).onPressed,
          isNull,
        );
        if (index == 1) await state.set(hapticKey, 'false');
        haptics.clear();
        final person = puzzle.person(trial.targetPersonId)!;
        final name = person.script('ru') ?? person.name;
        await tester.enterText(
          _key('fn-written-name'),
          index == 0 ? '  ${name.toUpperCase()}  ' : '??',
        );
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pump();
        expect(_key('fn-written-name').hitTestable(), findsOneWidget);
        if (index == 0) {
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pump();
        } else {
          await _tap(tester, 'fn-written-submit');
        }
        tester.view.resetViewInsets();
        expect(haptics, [if (index == 0) 'HapticFeedbackType.selectionClick']);
        await tester.pump(const Duration(milliseconds: 650));
      }
      await tester.pumpAndSettle();
      expect(_key('level-result'), findsOneWidget);
      final result =
          "${library.s('ru', 'nameRecall')}: 1/${puzzle.trials.length}";
      expect(find.text(result), findsOneWidget);
      expect(await store.readInt('faces_names.level'), 8);
      expect(await store.readStars('faces_names'), {7: 3});
      expect(reports, isEmpty);
    },
  );

  testWidgets('Practice entries do not appear in workouts', (tester) async {
    GamePreset.set({'wu': '1'});
    await _open(
      tester,
      '/games/faces-names',
      FacesNamesScreen(
        state: state,
        library: FacesNamesLibrary.fromJsonString(
          File('assets/faces-names.json').readAsStringSync(),
        ),
      ),
    );
    expect(find.byType(MnemonicsPracticeEntry), findsNothing);
    expect(_key('fn-next'), findsOneWidget);
  });
}

MemoryPalaceContent _palaceContent() => MemoryPalaceContent.fromJsonString(
  File('assets/memory-palace.json').readAsStringSync(),
);

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _open(WidgetTester tester, String route, Widget game) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(312, 680);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: applyUiTemplate(
        classicShellTheme(Brightness.dark),
        UiTemplate.aurora,
      ),
      home: AuroraGameScope(route: route, child: game),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String key) async {
  final button = find.descendant(
    of: _key(key),
    matching: find.byType(OutlinedButton),
  );
  await _tapFinder(tester, button);
}

Future<void> _checkRules(WidgetTester tester, String passage) async {
  await _tapFinder(tester, find.byTooltip(L.t('btn_rules')));
  await tester.pumpAndSettle();
  expect(_key('game-rules'), findsOneWidget);
  expect(find.textContaining(passage), findsOneWidget);
  await _tap(tester, 'game-rules-close');
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) =>
    _tapFinder(tester, _key(key));

Future<void> _tapFinder(WidgetTester tester, Finder target) async {
  expect(target, findsOneWidget);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(tester.element(target), alignment: .55);
    await tester.pump();
  }
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pump();
}
