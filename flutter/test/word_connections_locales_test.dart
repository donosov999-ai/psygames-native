import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:psygames_flutter/games/word_connections/model.dart';
import 'package:psygames_flutter/games/word_connections/screen.dart';
import 'package:psygames_flutter/games/word_puzzles/locale.dart';
import 'package:psygames_flutter/shell/app_look.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/settings_screen.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/diogen_words_answers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final language in [...L.locales, ...L.beta.keys]) {
    test('all $language word connections boards have a unique key', () async {
      final boards = await loadWordConnections(language);
      expect(boards, hasLength(20));
      expect(boards.map((board) => board.id).toSet(), hasLength(20));
      final progressId = wordPuzzleProgressId('word_connections', language);
      expect(
        progressId,
        language == 'en' ? 'word_connections' : 'word_connections_$language',
      );
      for (final board in boards) {
        if (language != 'en' && language != 'ru') {
          expect(board.id, startsWith('word-connections-$language-'));
          expect(board.plurals.keys, unorderedEquals(board.roots));
        }
        final tiles = board.symbols;
        expect(tiles.every((tile) => tile.characters.length == 1), isTrue);
        expect(tiles.toSet(), hasLength(tiles.length));
        final solution = {
          for (final (index, tile) in tiles.indexed) index + 1: tile,
        };
        final roots = board.roots;
        final sequence = roots.expand((root) => [root, board.plural(root)]);
        final coded = sequence.map(board.code).toList();
        expect(
          coded.expand((row) => row),
          isNot(contains(0)),
          reason: board.id,
        );
        expect(
          board.clues.entries.every((e) => solution[e.key] == e.value),
          isTrue,
        );
        expect(board.accepts(solution), isTrue, reason: board.id);
        final free = solution.keys
            .where((code) => !board.clues.containsKey(code))
            .toList();
        expect(free.length, greaterThanOrEqualTo(2));
        expect(
          board.accepts({
            ...solution,
            free[0]: solution[free[1]]!,
            free[1]: solution[free[0]]!,
          }),
          isFalse,
          reason: board.id,
        );
        final validKeys = permutations(roots).where((ordering) {
          final key = {...board.clues};
          final letters = ordering
              .expand((root) => [root, board.plural(root)])
              .toList();
          for (final (row, word) in letters.indexed) {
            final units = word.characters.toList();
            if (units.length != coded[row].length) return false;
            for (final (column, unit) in units.indexed) {
              final digit = coded[row][column];
              if (key.putIfAbsent(digit, () => unit) != unit) return false;
            }
          }
          if (key.values.toSet().length != key.length) return false;
          expect(board.accepts(key), isTrue, reason: board.id);
          return true;
        });
        expect(validKeys, hasLength(1), reason: board.id);
      }
    });
  }
  testWidgets('settings select every word-bank language and keep its data', (
    t,
  ) async {
    const englishLevel = 'psygames_word_connections_level___shared__';
    const turkishLevel = 'psygames_word_connections_tr_level___shared__';
    const turkishStars = 'psygames_word_connections_tr_stars___shared__';
    const turkishDraft =
        'psygames_word_connections_draft_nzt48_word-connections-tr-01';
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      'psygames_active_profile': 'nzt48',
      englishLevel: '8',
      turkishLevel: '1',
      turkishStars: '{"1":2}',
    });
    PackageInfo.setMockInitialValues(
      appName: 'PsyGames',
      packageName: 'pro.psygames.psygamesFlutter',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    final state = await SharedState.open();
    await t.runAsync(() async {
      await L.load('en');
      await AppLook.load(state);
    });
    await t.binding.setSurfaceSize(const Size(390, 780));
    addTearDown(() => t.binding.setSurfaceSize(null));

    Future<void> selectLanguage(String language) async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(MaterialApp(home: SettingsScreen(state: state)));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 70)),
      );
      await t.pumpAndSettle();
      final tile = find.byKey(ValueKey('settings-lang-$language'));
      await t.ensureVisible(tile);
      await t.runAsync(() async {
        await t.tap(tile);
        await Future<void>.delayed(const Duration(milliseconds: 70));
      });
      await t.pumpAndSettle();
      expect(state.uiLanguage, language);
    }

    Future<void> openBoard() async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        MaterialApp(home: WordConnectionsScreen(state: state)),
      );
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 70)),
      );
      await t.pumpAndSettle();
      final dismissRules = find.byKey(const Key('game-rules-close'));
      if (dismissRules.evaluate().isNotEmpty) {
        await t.tap(dismissRules);
        await t.pumpAndSettle();
      }
      await t.tap(find.byKey(const Key('game-start')));
      await t.pumpAndSettle();
    }

    for (final language in [...L.locales, ...L.beta.keys]) {
      if (language == 'en' || language == 'tr') continue;
      await selectLanguage(language);
      await openBoard();
      final board = (await t.runAsync(() => loadWordConnections(language)))!
          .first;
      expect(
        find.text((board.roots.toList()..sort()).join('  ·  ')),
        findsOneWidget,
      );
    }
    await selectLanguage('tr');
    expect(
      state.language,
      'en',
      reason: 'other beta data still resolves independently',
    );
    final puzzle = (await t.runAsync(() => loadWordConnections('tr')))!.first;
    final index = puzzle.symbols.indexWhere(
      (tile) => !puzzle.clues.containsValue(tile),
    );
    final field = find.byKey(ValueKey('connections-code-${index + 1}'));
    await openBoard();
    expect(
      find.text((puzzle.roots.toList()..sort()).join('  ·  ')),
      findsOneWidget,
    );
    await t.ensureVisible(field);
    await t.tap(field);
    await t.pumpAndSettle();
    final option = find.byKey(
      ValueKey('connections-letter-${puzzle.symbols[index]}'),
    );
    await t.ensureVisible(option);
    await t.tap(option);
    await t.pumpAndSettle();
    final saved = state.get(turkishDraft);
    expect(saved, isNotNull);
    expect((jsonDecode(saved!) as Map)['${index + 1}'], puzzle.symbols[index]);
    await selectLanguage('en');
    await openBoard();
    final english = (await t.runAsync(() => loadWordConnections('en')))![7];
    expect(
      find.text((english.roots.toList()..sort()).join('  ·  ')),
      findsOneWidget,
    );
    expect(state.get(englishLevel), '8');
    await selectLanguage('tr');
    await openBoard();
    expect(
      t.widget<Semantics>(field).properties.label,
      '${index + 1} · ${puzzle.symbols[index]}',
    );
    expect(state.get(turkishDraft), saved);
    expect(state.get(turkishStars), '{"1":2}');
  });
  testWidgets('Arabic keys stay readable and usable with large text', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ar'});
    final state = await SharedState.open();
    final puzzle = (await t.runAsync(() async {
      await L.load('ar');
      return loadWordConnections('ar');
    }))!.first;
    await t.binding.setSurfaceSize(const Size(330, 760));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.4)),
          child: child!,
        ),
        home: WordConnectionsScreen(state: state),
      ),
    );
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 70)),
    );
    await t.pumpAndSettle();
    final dismissRules = find.byKey(const Key('game-rules-close'));
    if (dismissRules.evaluate().isNotEmpty) {
      await t.tap(dismissRules);
      await t.pumpAndSettle();
    }
    await t.tap(find.byKey(const Key('game-start')));
    await t.pumpAndSettle();
    final codedPair = find.byKey(const ValueKey('connections-pair-0-source'));
    expect(codedPair, findsOneWidget);
    expect(Directionality.of(t.element(codedPair)), TextDirection.rtl);
    expect(
      MediaQuery.textScalerOf(t.element(codedPair)).scale(10),
      closeTo(14, .001),
    );
    final digit =
        puzzle.symbols.indexWhere((tile) => !puzzle.clues.containsValue(tile)) +
        1;
    final field = find.byKey(ValueKey('connections-code-$digit'));
    await t.ensureVisible(field);
    await t.tap(field);
    await t.pumpAndSettle();
    final option = find.byKey(
      ValueKey('connections-letter-${puzzle.symbols[digit - 1]}'),
    );
    await t.ensureVisible(option);
    await t.tap(option);
    await t.pumpAndSettle();
    expect(
      t.widget<Semantics>(field).properties.label,
      '$digit · ${puzzle.symbols[digit - 1]}',
    );
    expect(t.takeException(), isNull);
  });
}
