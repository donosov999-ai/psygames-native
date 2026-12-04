import { PROFILE_BY_ID } from '@/src/constants/profiles';
import { разобратьДляНатива, заводскойСостав, совместитьСоставы } from '@/src/services/playlistOverride';
import { заводскойФайл } from '@/src/services/warmupData';

describe('profile catalogue playlists', () => {
  it('ships both age groups without rewriting the existing school-age workout', () => {
    const factory = заводскойСостав()!;
    expect(PROFILE_BY_ID.kids.display_name).toBe('Дети 7+');
    expect(PROFILE_BY_ID.preschool.display_name).toBe('Дети 4–6');
    expect(factory.профили.kids.каталог?.старт).toHaveLength(6);
    expect(factory.профили.kids.каталог?.дальше).toHaveLength(4);
    expect(factory.профили.preschool.каталог?.старт).toHaveLength(4);
    expect(factory.профили.preschool.каталог?.дальше).toHaveLength(2);
    expect(factory.профили.kids.утро?.map(step => step.game_id))
      .toEqual(заводскойФайл.профили.kids.утро.map((step: { game_id: string }) => step.game_id));
  });

  it('accepts a personal mode in an override and rejects hubs, duplicate and invalid routes', () => {
    const imported = разобратьДляНатива(JSON.stringify({
      app: 'PsyGames-Playlists', format: 1,
      профили: { kids: { каталог: {
        старт: ['/games/picture-pairs?pairsMode=levels', '/games/picture-pairs?auto=1', '/games/search-hub'],
        дальше: ['/games/picture-pairs?pairsMode=levels', '/games/visual-search'],
      } } },
    }));
    expect(imported.ok).toBe(true);
    expect(imported.dropped).toHaveLength(3);
    const base = заводскойСостав()!;
    const combined = совместитьСоставы(base, JSON.parse(imported.saved!));
    expect(combined.профили.kids.каталог).toEqual({
      старт: ['/games/picture-pairs?pairsMode=levels'],
      дальше: ['/games/visual-search'],
    });
    expect(combined.профили.kids.утро).toEqual(base.профили.kids.утро);
    expect(combined.профили.preschool.каталог).toEqual(base.профили.preschool.каталог);
  });
});
