import '../../shell/hub_screen.dart';

/// Two modes of the same Monster Traits game, grouped only at the hub door.
/// Each mode retains its canonical URL, level key and native screen.
const searchModeGroups = [
  HubModeGroup('searchGroupMonsters', [
    '/games/monster-traits',
    '/games/monster-traits?mode=missing',
  ], nativeHomes: true),
];
