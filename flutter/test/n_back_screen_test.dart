import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/n_back/model.dart';
import 'package:psygames_flutter/games/n_back/screen.dart';
import 'package:psygames_flutter/shell/demo_lesson.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fit.dart';

import 'support/real_fonts.dart';

/// Голос для проб: считает, что сказано, и умеет «не иметь голоса».
class _FakeVoice implements VoiceBackend {
  _FakeVoice({required this.system, this.failPlayback = false});
  final bool system;
  final bool failPlayback;
  final played = <String>[];
  final playRates = <double>[];
  final spoken = <String>[];

  @override
  Future<bool> playUrl(String url, double rate) async {
    played.add(url);
    playRates.add(rate);
    return !failPlayback;
  }

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async {
    spoken.add(text);
    return system && !failPlayback;
  }

  @override
  Future<bool> hasSystemVoice(String bcp47) async => system;

  @override
  Future<void> cancel() async {}
}

/// 🔴 N-BACK ИГРАЕТСЯ НАЖАТИЯМИ, РЯД ЧИТАЕТСЯ С ЭКРАНА.
///
/// Какая клетка горит — считывается с сетки игры, как это видит человек; подсмотреть
/// ряд в модели значило бы пройти пробу и при сломанном показе. Отчёт партии
/// перехватывается: в нём проверяются длительность (039822b3) и метки шага «Оценки»
/// (177a13df) — ровно то, что раньше уходило неверным молча.
void main() {
  late SharedState state;
  late _FakeVoice fake;
  final sent = <Map<String, dynamic>>[];
  final stringData = jsonDecode(
    File('assets/l10n/n_back.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  // Словарь и таблица правил — до проб, как в приложении: догруженные посреди партии,
  // они перестраивают шапку каркаса в случайный момент поддельного времени.
  setUpAll(() async {
    await L.load('ru');
    await LevelRules.load();
    final icons = File(
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    await (FontLoader(
          'MaterialIcons',
        )..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync()))))
        .load();
  });

  Future<void> boot(
    WidgetTester tester, {
    int level = 2,
    bool voice = false,
    bool voiceFailure = false,
    bool ruleSeen = true,
    Map<String, String>? preset,
    Map<String, String> extra = const {},
    double textScale = 1,
  }) async {
    // Часы партии идут с поддельным временем пробы, а не с настоящими часами машины.
    gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'psygames_n_back_level_nzt48': '$level',
      if (ruleSeen) LevelRules.seenKey('n_back', 'dual'): '1',
      if (ruleSeen) LevelRules.seenKey('n_back', 'switch'): '1',
      ...extra,
    });
    state = await SharedState.open();
    sent.clear();
    SessionReport.sink = (json) async =>
        sent.add(jsonDecode(json) as Map<String, dynamic>);
    if (preset != null) GamePreset.set(preset);
    fake = _FakeVoice(system: voice, failPlayback: voiceFailure);
    final layer = VoiceLayer(
      backend: fake,
      soundOn: () => true,
      letters: {for (final l in nbAudioLetters) l: '$l.opus'},
    );
    // Поток на ЦЕЛОМ состоянии: на дроби он сходится к ≈0,22 и выдаёт почти одно и то же (01.10.2026).
    var st = 4242;
    double rng() {
      st = (st * 9301 + 49297) % 233280;
      return st / 233280;
    }

    final aurora = Platform.environment['NBACK_AURORA'] == '1';
    final dark = Platform.environment['NBACK_DARK'] == '1';
    final screen = NBackScreen(
      state: state,
      voice: layer,
      strings: NbStrings.fromJson(stringData, L.resolve(L.locale)),
      rng: rng,
    );
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        theme: aurora
            ? appShellTheme(
                state,
                brightness: dark ? Brightness.dark : Brightness.light,
                templateOverride: UiTemplate.aurora,
              )
            : null,
        home: RepaintBoundary(
          key: const Key('nb-capture'),
          child: aurora
              ? AuroraGameScope(route: '/games/n-back', child: screen)
              : screen,
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
  }

  tearDown(() {
    gameWallMs = () => DateTime.now().millisecondsSinceEpoch;
    GamePreset.clear();
    SessionReport.sink = null;
  });

  int? litCell(WidgetTester tester) {
    final grids = find.byType(NbGrid).evaluate().toList();
    if (grids.isEmpty) return null;
    return (grids.first.widget as NbGrid).lit;
  }

  for (final width in [312, 390]) {
    for (final warmup in [false, true]) {
      testWidgets('maximum grid fits $width warmup=$warmup', (tester) async {
        await loadRoboto();
        tester.view.physicalSize = Size(width.toDouble(), 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await boot(
          tester,
          level: 43,
          preset: warmup ? {'wu': '1', 'progress': '1'} : null,
          extra: warmup ? {'psygames_n_back_warmup_level_nzt48': '3'} : {},
        );
        if (!warmup) {
          await tester.tap(find.byKey(const Key('game-start')));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 650));
        for (var tick = 0; tick < 2000; tick++) {
          final button = find.byKey(const Key('nb-match'));
          final grids = find.byType(NbGrid);
          if (button.evaluate().isNotEmpty &&
              grids.evaluate().isNotEmpty &&
              tester.widget<FilledButton>(button).onPressed != null &&
              tester.widget<NbGrid>(grids).lit != null) {
            break;
          }
          await tester.pump(const Duration(milliseconds: 50));
        }
        final grid = find.byType(NbGrid);
        expect(tester.widget<NbGrid>(grid).gridSize, 9);
        expect(find.byKey(const Key('nb-cell-80')), findsOneWidget);
        final bounds = tester.getRect(grid);
        for (var i = 0; i < 81; i++) {
          final cell = tester.getRect(find.byKey(Key('nb-cell-$i')));
          final rowStart = tester.getRect(
            find.byKey(Key('nb-cell-${i ~/ 9 * 9}')),
          );
          expect(
            cell.top,
            closeTo(rowStart.top, 0.1),
            reason: 'cell $i must stay in row ${i ~/ 9}',
          );
          expect(cell.right, lessThanOrEqualTo(bounds.right + 0.1));
          expect(cell.bottom, lessThanOrEqualTo(bounds.bottom + 0.1));
        }
        expect(tester.widget<NbGrid>(grid).lit, isNotNull);
        final badge = find.byKey(const Key('nb-depth-rule'));
        final button = find.byKey(const Key('nb-match'));
        expect(badge.hitTestable(), findsOneWidget);
        expect(button.hitTestable(), findsOneWidget);
        expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
        expect(
          tester.getRect(badge).bottom,
          lessThanOrEqualTo(tester.getRect(grid).top),
        );
        expect(tester.takeException(), isNull);
        if (Platform.environment['NBACK_AURORA'] == '1') {
          expect(
            find.text(L.t('sudokuPracticeBadge')).hitTestable(),
            findsOneWidget,
          );
        }
        final dir = Platform.environment['NBACK_CAPTURE_DIR'];
        if (dir != null) {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const Key('nb-capture')),
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 1);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$dir/${warmup ? 'warmup' : 'game'}-$width.png')
                .writeAsBytesSync(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets(
    'seven by seven follows the level; fixed assessment stays three by three',
    (tester) async {
      await boot(tester, level: 34);
      expect(tester.widget<NbGrid>(find.byType(NbGrid)).gridSize, 7);
      expect(find.byKey(const Key('setup-nb-cell-48')), findsOneWidget);
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      expect(find.byKey(const Key('nb-cell-48')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await boot(tester, level: 43, preset: {'wu': '1', 'mode': '2-back'});
      expect(tester.widget<NbGrid>(find.byType(NbGrid)).gridSize, 3);
      expect(find.byKey(const Key('nb-cell-8')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('large grid is used in the lesson at narrow width', (
    tester,
  ) async {
    await loadRoboto();
    tester.view.physicalSize = const Size(312, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await boot(tester, level: 43);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    final grids = find.byType(NbGrid);
    expect(
      grids.evaluate().where((e) => (e.widget as NbGrid).gridSize == 9),
      isNotEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('self-paced waits for Next and does not change level or record', (
    tester,
  ) async {
    await boot(tester, level: 1);
    final toggle = find.byKey(const Key('hub-mode-self'));
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pump();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump(const Duration(milliseconds: 650));
    var current = tester.widget<NbGrid>(find.byType(NbGrid)).lit!;
    final seen = <int>[];
    var hits = 0;
    await tester.pump(const Duration(milliseconds: 750));
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == '${L.t('round')}: 1/20',
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 10));
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == '${L.t('round')}: 1/20',
      ),
      findsOneWidget,
    );
    for (var i = 0; i < 20; i++) {
      if (seen.isNotEmpty && current == seen.last) {
        await tester.tap(find.byKey(const Key('nb-match')));
        await tester.pump();
        hits++;
      }
      seen.add(current);
      final next = find.byKey(const Key('nb-next-trial'));
      expect(next, findsOneWidget);
      await tester.tap(next);
      await tester.pump();
      if (i < 19) {
        current = tester.widget<NbGrid>(find.byType(NbGrid)).lit!;
        await tester.pump(const Duration(milliseconds: 750));
      }
    }
    await tester.pump();
    expect(hits, greaterThan(0));
    expect(find.text(L.t('pausePracticeComplete')), findsOneWidget);
    expect(state.get('psygames_n_back_level_nzt48'), '1');
    expect(state.get(nbBestStreakKey), isNull);
    expect(sent, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'self-paced unavailable in fixed assessment and progressive warmup',
    (tester) async {
      for (final preset in [
        {'wu': '1', 'mode': '2-back'},
        {'wu': '1', 'progress': '1'},
      ]) {
        await boot(tester, level: 1, preset: preset);
        expect(find.byKey(const Key('hub-mode-self')), findsNothing);
        expect(find.byKey(const Key('nb-next-trial')), findsNothing);
        await tester.pumpWidget(const SizedBox());
        GamePreset.clear();
      }
    },
  );

  for (final width in [312, 390]) {
    testWidgets('self-paced dual controls fit $width', (tester) async {
      await loadRoboto();
      tester.view.physicalSize = Size(width.toDouble(), 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await boot(tester, level: 9, voice: true);
      final toggle = find.byKey(const Key('hub-mode-self'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump(const Duration(milliseconds: 650));
      await tester.pump(const Duration(milliseconds: 750));
      for (var trial = 0; trial < 2; trial++) {
        await tester.tap(find.byKey(const Key('nb-next-trial')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 750));
      }
      final next = find.byKey(const Key('nb-next-trial'));
      final position = find.byKey(const Key('nb-position'));
      final sound = find.byKey(const Key('nb-sound'));
      expect(next.hitTestable(), findsOneWidget);
      expect(tester.widget<FilledButton>(next).onPressed, isNotNull);
      final hint = find.textContaining('Сравни позицию и звук');
      expect(hint, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(hint).didExceedMaxLines,
        isFalse,
      );
      expect(position.hitTestable(), findsOneWidget);
      expect(sound.hitTestable(), findsOneWidget);
      expect(tester.getRect(next).height, greaterThanOrEqualTo(48));
      expect(tester.getRect(next).overlaps(tester.getRect(position)), isFalse);
      expect(tester.getRect(next).bottom, lessThanOrEqualTo(640));
      expect(tester.takeException(), isNull);
      final dir = Platform.environment['NBACK_CAPTURE_DIR'];
      if (dir != null) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('nb-capture')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/self-paced-$width.png')
              .writeAsBytesSync(data!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'self-paced and cross-modal controls fit every locale on 312 px',
    (tester) async {
      await loadRoboto();
      tester.view.physicalSize = const Size(312, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(() async {
        await L.load('ru');
      });
      for (final locale in [
        'ru',
        'en',
        'es',
        'de',
        'zh',
        'hi',
        'pt',
        'fr',
        'it',
        'ja',
        'ko',
        'ar',
      ]) {
        await L.load(locale);
        for (final mode in ['self', 'cross']) {
          await boot(tester, level: 9, voice: true);
          final toggle = find.byKey(
            Key(mode == 'self' ? 'hub-mode-self' : 'hub-mode-cross'),
          );
          await tester.ensureVisible(toggle);
          await tester.tap(toggle);
          await tester.pump();
          await tester.tap(find.byKey(const Key('game-start')));
          await tester.pump(const Duration(milliseconds: 650));
          if (mode == 'self') {
            for (var i = 0; i < 2; i++) {
              await tester.pump(const Duration(milliseconds: 750));
              await tester.tap(find.byKey(const Key('nb-next-trial')));
              await tester.pump();
            }
          } else {
            for (var tick = 0; tick < 1000; tick++) {
              final answer = find.byKey(const Key('nb-cross-visual-answer'));
              if (tester.widget<FilledButton>(answer).onPressed != null) break;
              await tester.pump(const Duration(milliseconds: 50));
            }
          }
          final keys = mode == 'self'
              ? ['nb-position', 'nb-sound', 'nb-next-trial']
              : ['nb-cross-visual-answer', 'nb-cross-audio-answer'];
          for (final key in keys) {
            final button = find.byKey(Key(key));
            expect(
              button.hitTestable(),
              findsOneWidget,
              reason: '$locale $key',
            );
            final text = find.descendant(
              of: button,
              matching: find.byType(Text),
            );
            expect(
              tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
              isFalse,
              reason: '$locale $key',
            );
          }
          expect(tester.takeException(), isNull, reason: '$locale $mode');
          await tester.pumpWidget(const SizedBox());
        }
      }
    },
  );

  testWidgets(
    'practice modes remain usable with larger text on narrow screens',
    (tester) async {
      await loadRoboto();
      tester.view.physicalSize = const Size(312, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final mode in [
        'color',
        'cross',
        'multi',
        'reverse',
        'count',
        'arithmetic',
        'self',
      ]) {
        await boot(tester, level: 9, voice: true, textScale: 1.3);
        final toggle = find.byKey(
          Key(mode == 'self' ? 'hub-mode-self' : 'hub-mode-$mode'),
        );
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pump();
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pump(const Duration(milliseconds: 650));
        expect(tester.takeException(), isNull, reason: mode);
        expect(
          find
              .byKey(
                mode == 'reverse'
                    ? const Key('nb-reverse-badge')
                    : const Key('nb-depth-rule'),
              )
              .hitTestable(),
          findsOneWidget,
          reason: mode,
        );
        final dict = NbStrings.fromJson(stringData, 'ru');
        final hintKey = switch (mode) {
          'color' => 'colorDualHint',
          'cross' => 'crossHint',
          'multi' => 'multiHint',
          'reverse' => 'reverseHint',
          'count' => 'countHint',
          'arithmetic' => 'arithmeticRemember',
          _ => 'selfPacedDualHint',
        };
        final hintText = dict.t(hintKey).replaceAll('{n}', '2');
        final hint = find.text(hintText);
        expect(hint, findsOneWidget, reason: mode);
        expect(
          tester.renderObject<RenderParagraph>(hint).didExceedMaxLines,
          isFalse,
          reason: mode,
        );
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets('every practice mode excludes the others', (tester) async {
    await boot(tester, level: 2, voice: true);
    const keys = [
      'hub-mode-shape',
      'hub-mode-color',
      'hub-mode-multi',
      'hub-mode-cross',
      'hub-mode-reverse',
      'hub-mode-count',
      'hub-mode-arithmetic',
      'hub-mode-self',
    ];
    for (final key in keys) {
      final toggle = find.byKey(Key(key));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      for (final other in keys) {
        expect(
          tester.widget<ListTile>(find.byKey(Key(other))).selected,
          other == key,
          reason: '$key versus $other',
        );
      }
      final shell = tester.widget<GameShell>(find.byType(GameShell));
      expect(shell.practice, isTrue);
      expect(shell.levelMap, isFalse);
    }
    final classic = find.byKey(const Key('hub-mode-classic'));
    await tester.ensureVisible(classic);
    await tester.tap(classic);
    await tester.pump();
    final normal = tester.widget<GameShell>(find.byType(GameShell));
    expect(normal.practice, isNull);
    expect(normal.levelMap, isTrue);
    expect(state.get('psygames_n_back_level_nzt48'), '2');
    expect(sent, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  for (final width in [312, 390]) {
    for (final mode in ['reverse', 'count']) {
      testWidgets('$mode practice fits $width with depth and controls', (
        tester,
      ) async {
        await loadRoboto();
        final font = File(
          '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        );
        final loader = FontLoader('MaterialIcons')
          ..addFont(
            Future.value(
              ByteData.sublistView(Uint8List.fromList(font.readAsBytesSync())),
            ),
          );
        await loader.load();
        tester.view.physicalSize = Size(width.toDouble(), 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await boot(tester, level: 2);
        final toggle = find.byKey(Key('hub-mode-$mode'));
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pump();
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pump(const Duration(milliseconds: 650));
        if (mode == 'count') {
          for (
            var tick = 0;
            tick < 2000 &&
                find.byKey(const Key('nb-count-submit')).evaluate().isEmpty;
            tick++
          ) {
            await tester.pump(const Duration(milliseconds: 50));
          }
          final submit = find.byKey(const Key('nb-count-submit'));
          final plus = find.byKey(const Key('nb-count-plus'));
          expect(submit.hitTestable(), findsOneWidget);
          expect(plus.hitTestable(), findsOneWidget);
          final fieldBottom = tester
              .getRect(find.byKey(const Key('game-field')))
              .bottom;
          expect(tester.getRect(submit).top, greaterThanOrEqualTo(fieldBottom));
          expect(tester.getRect(plus).top, greaterThanOrEqualTo(fieldBottom));
          expect(tester.getSize(submit).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(plus).width, greaterThanOrEqualTo(48));
        } else {
          expect(
            find.byKey(const Key('nb-reverse-badge')).hitTestable(),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('nb-match')).hitTestable(),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
        final dir = Platform.environment['NBACK_CAPTURE_DIR'];
        if (dir != null) {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const Key('nb-capture')),
          );
          await tester.runAsync(() async {
            final picture = await boundary.toImage(pixelRatio: 1);
            final data = await picture.toByteData(
              format: ui.ImageByteFormat.png,
            );
            File('$dir/$mode-$width.png')
                .writeAsBytesSync(data!.buffer.asUint8List());
            picture.dispose();
          });
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  for (final width in [312, 390]) {
    testWidgets('arithmetic controls fit on $width', (tester) async {
      await loadRoboto();
      final font = File(
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      final loader = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(Uint8List.fromList(font.readAsBytesSync())),
          ),
        );
      await loader.load();
      tester.view.physicalSize = Size(width.toDouble(), 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await boot(tester, level: 9);
      final toggle = find.byKey(const Key('hub-mode-arithmetic'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byKey(const Key('nb-arithmetic-next')));
        await tester.pump();
      }
      final choices = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith(
              'nb-arithmetic-choice-',
            ),
      );
      expect(choices, findsNWidgets(4));
      for (final element in choices.evaluate()) {
        final finder = find.byWidget(element.widget);
        expect(finder.hitTestable(), findsOneWidget);
        expect(tester.getRect(finder).bottom, lessThanOrEqualTo(640));
        expect(
          tester.getRect(finder).top,
          greaterThanOrEqualTo(
            tester.getRect(find.byKey(const Key('game-field'))).bottom,
          ),
        );
        expect(tester.getRect(finder).width, greaterThanOrEqualTo(48));
      }
      expect(find.byKey(const Key('nb-depth-rule')), findsOneWidget);
      expect(tester.takeException(), isNull);
      final dir = Platform.environment['NBACK_CAPTURE_DIR'];
      if (dir != null) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('nb-capture')),
        );
        await tester.runAsync(() async {
          final picture = await boundary.toImage(pixelRatio: 1);
          final data = await picture.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/arithmetic-$width.png')
              .writeAsBytesSync(data!.buffer.asUint8List());
          picture.dispose();
        });
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'arithmetic records an incorrect answer and reviews the operands',
    (tester) async {
      await boot(tester, level: 9);
      final toggle = find.byKey(const Key('hub-mode-arithmetic'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      final values = <int>[];
      for (var i = 0; i < 20; i++) {
        final value = int.parse(
          tester
              .widget<Text>(find.byKey(const Key('nb-arithmetic-value')))
              .data!,
        );
        values.add(value);
        if (i < 2) {
          await tester.tap(find.byKey(const Key('nb-arithmetic-next')));
        } else {
          final expected = (i - 2).isEven
              ? values[i - 2] + value
              : values[i - 2] - value;
          final buttons = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key as ValueKey<String>).value.startsWith(
                  'nb-arithmetic-choice-',
                ),
          );
          final wrong = buttons.evaluate().firstWhere(
            (e) => e.widget.key != Key('nb-arithmetic-choice-$expected'),
          );
          await tester.tap(
            i == 2
                ? find.byWidget(wrong.widget)
                : find.byKey(Key('nb-arithmetic-choice-$expected')),
          );
        }
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('Верно: 17 из 18'), findsOneWidget);
      final review = Platform.environment['NBACK_AURORA'] == '1'
          ? find.text(L.t('puzzleShowSolution'))
          : find.byTooltip(L.t('puzzleShowSolution'));
      await tester.tap(review);
      await tester.pump();
      expect(
        find.text('${values[0]} + ${values[2]} = ${values[0] + values[2]}'),
        findsOneWidget,
      );
      expect(sent, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'arithmetic practice computes using remembered and current numbers',
    (tester) async {
      await boot(tester, level: 1);
      final toggle = find.byKey(const Key('hub-mode-arithmetic'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      final seen = <int>[];
      for (var i = 0; i < 20; i++) {
        final value = int.parse(
          tester
              .widget<Text>(find.byKey(const Key('nb-arithmetic-value')))
              .data!,
        );
        seen.add(value);
        if (i == 0) {
          expect(find.byKey(const Key('nb-arithmetic-next')), findsOneWidget);
          await tester.tap(find.byKey(const Key('nb-arithmetic-next')));
        } else {
          final answer = (i - 1).isEven
              ? seen[i - 1] + value
              : seen[i - 1] - value;
          await tester.tap(find.byKey(Key('nb-arithmetic-choice-$answer')));
        }
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('Верно: 19 из 19'), findsOneWidget);
      expect(state.get('psygames_n_back_level_nzt48'), '1');
      expect(state.get(nbBestStreakKey), isNull);
      expect(sent, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'count practice asks only after the block and checks the actual matches',
    (tester) async {
      await boot(tester, level: 1);
      final toggle = find.byKey(const Key('hub-mode-count'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      final seen = <int>[];
      var dark = true;
      for (
        var tick = 0;
        tick < 2000 &&
            find.byKey(const Key('nb-count-submit')).evaluate().isEmpty;
        tick++
      ) {
        final value = litCell(tester);
        if (value == null) {
          dark = true;
        } else if (dark) {
          dark = false;
          seen.add(value);
        }
        expect(find.byKey(const Key('nb-match')), findsNothing);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(seen.length, 20);
      final count = countMatches(seen, 1);
      for (var i = 0; i < count; i++) {
        await tester.tap(find.byKey(const Key('nb-count-plus')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const Key('nb-count-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Совпадений: $count'), findsOneWidget);
      expect(find.text('Ваш ответ: $count'), findsOneWidget);
      expect(find.text(L.t('a11yCorrect')), findsOneWidget);
      expect(state.get('psygames_n_back_level_nzt48'), '1');
      expect(state.get(nbBestStreakKey), isNull);
      expect(sent, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'count practice handles a wrong answer and opens lesson and review',
    (tester) async {
      await boot(tester, level: 1);
      final toggle = find.byKey(const Key('hub-mode-count'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-lesson')));
      await tester.pumpAndSettle();
      expect(find.byType(DemoCard), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      for (
        var tick = 0;
        tick < 2000 &&
            find.byKey(const Key('nb-count-submit')).evaluate().isEmpty;
        tick++
      ) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.tap(find.byKey(const Key('nb-count-submit')));
      await tester.pumpAndSettle();
      expect(find.text(L.t('incorrect')), findsOneWidget);
      expect(find.text('Ваш ответ: 0'), findsOneWidget);
      final review = Platform.environment['NBACK_AURORA'] == '1'
          ? find.text(L.t('puzzleShowSolution'))
          : find.byTooltip(L.t('puzzleShowSolution'));
      await tester.tap(review);
      await tester.pump();
      expect(find.byKey(const Key('nb-sol-0')), findsOneWidget);
      expect(sent, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'reverse blocks compare each stimulus to the mirrored prior block',
    (tester) async {
      await boot(tester, level: 1);
      final toggle = find.byKey(const Key('hub-mode-reverse'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      var dark = true;
      final seen = <int>[];
      for (
        var tick = 0;
        tick < 2000 && find.byType(NbGrid).evaluate().isNotEmpty;
        tick++
      ) {
        final value = litCell(tester);
        if (value == null) {
          dark = true;
        } else if (dark) {
          dark = false;
          final target = nbReverseTargetIndex(seen.length, 2);
          if (target != null && seen[target] == value) {
            await tester.tap(find.byKey(const Key('nb-match')));
          }
          seen.add(value);
          expect(find.byKey(const Key('nb-reverse-badge')), findsOneWidget);
          expect(find.byKey(const Key('nb-depth-rule')), findsNothing);
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump();
      expect(seen.length, 20);
      expect(find.text('100%'), findsWidgets);
      expect(find.text(L.t('pausePracticeComplete')), findsOneWidget);
      expect(state.get('psygames_n_back_level_nzt48'), '1');
      expect(state.get(nbBestStreakKey), isNull);
      expect(sent, isEmpty);
      final review = Platform.environment['NBACK_AURORA'] == '1'
          ? find.text(L.t('puzzleShowSolution'))
          : find.byTooltip(L.t('puzzleShowSolution'));
      await tester.tap(review);
      await tester.pump();
      expect(find.text('3 ← 2'), findsOneWidget);
      expect(find.text('4 ← 1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'shape practice plays visual matches without changing personal records',
    (tester) async {
      await boot(tester, level: 1);
      final toggle = find.byKey(const Key('hub-mode-shape'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      expect(find.byType(NbShape), findsOneWidget);
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      var dark = true;
      final seen = <int>[];
      for (
        var tick = 0;
        tick < 2000 && find.byKey(const Key('nb-match')).evaluate().isNotEmpty;
        tick++
      ) {
        final shape = find.byType(NbShape);
        final value = shape.evaluate().isEmpty
            ? null
            : tester.widget<NbShape>(shape).value;
        if (value == null) {
          dark = true;
        } else if (dark) {
          dark = false;
          if (seen.isNotEmpty && seen.last == value) {
            await tester.tap(find.byKey(const Key('nb-match')));
          }
          seen.add(value);
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump();
      expect(seen.length, 20);
      expect(seen.toSet().length, greaterThan(1));
      expect(find.text(L.t('pausePracticeComplete')), findsOneWidget);
      expect(state.get('psygames_n_back_level_nzt48'), '1');
      expect(state.get(nbBestStreakKey), isNull);
      expect(sent, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'shape lesson and solution use shapes; assessments keep regular mode',
    (tester) async {
      await boot(tester, level: 1);
      final toggle = find.byKey(const Key('hub-mode-shape'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-lesson')));
      await tester.pumpAndSettle();
      expect(find.byType(DemoCard), findsOneWidget);
      expect(find.byType(NbShape), findsWidgets);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byTooltip(L.t('puzzleShowSolution')));
      await tester.pump();
      final solution = tester.widget<NbSolution>(find.byType(NbSolution));
      expect(solution.shapePractice, isTrue);
      expect(
        find.descendant(
          of: find.byKey(const Key('nb-sol-0')),
          matching: find.byType(Icon),
        ),
        findsOneWidget,
      );
      expect(sent, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await boot(tester, level: 1, preset: {'wu': '1', 'mode': '2-back'});
      expect(find.byKey(const Key('hub-mode-shape')), findsNothing);
      expect(find.byType(NbGrid), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final width in [312, 390]) {
    testWidgets('shape practice draws a visible symbol at $width', (
      tester,
    ) async {
      await loadRoboto();
      final font = File(
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      final loader = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(Uint8List.fromList(font.readAsBytesSync())),
          ),
        );
      await loader.load();
      tester.view.physicalSize = Size(width.toDouble(), 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await boot(tester, level: 1);
      final toggle = find.byKey(const Key('hub-mode-shape'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump(const Duration(milliseconds: 650));
      final shape = find.byType(NbShape);
      expect(tester.widget<NbShape>(shape).value, inInclusiveRange(0, 8));
      expect(
        find.descendant(of: shape, matching: find.byType(Icon)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      final dir = Platform.environment['NBACK_CAPTURE_DIR'];
      if (dir != null) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('nb-capture')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/shapes-$width.png')
              .writeAsBytesSync(data!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('all nine shape icons are distinct', (tester) async {
    final font = File(
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    final loader = FontLoader('MaterialIcons')
      ..addFont(
        Future.value(
          ByteData.sublistView(Uint8List.fromList(font.readAsBytesSync())),
        ),
      );
    await loader.load();
    tester.view.physicalSize = const Size(312, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: const Key('shape-sheet'),
          child: Scaffold(
            body: Center(
              child: Wrap(
                children: [
                  for (var i = 0; i < 9; i++) NbShape(value: i, size: 78),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final icons = tester
        .widgetList<Icon>(find.byType(Icon))
        .map((i) => i.icon)
        .toSet();
    expect(icons.length, 9);
    final dir = Platform.environment['NBACK_CAPTURE_DIR'];
    if (dir != null) {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('shape-sheet')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/shapes-sheet.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }
  });

  testWidgets(
    'color practice matches position and color independently without personal record',
    (tester) async {
      await boot(tester, level: 1);
      final toggle = find.byKey(const Key('hub-mode-color'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      var dark = true;
      final positions = <int>[];
      final colors = <Color>[];
      for (
        var tick = 0;
        tick < 2000 && find.byType(NbGrid).evaluate().isNotEmpty;
        tick++
      ) {
        final grid = tester.widget<NbGrid>(find.byType(NbGrid));
        if (grid.lit == null) {
          dark = true;
        } else if (dark) {
          dark = false;
          if (positions.isNotEmpty && positions.last == grid.lit) {
            await tester.tap(find.byKey(const Key('nb-position')));
          }
          if (colors.isNotEmpty && colors.last == grid.activeColor) {
            await tester.tap(find.byKey(const Key('nb-color')));
          }
          positions.add(grid.lit!);
          colors.add(grid.activeColor);
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump();
      expect(positions.length, 20);
      expect(colors.toSet().length, greaterThan(1));
      expect(find.text(L.t('pausePracticeComplete')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('nb-color-accuracy'))).data,
        '100%',
      );
      expect(state.get('psygames_n_back_level_nzt48'), '1');
      expect(state.get(nbBestStreakKey), isNull);
      expect(sent, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'color and shape modes are exclusive; color solution shows color stream',
    (tester) async {
      await boot(tester, level: 1);
      await tester.ensureVisible(find.byKey(const Key('hub-mode-color')));
      await tester.tap(find.byKey(const Key('hub-mode-color')));
      await tester.pump();
      expect(
        tester
            .widget<ListTile>(find.byKey(const Key('hub-mode-color')))
            .selected,
        isTrue,
      );
      await tester.ensureVisible(find.byKey(const Key('hub-mode-shape')));
      await tester.tap(find.byKey(const Key('hub-mode-shape')));
      await tester.pump();
      expect(
        tester
            .widget<ListTile>(find.byKey(const Key('hub-mode-color')))
            .selected,
        isFalse,
      );
      await tester.ensureVisible(find.byKey(const Key('hub-mode-color')));
      await tester.tap(find.byKey(const Key('hub-mode-color')));
      await tester.pump();
      expect(
        tester
            .widget<ListTile>(find.byKey(const Key('hub-mode-shape')))
            .selected,
        isFalse,
      );
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byTooltip(L.t('puzzleShowSolution')));
      await tester.pump();
      final solution = tester.widget<NbSolution>(find.byType(NbSolution));
      expect(solution.game.colorEnabled, isTrue);
      expect(find.byKey(const Key('nb-color-sol-0')), findsOneWidget);
      expect(sent, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final width in [312, 390]) {
    testWidgets('three independent controls fit $width', (tester) async {
      await loadRoboto();
      final font = File(
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      final loader = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(Uint8List.fromList(font.readAsBytesSync())),
          ),
        );
      await loader.load();
      tester.view.physicalSize = Size(width.toDouble(), 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await boot(tester, level: 9, voice: true);
      await tester.ensureVisible(find.byKey(const Key('hub-mode-color')));
      await tester.tap(find.byKey(const Key('hub-mode-color')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump(const Duration(milliseconds: 650));
      for (var tick = 0; tick < 1000; tick++) {
        final button = find.byKey(const Key('nb-color'));
        final grids = find.byType(NbGrid);
        if (button.evaluate().isNotEmpty &&
            grids.evaluate().isNotEmpty &&
            tester.widget<FilledButton>(button).onPressed != null &&
            tester.widget<NbGrid>(grids).lit != null) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      final color = find.byKey(const Key('nb-color'));
      final pos = find.byKey(const Key('nb-position'));
      final sound = find.byKey(const Key('nb-sound'));
      expect(color.hitTestable(), findsOneWidget);
      expect(pos.hitTestable(), findsOneWidget);
      expect(sound.hitTestable(), findsOneWidget);
      expect(tester.getRect(color).overlaps(tester.getRect(pos)), isFalse);
      expect(tester.getRect(color).overlaps(tester.getRect(sound)), isFalse);
      for (final button in [pos, sound, color]) {
        final label = find.descendant(of: button, matching: find.byType(Text));
        expect(
          tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
          isFalse,
        );
        expect(tester.getRect(button).height, greaterThanOrEqualTo(48));
      }
      expect(tester.getRect(color).bottom, lessThanOrEqualTo(640));
      expect(tester.takeException(), isNull);
      final hint = find.textContaining('Сравни позицию, цвет и звук');
      expect(hint, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(hint).didExceedMaxLines,
        isFalse,
      );
      final dir = Platform.environment['NBACK_CAPTURE_DIR'];
      if (dir != null) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('nb-capture')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/color-$width.png')
              .writeAsBytesSync(data!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'three color controls show their labels in every locale on 312 px',
    (tester) async {
      await loadRoboto();
      tester.view.physicalSize = const Size(312, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(() async {
        await L.load('ru');
      });
      for (final locale in [
        'ru',
        'en',
        'es',
        'de',
        'zh',
        'hi',
        'pt',
        'fr',
        'it',
        'ja',
        'ko',
        'ar',
      ]) {
        await L.load(locale);
        await boot(tester, level: 9, voice: true);
        final toggle = find.byKey(const Key('hub-mode-color'));
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pump();
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pump(const Duration(milliseconds: 650));
        for (final key in ['nb-position', 'nb-sound', 'nb-color']) {
          final button = find.byKey(Key(key));
          final text = find.descendant(of: button, matching: find.byType(Text));
          expect(
            tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
            isFalse,
            reason: '$locale $key',
          );
        }
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets(
    'color stimulus has a contrasting outline without changing other cells',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NbGrid(
                side: 180,
                lit: 4,
                activeColor: const Color(0xFF138347),
                activeLabel: 'Color 3',
              ),
            ),
          ),
        ),
      );
      final active =
          tester
                  .widget<Container>(find.byKey(const Key('nb-cell-4')))
                  .decoration!
              as BoxDecoration;
      final inactive =
          tester
                  .widget<Container>(find.byKey(const Key('nb-cell-0')))
                  .decoration!
              as BoxDecoration;
      expect(active.border, isNotNull);
      expect(inactive.border, isNull);
    },
  );

  for (final width in [312, 390]) {
    for (final level in [34, 40]) {
      testWidgets(
        'color grid at level $level stays visible with large text at $width',
        (tester) async {
          await loadRoboto();
          final font = File(
            '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
          );
          final loader = FontLoader('MaterialIcons')
            ..addFont(
              Future.value(
                ByteData.sublistView(
                  Uint8List.fromList(font.readAsBytesSync()),
                ),
              ),
            );
          await loader.load();
          tester.view.physicalSize = Size(width.toDouble(), 640);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await boot(tester, level: level, voice: true, textScale: 1.3);
          final toggle = find.byKey(const Key('hub-mode-color'));
          await tester.ensureVisible(toggle);
          await tester.tap(toggle);
          await tester.pump();
          await tester.tap(find.byKey(const Key('game-start')));
          await tester.pump(const Duration(milliseconds: 650));
          final grid = tester.widget<NbGrid>(find.byType(NbGrid));
          expect(grid.gridSize, NbLevelParams.gridSizeFor(level));
          expect(grid.lit, isNotNull);
          expect(
            find.byKey(Key('nb-cell-${grid.lit}')).hitTestable(),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('nb-depth-rule')).hitTestable(),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('nb-color')).hitTestable(),
            findsOneWidget,
          );
          final size = tester.getSize(find.byKey(const Key('nb-cell-0')));
          debugPrint(
            'NBACK LARGE TEXT $width grid ${grid.gridSize}: cell ${size.width.toStringAsFixed(1)} x ${size.height.toStringAsFixed(1)}',
          );
          expect(tester.takeException(), isNull);
          final dir = Platform.environment['NBACK_CAPTURE_DIR'];
          if (dir != null) {
            final boundary = tester.renderObject<RenderRepaintBoundary>(
              find.byKey(const Key('nb-capture')),
            );
            await tester.runAsync(() async {
              final picture = await boundary.toImage(pixelRatio: 1);
              final data = await picture.toByteData(
                format: ui.ImageByteFormat.png,
              );
              File('$dir/color-grid${grid.gridSize}-large-text-$width.png')
                  .writeAsBytesSync(data!.buffer.asUint8List());
              picture.dispose();
            });
          }
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets(
    'color practice retains all cells at maximum grid on narrow phone',
    (tester) async {
      await loadRoboto();
      final font = File(
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      final loader = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(Uint8List.fromList(font.readAsBytesSync())),
          ),
        );
      await loader.load();
      tester.view.physicalSize = const Size(312, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await boot(tester, level: 43, voice: true);
      await tester.ensureVisible(find.byKey(const Key('hub-mode-color')));
      await tester.tap(find.byKey(const Key('hub-mode-color')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump(const Duration(milliseconds: 650));
      final grid = find.byType(NbGrid);
      expect(tester.widget<NbGrid>(grid).gridSize, 9);
      final bounds = tester.getRect(grid);
      for (var i = 0; i < 81; i++) {
        final cell = tester.getRect(find.byKey(Key('nb-cell-$i')));
        expect(cell.right, lessThanOrEqualTo(bounds.right + .1));
        expect(cell.bottom, lessThanOrEqualTo(bounds.bottom + .1));
      }
      expect(
        tester.getRect(find.byKey(const Key('nb-cell-0'))).width,
        greaterThan(12),
      );
      expect(find.byKey(const Key('nb-color')).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      final dir = Platform.environment['NBACK_CAPTURE_DIR'];
      if (dir != null) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('nb-capture')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/color-grid9-312.png')
              .writeAsBytesSync(data!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'two objects play and score independently without changing records',
    (tester) async {
      await boot(tester, level: 1);
      final toggle = find.byKey(const Key('hub-mode-multi'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      final preview = tester.widget<NbGrid>(find.byType(NbGrid));
      expect(preview.multi, isTrue);
      expect(preview.lit, isNot(preview.secondLit));
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      var dark = true;
      final first = <int>[];
      final second = <int>[];
      for (
        var tick = 0;
        tick < 2000 && find.byType(NbGrid).evaluate().isNotEmpty;
        tick++
      ) {
        final grid = tester.widget<NbGrid>(find.byType(NbGrid));
        if (grid.lit == null) {
          dark = true;
        } else if (dark) {
          dark = false;
          expect(grid.lit, isNot(grid.secondLit));
          if (first.isNotEmpty && first.last == grid.lit) {
            await tester.tap(find.byKey(const Key('nb-position')));
          }
          if (second.isNotEmpty && second.last == grid.secondLit) {
            await tester.tap(find.byKey(const Key('nb-second')));
          }
          first.add(grid.lit!);
          second.add(grid.secondLit!);
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump();
      expect(first.length, 20);
      expect(second.length, 20);
      expect(find.text(L.t('pausePracticeComplete')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('nb-second-accuracy'))).data,
        '100%',
      );
      expect(state.get('psygames_n_back_level_nzt48'), '1');
      expect(state.get(nbBestStreakKey), isNull);
      expect(sent, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('two-object lesson and solution show both streams', (
    tester,
  ) async {
    await boot(tester, level: 1);
    final toggle = find.byKey(const Key('hub-mode-multi'));
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pump();
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    expect(find.byType(DemoCard), findsOneWidget);
    expect(
      tester
          .widgetList<NbGrid>(find.byType(NbGrid))
          .where((g) => g.multi && g.secondLit != null),
      isNotEmpty,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip(L.t('puzzleShowSolution')));
    await tester.pump();
    final solution = tester.widget<NbSolution>(find.byType(NbSolution));
    expect(solution.game.multiEnabled, isTrue);
    expect(find.byKey(const Key('nb-sol-b-0')), findsOneWidget);
    expect(sent, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('two objects remain distinct on 9×9 at 312 pixels', (
    tester,
  ) async {
    await loadRoboto();
    final font = File(
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    final loader = FontLoader('MaterialIcons')
      ..addFont(
        Future.value(
          ByteData.sublistView(Uint8List.fromList(font.readAsBytesSync())),
        ),
      );
    await loader.load();
    tester.view.physicalSize = const Size(312, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await boot(tester, level: 43);
    await tester.ensureVisible(find.byKey(const Key('hub-mode-multi')));
    await tester.tap(find.byKey(const Key('hub-mode-multi')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump(const Duration(milliseconds: 650));
    final grid = tester.widget<NbGrid>(find.byType(NbGrid));
    expect(grid.gridSize, 9);
    expect(grid.lit, isNotNull);
    expect(grid.secondLit, isNotNull);
    expect(grid.lit, isNot(grid.secondLit));
    expect(find.byKey(const Key('nb-position')).hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('nb-second')).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    final dir = Platform.environment['NBACK_CAPTURE_DIR'];
    if (dir != null) {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('nb-capture')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/multi-grid9-312.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'cross-modal practice compares sound and sight in both directions',
    (tester) async {
      await boot(tester, level: 1, voice: true);
      final toggle = find.byKey(const Key('hub-mode-cross'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      expect(find.byKey(const Key('nb-cross-preview')), findsOneWidget);
      expect(fake.played, isEmpty);
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      final seen = <String>[];
      final heard = <String>[];
      var dark = true;
      for (
        var tick = 0;
        tick < 2000 &&
            find
                .byKey(const Key('nb-cross-visual-answer'))
                .evaluate()
                .isNotEmpty;
        tick++
      ) {
        final visual = find.byKey(const Key('nb-cross-visual'));
        if (visual.evaluate().isEmpty) {
          dark = true;
        } else if (dark) {
          dark = false;
          final currentVisual = tester.widget<Text>(visual).data!;
          expect(fake.played.length, greaterThan(seen.length));
          final currentAudio = fake.played.last
              .split('/')
              .last
              .split('.')
              .first;
          if (heard.isNotEmpty && currentVisual == heard.last) {
            await tester.tap(find.byKey(const Key('nb-cross-visual-answer')));
          }
          if (seen.isNotEmpty && currentAudio == seen.last) {
            await tester.tap(find.byKey(const Key('nb-cross-audio-answer')));
          }
          seen.add(currentVisual);
          heard.add(currentAudio);
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump();
      expect(seen.length, 20);
      expect(find.text(L.t('pausePracticeComplete')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('nb-accuracy'))).data,
        '100%',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('nb-audio-accuracy'))).data,
        '100%',
      );
      expect(state.get('psygames_n_back_level_nzt48'), '1');
      expect(state.get(nbBestStreakKey), isNull);
      expect(sent, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'cross-modal mode refuses missing voice and stops on playback failure',
    (tester) async {
      await boot(tester, level: 1, voice: false);
      final toggle = find.byKey(const Key('hub-mode-cross'));
      await tester.ensureVisible(toggle);
      expect(tester.widget<ListTile>(toggle).enabled, isFalse);
      await tester.pumpWidget(const SizedBox());
      await boot(tester, level: 1, voice: true, voiceFailure: true);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump(const Duration(milliseconds: 650));
      await tester.pump();
      expect(find.byKey(const Key('nb-audio-unavailable')), findsOneWidget);
      expect(sent, isEmpty);
      expect(state.get('psygames_n_back_level_nzt48'), '1');
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('lessons demonstrate both streams and real arithmetic examples', (
    tester,
  ) async {
    final strings = NbStrings.fromJson(stringData, 'ru');
    final multi = nBackMultiLessonTrials(strings);
    expect(multi.map((e) => e.sub).toSet(), {'A', 'B'});
    for (final trial in multi) {
      final grids = (trial.art! as Wrap).children.cast<NbGrid>();
      expect(grids.length, 2);
      expect(grids[0].lit == grids[1].lit, trial.sub == 'A');
      expect(grids[0].secondLit == grids[1].secondLit, trial.sub == 'B');
      expect(trial.answer, trial.sub);
    }
    final cross = nBackCrossLessonTrials(strings);
    expect(cross.map((e) => e.sub).toSet(), {
      strings.t('crossVisualButton'),
      strings.t('crossAudioButton'),
    });
    for (final trial in cross) {
      final rows = (trial.art! as Column).children
          .skip(1)
          .cast<Text>()
          .map((t) => t.data!)
          .toList();
      final prior = RegExp(r'👁 (.) / 🔊 (.)').firstMatch(rows[0])!;
      final current = RegExp(r'👁 (.) / 🔊 (.)').firstMatch(rows[1])!;
      expect(
        current.group(1) == prior.group(2),
        trial.sub == strings.t('crossVisualButton'),
      );
      expect(
        current.group(2) == prior.group(1),
        trial.sub == strings.t('crossAudioButton'),
      );
      expect(trial.answer, trial.sub);
    }
    final math = nBackArithmeticLessonTrials(strings);
    expect(math.length, 2);
    for (final trial in math) {
      final pair = RegExp(r'^(\d+) → (\d+)$').firstMatch(trial.text)!;
      final a = int.parse(pair.group(1)!), b = int.parse(pair.group(2)!);
      final addition = trial.answer!.contains(' + ');
      expect(
        trial.answer,
        '$a ${addition ? '+' : '−'} $b = ${addition ? a + b : a - b}',
      );
    }
    expect(math[0].answer, contains(' + '));
    expect(math[1].answer, contains(' − '));
  });

  testWidgets('cross-modal review shows the actual variable comparison step', (
    tester,
  ) async {
    final game = NbackGame(
      n: 3,
      trials: 20,
      modality: NbModality.dual,
      crossEnabled: true,
      switchEvery: 4,
      rng: () => 0.34,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NbSolution(game: game, onAgain: () {}),
        ),
      ),
    );
    for (final i in [0, 3, 4, 8, 12]) {
      final expected = i >= game.plan[i] ? '${i - game.plan[i] + 1}' : '—';
      expect(
        tester.widget<Text>(find.byKey(Key('nb-cross-target-$i'))).data,
        '${i + 1} ← $expected',
      );
    }
  });

  testWidgets('cross-modal lesson and solution explain both streams', (
    tester,
  ) async {
    await boot(tester, level: 1, voice: true);
    final toggle = find.byKey(const Key('hub-mode-cross'));
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pump();
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    expect(find.byType(DemoCard), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.byKey(const Key('nb-letter')),
      findsNothing,
      reason: 'current sound must not be shown',
    );
    await tester.tap(find.byTooltip(L.t('puzzleShowSolution')));
    await tester.pump();
    expect(find.byKey(const Key('nb-cross-sol-0')), findsOneWidget);
    expect(sent, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  for (final width in [312, 390]) {
    testWidgets('cross-modal controls fit and keep sound hidden at $width', (
      tester,
    ) async {
      await loadRoboto();
      final font = File(
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      final loader = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(Uint8List.fromList(font.readAsBytesSync())),
          ),
        );
      await loader.load();
      tester.view.physicalSize = Size(width.toDouble(), 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await boot(tester, level: 9, voice: true);
      final toggle = find.byKey(const Key('hub-mode-cross'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump(const Duration(milliseconds: 650));
      for (var tick = 0; tick < 1000; tick++) {
        final b = find.byKey(const Key('nb-cross-audio-answer'));
        if (b.evaluate().isNotEmpty &&
            tester.widget<FilledButton>(b).onPressed != null &&
            find.byKey(const Key('nb-cross-visual')).evaluate().isNotEmpty) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      final a = find.byKey(const Key('nb-cross-visual-answer'));
      final b = find.byKey(const Key('nb-cross-audio-answer'));
      expect(a.hitTestable(), findsOneWidget);
      expect(b.hitTestable(), findsOneWidget);
      expect(tester.widget<FilledButton>(b).onPressed, isNotNull);
      expect(find.byKey(const Key('nb-letter')), findsNothing);
      for (final button in [a, b]) {
        final label = find.descendant(of: button, matching: find.byType(Text));
        expect(
          tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
          isFalse,
        );
      }
      expect(tester.getRect(b).bottom, lessThanOrEqualTo(640));
      expect(tester.takeException(), isNull);
      final dir = Platform.environment['NBACK_CAPTURE_DIR'];
      if (dir != null) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('nb-capture')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '$dir/${Platform.environment['NBACK_AURORA'] == '1' ? 'aurora-${Platform.environment['NBACK_DARK'] == '1' ? 'dark' : 'light'}-' : ''}cross-$width.png',
          ).writeAsBytesSync(data!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'settings show the real grid and dual letter without starting voice or trials',
    (tester) async {
      await boot(tester, level: 9, voice: true);
      final preview = find.byKey(const Key('nb-setup-preview-9'));
      final grid = tester.widget<NbGrid>(preview);
      final letter = find.byKey(const Key('nb-setup-letter'));
      expect(grid.lit, inInclusiveRange(0, nbCells - 1));
      expect(tester.widget<Text>(letter).data, isIn(nbAudioLetters));
      await tester.pump(const Duration(seconds: 5));
      expect(tester.widget<NbGrid>(preview).lit, grid.lit);
      expect(fake.played, isEmpty);
      expect(fake.spoken, isEmpty);
      expect(sent, isEmpty);
      expect(find.byKey(const Key('nb-letter')), findsNothing);
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      expect(preview, findsNothing);
      expect(letter, findsNothing);
      await tester.pump(const Duration(milliseconds: 650));
      expect(find.byKey(const Key('nb-letter')), findsOneWidget);
    },
  );

  /// Играет партию до конца: жмёт «совпадение», когда горящая клетка равна той, что
  /// горела n проб назад. [wrongEvery] — нарочно жать мимо на каждой такой пробе.
  Future<List<int>> play(
    WidgetTester tester, {
    required int n,
    Key button = const Key('nb-match'),
  }) async {
    final seen = <int>[];
    var dark = true;
    for (
      var step = 0;
      step < 4000 && find.byType(NbGrid).evaluate().isNotEmpty;
      step++
    ) {
      final lit = litCell(tester);
      if (lit == null) {
        dark = true;
      } else if (dark) {
        dark = false;
        seen.add(lit);
        final i = seen.length - 1;
        if (i >= n && seen[i] == seen[i - n]) {
          await tester.tap(find.byKey(button));
        }
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(seconds: 1));
    return seen;
  }

  bool hud(WidgetTester tester, String label, String value) => find
      .byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == '$label: $value',
      )
      .evaluate()
      .isNotEmpty;

  TextSpan depthCaption(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('nb-steps-back'))).textSpan!
          as TextSpan;

  /// Цвет фона кнопки ответа, каким его видит человек.
  Color? buttonFill(WidgetTester tester, Key key) => tester
      .widget<Material>(
        find
            .descendant(of: find.byKey(key), matching: find.byType(Material))
            .first,
      )
      .color;

  testWidgets(
    '🔴 нажатие видно: попадание красит кнопку зелёным, ложная тревога — красным',
    (tester) async {
      // Нажатие сразу запирает кнопку (одно нажатие на пробу), а цвет «верно / мимо» был задан
      // только для открытой кнопки — запертая брала серый цвет темы, и ответ на нажатие не был
      // виден никогда (сверка веб → натив 02.10.2026).
      await boot(tester, level: 10);
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      final seen = <int>[];
      final fills = <String, Color?>{};
      var dark = true;
      for (
        var step = 0;
        step < 4000 &&
            fills.length < 2 &&
            find.byType(NbGrid).evaluate().isNotEmpty;
        step++
      ) {
        final lit = litCell(tester);
        if (lit == null) {
          dark = true;
        } else if (dark) {
          dark = false;
          seen.add(lit);
          final i = seen.length - 1;
          final kind = i < 2
              ? null
              : (seen[i] == seen[i - 2] ? 'hit' : 'falseAlarm');
          if (kind != null && !fills.containsKey(kind)) {
            await tester.tap(find.byKey(const Key('nb-match')));
            await tester.pump();
            fills[kind] = buttonFill(tester, const Key('nb-match'));
          }
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(
        'попадание ${fills['hit']} · мимо ${fills['falseAlarm']}',
        'попадание ${const Color(0xFF2E9E5B)} · мимо ${const Color(0xFFD9534F)}',
      );
      await tester.tap(find.byTooltip(L.t('restart')));
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets(
    '🔴 рекорд серии: каждое попадание +1, рекорд пишется в ключ веба и стоит в шапке',
    (tester) async {
      // Веб: frontend/app/games/n-back.tsx (streakRef, bumpBestStreak) — серия попаданий подряд,
      // ложная тревога обнуляет; ключ psygames.bestStreak.n_back общий для обеих половин гибрида.
      await boot(tester, level: 10);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              (w.properties.label ?? '').startsWith('${L.t('hud_best')}: '),
        ),
        findsNothing,
        reason: 'рекорда ещё нет — плашки нет, как у веба',
      );
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      final seen = await play(tester, n: 2);
      final matches = [
        for (var i = 2; i < seen.length; i++)
          if (seen[i] == seen[i - 2]) i,
      ].length;
      expect(matches, greaterThan(1), reason: 'в партии есть что брать');
      expect(
        'ключ ${state.get(nbBestStreakKey)} · шапка ${hud(tester, L.t('hud_best'), '$matches')}',
        'ключ $matches · шапка true',
        reason: 'все $matches совпадений взяты подряд, ложных тревог нет',
      );
    },
  );

  testWidgets(
    '🔴 ложная тревога обнуляет серию: рекорд — лучший отрезок, а не сумма попаданий',
    (tester) async {
      await boot(tester, level: 10);
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      final seen = <int>[];
      var hits = 0;
      var falseAlarmDone = false;
      var after = 0;
      var dark = true;
      for (
        var step = 0;
        step < 4000 && find.byType(NbGrid).evaluate().isNotEmpty;
        step++
      ) {
        final lit = litCell(tester);
        if (lit == null) {
          dark = true;
        } else if (dark) {
          dark = false;
          seen.add(lit);
          final i = seen.length - 1;
          final match = i >= 2 && seen[i] == seen[i - 2];
          if (match) {
            await tester.tap(find.byKey(const Key('nb-match')));
            if (falseAlarmDone) {
              after++;
            } else {
              hits++;
            }
          } else if (i >= 2 && hits >= 2 && !falseAlarmDone) {
            await tester.tap(find.byKey(const Key('nb-match'))); // нарочно мимо
            falseAlarmDone = true;
          }
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump(const Duration(seconds: 1));
      expect(falseAlarmDone, isTrue, reason: 'ложная тревога случилась');
      final best = hits > after ? hits : after;
      expect(
        'рекорд ${state.get(nbBestStreakKey)}',
        'рекорд $best',
        reason:
            'до тревоги $hits, после $after — рекорд лучший отрезок, не сумма ${hits + after}',
      );
    },
  );

  testWidgets('рекорд, записанный вебом, виден в нативной шапке до партии', (
    tester,
  ) async {
    await boot(tester, level: 2, extra: {nbBestStreakKey: '17'});
    expect(hud(tester, L.t('hud_best'), '17'), isTrue);
  });

  testWidgets(
    '🔴 партия нажатиями: 2-back, все совпадения взяты — 100 %, уровень поднят',
    (tester) async {
      await boot(tester, level: 10);
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      final seen = await play(tester, n: 2);
      expect(
        seen.length,
        nbDefaultTrials,
        reason: 'показано столько проб, сколько в партии',
      );
      expect(
        find.byKey(const Key('nb-accuracy')),
        findsOneWidget,
        reason: 'итог партии на экране',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('nb-accuracy'))).data,
        '100%',
      );
      expect(
        hud(tester, L.t('level'), '11'),
        isTrue,
        reason: '≥ 80 % — уровень растёт',
      );

      final s = sent.single;
      expect(s['game_type'], 'n_back');
      expect(
        '${s['difficulty']} / ${s['mode']}',
        '2-back / 20t-single',
        reason: 'метки вне шага — как в вебе',
      );
      final details = s['details'] as Map;
      expect(details['n'], 2);
      expect(details['accuracy'], 100);
      expect(details['d_prime'], isA<num>());
    },
  );

  testWidgets(
    '🔴 время партии — секунды партии, а не отметка Unix (039822b3); вторая подряд не длиннее себя',
    (tester) async {
      await boot(tester, level: 1);
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      await play(tester, n: 1);
      final first = sent.single['time_seconds'] as int;
      expect(
        first,
        inInclusiveRange(20, 120),
        reason: '20 проб по ~1,8 с, а не 1 789 617 778',
      );

      // A won level now starts the next round directly, without going via setup.
      await tester.tap(find.byKey(const Key('level-result-next')));
      await tester.pump();
      await play(tester, n: 1);
      final second = sent.last['time_seconds'] as int;
      expect(
        second,
        inInclusiveRange(20, 120),
        reason: 'вторая партия не тянет за собой время первой',
      );
    },
  );

  testWidgets(
    '🔴 шаг «Оценки»: стартует сам, 2-back из режима шага, метки шага и d′ в отчёте (177a13df)',
    (tester) async {
      await boot(
        tester,
        level: 1,
        preset: {'wu': '1', 'diff': 'medium', 'mode': '2-back', 'trials': '15'},
      );
      expect(find.text(L.t('start')), findsNothing, reason: 'шаг стартует сам');
      expect(depthCaption(tester).toPlainText(), 'Шагов назад: 2');
      final seen = await play(tester, n: 2);
      expect(seen.length, 15, reason: 'проб — из шага (trials=15)');
      final s = sent.single;
      // Правило опознания «Оценки» (sessionFitsStep): difficulty и mode шага дословно.
      expect('${s['difficulty']} / ${s['mode']}', 'medium / 2-back');
      expect(
        (s['details'] as Map)['d_prime'],
        isA<num>(),
        reason: 'метрика домена «WM под нагрузкой»',
      );
      expect(
        hud(tester, L.t('level'), '1'),
        isTrue,
        reason: 'шаг зарядки личный уровень не двигает',
      );
    },
  );

  testWidgets('зарядка показывает фактическую глубину даже на 312 px', (
    tester,
  ) async {
    await loadRoboto();
    tester.view.physicalSize = const Size(312, 650);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await boot(
      tester,
      level: 1,
      preset: {'wu': '1', 'progress': '1', 'mode': '1-back'},
      extra: {'psygames_n_back_warmup_level_nzt48': '16'},
    );
    final depth = find.byKey(const Key('nb-steps-back'));
    final grid = find.byType(NbGrid);
    expect(depthCaption(tester).toPlainText(), 'Шагов назад: 3');
    expect(depth.hitTestable(), findsOneWidget);
    final before = tester.getRect(depth);
    expect(before.bottom, lessThan(tester.getRect(grid).top));
    await tester.pump(const Duration(milliseconds: 650));
    expect(depthCaption(tester).toPlainText(), 'Шагов назад: 3');
    expect(tester.getRect(depth), before);
    expect(find.textContaining('N шагов назад'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('personal and workout depth share a badge, not a level', (
    tester,
  ) async {
    final badge = find.byKey(const Key('nb-depth-rule'));
    BoxDecoration? previous;
    for (final (warmup, savedDepth, expectedDepth) in [
      (false, false, '3'),
      (true, false, '1'),
      (true, true, '3'),
    ]) {
      await boot(
        tester,
        level: 16,
        preset: warmup ? {'wu': '1', 'progress': '1'} : null,
        extra: savedDepth ? {'psygames_n_back_warmup_level_nzt48': '16'} : {},
      );
      if (!warmup) {
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pump();
      }
      final caption = depthCaption(tester);
      expect(caption.toPlainText(), 'Шагов назад: $expectedDepth');
      expect(state.get('psygames_n_back_level_nzt48'), '16');
      final number = caption.children!.whereType<TextSpan>().singleWhere(
        (span) => span.text == expectedDepth,
      );
      expect(number.style!.fontSize, 32);
      final decoration =
          tester.widget<DecoratedBox>(badge).decoration as BoxDecoration;
      expect(decoration.border, isNotNull);
      expect(decoration.borderRadius, isNotNull);
      if (previous != null) expect(decoration, previous);
      previous = decoration;
      expect(
        tester.getRect(badge).bottom,
        lessThan(tester.getRect(find.byType(NbGrid)).top),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
    '🔴 на 8-м уровне ДО партии — карточка правила «Два потока», не поверх стимулов',
    (tester) async {
      expect(LevelRules.activeKey('n_back', 8), 'dual');
      await boot(tester, level: 8, voice: true, ruleSeen: false);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byType(AlertDialog),
        findsOneWidget,
        reason: 'правило уровня объявлено в спокойный момент',
      );
      expect(find.text(L.t('lr_n_back_dual_title')), findsWidgets);
      await tester.tap(find.text(L.t('btn_got_it')));
      await tester.pumpAndSettle();
      expect(
        find.text(L.t('start')),
        findsOneWidget,
        reason: 'после «Понятно» — экран старта, партия не шла',
      );
    },
  );

  testWidgets(
    '🔴 на 27-м уровне ДО партии — карточка правила «Глубина меняется» (ось 9)',
    (tester) async {
      await boot(tester, level: 27, ruleSeen: false);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text(L.t('lr_n_back_switch_title')),
        findsWidgets,
        reason: 'новая механика объявлена до партии',
      );
      await tester.tap(find.text(L.t('btn_got_it')));
      await tester.pumpAndSettle();
      expect(find.text(L.t('start')), findsOneWidget);
    },
  );

  testWidgets(
    '🔴 ось 9 в партии: на 11-й пробе N в шапке сменился и объявлен новый N',
    (tester) async {
      const level = 27;
      final params = NbLevelParams.of(level);
      final initialN = params.n;
      final nextN = initialN - 1;
      expect(params.switchEvery, 10);
      await boot(tester, level: level);
      await tester.tap(find.text(L.t('start')));
      var sawInitial = false;
      for (var i = 0; i < 400 && !hud(tester, 'N', '$nextN'); i++) {
        if (hud(tester, 'N', '$initialN')) sawInitial = true;
        expect(
          find.byKey(const Key('nb-switch-note')),
          findsNothing,
          reason: 'до смены глубины объявления нет',
        );
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(sawInitial, isTrue, reason: 'первый отрезок — $initialN-back');
      expect(
        hud(tester, 'N', '$nextN'),
        isTrue,
        reason: 'со смены отрезка — $nextN-back',
      );
      expect(
        find.text(L.t('nBackSwitchNow').replaceAll('{n}', '$nextN')),
        findsOneWidget,
        reason: 'смена объявлена на экране',
      );
      expect(depthCaption(tester).toPlainText(), 'Шагов назад: $nextN');
      await tester.tap(find.byTooltip(L.t('restart')));
      await tester.pump(const Duration(seconds: 5));
    },
  );

  testWidgets('L43 updates depth badge and switch announcement every trial', (
    tester,
  ) async {
    await boot(tester, level: 43);
    await tester.tap(find.text(L.t('start')));
    await tester.pump(const Duration(milliseconds: 650));
    expect(depthCaption(tester).toPlainText(), 'Шагов назад: 6');
    for (var i = 0; i < 200 && !hud(tester, 'N', '5'); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(hud(tester, 'N', '5'), isTrue);
    expect(depthCaption(tester).toPlainText(), 'Шагов назад: 5');
    expect(
      find.text(L.t('nBackSwitchNow').replaceAll('{n}', '5')),
      findsOneWidget,
    );
    for (var i = 0; i < 200 && !hud(tester, 'N', '6'); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(hud(tester, 'N', '6'), isTrue);
    expect(depthCaption(tester).toPlainText(), 'Шагов назад: 6');
    expect(
      find.text(L.t('nBackSwitchNow').replaceAll('{n}', '6')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    '🔴 двойной поток с голосом: кнопки «Позиция» и «Звук» на языке интерфейса, буква и звучит, и видна',
    (tester) async {
      await boot(tester, level: 9, voice: true);
      await tester.tap(find.text(L.t('start')));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byKey(const Key('nb-position')), findsOneWidget);
      expect(find.byKey(const Key('nb-sound')), findsOneWidget);
      expect(
        find.byKey(const Key('nb-letter')),
        findsOneWidget,
        reason: 'букву видно и глазами',
      );
      // Подписи кнопок появляются, когда уже можно отвечать (до того на них «Запоминаем…»).
      Finder label(String key, String text) =>
          find.descendant(of: find.byKey(Key(key)), matching: find.text(text));
      for (
        var i = 0;
        i < 80 &&
            label('nb-position', L.t('suiteModeSimon')).evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(
        label('nb-position', L.t('suiteModeSimon')),
        findsOneWidget,
        reason: 'кнопка позиции — на языке интерфейса',
      );
      expect(
        label('nb-sound', L.t('label_sound')),
        findsOneWidget,
        reason: 'кнопка звука — на языке интерфейса',
      );
      // В русском экране партии — ни одного латинского слова, кроме названия методики «N-back»
      // (приёмка 6596a00d: висели «Position», «Sound» и «Жми Position»).
      final latin = [
        for (final e in find.byType(Text).evaluate())
          for (final m in RegExp(
            r'[A-Za-z]{3,}',
          ).allMatches((e.widget as Text).data ?? ''))
            if (m.group(0) != 'back') m.group(0)!,
      ];
      expect('латинских слов: ${latin.join(', ')}', 'латинских слов: ');
      await tester.tap(find.byTooltip(L.t('restart')));
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets(
    '🔴 запись буквы звучит со скоростью 1, как в вебе (speakLetterName), а не 0,9 по умолчанию',
    (tester) async {
      // Записи букв подбирались по длительности под окно пробы при скорости 1 (n-back.tsx); на 0,9
      // имя буквы тянулось на десятую дольше веба (сверка веб → натив 02.10.2026).
      await boot(tester, level: 9, voice: true);
      await tester.tap(find.text(L.t('start')));
      for (var i = 0; i < 40 && fake.playRates.length < 3; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(
        'букв ${fake.playRates.length >= 3} · скорости ${fake.playRates.toSet()}',
        'букв true · скорости {1.0}',
      );
      await tester.tap(find.byTooltip(L.t('restart')));
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets(
    '🔴 голоса нет — двойной уровень играется одним потоком (немой поток валил бы уровень)',
    (tester) async {
      await boot(tester, level: 9, voice: false);
      await tester.tap(find.text(L.t('start')));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byKey(const Key('nb-sound')), findsNothing);
      expect(find.byKey(const Key('nb-match')), findsOneWidget);
      await tester.tap(find.byTooltip(L.t('restart')));
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets(
    '🔴 «Показать решение»: весь блок, совпадения — ровно те, что в ряду; партия не засчитана',
    (tester) async {
      await boot(tester, level: 10);
      await tester.tap(find.text(L.t('start')));
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.byTooltip(L.t('puzzleShowSolution')));
      await tester.pump();
      expect(find.byType(NbSolution), findsOneWidget);
      final chips = find.byWidgetPredicate(
        (w) =>
            w is Semantics && (w.properties.label ?? '').startsWith('nb-sol-'),
      );
      final labels = chips
          .evaluate()
          .map((e) => (e.widget as Semantics).properties.label!)
          .toList();
      expect(labels.length, nbDefaultTrials, reason: 'раскрыт весь блок');
      final solution = tester.widget<NbSolution>(find.byType(NbSolution));
      expect(
        labels.where((l) => l.endsWith('-match')).length,
        countMatches(solution.game.visual.items, 2),
        reason: 'отмечено столько совпадений, сколько в ряду партии',
      );
      expect(
        sent,
        isEmpty,
        reason: 'показанное решение в статистику и лестницу не идёт',
      );
    },
  );

  testWidgets(
    '🔴 разбор открывается ДО партии; ответы примеров — по правилу самой игры',
    (tester) async {
      await boot(tester, level: 2);
      await tester.tap(find.byKey(const Key('game-lesson')));
      await tester.pumpAndSettle();
      expect(find.byType(DemoCard), findsOneWidget);
      expect(
        find.byType(NbLessonArt),
        findsOneWidget,
        reason: 'в разборе сетка самой игры',
      );

      final arts = nBackLessonTrials()
          .map((t) => t.art! as NbLessonArt)
          .toList();
      expect(arts.map((a) => a.isMatch).toList(), [
        true,
        true,
        false,
      ], reason: 'совпадение 1-back, совпадение 2-back, приманка');
      final lure = arts[2];
      expect(
        lure.cells.last,
        lure.cells[lure.cells.length - 2],
        reason: 'приманка — повтор на лаге n−1',
      );
      for (final a in arts) {
        final g = a.cells;
        expect(countMatches(g, a.n) >= (a.isMatch ? 1 : 0), isTrue);
      }
      await tester.tap(find.byKey(const Key('lesson-close')));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('solution marks a 2N lure but gives a true N match priority', (
    tester,
  ) async {
    final game = NbackGame(
      n: 2,
      trials: 9,
      modality: NbModality.single,
      gridSize: 9,
      farLures: true,
    );
    game.visual.items.setAll(0, [31, 7, 8, 2, 31, 9, 31, 1, 31]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NbSolution(game: game, onAgain: () {}),
        ),
      ),
    );
    final labels = tester
        .widgetList<Semantics>(find.byType(Semantics))
        .map((node) => node.properties.label)
        .toList();
    expect(labels, containsAll(['nb-sol-4-lure', 'nb-sol-8-match']));
    expect(labels, isNot(contains('nb-sol-8-lure')));
  });

  // Кадр 07.10.2026, 2.56.15 на 360 пт: подсказка двойного потока обрезана на en / ru / es —
  // «…You can tap bo…», «…повторяет 2 на…». Мера — живым Roboto ([loadRoboto]).
  testWidgets(
    '🔴 подсказка двойного потока на 360×640 живым шрифтом — целиком (en ru de es fr it pt)',
    (tester) async {
      await loadRoboto();
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      addTearDown(() => L.load('ru'));
      final cut = <String>[];
      for (final lang in robotoLanguages) {
        L.useForTest(
          lang,
          (jsonDecode(File('assets/l10n/$lang.json').readAsStringSync()) as Map)
              .cast<String, String>(),
        );
        await tester.pumpWidget(const SizedBox());
        // Двойной поток — с голосом, как у соседней пробы кнопок «Позиция» и «Звук».
        await boot(tester, level: 9, voice: true);
        await tester.tap(find.text(L.t('start')));
        await tester.pump();
        final hint = find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText().startsWith(
                L.t('nBackDualHint').split('{n}').first,
              ),
        );
        expect(
          hint,
          findsOneWidget,
          reason: '$lang: подсказка двойного потока на экране партии',
        );
        final p = tester.renderObject<RenderParagraph>(hint);
        if (p.didExceedMaxLines) cut.add('$lang: «${p.text.toPlainText()}»');
        await tester.pumpWidget(const SizedBox());
      }
      expect(cut, isEmpty, reason: 'подсказка обрезана');
    },
  );

  testWidgets(
    '🔴 настройка на 360×640 по-английски и по-русски: «Начать» на первом экране (ae1d918b)',
    (tester) async {
      await expectSettingsFit(
        tester,
        () => boot(tester, level: 9, voice: true),
        where: 'n-back L9 двойной поток',
      );
    },
  );

  testWidgets(
    '🔴 партия на 360×640: органы ответа целиком на экране (или в прокрутке поля), не меньше 48×48 (приёмка 6596a00d)',
    (tester) async {
      bool answering() => ['nb-match', 'nb-position', 'nb-sound'].any((k) {
        final f = find.byKey(Key(k));
        return f.evaluate().isNotEmpty &&
            (tester.widget(f) as ButtonStyleButton).onPressed != null;
      });
      await expectPlayFit(tester, () async {
        await boot(tester, level: 9, voice: true);
        await tester.tap(find.text(L.t('start')));
        for (var i = 0; i < 80 && !answering(); i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        expect(answering(), isTrue, reason: 'кнопки ответа так и не открылись');
      }, where: 'n-back L9 двойной поток');
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'shape, cross, arithmetic and count keep stimuli on level-sized grids',
    (tester) async {
      await loadRoboto();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final mode in ['shape', 'cross', 'arithmetic', 'count']) {
        await boot(tester, level: 34, voice: true);
        final toggle = find.byKey(Key('hub-mode-$mode'));
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pump();
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pump(const Duration(milliseconds: 650));
        if (mode == 'cross') {
          for (
            var tick = 0;
            tick < 2000 &&
                find.byKey(const Key('nb-cross-visual')).evaluate().isEmpty;
            tick++
          ) {
            await tester.pump(const Duration(milliseconds: 50));
          }
        }
        if (mode == 'count') {
          for (
            var tick = 0;
            tick < 4000 &&
                find.byKey(const Key('nb-count-submit')).evaluate().isEmpty;
            tick++
          ) {
            await tester.pump(const Duration(milliseconds: 50));
          }
        }
        final grid = find.byType(NbGrid);
        expect(grid, findsOneWidget, reason: mode);
        expect(tester.widget<NbGrid>(grid).gridSize, 7, reason: mode);
        if (mode != 'count') {
          expect(tester.widget<NbGrid>(grid).lit, isNotNull, reason: mode);
        }
        final stimulus = switch (mode) {
          'shape' => find.byType(NbShape),
          'cross' => find.byKey(const Key('nb-cross-visual')),
          'arithmetic' => find.byKey(const Key('nb-arithmetic-value')),
          _ => find.byKey(const Key('nb-count-submit')),
        };
        expect(stimulus, findsOneWidget, reason: mode);
        if (mode != 'count') {
          expect(
            find.descendant(of: grid, matching: stimulus),
            findsOneWidget,
            reason: '$mode stimulus must be inside its active grid cell',
          );
        }
        if (mode == 'shape') {
          final icon = find.descendant(
            of: stimulus,
            matching: find.byType(Icon),
          );
          expect(tester.widget<Icon>(icon).color, Colors.white);
        }
        expect(tester.takeException(), isNull, reason: mode);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets('a trail URL activates shape mode and reports its victory', (
    tester,
  ) async {
    bool? reported;
    LevelLadder.onOutcome = (passed, lesson) => reported = passed;
    addTearDown(() => LevelLadder.onOutcome = null);
    await boot(
      tester,
      level: 1,
      voice: true,
      preset: {
        'auto': '1',
        'spanTrail': '1',
        'spanTrailTask': 'n-back/shape/1',
        'ladderGame': 'span_grid_trail',
        'ladderRun': 'shape-test',
        'nbMode': 'shape',
      },
    );
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.byType(NbShape), findsOneWidget);
    var dark = true;
    final seen = <int>[];
    for (
      var tick = 0;
      tick < 3000 && find.byType(LevelResult).evaluate().isEmpty;
      tick++
    ) {
      final shape = find.byType(NbShape);
      final value = shape.evaluate().isEmpty
          ? null
          : tester.widget<NbShape>(shape).value;
      if (value == null) {
        dark = true;
      } else if (dark) {
        dark = false;
        if (seen.isNotEmpty && seen.last == value) {
          await tester.tap(find.byKey(const Key('nb-match')));
        }
        seen.add(value);
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(seen, hasLength(20));
    expect(reported, isTrue);
    expect(state.get('psygames_n_back_level_nzt48'), '1');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'count and arithmetic report trail victories without personal progress',
    (tester) async {
      for (final mode in ['count', 'arithmetic']) {
        bool? reported;
        LevelLadder.onOutcome = (passed, lesson) => reported = passed;
        await boot(
          tester,
          level: 1,
          voice: true,
          preset: {
            'auto': '1',
            'spanTrail': '1',
            'spanTrailTask': 'n-back/$mode/1',
            'ladderGame': 'span_grid_trail',
            'ladderRun': '$mode-test',
            'nbMode': mode,
          },
        );
        if (mode == 'count') {
          final seen = <int>[];
          var dark = true;
          for (
            var tick = 0;
            tick < 3000 &&
                find.byKey(const Key('nb-count-submit')).evaluate().isEmpty;
            tick++
          ) {
            final value = litCell(tester);
            if (value == null) {
              dark = true;
            } else if (dark) {
              dark = false;
              seen.add(value);
            }
            await tester.pump(const Duration(milliseconds: 50));
          }
          final correct = countMatches(seen, 1);
          for (var i = 0; i < correct; i++) {
            await tester.tap(find.byKey(const Key('nb-count-plus')));
            await tester.pump();
          }
          await tester.tap(find.byKey(const Key('nb-count-submit')));
        } else {
          final seen = <int>[];
          for (var i = 0; i < 20; i++) {
            final value = int.parse(
              tester
                  .widget<Text>(find.byKey(const Key('nb-arithmetic-value')))
                  .data!,
            );
            seen.add(value);
            if (i == 0) {
              await tester.tap(find.byKey(const Key('nb-arithmetic-next')));
            } else {
              final answer = (i - 1).isEven
                  ? seen[i - 1] + value
                  : seen[i - 1] - value;
              await tester.tap(find.byKey(Key('nb-arithmetic-choice-$answer')));
            }
            await tester.pump();
          }
        }
        await tester.pumpAndSettle();
        expect(reported, isTrue, reason: mode);
        expect(state.get('psygames_n_back_level_nzt48'), '1', reason: mode);
        await tester.pumpWidget(const SizedBox());
      }
      addTearDown(() => LevelLadder.onOutcome = null);
    },
  );

  testWidgets('standard N-back captures the real Aurora game frame', (
    tester,
  ) async {
    await loadRoboto();
    tester.view.physicalSize = const Size(390, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await boot(tester, level: 9, voice: true);
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump(const Duration(milliseconds: 650));
    for (var tick = 0; tick < 2000 && litCell(tester) == null; tick++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(litCell(tester), isNotNull);
    expect(tester.takeException(), isNull);
    final dir = Platform.environment['NBACK_CAPTURE_DIR'];
    if (dir != null) {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('nb-capture')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/game-390.png').writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('all modes match the standard grid width at 3x3 and 9x9', (
    tester,
  ) async {
    await loadRoboto();
    tester.view.physicalSize = const Size(312, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final level in [1, 43]) {
      double? standardWidth;
      for (final mode in [
        'main',
        'shape',
        'color',
        'multi',
        'cross',
        'reverse',
        'count',
        'arithmetic',
        'self',
      ]) {
        await boot(tester, level: level, voice: true);
        if (mode != 'main') {
          final toggle = find.byKey(
            Key(mode == 'self' ? 'hub-mode-self' : 'hub-mode-$mode'),
          );
          expect(toggle, findsOneWidget, reason: '$level $mode');
          await tester.ensureVisible(toggle);
          await tester.tap(toggle);
          await tester.pump();
        }
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pump(const Duration(milliseconds: 650));
        for (var tick = 0; tick < 2000 && litCell(tester) == null; tick++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        final grid = find.byType(NbGrid);
        expect(grid, findsOneWidget, reason: '$level $mode');
        expect(
          tester.widget<NbGrid>(grid).gridSize,
          level == 1 ? 3 : 9,
          reason: '$level $mode',
        );
        final width = tester.getRect(grid).width;
        standardWidth ??= width;
        expect(
          width,
          closeTo(standardWidth, 0.1),
          reason: '$level $mode: $width != $standardWidth',
        );
        expect(tester.takeException(), isNull, reason: '$level $mode');
        final dir = Platform.environment['NBACK_CAPTURE_DIR'];
        if (dir != null) {
          Directory(dir).createSync(recursive: true);
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const Key('nb-capture')),
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 1);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$dir/width-L$level-$mode.png')
                .writeAsBytesSync(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  });
}
