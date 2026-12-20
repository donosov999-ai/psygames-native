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
  expect(workflow).toContain('--exclude-tags course-audit');
  expect(workflow).toContain('  course_audit:');
  expect(workflow).toContain(
    'flutter test --no-pub --tags course-audit test/anagram_course_audit_test.dart',
  );
});
