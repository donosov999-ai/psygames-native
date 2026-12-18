import assert from 'node:assert/strict';
import test from 'node:test';
import { findReviewedDraft, replaceReviewedDraft } from './appstore-replace-draft.mjs';

function fixture({ extraItem = false, mediaLost = false, outdated = false, otherVersion = 'none', releaseType = 'MANUAL' } = {}) {
  const previous = { id: 'old-draft', attributes: {
    platform: 'IOS', versionString: '2.74.5', releaseType,
    copyright: 'PsyGames', appStoreState: outdated ? 'PENDING_DEVELOPER_RELEASE' : 'IN_REVIEW',
  } };
  const trace = [];
  let updated = false;
  const loc = locale => ({
    id: locale, attributes: { locale, description: 'Description', keywords: 'game', supportUrl: 'https://example.com' },
  });
  const call = async (method, path, request) => {
    trace.push({ method, path, request });
    if (path.includes('appStoreVersionLocalizations?')) {
      return { data: [loc('ru'), loc('en-US')] };
    }
    if (path.includes('/placements?')) {
      return { data: Array.from({ length: updated && mediaLost ? 11 : 12 }, (_, i) => ({
        id: `p-${i}`, attributes: { placementType: i < 2 ? 'APP_PREVIEW' : 'APP_SCREENSHOT',
          state: 'ACTIVE', placementGroupPosition: i },
      })) };
    }
    if (path.startsWith('/apps/app/reviewSubmissions?')) {
      return { data: [{
        id: 'old-review', attributes: { state: 'IN_REVIEW', platform: 'IOS' },
        relationships: { appStoreVersionForReview: { data: { id: 'old-draft' } },
          items: { data: extraItem ? [{ id: 'item' }, { id: 'other' }] : [{ id: 'item' }] } },
      }, {
        id: 'other-review', attributes: { state: 'WAITING_FOR_REVIEW' },
        relationships: { appStoreVersionForReview: { data: otherVersion === 'none' ? null : { id: 'another-draft' } } },
      }] };
    }
    if (path === '/appStoreVersions/another-draft' && method === 'GET') {
      return { data: { attributes: { platform: 'IOS', versionString: '2.74.2', appStoreState: otherVersion } } };
    }
    if (path === '/reviewSubmissions/old-review' && method === 'PATCH') {
      assert.deepEqual(request.data.attributes, { canceled: true });
      return {};
    }
    if (path === '/appStoreVersions/old-draft' && method === 'GET') {
      return { data: { attributes: { appStoreState: 'DEVELOPER_REJECTED' } } };
    }
    if (path === '/appStoreVersions/old-draft' && method === 'PATCH') {
      updated = true;
      assert.equal(request.data.relationships.build.data.id, 'new-build');
      return { data: { id: 'old-draft', attributes: request.data.attributes } };
    }
    if (path === '/appStoreVersions/old-draft/relationships/build') {
      return { data: { id: 'new-build' } };
    }
    throw new Error(`Unexpected ${method} ${path}`);
  };
  return { trace, request: {
    call, appId: 'app', previous, versionId: 'old-draft', submissionId: 'old-review',
    versionString: '2.74.8', buildId: 'new-build', pause: async () => {},
  } };
}

test('finds the exact iOS version review with GETs only', async () => {
  const { trace, request } = fixture({ otherVersion: 'WAITING_FOR_REVIEW' });
  assert.deepEqual(await findReviewedDraft(request), {
    versionId: 'old-draft', submissionId: 'old-review',
  });
  assert.ok(trace.every(event => event.method === 'GET'));
});

test('moves one reviewed draft in place; no media write and no publish', async () => {
  const { trace, request } = fixture();
  const result = await replaceReviewedDraft(request);
  assert.equal(result.id, 'old-draft');
  assert.deepEqual(trace.filter(x => x.method !== 'GET').map(x => [x.method, x.path]), [
    ['PATCH', '/reviewSubmissions/old-review'],
    ['PATCH', '/appStoreVersions/old-draft'],
  ]);
});

test('does not withdraw a submission with another item', async () => {
  const { trace, request } = fixture({ extraItem: true });
  await assert.rejects(replaceReviewedDraft(request), /unrelated review items/);
  assert.ok(trace.every(x => x.method === 'GET'));
});

test('does not touch another active iOS version review', async () => {
  const { trace, request } = fixture({ otherVersion: 'WAITING_FOR_REVIEW' });
  await assert.rejects(replaceReviewedDraft(request), /another active iOS version/);
  assert.ok(trace.every(x => x.method === 'GET'));
});

test('leaves independent review items referencing the published version alone', async () => {
  const { trace, request } = fixture({ otherVersion: 'READY_FOR_DISTRIBUTION' });
  await replaceReviewedDraft(request);
  assert.ok(trace.filter(x => x.path.includes('other-review') || x.path.includes('another-draft'))
    .every(x => x.method === 'GET'));
});

test('does not withdraw an already approved version', async () => {
  const { trace, request } = fixture({ outdated: true });
  await assert.rejects(replaceReviewedDraft(request), /PENDING_DEVELOPER_RELEASE/);
  assert.equal(trace.length, 0);
});

test('does not hand off media that disappear after updating the draft', async () => {
  const { request } = fixture({ mediaLost: true });
  await assert.rejects(replaceReviewedDraft(request), /unexpected order/);
});

test('preserves AFTER_APPROVAL when replacing the reviewed draft', async () => {
  const { trace, request } = fixture({ releaseType: 'AFTER_APPROVAL' });
  const result = await replaceReviewedDraft(request);
  assert.equal(result.attributes.releaseType, 'AFTER_APPROVAL');
  const update = trace.find(event => event.method === 'PATCH' && event.path === '/appStoreVersions/old-draft');
  assert.equal(update?.request.data.attributes.releaseType, 'AFTER_APPROVAL');
});
