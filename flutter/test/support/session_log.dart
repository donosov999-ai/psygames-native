import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/session_report.dart';

/// Партии, ушедшие в статистику за пробу — то самое тело, что получает `saveSession`.
///
/// Часы игры каждым чтением уходят на 40 мс: партия заведомо длится больше нуля, и
/// «0 секунд» в отчёте означает, что экран время не передал.
List<Map<String, dynamic>> listenSessions() {
  final sent = <Map<String, dynamic>>[];
  final sink = SessionReport.sink, wall = gameWallMs;
  var ms = 0;
  gameWallMs = () => ms += 40;
  SessionReport.sink = (json) async => sent.add(jsonDecode(json) as Map<String, dynamic>);
  addTearDown(() {
    SessionReport.sink = sink;
    gameWallMs = wall;
  });
  return sent;
}
