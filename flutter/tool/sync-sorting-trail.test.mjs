import assert from 'node:assert/strict';
import { readFile, mkdtemp, mkdir, writeFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { test } from 'node:test';
import { planSortingTrail, syncSortingTrail } from './sync-sorting-trail.mjs';

const root = new URL('../assets/', import.meta.url);
const load = async file => JSON.parse(await readFile(new URL(file, root), 'utf8'));
const files = ['goods_sort.json', 'sort_tubes.json', 'cake_sort.json', 'tower_london.json'];
const hubs = await load('hubs.json');
const catalogs = Object.fromEntries(await Promise.all(files.map(async f => [f, await load('levels/' + f)])));
const published = await load('levels/sorting-trail-candidate.json');

test('checked-in output is reproducible and contains each task exactly once', async () => {
  assert.deepEqual(planSortingTrail(hubs, catalogs), published);
  assert.deepEqual(planSortingTrail(hubs, catalogs, published), published);
  assert.equal(await syncSortingTrail('--check'), published.steps.length);
});

test('one new goods level appends one entry and leaves the published order intact', () => {
  const sources = structuredClone(catalogs);
  const goods = sources['goods_sort.json'].levels;
  const level = goods.length + 1;
  goods.push({ ...goods[0], level });
  const next = planSortingTrail(hubs, sources, published);
  assert.deepEqual(next.steps.slice(0, -1), published.steps);
  assert.equal(next.steps.filter(step => step.taskId === `goods-sort/${level}`).length, 1);
});

test('duplicate, deletion, retargeting, unsupported route and invalid params fail', () => {
  const changed = mutate => {
    const sources = structuredClone(catalogs);
    mutate(sources['goods_sort.json'].levels);
    return sources;
  };
  assert.throws(() => planSortingTrail(hubs, changed(rows => rows.push(rows[0])), published), /Duplicate/);
  assert.throws(() => planSortingTrail(hubs, changed(rows => rows.pop()), published), /missing/);
  assert.throws(() => planSortingTrail(hubs, changed(rows => rows[0].reference++), published), /points elsewhere/);
  assert.throws(() => planSortingTrail(hubs, changed(rows => delete rows[0].cells), published), /parameters/);
  const missing = structuredClone(hubs);
  missing.hubs['/games/sorting-hub'] = missing.hubs['/games/sorting-hub'].filter(x => x.route !== '/games/goods-sort');
  assert.throws(() => planSortingTrail(missing, catalogs, published), /Unsupported route/);
});

test('--write is byte stable and a rejected deletion cannot overwrite the output', async () => {
  const dir = await mkdtemp(join(tmpdir(), 'sorting-trail-'));
  try {
    const url = pathToFileURL(dir + '/');
    const assets = join(dir, 'assets');
    const levels = join(assets, 'levels');
    await mkdir(levels, { recursive: true });
    await writeFile(join(assets, 'hubs.json'), JSON.stringify(hubs));
    for (const name of files) await writeFile(join(levels, name), JSON.stringify(catalogs[name]));
    const manifest = join(levels, 'sorting-trail-candidate.json');
    await syncSortingTrail('--write', url);
    const first = await readFile(manifest, 'utf8');
    await syncSortingTrail('--write', url);
    assert.equal(await readFile(manifest, 'utf8'), first);
    const changed = structuredClone(catalogs['goods_sort.json']);
    changed.levels.pop();
    await writeFile(join(levels, 'goods_sort.json'), JSON.stringify(changed));
    await assert.rejects(syncSortingTrail('--write', url), /missing/);
    assert.equal(await readFile(manifest, 'utf8'), first);
  } finally {
    await rm(dir, { recursive: true });
  }
});
