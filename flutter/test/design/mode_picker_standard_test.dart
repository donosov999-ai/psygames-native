import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/mental_rotation/screen.dart';
import 'package:psygames_flutter/games/mental_rotation/words.dart';
import 'package:psygames_flutter/games/n_back/screen.dart';
import 'package:psygames_flutter/games/schulte/screen.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SilentVoice implements VoiceBackend {
  @override
  Future<bool> hasSystemVoice(String bcp47) async => false;

  @override
  Future<bool> playUrl(String url, double rate) async => false;

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async =>
      false;

  @override
  Future<void> cancel() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      '${SharedState.prefix}language': 'ru',
    });
    await L.load('ru');
    await loadMentalRotationWords();
  });

  Future<SharedState> openState() => SharedState.open();

  Finder mode(String route) => find.byKey(Key('hub-mode-$route'));

  testWidgets('N-back uses exclusive shared mode cards without auto-start', (
    tester,
  ) async {
    final strings = NbStrings.fromJson(
      jsonDecode(File('assets/l10n/n_back.json').readAsStringSync())
          as Map<String, dynamic>,
      'ru',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: NBackScreen(
          state: await openState(),
          strings: strings,
          voice: VoiceLayer(
            backend: _SilentVoice(),
            soundOn: () => true,
            letters: const {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final list = tester.widget<GameModeList>(find.byType(GameModeList));
    expect(list.options.map((option) => option.route), [
      'classic',
      'shape',
      'color',
      'multi',
      'cross',
      'reverse',
      'count',
      'arithmetic',
      'self',
    ]);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(tester.widget<ListTile>(mode('classic')).selected, isTrue);
    expect(tester.widget<ListTile>(mode('cross')).enabled, isFalse);
    for (final option in list.options) {
      expect(
        find.byKey(Key('hub-mode-settings-${option.route}')),
        findsOneWidget,
      );
    }

    final shapeSettings = find.byKey(const Key('hub-mode-settings-shape'));
    await tester.ensureVisible(shapeSettings);
    await tester.tap(shapeSettings);
    await tester.pumpAndSettle();
    final sheet = find.byKey(const Key('nb-mode-settings'));
    expect(sheet, findsOneWidget);
    expect(tester.widget<ListTile>(mode('classic')).selected, isTrue);
    await tester.tap(find.descendant(of: sheet, matching: find.text('30')));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SegmentedButton<int>>(find.byKey(const Key('nb-trials')))
          .selected,
      {30},
    );

    await tester.ensureVisible(mode('shape'));
    await tester.tap(mode('shape'));
    await tester.pump();
    expect(tester.widget<ListTile>(mode('shape')).selected, isTrue);
    expect(tester.widget<ListTile>(mode('classic')).selected, isFalse);
    expect(tester.widget<GameShell>(find.byType(GameShell)).practice, isTrue);
    expect(find.byKey(const Key('nb-setup-preview-1')), findsOneWidget);
    expect(
      tester
          .widget<GameModeList>(find.byType(GameModeList))
          .options
          .first
          .description,
      L.t('nBackHint'),
    );

    await tester.ensureVisible(mode('classic'));
    await tester.tap(mode('classic'));
    await tester.pump();
    expect(tester.widget<GameShell>(find.byType(GameShell)).practice, isNull);
    expect(find.byKey(const Key('game-start')), findsOneWidget);
  });

  testWidgets('Schulte uses shared cards and keeps free-mode settings', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: SchulteScreen(state: await openState())),
    );
    await tester.pump();
    await tester.pump();

    final list = tester.widget<GameModeList>(find.byType(GameModeList));
    expect(list.options.map((option) => option.route), [
      'levels',
      'free',
      'speed',
    ]);
    expect(tester.widget<ListTile>(mode('levels')).selected, isTrue);
    expect(find.byKey(const Key('schulte-content-numbers')), findsNothing);
    for (final option in list.options) {
      expect(
        find.byKey(Key('hub-mode-settings-${option.route}')),
        findsOneWidget,
      );
    }

    final freeSettings = find.byKey(const Key('hub-mode-settings-free'));
    await tester.ensureVisible(freeSettings);
    await tester.tap(freeSettings);
    await tester.pumpAndSettle();
    final sheet = find.byKey(const Key('schulte-free-settings'));
    expect(sheet, findsOneWidget);
    expect(tester.widget<ListTile>(mode('levels')).selected, isTrue);
    final letters = find.descendant(
      of: sheet,
      matching: find.byKey(const Key('schulte-content-letters')),
    );
    await tester.ensureVisible(letters);
    await tester.tap(letters);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.ensureVisible(mode('free'));
    await tester.tap(mode('free'));
    await tester.pump();
    expect(tester.widget<ListTile>(mode('free')).selected, isTrue);
    expect(find.byKey(const Key('schulte-content-numbers')), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(const Key('schulte-content-letters')))
          .selected,
      isTrue,
    );
    expect(find.byKey(const Key('game-start')), findsOneWidget);
    expect(find.byKey(const Key('цель')), findsNothing);
  });

  testWidgets(
    'Mental rotation exposes mixed and every practice as mode cards',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: MentalRotationScreen(state: await openState())),
      );
      await tester.pump();
      await tester.pump();

      final list = tester.widget<GameModeList>(find.byType(GameModeList));
      expect(list.options.map((option) => option.route), [
        'mixed',
        'rotation',
        'projection',
        'net',
        'viewpoint',
        'same',
        'assembly',
        'memory',
        'formation',
        'section',
        'missing',
        'oblique',
      ]);
      expect(find.byKey(const Key('вид-заданий')), findsNothing);
      expect(tester.widget<ListTile>(mode('mixed')).selected, isTrue);
      for (final option in list.options) {
        expect(
          find.byKey(Key('hub-mode-settings-${option.route}')),
          findsOneWidget,
        );
      }

      final settings = find.byKey(const Key('hub-mode-settings-oblique'));
      await tester.ensureVisible(settings);
      await tester.tap(settings);
      await tester.pumpAndSettle();
      final sheet = find.byKey(const Key('mental-rotation-settings-oblique'));
      expect(sheet, findsOneWidget);
      expect(tester.widget<ListTile>(mode('mixed')).selected, isTrue);
      expect(find.byKey(const Key('вариант0')), findsNothing);
      await tester.tap(
        find.descendant(of: sheet, matching: find.byKey(const Key('заданий5'))),
      );
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester.widget<ChoiceChip>(find.byKey(const Key('заданий5'))).selected,
        isTrue,
      );

      await tester.ensureVisible(mode('oblique'));
      await tester.tap(mode('oblique'));
      await tester.pump();
      expect(tester.widget<ListTile>(mode('oblique')).selected, isTrue);
      expect(
        find.byKey(const Key('rotation-preview-24-oblique')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('вариант0')), findsNothing);
    },
  );

  testWidgets('Every mental rotation practice starts its selected task kind', (
    tester,
  ) async {
    const routes = [
      'rotation',
      'projection',
      'net',
      'viewpoint',
      'same',
      'assembly',
      'memory',
      'formation',
      'section',
      'missing',
      'oblique',
    ];
    for (final route in routes) {
      await tester.pumpWidget(
        MaterialApp(home: MentalRotationScreen(state: await openState())),
      );
      await tester.pump();
      await tester.pump();
      final options = tester
          .widget<GameModeList>(find.byType(GameModeList))
          .options;
      final selected = options.singleWhere((option) => option.route == route);
      await tester.ensureVisible(mode(route));
      await tester.tap(mode(route));
      await tester.pump();
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      expect(
        find.text('${mrWord('taskLabel')}: ${selected.name}'),
        findsOneWidget,
        reason: route,
      );
      expect(tester.takeException(), isNull, reason: route);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
