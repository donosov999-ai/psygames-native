import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/world_loops/boards.dart';
import 'package:psygames_flutter/games/world_loops/catalogue.dart';
import 'package:psygames_flutter/games/world_loops/mix.dart';
import 'package:psygames_flutter/games/world_loops/mode.dart';
import 'package:psygames_flutter/games/world_loops/rules.dart';
import 'package:psygames_flutter/games/world_loops/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/spatial_frame_capture.dart';

/// Самые длинные тексты каждого языка на узком телефоне.
///
/// Берём режимы с самым длинным правилом, самой длинной подсказкой хода и все
/// три «Предателя»: у них список правил стоит на самом поле.
final _languages = [...L.locales, ...L.beta.keys];

void main() {
  // Первый загруженный шрифт семьи побеждает: письменности всех языков нужны
  // до Arial, иначе проба мерила бы пустые квадраты.
  final script = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf');
  final measured = script.existsSync();
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (!measured) return;
    final data = script.readAsBytesSync().buffer.asByteData();
    for (final family in ['Ahem', 'Roboto', '.SF Pro Text']) {
      await (FontLoader(family)..addFont(Future.value(data))).load();
    }
  });

  List<WorldMode> longest() {
    int size(String key) => L.t(key).length;
    final byRule = [...worldModes]
      ..sort((a, z) => size(z.ruleKey).compareTo(size(a.ruleKey)));
    final byCue = [...worldModes]
      ..sort((a, z) => size(z.cueKey).compareTo(size(a.cueKey)));
    return {
      ...byRule.take(3),
      byCue.first,
      LoopRule.traitorLoops,
      ...MixRule.values.where((r) => r.traitor),
    }.toList();
  }

  for (final lang in _languages) {
    for (final look in const [UiTemplate.aurora, UiTemplate.classic]) {
      testWidgets('$lang ${look.name}: вход, урок и поле без вылета', (
        t,
      ) async {
        await SpatialFrameCapture(t, '').prepare();
        await L.load(lang);
        t.view.physicalSize = const Size(312, 730);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        for (final mode in longest()) {
          for (final scale in const [1.0, 1.5]) {
            t.platformDispatcher.textScaleFactorTestValue = scale;
            await t.pumpWidget(const SizedBox.shrink());
            SharedPreferences.setMockInitialValues({
              'psygames_${mode.gameId}_level___shared__':
                  '${worldLevels(mode)}',
            });
            final state = await SharedState.open();
            await t.pumpWidget(
              MaterialApp(
                theme: appShellTheme(
                  state,
                  brightness: Brightness.light,
                  templateOverride: look,
                ),
                home: AuroraGameScope(
                  route: mode.route,
                  child: HybridApp.native[mode.route]!(state),
                ),
              ),
            );
            await t.pumpAndSettle();
            final at = '$lang ${mode.ww} ×$scale';
            expect(t.takeException(), isNull, reason: 'вход $at');
            // В «Авроре» урок лежит в меню шапки, в Classic кнопка стоит сразу.
            final menu = find.byKey(const Key('game-help-menu')).hitTestable();
            if (menu.evaluate().isNotEmpty) {
              await t.tap(menu);
              await t.pumpAndSettle();
            }
            await t.tap(find.byKey(const Key('game-lesson')).hitTestable());
            await t.pumpAndSettle();
            expect(t.takeException(), isNull, reason: 'урок $at');
            await t.tap(find.byIcon(Icons.close).hitTestable().first);
            await t.pumpAndSettle();
            await t.tap(find.byKey(const ValueKey('game-start')));
            await t.pumpAndSettle();
            expect(t.takeException(), isNull, reason: 'поле $at');
            // Список правил под полем не должен съедать клетку.
            if (measured && scale == 1) {
              final box = t.getRect(
                find.byKey(const ValueKey('world-loop-touch')),
              );
              final board = t
                  .state<WorldLoopScreenState>(find.byType(WorldLoopScreen))
                  .board;
              if (mode is MixRule) {
                expect(
                  box.width / mixExtent(mode, board.grid).$1,
                  greaterThan(31.9),
                  reason: at,
                );
              }
            }
          }
        }
      });
    }
  }

  test('арабское правило держит направление само', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ar');
    final key = LoopRule.traitorLoops.ruleKey;
    expect(L.t(key), isNot(contains('\u2067')));
    expect(worldSay(key), '\u2067${L.t(key)}\u2069');
    await L.load('en');
    expect(worldSay(key), L.t(key));
  });
}
