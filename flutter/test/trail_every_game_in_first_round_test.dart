import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/shell/hub_trail_setup.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/trail_settings.dart';

/// 🔴 ГЕЙТ: ЗА ПЕРВЫЙ КРУГ ТРОПЫ ВСТРЕЧАЕТСЯ КАЖДАЯ ВКЛЮЧЁННАЯ ИГРА (Денис 02.01.2027).
///
/// В 2.75.27 семья стояла в очереди одной строкой: за 13 уровней «Конфликта внимания» человек
/// видел только первые игры семей, а «Струп эмоциональный» или «Бока» ждали до 20–30-го. Список
/// игр при этом был полный и настройки тоже, поэтому прежние пробы молчали.
///
/// Что включено, берём из настоящих настроек тропы, что играется — из её карты. Новая тропа и
/// новая игра попадают сюда сами.
void main() {
  setUpAll(() => L.load('ru'));
  final trails = HybridApp.native.keys.where((route) => route.endsWith('-trail')).toList()..sort();

  for (final trail in trails) {
    testWidgets('$trail: каждая включённая игра — в первом круге', (t) async {
      TathamEngine.debugLibraryPath =
          File('build/tatham/${TathamEngine.libraryName}').absolute.path;
      addTearDown(() => TathamEngine.debugLibraryPath = null);
      SharedPreferences.setMockInitialValues({
        'language': 'ru', 'psygames_active_profile': 'aurora', 'psygames_sound_enabled': 'false',
      });
      final state = await SharedState.open();
      final resolve = LevelTransition.resolve;
      LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
      addTearDown(() => LevelTransition.resolve = resolve);
      rootBundle.clear();
      t.view.physicalSize = const Size(402, 874);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: HybridApp.native[trail]!(state)));
      final setup = find.byType(HubTrailSetup, skipOffstage: false);
      await t.runAsync(() async {
        for (var i = 0; i < 500 && setup.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 8));
          await t.pump(const Duration(milliseconds: 40));
        }
      });
      await t.pump(const Duration(seconds: 1));
      final map = t.widget<HubTrailSetup>(setup);
      final steps = [for (var n = 1; n <= map.last; n++) Uri.parse(map.previewAt!(n)!.route)];
      map.onTrailSettings!();
      await t.pumpAndSettle();
      final rows = {
        for (final row in await trailSettingsGames(t))
          if (row.value == true)
            Uri.parse((row.key! as ValueKey<String>).value.substring('trail-settings-game-'.length)),
      };
      expect(rows, isNotEmpty);

      // Круг — столько шагов, сколько строк. По каждому адресу в нём столько разных игр, сколько
      // у адреса строк. Строка без режима играет один из режимов («Блоки»), он может совпасть с
      // соседней строкой: такую одну недостачу прощаем.
      final round = steps.take(rows.length);
      int played(Iterable<Uri> round, String path, Set<String> names) => {
        for (final step in round)
          if (step.path == path) [for (final name in names) step.queryParameters[name]].join('|'),
      }.length;
      final late_ = [
        for (final path in {for (final row in rows) row.path})
          if (rows.where((row) => row.path == path).toList() case final own)
            if (played(round, path, {for (final row in own) ...row.queryParameters.keys}) <
                own.length - (own.length > 1 && own.any((row) => !row.hasQuery) ? 1 : 0))
              path,
      ];
      expect(late_, isEmpty, reason: '$trail: не вошли в первый круг из ${rows.length}');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }
}
