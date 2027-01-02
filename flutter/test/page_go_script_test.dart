import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

/// Скрипт, которым оболочка уводит страницу на вкладку. Исполняется настоящим JS на подставной
/// странице: при холодном запуске роутер появляется позже просьбы.
void main() {
  List<Object?> run(List<String> scripts, {int? routerAt, int throws = 0, int wait = 400}) {
    final result = Process.runSync('node', ['-e', '''
const log = [];
const window = globalThis;
globalThis.location = { replace: (u) => log.push('reload ' + u), assign: (u) => log.push('load ' + u) };
let bad = $throws;
const router = () => {
  window.__psyReplace = (r) => { if (bad-- > 0) throw new Error('not ready'); log.push('replace ' + r); };
  window.__psyPush = (r) => log.push('push ' + r);
};
${routerAt == 0 ? 'router();' : routerAt == null ? '' : 'setTimeout(router, $routerAt);'}
${scripts.join('\n')}
const now = JSON.stringify(log);
setTimeout(() => { console.log(JSON.stringify([JSON.parse(now), log])); process.exit(0); }, $wait);
''']);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return jsonDecode(result.stdout as String) as List<Object?>;
  }

  const origin = 'http://127.0.0.1:1';
  final workout = HybridApp.pageGoJs(origin, '/warmup-picker');

  test('страница уже работает — переход сразу и один раз', () {
    expect(run([workout], routerAt: 0), [
      ['replace /warmup-picker'],
      ['replace /warmup-picker'],
    ]);
    expect(run([HybridApp.pageGoJs(origin, '/games/x?a=1', push: true)], routerAt: 0).last, [
      'push /games/x?a=1',
    ]);
  });

  test('холодный запуск: ждём роутер и не перезагружаем страницу', () {
    expect(run([workout], routerAt: 120), [
      <Object?>[],
      ['replace /warmup-picker'],
    ]);
  });

  test('роутер есть, но ещё не готов — просьба не теряется', () {
    expect(run([workout], routerAt: 60, throws: 2).last, ['replace /warmup-picker']);
  });

  test('пока ждали, нажали другую вкладку — открывается только она', () {
    final games = HybridApp.pageGoJs(origin, '/games');
    expect(run([workout, games], routerAt: 120).last, ['replace /games']);
  });
}
