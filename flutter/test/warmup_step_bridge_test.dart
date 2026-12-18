import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/game_time_strip.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/warmup_owner.dart';
import 'package:psygames_flutter/shell/warmup_progress.dart';
import 'package:psygames_flutter/shell/warmup_step_bridge.dart';

/// 🔴 НАТИВНЫЙ МОСТ МЕЖДУ ДВУМЯ НАТИВНЫМИ ШАГАМИ ЗАРЯДКИ.
///
/// Решение Дениса 01.10.2026: «зачем вебом скреплять переходы между двумя
/// упражнениями? это лишний глюк». Веб присылает `warmupStepDone`
/// (`frontend/src/services/hostWarmup.ts`), оболочка показывает этот экран и по
/// выбору человека сама открывает следующую игру (`hybrid_app.dart::_warmupStepDone`).
/// Здесь меряется сам экран: отсчёт уводит дальше сам, кнопки дают нужный выбор,
/// «Остановить» переспрашивает и держит отсчёт, пока висит вопрос.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => L.load('ru'));

  final msg = <String, Object?>{
    'op': 'warmupStepDone',
    'fromIdx': 0,
    'total': 5,
    'playedSteps': [0],
    'evening': false,
    'next': {'url': '/games/word-pairs?wu=1&level=3', 'title': 'Пары слов'},
    'afterNext': {'url': '/games/digit-span?wu=1', 'title': 'Объём цифр'},
    'played': {'score': 5, 'time_seconds': 29.0, 'errors': 0},
  };

  WarmupBridgeChoice? got;
  var popped = false;

  Future<void> open(WidgetTester tester, {int? seconds}) async {
    got = null;
    popped = false;
    final done = WarmupStepDone.fromJson(msg)!;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => Scaffold(
          body: TextButton(
            onPressed: () async {
              got = await Navigator.of(c).push<WarmupBridgeChoice>(
                MaterialPageRoute(builder: (_) => WarmupStepBridge(done: done, seconds: seconds)),
              );
              popped = true;
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  test('сообщение веба читается целиком; без адреса следующего шага — отказ', () {
    final d = WarmupStepDone.fromJson(msg)!;
    expect(d.fromIdx, 0);
    expect(d.total, 5);
    expect(d.nextUrl, '/games/word-pairs?wu=1&level=3');
    expect(d.nextTitle, 'Пары слов');
    expect(d.afterNextTitle, 'Объём цифр');
    expect(d.score, 5);
    expect(d.seconds, 29.0);
    expect(WarmupStepDone.fromJson({...msg, 'next': {'title': 'x'}}), isNull);
    expect(WarmupStepDone.fromJson({...msg, 'fromIdx': null}), isNull);
  });

  testWidgets('🔴 отсчёт уводит на следующую игру сам — без нажатия', (tester) async {
    await open(tester);
    expect(find.text('Пары слов'), findsOneWidget);
    final progress = tester.widget<WarmupProgressStrip>(
      find.byKey(const Key('warmup-bridge-progress')),
    ).progress;
    expect(progress.segments.take(3), [
      WarmupSegmentState.played,
      WarmupSegmentState.active,
      WarmupSegmentState.pending,
    ]);
    expect(find.textContaining('1/5'), findsNothing);
    expect(find.byKey(const Key('warmup-bridge-played')), findsOneWidget);
    expect(find.textContaining(L.t('startingInN').replaceAll('{n}', '5')), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(got, WarmupBridgeChoice.go);
  });

  testWidgets('«Старт сейчас» — сразу дальше', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('warmup-bridge-go')));
    await tester.pumpAndSettle();
    expect(got, WarmupBridgeChoice.go);
  });

  testWidgets('«Пропустить» — выбор skip', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('warmup-bridge-skip')));
    await tester.pumpAndSettle();
    expect(got, WarmupBridgeChoice.skip);
  });

  testWidgets('🔴 «Остановить» переспрашивает; пока висит вопрос — отсчёт стоит', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('warmup-bridge-stop')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('warmup-bridge-keep')), findsOneWidget);
    // Под вопросом время идёт — но на следующую игру мост не уходит.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(popped, isFalse, reason: 'отсчёт ушёл на следующую игру под вопросом «остановить?»');
    // «Продолжить зарядку» — вопрос закрыт, отсчёт снова идёт и уводит дальше.
    await tester.tap(find.byKey(const Key('warmup-bridge-keep')));
    await tester.pumpAndSettle();
    expect(popped, isFalse);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(got, WarmupBridgeChoice.go);
  });

  testWidgets('«Остановить» → «Остановить» — выбор stop', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('warmup-bridge-stop')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('warmup-bridge-stop-yes')));
    await tester.pumpAndSettle();
    expect(got, WarmupBridgeChoice.stop);
  });

  testWidgets('системное «назад» не уводит молча — тот же вопрос', (tester) async {
    await open(tester);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).last);
    await nav.maybePop();
    await tester.pumpAndSettle();
    expect(popped, isFalse);
    expect(find.byKey(const Key('warmup-bridge-keep')), findsOneWidget);
  });

  testWidgets('тексты моста — из словаря, а не сырые ключи', (tester) async {
    await open(tester);
    for (final key in ['complexWarmup', 'bridgeJustPlayed', 'onbNext', 'ctaStartNow', 'skipGameNamed', 'stopComplex']) {
      expect(L.t(key), isNot(key), reason: 'ключ $key не попал в словарь приложения');
    }
  });

  group('🔴 полоска серии в нативном шаге (63bccf96)', () {
    Widget game() => GameShell(title: 'Game', field: (_, _) => const Center(child: Text('ИГРА')));

    Future<int> frame(WidgetTester tester, WarmupStepInfo? info) async {
      var skips = 0;
      final note = ValueNotifier<WarmupStepInfo?>(info);
      await tester.pumpWidget(MaterialApp(
        home: WarmupStepFrame(
          info: note,
          onSkip: () { skips++; return true; },
          child: game(),
        ),
      ));
      await tester.pump();
      return skips;
    }

    test('ответ веба читается; неактивная зарядка — пусто', () {
      final i = WarmupStepInfo.fromJson({'active': true, 'idx': 1, 'total': 5, 'title': 'Пары слов'})!;
      expect(i.idx, 1);
      expect(i.total, 5);
      expect(WarmupStepInfo.fromJson({'active': false, 'idx': 1, 'total': 5}), isNull);
      expect(WarmupStepInfo.fromJson(null), isNull);
    });

    testWidgets('step results distinguish played, skipped, active and pending', (tester) async {
      await frame(tester, WarmupStepInfo.fromJson({
        'active': true, 'idx': 2, 'total': 5, 'title': 'Пары слов',
        'playedSteps': [0],
      }));
      final strip = find.byKey(const Key('warmup-position'));
      expect(tester.widget<WarmupProgressStrip>(strip).progress.segments, [
        WarmupSegmentState.played,
        WarmupSegmentState.skipped,
        WarmupSegmentState.active,
        WarmupSegmentState.pending,
        WarmupSegmentState.pending,
      ]);
      expect(find.textContaining('3/5'), findsNothing);
      expect(
        tester.widget<Semantics>(find.descendant(
          of: strip, matching: find.byType(Semantics),
        ).first).properties.value,
        contains('3/5'),
      );
      expect(tester.getRect(strip).bottom,
          tester.getRect(find.byKey(const Key('game-field'))).top);
      expect(find.text('ИГРА'), findsOneWidget);
      expect(find.byKey(const Key('warmup-skip-step')), findsOneWidget);
      expect(find.byKey(const Key('warmup-footer-pause')), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const Key('warmup-skip-step'))).dy,
        greaterThan(tester.getBottomLeft(find.byKey(const Key('warmup-position'))).dy),
      );
    });

    testWidgets('no invented segments and no field jump while host metadata loads', (tester) async {
      final note = ValueNotifier<WarmupStepInfo?>(null);
      addTearDown(note.dispose);
      await tester.pumpWidget(MaterialApp(home: WarmupStepFrame(
        info: note, onSkip: () => true, child: game(),
      )));
      final strip = find.byKey(const Key('warmup-position'));
      final field = find.byKey(const Key('game-field'));
      final before = tester.getRect(field);
      expect(strip, findsNothing);
      note.value = WarmupStepInfo.fromJson({
        'active': true, 'idx': 0, 'total': 3, 'title': 'Корси',
        'playedSteps': <int>[],
      });
      await tester.pump();
      expect(strip, findsOneWidget);
      expect(tester.getRect(field), before);
    });

    testWidgets('timed workout exercise keeps the route in the one progress slot', (tester) async {
      final note = ValueNotifier<WarmupStepInfo?>(null);
      addTearDown(note.dispose);
      await tester.pumpWidget(MaterialApp(home: WarmupStepFrame(
        info: note, onSkip: () => true,
        child: GameShell(
          title: 'Game',
          timeProgress: const GameTimeProgress(elapsedMs: 2000, totalMs: 10000),
          field: (_, _) => const Center(child: Text('ИГРА')),
        ),
      )));
      final time = find.byKey(const Key('game-time-strip'));
      final route = find.byKey(const Key('warmup-position'));
      final field = find.byKey(const Key('game-field'));
      final before = tester.getRect(field);
      expect(time, findsNothing);
      expect(route, findsNothing);
      note.value = WarmupStepInfo.fromJson({
        'active': true, 'idx': 1, 'total': 3, 'title': 'Тренировка',
        'playedSteps': [0],
      });
      await tester.pump();
      expect(time, findsNothing);
      expect(tester.widget<WarmupProgressStrip>(route).progress.segments, [
        WarmupSegmentState.played,
        WarmupSegmentState.active,
        WarmupSegmentState.pending,
      ]);
      expect(tester.getRect(field), before);
      expect(tester.getRect(route).bottom, before.top);
    });

    testWidgets('без числа шагов пропуск не обещает открыть следующую игру', (tester) async {
      const owner = WarmupOwner('run', 7, 'attempt');
      final info = ValueNotifier<WarmupStepInfo?>(
        const WarmupStepInfo(idx: 7, total: 0, title: '', owner: owner),
      );
      addTearDown(info.dispose);
      var requests = 0;
      await tester.pumpWidget(MaterialApp(home: WarmupStepFrame(
        info: info,
        validateSkip: (snapshot) => snapshot?.owner == owner,
        onSkip: () { requests++; return true; },
        child: game(),
      )));
      await tester.tap(find.byKey(const Key('warmup-skip-step')));
      await tester.pumpAndSettle();
      final confirm = find.byKey(const Key('skip-step-confirm'));
      expect(find.descendant(of: confirm, matching: find.text(L.t('skip'))), findsOneWidget);
      expect(find.text(L.t('warmupNextGame')), findsNothing);
      expect(find.text(L.t('warmupFinish')), findsNothing);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(requests, 1);
    });

    testWidgets('⏭ переспрашивает: «Отмена» — остаёмся, «Пропустить» — пропуск', (tester) async {
      var skips = 0;
      final note = ValueNotifier<WarmupStepInfo?>(const WarmupStepInfo(idx: 1, total: 5, title: 'Пары слов'));
      await tester.pumpWidget(MaterialApp(
        home: WarmupStepFrame(info: note, onSkip: () { skips++; return true; }, child: game()),
      ));
      await tester.tap(find.byKey(const Key('warmup-skip-step')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('skip-step-body')), findsOneWidget);
      await tester.tap(find.byKey(const Key('skip-step-stay')));
      await tester.pumpAndSettle();
      expect(skips, 0, reason: '«Отмена» не должна пропускать шаг');
      await tester.tap(find.byKey(const Key('warmup-skip-step')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('skip-step-confirm')));
      await tester.pumpAndSettle();
      expect(skips, 1);
    });

    testWidgets('два подтверждения одного диалога не закрывают страницу игры', (tester) async {
      const owner = WarmupOwner('run', 6, 'attempt');
      final info = ValueNotifier<WarmupStepInfo?>(
        const WarmupStepInfo(idx: 6, total: 8, title: 'Пары слов', owner: owner),
      );
      addTearDown(info.dispose);
      var requests = 0;
      final navigation = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(navigatorKey: navigation, home: const SizedBox()));
      final route = MaterialPageRoute<void>(
        builder: (_) => WarmupStepFrame(
          info: info,
          onSkip: () { requests++; return true; },
          child: game(),
        ),
      );
      navigation.currentState!.push(route);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('warmup-skip-step')));
      await tester.pumpAndSettle();
      final confirm = tester.widget<FilledButton>(
        find.byKey(const Key('skip-step-confirm')),
      ).onPressed!;
      // Both callbacks may already have reached the UI queue before the
      // dialog finishes its closing animation.
      confirm();
      confirm();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(requests, 1);
      expect(route.isCurrent, isTrue);
      expect(find.text('ИГРА'), findsOneWidget);
    });

    testWidgets('открытый диалог не пропускает новый шаг с другим владельцем', (tester) async {
      const previous = WarmupOwner('run', 6, 'old');
      const next = WarmupOwner('run', 7, 'new');
      final info = ValueNotifier<WarmupStepInfo?>(
        const WarmupStepInfo(idx: 6, total: 8, title: 'Пары слов', owner: previous),
      );
      addTearDown(info.dispose);
      var requests = 0;
      await tester.pumpWidget(MaterialApp(home: WarmupStepFrame(
        info: info,
        validateSkip: (snapshot) => snapshot?.owner == info.value?.owner,
        onSkip: () { requests++; return true; },
        child: game(),
      )));
      await tester.tap(find.byKey(const Key('warmup-skip-step')));
      await tester.pumpAndSettle();
      info.value = const WarmupStepInfo(idx: 7, total: 8, title: 'Корси', owner: next,
          progress: WarmupProgress(active: 7, total: 8, playedSteps: [0, 3]));
      await tester.pump();
      await tester.tap(find.byKey(const Key('skip-step-confirm')));
      await tester.pumpAndSettle();
      expect(requests, 0);
      expect(tester.widget<WarmupProgressStrip>(
        find.byKey(const Key('warmup-position')),
      ).progress.active, 7);
      await tester.tap(find.byKey(const Key('warmup-skip-step')));
      await tester.pumpAndSettle();
      expect(find.text(L.t('warmupFinish')), findsOneWidget);
    });

    testWidgets('night chrome ends with the route and never overrides the game theme', (tester) async {
      final info = ValueNotifier<WarmupStepInfo?>(
        const WarmupStepInfo(idx: 1, total: 3, title: 'Дыхание', evening: true),
      );
      addTearDown(info.dispose);
      final light = classicShellTheme(Brightness.light);
      final dark = classicShellTheme(Brightness.dark);
      Future<void> show({ThemeData? override}) async {
        await tester.pumpWidget(MaterialApp(
          theme: light,
          builder: (_, child) => AppStatusBarStyle(child: child!),
          home: WarmupStepFrame(
            chromeTheme: override,
            info: info,
            onSkip: () => true,
            child: game(),
          ),
        ));
        await tester.pumpAndSettle();
      }

      final surface = find.byKey(const Key('warmup-step-surface'));
      final skip = find.byKey(const Key('warmup-skip-step'));
      Iterable<Brightness?> statusStyles() => tester
          .widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          )
          .map((region) => region.value.statusBarIconBrightness);

      await show(override: dark);
      expect(tester.widget<Material>(surface).color, dark.colorScheme.surface);
      expect(Theme.of(tester.element(find.byType(GameShell))).brightness, Brightness.light);
      expect(statusStyles(), [Brightness.dark, Brightness.light]);
      await tester.tap(skip);
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(find.byType(AlertDialog))).brightness, Brightness.dark);
      await tester.tap(find.byKey(const Key('skip-step-stay')));
      await tester.pumpAndSettle();
      await show();
      expect(tester.widget<Material>(surface).color, light.colorScheme.surface);
      expect(statusStyles(), [Brightness.dark]);
    });

    testWidgets('no same-class replacement leaves the last step open and still skippable', (tester) async {
      var skips = 0;
      var attempts = 0;
      const owner = WarmupOwner('run', 4, 'attempt');
      final info = ValueNotifier<WarmupStepInfo?>(
        const WarmupStepInfo(idx: 4, total: 5, title: 'Пары слов', owner: owner),
      );
      addTearDown(info.dispose);
      await tester.pumpWidget(MaterialApp(home: WarmupStepFrame(
        info: info, child: game(),
        onSkip: () { skips++; return true; },
        onReplace: (actual) async { expect(actual, owner); attempts++; return false; },
      )));
      await tester.tap(find.byKey(const Key('warmup-skip-step')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('skip-step-replace')));
      await tester.pumpAndSettle();
      expect(attempts, 1);
      expect(skips, 0);
      expect(find.text(L.t('warmupNoReplacement')), findsOneWidget);
      expect(find.text(L.t('warmupFinish')), findsOneWidget);
      await tester.tap(find.byKey(const Key('skip-step-confirm')));
      await tester.pumpAndSettle();
      expect(skips, 1);
    });

    testWidgets('Aurora keeps Pause and Skip fixed with or without game actions and over fullscreen fields', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.reset);
      final info = ValueNotifier<WarmupStepInfo?>(WarmupStepInfo.fromJson({
        'active': true, 'idx': 2, 'total': 4, 'title': 'Pairs', 'playedSteps': [0],
      }));
      addTearDown(info.dispose);
      Future<void> show({Widget? aux, bool fieldOnly = false, bool jewelPause = true, Brightness brightness = Brightness.light}) => tester.pumpWidget(MaterialApp(
        theme: applyUiTemplate(classicShellTheme(brightness), UiTemplate.aurora),
        home: WarmupStepFrame(info: info, onSkip: () => true, child: GameShell(
          title: 'Game',
          field: (_, _) => const SizedBox.expand(),
          auxRow: aux, fieldOnly: fieldOnly, auroraJewelPause: jewelPause,
        )),
      ));
      await show();
      await tester.pumpAndSettle();
      final pause = find.byKey(const Key('game-pause'));
      final skip = find.byKey(const Key('warmup-skip-step'));
      final pausePosition = tester.getCenter(pause).dx;
      final skipPosition = tester.getCenter(skip).dx;
      final pauseHeightPosition = tester.getCenter(pause).dy;
      final skipHeightPosition = tester.getCenter(skip).dy;
      expect(tester.getCenter(skip).dx, greaterThan(tester.getCenter(pause).dx));
      await show(aux: const AuxBar(children: [
        AuxAction(icon: Icons.lightbulb_outline, label: 'Hint'),
        AuxAction(icon: Icons.undo, label: 'Undo'),
        AuxAction(icon: Icons.palette, label: 'Color'),
        AuxAction(icon: Icons.edit, label: 'Notes'),
      ]));
      await tester.pumpAndSettle();
      final footer = find.byKey(const Key('game-bar-aurora'));
      expect(find.descendant(of: footer, matching: skip), findsOneWidget);
      expect(tester.getCenter(pause).dx, closeTo(pausePosition, 0.01));
      final scroll = find.byKey(const Key('trail-actions-scroll'));
      expect(scroll, findsOneWidget);
      await tester.drag(scroll, const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(tester.getCenter(skip).dx, closeTo(skipPosition, 0.01));
      expect(find.descendant(of: skip, matching: find.text(L.t('skip'))), findsOneWidget);
      expect(tester.takeException(), isNull);
      await show(aux: const SizedBox(height: 92), brightness: Brightness.dark, jewelPause: false);
      await tester.pumpAndSettle();
      expect(tester.getCenter(pause).dy, closeTo(pauseHeightPosition, 0.01));
      expect(tester.getCenter(skip).dy, closeTo(skipHeightPosition, 0.01));
      await show(fieldOnly: true);
      await tester.pumpAndSettle();
      final strip = find.byKey(const Key('warmup-position'));
      expect(tester.widget<WarmupProgressStrip>(strip).progress.segments, [
        WarmupSegmentState.played, WarmupSegmentState.skipped,
        WarmupSegmentState.active, WarmupSegmentState.pending,
      ]);
      expect(tester.getRect(strip).bottom,
          tester.getRect(find.byKey(const Key('game-field'))).top);
      expect(tester.getCenter(pause).dx, closeTo(pausePosition, 0.01));
      expect(tester.getCenter(skip).dx, closeTo(skipPosition, 0.01));
      expect(tester.getCenter(pause).dy, closeTo(pauseHeightPosition, 0.01));
      expect(tester.getCenter(skip).dy, closeTo(skipHeightPosition, 0.01));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Classic has one Pause, with Skip immediately to its right', (tester) async {
      await frame(tester, null);
      final pause = find.byKey(const Key('warmup-footer-pause'));
      final skip = find.byKey(const Key('warmup-skip-step'));
      expect(find.byTooltip(L.t('teachPause')), findsNothing);
      expect(tester.getTopLeft(pause).dx, 12);
      expect(tester.getTopRight(pause).dx, tester.getTopLeft(skip).dx);
    });

    testWidgets('rejected skip keeps the current game open and lets the player retry', (tester) async {
      final info = ValueNotifier<WarmupStepInfo?>(const WarmupStepInfo(idx: 0, total: 3, title: 'Галактики'));
      addTearDown(info.dispose);
      var attempts = 0;
      await tester.pumpWidget(MaterialApp(home: WarmupStepFrame(
        info: info,
        child: game(),
        onSkip: () async => ++attempts == 2,
      )));
      await tester.tap(find.byKey(const Key('warmup-skip-step')));
      await tester.pumpAndSettle();
      final confirm = find.byKey(const Key('skip-step-confirm'));
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('skip-step-failed')), findsOneWidget);
      expect(find.text('ИГРА'), findsOneWidget);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(confirm, findsNothing);
    });
  });
}
