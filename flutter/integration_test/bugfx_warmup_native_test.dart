import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/warmup_owner.dart';
import 'package:psygames_flutter/shell/warmup_step_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'native Galaxies: shared Skip is fixed, does not submit a score, opens one next exercise',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await L.load('ru');
      final owner = ValueNotifier<WarmupStepInfo?>(
        const WarmupStepInfo(
          idx: 0,
          total: 3,
          title: 'Галактики',
          owner: WarmupOwner('local-qa', 0, 'galaxy'),
        ),
      );
      final reports = <String>[];
      SessionReport.sink = (body) async => reports.add(body);
      addTearDown(() {
        owner.dispose();
        GamePreset.clear();
        SessionReport.sink = null;
      });
      final step = ValueNotifier(0);
      addTearDown(step.dispose);
      GamePreset.set({'wu': '1', 'calm': '1', 'diff': 'easy', 'quiet': '1'});
      await t.pumpWidget(
        MaterialApp(
          theme: applyUiTemplate(
            classicShellTheme(Brightness.light),
            UiTemplate.aurora,
          ),
          home: ValueListenableBuilder<int>(
            valueListenable: step,
            builder: (_, idx, __) => WarmupStepFrame(
              key: ValueKey(idx),
              info: owner,
              onSkip: () {
                step.value++;
                GamePreset.set({'wu': '1', 'mode': 'forward'});
                owner.value = const WarmupStepInfo(
                  idx: 1,
                  total: 3,
                  title: 'Кубики Корси',
                  owner: WarmupOwner('local-qa', 1, 'corsi'),
                );
                return true;
              },
              child: idx == 0
                  ? PuzzlesScreen(
                      state: state,
                      mode: 'Galaxies',
                      seed: 20261202,
                    )
                  : CorsiScreen(state: state),
            ),
          ),
        ),
      );
      for (
        var i = 0;
        i < 80 && find.byKey(const Key('board')).evaluate().isEmpty;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(find.byKey(const Key('board')), findsOneWidget);
      final skip = find.byKey(const Key('warmup-skip-step'));
      final pause = find.byKey(const Key('game-pause'));
      final position = t.getCenter(skip).dx;
      expect(t.getCenter(pause).dx, lessThan(position));
      await t.tap(skip);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('skip-step-confirm')));
      await t.pumpAndSettle();
      expect(step.value, 1);
      expect(find.byType(PuzzlesScreen), findsNothing);
      expect(find.byType(CorsiScreen), findsOneWidget);
      expect(t.getCenter(skip).dx, closeTo(position, 0.1));
      expect(find.text('Повторите в том же порядке'), findsOneWidget);
      expect(reports, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );
}
