import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hub_trail_setup.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:psygames_flutter/shell/trail/settings_sheet.dart';
import 'package:psygames_flutter/shell/trail_step_preview.dart';

const _gear = Key('hub-trail-settings');
const _cadence = Key('trail-settings-cadence');
const _apply = Key('trail-settings-apply');
const _cancel = Key('trail-settings-cancel');
const _defaults = Key('trail-settings-defaults');
const _start = Key('start');
const _schulte = Key('trail-settings-game-schulte');
const _visual = Key('trail-settings-game-visual');

void main() {
  Future<void> mount(
    WidgetTester tester, {
    required void Function(TrailProfileScheduleState?) onSettings,
    required void Function(int) onPlay,
    TrailProfileScheduleState? current,
    int? defaultCadence = 1,
    bool busy = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(312, 568);
    addTearDown(tester.view.reset);
    await tester.runAsync(() => L.load('ru'));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => HubTrailSetup(
            title: 'Поиск глазами',
            startKey: _start,
            last: 8,
            current: 3,
            stars: const {1: 2, 2: 3},
            busy: busy,
            onStart: onPlay,
            previewAt: (level) => TrailStepPreview(
              taskId: 'schulte/$level',
              route: '/games/schulte',
              example: const Text('Поле Шульте'),
            ),
            onTrailSettings: () async {
              final chosen = await showTrailSettings(
                context,
                games: const [
                  (id: 'schulte', label: 'Шульте'),
                  (id: 'visual', label: 'Зрительный поиск'),
                ],
                defaultGames: const {'schulte', 'visual'},
                current: current ?? TrailProfileScheduleState(),
                defaultLevelsPerGame: defaultCadence,
              );
              onSettings(chosen);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('gear opens a draft on a narrow phone; only Apply changes it', (
    t,
  ) async {
    final returned = <TrailProfileScheduleState?>[];
    final played = <int>[];
    await mount(
      t,
      current: TrailProfileScheduleState(protectedPrefix: ['a', 'b', 'c']),
      onSettings: returned.add,
      onPlay: played.add,
    );
    expect(find.text('Поле Шульте'), findsOneWidget);
    await t.tap(find.byKey(_gear));
    await t.pumpAndSettle();
    expect(find.text('Игры в тропе'), findsOneWidget);
      expect(
        t.widget<TextField>(find.byKey(_cadence)).decoration!.hintText,
        '1',
      );
    expect(returned, isEmpty);
    await t.tap(find.byKey(_visual));
    await t.pumpAndSettle();
    final lastGame = t.widget<CheckboxListTile>(find.byKey(_schulte));
    expect(lastGame.value, isTrue);
    expect(lastGame.onChanged, isNull);

    await t.enterText(find.byKey(_cadence), '0');
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(_apply)).onPressed, isNull);
    expect(find.text('Введите целое число от 1'), findsOneWidget);
    await t.enterText(find.byKey(_cadence), '2');
      t.view.viewInsets = const FakeViewPadding(bottom: 280);
    await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byKey(_apply).hitTestable(), findsOneWidget);
    await t.tap(find.byKey(_apply));
      t.view.resetViewInsets();
    await t.pumpAndSettle();

    expect(played, isEmpty);
    expect(returned.single!.levelsPerGame, 2);
    expect(returned.single!.selectedGames, {'schulte'});
    expect(returned.single!.protectedPrefix, ['a', 'b', 'c']);
    expect(find.text('Поле Шульте'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'cancel discards changes; reset keeps the authored Sudoku policy',
    (t) async {
      final returned = <TrailProfileScheduleState?>[];
      await mount(
        t,
        current: TrailProfileScheduleState(
          levelsPerGame: 5,
          selectedGames: ['schulte'],
        ),
        defaultCadence: null,
        onSettings: returned.add,
        onPlay: (_) => fail('Settings started a game'),
      );
      await t.tap(find.byKey(_gear));
      await t.pumpAndSettle();
      await t.tap(find.byKey(_defaults));
      await t.pumpAndSettle();
      expect(find.text('Порядок тропы'), findsOneWidget);
      expect(t.widget<CheckboxListTile>(find.byKey(_visual)).value, isTrue);
      await t.tap(find.byKey(_cancel));
      await t.pumpAndSettle();
      expect(returned, [null]);
      await t.tap(find.byKey(_gear));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(find.byKey(_cadence)).controller!.text, '5');
      expect(t.widget<CheckboxListTile>(find.byKey(_visual)).value, isFalse);
      await t.tap(find.byKey(_defaults));
      await t.pumpAndSettle();
      await t.tap(find.byKey(_apply));
      await t.pumpAndSettle();
      expect(returned.last!.selectedGames, isNull);
      expect(returned.last!.levelsPerGame, isNull);
    },
  );

  testWidgets('the gear cannot open while a guest is launching', (t) async {
    await mount(
      t,
      busy: true,
      onSettings: (_) => fail('Busy trail accepted settings'),
      onPlay: (_) => fail('Busy trail started a game'),
    );
    expect(t.widget<IconButton>(find.byKey(_gear)).onPressed, isNull);
  });
}
