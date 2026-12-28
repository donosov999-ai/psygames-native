import { execFileSync } from 'node:child_process';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { nativeOutcomeRegistrations } from './native-outcome-registrations.mjs';

test('literal, named and enum routes resolve to their actual screen', () => {
  const maps = [`
    '/games/direct': (s) => DirectGame(state: s),
    classicRoute: (s) => ClassicGame(state: s),
    for (final mode in PuzzleMode.values)
      mode.route: (s) => PuzzleScreen(state: s, mode: mode),
    for (final opponent in Opponent.values)
      opponent.route: (s) => DuelScreen(state: s, opponent: opponent),
`];
  const dart = [`
const classicRoute = '/games/classic';
enum PuzzleMode {
  easy('/games/puzzle?mode=easy'),
  hard('/games/puzzle?mode=hard');
  const PuzzleMode(this.route);
  final String route;
}
enum Opponent {
  bot, friend;
  String get route => '/games/duel?opponent=$name';
}
`];
  const { screens } = nativeOutcomeRegistrations(maps, dart);
  assert.deepEqual([...screens], [
    ['/games/direct', 'DirectGame'], ['/games/classic', 'ClassicGame'],
    ['/games/puzzle?mode=easy', 'PuzzleScreen'], ['/games/puzzle?mode=hard', 'PuzzleScreen'],
    ['/games/duel?opponent=bot', 'DuelScreen'], ['/games/duel?opponent=friend', 'DuelScreen'],
  ]);
});

test('a switch exposes both its default and explicitly registered alternate screen', () => {
  const { screens, alternateScreens } = nativeOutcomeRegistrations([`
    '/games/sea': (s) => switch (Pick.parse(GamePreset.str('mode'))) {
      final choice? => DuelScreen(state: s, choice: choice),
      null => SoloScreen(state: s),
    },
`], []);
  assert.equal(screens.get('/games/sea'), 'SoloScreen');
  assert.deepEqual(alternateScreens.get('/games/sea'), ['DuelScreen']);
});

test('ambiguous constants, switches without a default, and unsupported enum routes stay unresolved', () => {
  const { screens } = nativeOutcomeRegistrations([`
    collision: (s) => SomeScreen(state: s),
    '/games/no-default': (s) => switch (Pick.value) {
      Pick.x => FirstScreen(state: s),
      Pick.y => SecondScreen(state: s),
    },
    for (final v in Unsupported.values)
      v.route: (s) => UnsupportedScreen(state: s),
`], [`
const collision = '/games/first';
const collision = '/games/second';
enum Unsupported {
  one('/games/no-route-field');
  const Unsupported(this.displayText);
  final String displayText;
}
`]);
  assert.equal(screens.size, 0);
});

test('canonical audit proves shared outcomes for the three R7 registration shapes', () => {
  const audit = fileURLToPath(new URL('./audit-result-frames.mjs', import.meta.url));
  const { issues, routes } = JSON.parse(execFileSync(
    process.execPath, [audit, '--check', '--json'], { encoding: 'utf8' },
  ));
  assert.deepEqual(issues, []);
  for (const [route, screen] of [
    ['/games/goods-sort', 'GoodsSortScreen'],
    ['/games/dots-connect', 'DotsConnectScreen'],
    ['/games/submarines', 'SubmarinesScreen'],
  ]) {
    const result = routes.find(row => row.route === route);
    assert.equal(result?.screen, screen);
    assert.equal(result?.surface, 'adapter-call');
  }
});
