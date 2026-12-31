import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/warmup_step_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(GamePreset.clear);

  for (final (language, mode, expected) in [
    ('ru', 'forward', 'Повторите в том же порядке'),
    ('ru', 'backward', 'Повторите в обратном порядке'),
    ('en', 'forward', 'Reproduce in same order'),
    ('en', 'backward', 'Reproduce in reverse order'),
  ]) {
    testWidgets(
      'Corsi workout $language/$mode: read the flashes and complete a round',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          SharedState.gamePreferenceKey('corsi_layout_v2'): 'grid',
          'psygames_corsi_level_nzt48':
              '12', // The personal ladder uses reverse here.
        });
        final state = await SharedState.open();
        await tester.runAsync(() => L.load(language));
        GamePreset.set({'wu': '1', 'mode': mode, 'startLen': '3'});
        final info = ValueNotifier<WarmupStepInfo?>(
          const WarmupStepInfo(idx: 1, total: 4, title: 'Corsi'),
        );
        addTearDown(info.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: applyUiTemplate(
              classicShellTheme(Brightness.light),
              UiTemplate.aurora,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(1.7)),
              child: child!,
            ),
            home: WarmupStepFrame(
              info: info,
              onSkip: () => true,
              child: CorsiScreen(state: state),
            ),
          ),
        );
        await tester.pump();
        final prompt = find.byKey(const Key('corsi-direction-prompt'));
        final board = find.byType(CorsiBoardView);
        expect(tester.widget<CorsiBoardView>(board).layout, CorsiLayout.classic);
        expect(state.get(SharedState.gamePreferenceKey('corsi_layout_v2')), 'grid');
        void expectPrompt() {
          expect(tester.widget<Text>(prompt).data, expected);
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(of: prompt, matching: find.byType(RichText)),
          );
          expect(paragraph.didExceedMaxLines, isFalse);
          expect(
            tester.getRect(prompt).bottom,
            lessThan(tester.getRect(board).top),
          );
        }

        expectPrompt();
        expect(find.byKey(const Key('warmup-skip-step')), findsOneWidget);
        final initial = tester.getRect(board);
        Finder block(int index) => find.byKey(Key('corsi-block-$index'));
        bool isHighlighted(int index) {
          final context = tester.element(block(index));
          final face = context.findAncestorWidgetOfExactType<Material>();
          return face?.color == Theme.of(context).colorScheme.primary;
        }

        final seen = <int>[];
        int? lastFlash;
        for (var i = 0; i < 50; i++) {
          if (tester.widget<InkWell>(block(0)).onTap != null) break;
          final lit = [
            for (var index = 0; index < 9; index++)
              if (isHighlighted(index)) index,
          ];
          expect(lit.length, lessThanOrEqualTo(1));
          if (lit.isNotEmpty && lit.single != lastFlash) seen.add(lit.single);
          lastFlash = lit.firstOrNull;
          await tester.pump(const Duration(milliseconds: 80));
        }
        expectPrompt();
        expect(
          tester.getRect(board),
          initial,
          reason: 'phase must not move any memorized tile',
        );
        expect(seen, hasLength(3));
        expect(tester.widget<InkWell>(block(0)).onTap, isNotNull);
        final answer = mode == 'backward' ? seen.reversed : seen;
        for (final index in answer) {
          await tester.tap(block(index));
          await tester.pump();
        }
        expect(
          isHighlighted(answer.last),
          isTrue,
          reason: 'the game accepted the observed order',
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  // Просьба Дениса 26.12.2026: в зарядке — таблица 3×3, а не россыпь блоков.
  for (final (name, preset, layout) in [
    ('зарядка — таблица', {'wu': '1', 'progress': '1', 'startLen': '3'}, CorsiLayout.grid),
    ('шаг «Оценки» — россыпь, с ней сняты нормы', {'wu': '1', 'diff': 'medium', 'mode': 'forward'}, CorsiLayout.classic),
  ]) {
    testWidgets(name, (tester) async {
      SharedPreferences.setMockInitialValues({'psygames_active_profile': 'nzt48'});
      final state = await SharedState.open();
      await tester.runAsync(() => L.load('ru'));
      GamePreset.set(preset);
      await tester.pumpWidget(MaterialApp(home: CorsiScreen(state: state)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<CorsiBoardView>(find.byType(CorsiBoardView)).layout, layout);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
