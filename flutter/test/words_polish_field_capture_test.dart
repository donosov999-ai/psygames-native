import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/model.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/screen.dart';
import 'package:psygames_flutter/games/anagrams/links/screen.dart';
import 'package:psygames_flutter/games/semantic_sort/odd_word.dart';
import 'package:psygames_flutter/games/word_connections/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final out = Platform.environment['WORD_FIELD_FRAMES'];
  final cases = {
    '028': ('/games/word-connections', 'connections-code-1'),
    '039': ('/games/semantic-sort?mode=odd-word', 'odd-word-СОН'),
    '052': ('/games/anagrams?mode=links', 'links-slot-2'),
    '110': ('/games/anagrams?mode=linked-grid', 'letter-grid-0-0'),
    '134': ('/games/anagrams?mode=honeycomb', 'letter-grid-1--1'),
  };
  for (final theme in Brightness.values) {
    for (final MapEntry(key: id, value: (route, control)) in cases.entries) {
      testWidgets('$id / ${theme.name} on a narrow phone with larger text', (
        t,
      ) async {
        await t.binding.setSurfaceSize(const Size(330, 740));
        addTearDown(() => t.binding.setSurfaceSize(null));
        SharedPreferences.setMockInitialValues({'language': 'ru'});
        await L.load('ru');
        await t.runAsync(() async {
          final fontFile = Platform.environment['WORD_FIELD_FONT'];
          if (out != null && fontFile != null) {
            await (FontLoader('WordsAudit')..addFont(
                  File(fontFile).readAsBytes().then(ByteData.sublistView),
                ))
                .load();
            await (FontLoader('MaterialIcons')
                  ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
                .load();
          }
          for (final asset in [
            'assets/words/diogen-words.ru.json',
            'assets/words/odd-word-glyphs.json',
          ]) {
            rootBundle.evict(asset);
            await rootBundle.loadString(asset);
          }
        });
        final state = await SharedState.open();
        LevelLadder.newScreen();
        GamePreset.set({'auto': '1'});
        addTearDown(GamePreset.clear);
        const key = ValueKey('words-polish-capture');
        ThemeData forEvidence(ThemeData theme) =>
            out == null || Platform.environment['WORD_FIELD_FONT'] == null
            ? theme
            : theme.copyWith(
                textTheme: theme.textTheme.apply(fontFamily: 'WordsAudit'),
                primaryTextTheme: theme.primaryTextTheme.apply(
                  fontFamily: 'WordsAudit',
                ),
              );
        await t.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: forEvidence(
                appShellTheme(
                  state,
                  brightness: theme,
                  templateOverride: UiTemplate.aurora,
                ),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: AuroraGameScope(
                route: route,
                child: Builder(
                  builder: (context) => Theme(
                    data: forEvidence(Theme.of(context)),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        fontFamily:
                            out == null ||
                                Platform.environment['WORD_FIELD_FONT'] == null
                            ? null
                            : 'WordsAudit',
                      ),
                      child: switch (id) {
                        '028' => WordConnectionsScreen(state: state),
                        '039' => OddWordScreen(state: state),
                        '052' => WordLinksScreen(state: state),
                        '110' => LetterGridScreen(
                          state: state,
                          mode: LetterGridMode.linked,
                        ),
                        _ => LetterGridScreen(
                          state: state,
                          mode: LetterGridMode.honeycomb,
                        ),
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final target = find.byKey(ValueKey(control));
        for (var i = 0; i < 120 && target.evaluate().isEmpty; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await t.pump(const Duration(milliseconds: 25));
        }
        expect(target, findsWidgets);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        if (out != null) {
          final boundary = t.renderObject<RenderRepaintBoundary>(
            find.byKey(key),
          );
          Future<void> saveFrame(String suffix) async {
            await t.pumpAndSettle();
            await t.runAsync(() async {
              final image = await boundary.toImage(pixelRatio: 2);
              final png = (await image.toByteData(
                format: ui.ImageByteFormat.png,
              ))!;
              await File('$out/$id-${theme.name}$suffix.png')
                  .writeAsBytes(png.buffer.asUint8List());
              image.dispose();
            });
          }

          await saveFrame('');
          final move = switch (id) {
            '028' => find.byKey(const ValueKey('connections-code-4')),
            '039' => find.byKey(const ValueKey('odd-word-СОН')),
            '052' => find.byKey(const ValueKey('links-word-КИНО')),
            _ =>
              find
                  .byWidgetPredicate(
                    (widget) =>
                        widget is InkWell &&
                        widget.onTap != null &&
                        widget.key.toString().contains('letter-grid-'),
                  )
                  .first,
          };
          await t.ensureVisible(move);
          await t.tap(move);
          await t.pumpAndSettle();
          if (id == '028') {
            final choice = find.byKey(const ValueKey('connections-letter-Ы'));
            await t.ensureVisible(choice);
            await t.tap(choice);
          }
          await saveFrame('-move');
        }
      });
    }
  }
}
