import assert from 'node:assert/strict';
import { setTimeout } from 'node:timers/promises';

const locales = ['ru', 'en-US'];
const group = 'IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE';
const reviewStates = new Set(['READY_FOR_REVIEW', 'WAITING_FOR_REVIEW', 'IN_REVIEW']);

/// Find only the review attached to the exact iOS version record. This does
/// not approve, cancel or submit anything; the write path still requires IDs.
export async function findReviewedDraft({ call, appId, previous }) {
  assert.equal(previous?.attributes?.platform, 'IOS');
  assert.ok(reviewStates.has(previous.attributes.appStoreState));
  const query = new URLSearchParams({
    'filter[platform]': 'IOS', include: 'appStoreVersionForReview,items', limit: '40',
  });
  const { data, links } = await call('GET', `/apps/${appId}/reviewSubmissions?${query}`);
  assert.ok(!links?.next, 'Cannot identify a review from a partial queue');
  const matches = data.filter(entry =>
    entry.attributes.platform === 'IOS' && reviewStates.has(entry.attributes.state) &&
    entry.relationships?.appStoreVersionForReview?.data?.id === previous.id);
  assert.equal(matches.length, 1, 'Expected exactly one active submission for the named version');
  return { versionId: previous.id, submissionId: matches[0].id };
}

async function mediaSnapshot(call, id) {
  const { data } = await call('GET', `/appStoreVersions/${id}/appStoreVersionLocalizations?limit=50`);
  return Promise.all(locales.map(async locale => {
    const matches = data.filter(item => item.attributes.locale === locale);
    assert.equal(matches.length, 1, `Expected one existing ${locale} localization`);
    const loc = matches[0];
    for (const key of ['description', 'keywords', 'supportUrl']) {
      assert.ok(loc.attributes[key], `Missing ${locale} ${key}`);
    }
    const query = new URLSearchParams({
      'filter[placementGroup]': group, sort: 'placementGroupPosition', limit: '50',
    });
    const { data: placements, links } = await call(
      'GET', `/appStoreVersionLocalizations/${loc.id}/placements?${query}`,
    );
    assert.ok(!links?.next, 'Cannot verify paginated media safely');
    assert.deepEqual(placements.map(p => p.attributes.placementType), [
      'APP_PREVIEW', 'APP_PREVIEW', ...Array(10).fill('APP_SCREENSHOT'),
    ], `Video and screenshots have unexpected order in ${locale}`);
    return {
      locale, locId: loc.id, placements: placements.map(({ id, attributes, relationships }) => {
        assert.equal(attributes.state, 'ACTIVE');
        const asset = (relationships?.video ?? relationships?.image)?.data?.id;
        return [id, attributes.placementType, attributes.placementGroupPosition, asset ?? null];
      }),
    };
  }));
}

export async function inspectReviewedDraft({
  call, appId, previous, versionId, submissionId,
}) {
  assert.equal(previous?.id, versionId, 'Different draft; no change made');
  assert.equal(previous.attributes.platform, 'IOS');
  assert.ok(['MANUAL', 'AFTER_APPROVAL'].includes(previous.attributes.releaseType));
  assert.ok(previous.attributes.copyright, 'Existing version has no copyright');
  assert.ok(reviewStates.has(previous.attributes.appStoreState),
    `Old iOS version is ${previous.attributes.appStoreState}; no change made`);

  const before = await mediaSnapshot(call, versionId);
  const query = new URLSearchParams({
    'filter[platform]': 'IOS', include: 'appStoreVersionForReview,items', limit: '40',
  });
  const queue = await call('GET', `/apps/${appId}/reviewSubmissions?${query}`);
  const live = queue.data.filter(entry => reviewStates.has(entry.attributes.state));
  console.log('iOS active submissions (read-only):', JSON.stringify(live.map(entry => ({
    id: entry.id, state: entry.attributes.state, platform: entry.attributes.platform,
    versionId: entry.relationships?.appStoreVersionForReview?.data?.id ?? null,
    items: entry.relationships?.items?.data?.length ?? null,
  }))));
  const submission = live.find(entry => entry.id === submissionId);
  assert.ok(submission, 'Expected review is no longer active; no change made');
  for (const entry of live.filter(x => x.id !== submissionId)) {
    const referencedId = entry.relationships?.appStoreVersionForReview?.data?.id;
    if (!referencedId) continue;
    const { data: record } = await call('GET', `/appStoreVersions/${referencedId}`);
    const { platform, versionString, appStoreState } = record.attributes;
    console.log(`Independent submission ${entry.id} references ${platform} ${versionString}: ${appStoreState}`);
    // Standalone review items may reference the already-distributed version.
    // An unrelated editable or in-review iOS version is not safe to touch.
    assert.ok(platform !== 'IOS' || ['READY_FOR_SALE', 'READY_FOR_DISTRIBUTION'].includes(appStoreState),
      'There is another active iOS version review; no change made');
  }
  assert.equal(submission.relationships.appStoreVersionForReview.data.id, versionId);
  const items = submission.relationships?.items?.data;
  assert.equal(items?.length, 1, 'Refusing to withdraw unrelated review items');
  const item = queue.included?.find(row => row.id === items[0].id && row.type === 'reviewSubmissionItems');
  const relation = item?.relationships?.appStoreVersion?.data;
  assert.ok(!relation || relation.id === versionId, 'Review item differs from expected draft');
  return before;
}

// Reuses the version record so that approved media and metadata stay attached.
export async function replaceReviewedDraft({
  call, appId, previous, versionId, submissionId, versionString, buildId, pause = setTimeout,
}) {
  const before = await inspectReviewedDraft({ call, appId, previous, versionId, submissionId });
  await call('PATCH', `/reviewSubmissions/${submissionId}`, { data: {
    type: 'reviewSubmissions', id: submissionId, attributes: { canceled: true },
  } });
  console.log(`Apple приняла отзыв ${previous.attributes.versionString} (${submissionId})`);
  const path = `/appStoreVersions/${versionId}`;
  let confirmed = false;
  for (let tries = 0; tries < 24; tries++) {
    const { data } = await call('GET', path);
    if (data.attributes.appStoreState === 'DEVELOPER_REJECTED') {
      confirmed = true;
      break;
    }
    await pause(5000);
  }
  assert.ok(confirmed, 'Review cancellation not confirmed; did not alter version or build');
  const { data: updated } = await call('PATCH', path, { data: {
    type: 'appStoreVersions', id: versionId,
    attributes: { versionString, releaseType: previous.attributes.releaseType },
    relationships: { build: { data: { type: 'builds', id: buildId } } },
  } });
  assert.equal(updated.id, versionId);
  assert.equal(updated.attributes.versionString, versionString);
  assert.equal(updated.attributes.releaseType, previous.attributes.releaseType);
  const build = await call('GET', path + '/relationships/build');
  assert.equal(build.data?.id, buildId, 'Incorrect attached build; did not submit');
  assert.deepEqual(await mediaSnapshot(call, versionId), before,
    'Media placements changed unexpectedly; did not submit');
  console.log(`Тот же черновик теперь ${versionString}; сборка прикреплена, 12 медиа RU и 12 EN сохранены`);
  return updated;
}
