import { spawnSync } from 'node:child_process';
const url = new URL(process.env.DATABASE_URL);
if (
  process.env.NODE_ENV !== 'test' ||
  !['localhost', '127.0.0.1'].includes(url.hostname) ||
  !url.pathname.endsWith('_test')
) {
  throw new Error('Use a local test database ending in _test.');
}
const result = spawnSync(process.execPath, ['node_modules/prisma/build/index.js', 'migrate', 'deploy'], {
  stdio: 'inherit',
});
process.exitCode = result.status ?? 1;
