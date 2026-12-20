import { readFileSync } from 'node:fs';
import { join } from 'node:path';

test('local gate lets an overloaded machine limit Flutter concurrency without dropping tests', () => {
  const script = readFileSync(
    join(__dirname, '../../../scripts/local-gate.sh'),
    'utf8',
  );
  expect(script).toContain('CORES="${CORES:-');
  expect(script).toContain('flutter test -j');
});
