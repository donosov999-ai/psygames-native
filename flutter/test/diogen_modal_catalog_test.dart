import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/modal_catalog.dart';
import 'package:psygames_flutter/shell/catalog.dart';
import 'package:psygames_flutter/shell/catalog_options.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/playlist_fields.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/hub_playlist.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sudoku_hub.dart';

void main() {
  test(
    'all authored variants are native, searchable modes with their own ladder',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await state.set(
        PlaylistFields.storageKey,
        jsonEncode({
          PlaylistFields.profiles: {
            state.activeProfile: {
              PlaylistFields.catalog: {
                PlaylistFields.start: ['/games/counter'],
              },
            },
          },
        }),
      );
      final settings = ProfileSelection(state);
      expect(settings.restricted, isTrue);
      final hubs = jsonDecode(
        File('assets/hubs.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final catalog = await Catalog.load();
      final playlist = HubPlaylist.decode(
        File(HubPlaylist.asset).readAsStringSync(),
      );
      final declared = diogenModalModes.map((mode) => mode.route).toSet();
      expect(declared, hasLength(diogenModalModes.length));
      expect(
        diogenModalModes.map((mode) => mode.id).toSet(),
        hasLength(declared.length),
      );
      expect(playlist.routes, containsAll(declared));
      expect(
        catalog.games.map((entry) => entry.route).where(declared.contains),
        isEmpty,
      );

      for (final language in ['ru', 'en']) {
        await L.load(language);
        for (final mode in diogenModalModes) {
          final reason = mode.id;
          expect(L.has(mode.ruleKey), isTrue, reason: reason);
          expect(L.has(mode.nameKey), isTrue, reason: reason);
          expect(
            HybridApp.routeOf('${mode.route}&lvl=1&auto=1'),
            mode.route,
            reason: reason,
          );
          expect(HybridApp.routeOf(mode.parent), mode.parent, reason: reason);
          expect(
            hubs['nestedGameOwners'][mode.route],
            mode.parent,
            reason: reason,
          );
          expect(
            hubs['extra'][mode.route]['levelKey'],
            mode.id,
            reason: reason,
          );
          expect(
            catalog.find(L.t(mode.nameKey), null).map((entry) => entry.route),
            contains(mode.route),
            reason: reason,
          );
          expect(
            settings.includes(mode.route),
            mode.parent == '/games/counter',
            reason: reason,
          );
        }
      }
    },
  );

  testWidgets(
    'the counting card opens its actual variant home, not the parent game',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      final state = await SharedState.open();
      await t.runAsync(() => L.load('en'));
      await t.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      final nav = t.state<NavigatorState>(find.byType(Navigator));
      final result = nav.push<HubCardTap>(
        MaterialPageRoute(
          builder: (_) => HybridApp.native['/games/counting-hub']!(state),
        ),
      );
      await t.runAsync(() async {
        for (var i = 0; i < 16; i++) {
          await t.pump(const Duration(milliseconds: 40));
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
      });
      const growth = '/games/counter?mode=growth-grid';
      final parent = hubCard(growth);
      expect(parent, findsOneWidget);
      expect(find.byKey(const Key('hub-card-$growth')), findsNothing);
      await t.ensureVisible(parent);
      await t.tap(parent);
      await t.pumpAndSettle();
      final option = find.byKey(const Key('hub-mode-$growth'));
      await showHubMode(t, growth);
      await t.ensureVisible(option);
      await t.pumpAndSettle();
      await t.tap(option);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('hub-mode-play')));
      await t.pumpAndSettle();
      final picked = await result;
      expect(picked?.route, growth);
      expect(picked?.launchParams['auto'], isNull);
      await t.pumpWidget(MaterialApp(home: HybridApp.native[growth]!(state)));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('game-start-face')), findsOneWidget);
    },
  );
}
