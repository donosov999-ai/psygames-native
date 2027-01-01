import { readFileSync } from 'node:fs';
import { join } from 'node:path';

const root = join(__dirname, '../../..');

test('the full anagram audit runs in a fresh CI job and is not dropped from the main suite', () => {
  const workflow = readFileSync(
    join(root, '.github/workflows/flutter-pilot.yml'),
    'utf8',
  );
  const audit = readFileSync(
    join(root, 'flutter/test/anagram_course_audit_test.dart'),
    'utf8',
  );

  expect(audit).toContain("tags: ['course-audit']");
  expect(workflow).toContain("--exclude-tags 'course-audit || course-ui'");
  expect(workflow).not.toContain(
    '--exclude-tags course-audit --exclude-tags course-ui',
  );
  expect(workflow).toContain('  course_audit:');
  expect(workflow).toContain(
    'flutter test --no-pub --tags course-audit',
  );
  expect(workflow).toContain('test/anagram_course_audit_test.dart');
  expect(workflow).toContain('fail-fast: false');
  expect(workflow).toContain('--dart-define=COURSE_AUDIT_LOCALES=');
  expect(audit).toContain(
    "String.fromEnvironment('COURSE_AUDIT_LOCALES')",
  );
});

test('all course UI probes run separately on the pinned Ubuntu image', () => {
  const workflow = readFileSync(
    join(root, '.github/workflows/flutter-pilot.yml'),
    'utf8',
  );
  const courseUi = workflow.split('  course_ui:')[1].split('  probes:')[0];
  for (const file of [
    'flutter/test/anagram_course_translations_test.dart',
    'flutter/test/anagram_course_screen_test.dart',
    'flutter/test/design/anagram_course_capture_test.dart',
  ]) {
    expect(readFileSync(join(root, file), 'utf8')).toContain(
      "@Tags(['course-ui'])",
    );
    expect(courseUi).toContain(
      `flutter test --no-pub --tags course-ui ${file.replace('flutter/', '')}`,
    );
  }
  expect(workflow).toContain('  course_ui:');
  expect(workflow).toContain('--tags course-ui');

  // Новая Ubuntu роняет flutter_tester, а машину Mac GitHub не всегда даёт (28 ложно-красных прогонов).
  expect(courseUi).toContain('runs-on: ubuntu-24.04');
  expect(
    courseUi.match(/flutter test --no-pub --tags course-ui/g),
  ).toHaveLength(3);
});

test('transition audit does not depend on the optional remote AI service', () => {
  const audit = readFileSync(
    join(root, 'frontend/scripts/transition-audit.mjs'),
    'utf8',
  );

  expect(audit).toContain("ctx.route('**/functions/v1/ai-insight'");
  expect(audit).toContain('route.abort()');
});

test('Play release does not rerun the separately verified heavy course suites', () => {
  const workflow = readFileSync(
    join(root, '.github/workflows/flutter-play.yml'),
    'utf8',
  );

  expect(workflow).toContain(
    "flutter test --reporter compact --exclude-tags 'course-audit || course-ui'",
  );
});
